#!/usr/bin/env python3
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

CONTRACTS = {
    "backend": {
        "roots": [ROOT / "backend" / "app"],
        "example": ROOT / "backend" / ".env.example",
        "patterns": [re.compile(r"os\.getenv\(\s*[\"']([A-Z0-9_]+)[\"']")],
        "ignore": {"APP_ENV"},
    },
    "resume-generator": {
        "roots": [ROOT / "apps" / "resume-generator" / "src"],
        "example": ROOT / "apps" / "resume-generator" / ".env.example",
        "patterns": [re.compile(r"process\.env\.([A-Z0-9_]+)")],
        "ignore": set(),
    },
    "resume-optimizer": {
        "roots": [ROOT / "apps" / "resume-optimizer" / "src"],
        "example": ROOT / "apps" / "resume-optimizer" / ".env.example",
        "patterns": [re.compile(r"import\.meta\.env\.([A-Z0-9_]+)")],
        "ignore": {"DEV"},
    },
}

EXCLUDED_PARTS = {"node_modules", ".next", "dist", "__pycache__", ".venv"}
TEXT_EXTS = {".py", ".ts", ".tsx", ".vue", ".js"}


def read_example_keys(path: Path) -> set[str]:
    keys: set[str] = set()
    for raw in path.read_text(encoding="utf-8-sig").splitlines():
        line = raw.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        keys.add(line.split("=", 1)[0].strip())
    return keys


def iter_source_files(roots: list[Path]):
    for root in roots:
        for path in root.rglob("*"):
            if not path.is_file() or path.suffix not in TEXT_EXTS:
                continue
            if any(part in EXCLUDED_PARTS for part in path.parts):
                continue
            if path.name.endswith(".test.ts") or path.name.endswith(".test.tsx"):
                continue
            yield path


def main() -> int:
    errors: list[str] = []
    for name, config in CONTRACTS.items():
        example = config["example"]
        if not example.exists():
            errors.append(f"missing env example for {name}: {example.relative_to(ROOT).as_posix()}")
            continue
        example_keys = read_example_keys(example)
        referenced: set[str] = set()
        for path in iter_source_files(config["roots"]):
            text = path.read_text(encoding="utf-8-sig")
            for pattern in config["patterns"]:
                referenced.update(pattern.findall(text))
        referenced -= set(config.get("ignore", set()))
        missing = sorted(referenced - example_keys)
        if missing:
            errors.append(f"{name} .env.example missing keys: {', '.join(missing)}")
        print(f"{name}: referenced={len(referenced)} example={len(example_keys)} missing={len(missing)}")

    if errors:
        print("env contract failed:", file=sys.stderr)
        for error in errors:
            print(f"  - {error}", file=sys.stderr)
        return 1
    print("env contract OK")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
