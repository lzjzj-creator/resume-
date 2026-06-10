from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

EXCLUDED_DIRS = {
    ".git",
    ".next",
    ".superpowers",
    ".turbo",
    ".venv",
    "__pycache__",
    "dist",
    "node_modules",
    "reports",
    "artifacts",
    ".boss_profile",
    ".temp",
}

EXCLUDED_SUFFIXES = {
    ".db",
    ".ico",
    ".jpg",
    ".jpeg",
    ".png",
    ".gif",
    ".webp",
    ".pdf",
    ".pyc",
    ".pyd",
    ".dll",
    ".exe",
    ".zip",
    ".gz",
    ".tar",
    ".lockb",
}

TEXT_SUFFIXES = {
    "",
    ".bat",
    ".cjs",
    ".css",
    ".env",
    ".example",
    ".gitignore",
    ".gitattributes",
    ".html",
    ".ini",
    ".js",
    ".json",
    ".jsx",
    ".md",
    ".mjs",
    ".ps1",
    ".py",
    ".sh",
    ".toml",
    ".ts",
    ".tsx",
    ".txt",
    ".vue",
    ".yaml",
    ".yml",
}

MOJIBAKE_MARKERS = [
    chr(0xFFFD),
    bytes([0xC3]).decode("latin1"),
    bytes([0xC2]).decode("latin1"),
    "\u00e2\u20ac\u0153",
    "\u00e2\u20ac",
    "\u00e2\u20ac\u2122",
    "\u00e2\u20ac\u00a2",
    "\u9359",  # ?
    "\u9225",  # ?
    "\u9518",  # ?
    "\u7ba0",  # ?-like mojibake fragments
    "\u93c8",  # ?
    "\u9358",  # ?
    "\u9471",  # ?
    "\u95ab",  # ?
    "\u93b6",  # ?
    "\u9429",  # ?
    "\u943d",  # ?
    bytes([0xE7, 0xAE]).decode("latin1"),
    bytes([0xE5, 0x8D]).decode("latin1"),
    bytes([0xE6, 0x9C]).decode("latin1"),
]

SECRET_PATTERNS = [
    re.compile(r"(?i)(api[_-]?key|secret|token|password)\s*=\s*['\"]?([A-Za-z0-9_\-]{24,})"),
    re.compile(r"(?i)sk-[A-Za-z0-9_\-]{20,}"),
]

ALLOWED_SECRET_FILES = {
    "backend/.env.example",
    "apps/resume-generator/.env.example",
    "apps/resume-optimizer/.env.example",
}

RAW_ERROR_RESPONSE_RE = re.compile(
    r"\b(?:NextResponse\.json|return\s+\{)\s*\(?\s*\{\s*error\s*:",
    re.IGNORECASE,
)

UNSTABLE_OPTIMIZER_SYMBOL_RE = re.compile(
    r'icon:\s*"[\u2302\u2713\u270e\u2197\u25ce\u25a5]"|journey-icon">[\u2302\u2713\u270e\u2197\u25ce\u25a5?]<'
)

REQUIRED_GITIGNORE_ENTRIES = {
    ".env",
    ".env.*",
    "!.env.example",
    "*.env.local",
    ".pytest_cache/",
    "artifacts/",
    "*.sqlite",
    "*.sqlite3",
    "*.db",
    "backend/.env",
    "backend/data/",
    "apps/*/.env",
    "apps/*/.env.local",
    "apps/job-radar/.boss_profile/",
    "apps/job-radar/reports/",
}


def rel(path: Path) -> str:
    return path.relative_to(ROOT).as_posix()


def is_excluded(path: Path) -> bool:
    parts = set(path.relative_to(ROOT).parts)
    return bool(parts & EXCLUDED_DIRS)


def is_text_candidate(path: Path) -> bool:
    name = path.name.lower()
    if path.suffix.lower() in EXCLUDED_SUFFIXES:
        return False
    if name.endswith(".env.example"):
        return True
    return path.suffix.lower() in TEXT_SUFFIXES or name in {"license", "dockerfile"}


def git_file_list(args: list[str]) -> set[Path]:
    completed = subprocess.run(
        ["git", *args],
        cwd=ROOT,
        text=True,
        encoding="utf-8",
        errors="replace",
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=True,
    )
    return {ROOT / line.strip() for line in completed.stdout.splitlines() if line.strip()}


def iter_files() -> list[Path]:
    tracked = git_file_list(["ls-files"])
    untracked_unignored = git_file_list(["ls-files", "--others", "--exclude-standard"])
    files = tracked | untracked_unignored
    return sorted(path for path in files if path.exists() and path.is_file() and not is_excluded(path))


