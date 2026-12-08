#!/usr/bin/env python3
"""Policy checks on manifests rendered by `make template` / CI.

Usage: check-rendered.py RENDERED_DIR
"""

import re
import sys
from pathlib import Path

import yaml


def load(path: Path) -> list[dict]:
    return [d for d in yaml.safe_load_all(path.read_text()) if d]


def kinds(docs: list[dict]) -> set[str]:
    return {d["kind"] for d in docs}


def main(root: Path) -> int:
    errors: list[str] = []

    def check(cond: bool, msg: str) -> None:
        if not cond:
            errors.append(msg)

    for env, instances in (("dev", 1), ("prod", 3)):
        db = [d for d in load(root / env / "rag-db.yaml") if d["kind"] == "Cluster"]
        check(len(db) == 1, f"{env}: expected exactly one CNPG Cluster")
        if db:
            spec = db[0]["spec"]
            check(spec["instances"] == instances, f"{env}: expected {instances} database instance(s)")
            check("standard" in spec["imageName"], f"{env}: imageName must be a CNPG 'standard' image (pgvector)")
            sql = " ".join(spec["bootstrap"]["initdb"].get("postInitApplicationSQL", []))
            check("CREATE EXTENSION IF NOT EXISTS vector" in sql, f"{env}: pgvector is not created at bootstrap")

        app = load(root / env / "rag-app.yaml")
        for cm in (d for d in app if d["kind"] == "ConfigMap" and "RAG_DATABASE_URL" in d.get("data", {})):
            url = cm["data"]["RAG_DATABASE_URL"]
            check(not re.match(r"^postgres(ql)?://[^@/]*:[^@/]*@", url), f"{env}: RAG_DATABASE_URL contains a password")

        for a in (d for d in load(root / env / "apps.yaml") if d["kind"] == "Application"):
            src = a["spec"]["source"]
            name = a["metadata"]["name"]
            check("argocd.argoproj.io/sync-wave" in a["metadata"].get("annotations", {}), f"{env}/{name}: no sync wave")
            auto = a["spec"].get("syncPolicy", {}).get("automated", {})
            check(auto.get("prune") is True and auto.get("selfHeal") is True, f"{env}/{name}: automated prune/selfHeal off")
            if "chart" in src:
                rev = str(src.get("targetRevision", ""))
                check(bool(re.match(r"^v?\d+\.\d+\.\d+$", rev)), f"{env}/{name}: chart version not pinned ({rev!r})")

    dev_app, prod_app = kinds(load(root / "dev" / "rag-app.yaml")), kinds(load(root / "prod" / "rag-app.yaml"))
    check("PodDisruptionBudget" not in dev_app, "dev: rag-app should not have a PDB")
    check({"PodDisruptionBudget", "HorizontalPodAutoscaler"} <= prod_app, "prod: rag-app needs a PDB and an HPA")

    for e in errors:
        print(f"FAIL: {e}")
    print(f"{len(errors)} problem(s)" if errors else "all checks passed")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main(Path(sys.argv[1] if len(sys.argv) > 1 else "rendered")))
