#!/usr/bin/env python3
"""Generate the landing-page runtime config from the shared platform config."""

from __future__ import annotations

import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "config" / "platform.json"
TARGET = ROOT / "apps" / "landing-page" / "public" / "platform-config.json"


def load_source() -> dict:
    with SOURCE.open("r", encoding="utf-8-sig") as fh:
        return json.load(fh)


def build_landing_config(platform: dict) -> dict:
    services = platform["services"]
    backend_url = services["backend"]["url"].rstrip("/")
    return {
        "platformHealthUrl": f"{backend_url}/api/platform/health",
        "services": {
            "optimizer": {
                "name": "\u7b80\u5386\u4f18\u5316\u52a9\u624b",
                "url": services["optimizer"]["url"],
                "healthKey": "optimizer",
            },
            "generator": {
                "name": "\u7b80\u5386\u751f\u6210\u52a9\u624b",
                "url": services["generator"]["url"],
                "healthKey": "generator",
            },
            "radar": {
                "name": "\u6c42\u804c\u96f7\u8fbe",
                "url": services["jobRadar"]["url"],
                "healthKey": "job_radar",
            },
        },
    }


def stable_json(data: dict) -> str:
    return json.dumps(data, ensure_ascii=False, indent=2) + "\n"


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true", help="fail if generated file is missing or stale")
    args = parser.parse_args()

    expected = stable_json(build_landing_config(load_source()))
    if args.check:
        if not TARGET.exists():
            print(f"landing config missing: {TARGET}")
            return 1
        actual = TARGET.read_text(encoding="utf-8")
        if actual != expected:
            print(f"landing config stale: regenerate with python scripts/sync-landing-config.py")
            return 1
        print("landing config OK")
        return 0

    TARGET.parent.mkdir(parents=True, exist_ok=True)
    TARGET.write_text(expected, encoding="utf-8")
    print(f"wrote {TARGET.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