def read_text(path: Path) -> str | None:
    if not is_text_candidate(path):
        return None
    try:
        data = path.read_bytes()
    except OSError as exc:
        raise RuntimeError(f"cannot read {rel(path)}: {exc}") from exc
    if b"\x00" in data:
        return None
    try:
        return data.decode("utf-8-sig")
    except UnicodeDecodeError as exc:
        raise RuntimeError(f"not valid UTF-8: {rel(path)}: {exc}") from exc


def check_control_chars(path: Path, text: str, errors: list[str]) -> None:
    bad = sorted({ord(ch) for ch in text if ord(ch) < 32 and ch not in "\t\n\r"})
    if bad:
        errors.append(f"control chars {bad}: {rel(path)}")


def check_mojibake(path: Path, text: str, errors: list[str]) -> None:
    hits = [marker for marker in MOJIBAKE_MARKERS if marker in text]
    if hits:
        errors.append(f"mojibake markers {hits}: {rel(path)}")


def check_repeated_question_marks(path: Path, text: str, errors: list[str]) -> None:
    if ("?" * 4) in text:
        errors.append(f"suspicious repeated question marks: {rel(path)}")



def check_private_use_chars(path: Path, text: str, errors: list[str]) -> None:
    hits = sorted({f"U+{ord(ch):04X}" for ch in text if 0xE000 <= ord(ch) <= 0xF8FF})
    if hits:
        errors.append(f"private-use Unicode chars {hits}: {rel(path)}")

def check_secrets(path: Path, text: str, errors: list[str]) -> None:
    relative = rel(path)
    lower_name = path.name.lower()
    if lower_name == ".env" or (lower_name.endswith(".env") and not lower_name.endswith(".example")):
        errors.append(f"environment file must not be committed: {relative}")
    if relative in ALLOWED_SECRET_FILES:
        return
    for pattern in SECRET_PATTERNS:
        match = pattern.search(text)
        if match:
            errors.append(f"possible secret pattern in {relative}: {match.group(0)[:32]}...")
            return


def check_api_error_contract(path: Path, text: str, errors: list[str]) -> None:
    relative = rel(path)
    if not (
        relative.startswith("apps/resume-generator/src/app/api/")
        or relative.startswith("backend/app/")
        or relative.startswith("apps/job-radar/")
    ):
        return
    if RAW_ERROR_RESPONSE_RE.search(text):
        errors.append(f"raw error response bypasses unified error envelope: {relative}")


def check_optimizer_stable_symbols(path: Path, text: str, errors: list[str]) -> None:
    if rel(path) != "apps/resume-optimizer/src/components/ResumeUpload.vue":
        return
    if UNSTABLE_OPTIMIZER_SYMBOL_RE.search(text):
        errors.append(
            "optimizer navigation uses unstable glyph symbols; prefer ASCII labels "
            f"for Windows/browser font stability: {rel(path)}"
        )


def check_gitignore_contract(errors: list[str]) -> None:
    gitignore = ROOT / ".gitignore"
    try:
        lines = {
            line.strip()
            for line in gitignore.read_text(encoding="utf-8-sig").splitlines()
            if line.strip() and not line.lstrip().startswith("#")
        }
    except OSError as exc:
        errors.append(f"cannot read .gitignore: {exc}")
        return
    missing = sorted(REQUIRED_GITIGNORE_ENTRIES - lines)
    if missing:
        errors.append(f".gitignore missing enterprise safety entries: {', '.join(missing)}")


def main() -> int:
    parser = argparse.ArgumentParser(description="Repository-wide quality gate for the resume platform.")
    parser.add_argument("--list-files", action="store_true", help="Print scanned text files.")
    args = parser.parse_args()

    errors: list[str] = []
    scanned = 0
    for path in iter_files():
        try:
            text = read_text(path)
        except RuntimeError as exc:
            errors.append(str(exc))
            continue
        if text is None:
            continue
        scanned += 1
        if args.list_files:
            print(rel(path))
        check_control_chars(path, text, errors)
        check_mojibake(path, text, errors)
        check_repeated_question_marks(path, text, errors)
        check_private_use_chars(path, text, errors)
        check_secrets(path, text, errors)
        check_api_error_contract(path, text, errors)
        check_optimizer_stable_symbols(path, text, errors)

    check_gitignore_contract(errors)

    print(f"quality-gate scanned {scanned} text files")
    if errors:
        print("quality-gate failed:", file=sys.stderr)
        for error in errors:
            print(f"  - {error}", file=sys.stderr)
        return 1
    print("quality-gate OK")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
