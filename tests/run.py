# /// script
# requires-python = ">=3.9"
# dependencies = ["lupa"]
# ///
"""Run the Souls of Azeroth tests outside the game (LuaJIT through lupa).

Usage, from the repository root or anywhere:
    uv run tests/run.py
Exits with status 1 if any test fails.
"""
import sys
from pathlib import Path

from lupa import luajit21 as lupa

ROOT = Path(__file__).resolve().parent.parent


def main() -> int:
    runtime = lupa.LuaRuntime()
    runtime.globals().ROOT = str(ROOT) + "/"
    source = (ROOT / "tests" / "test_addon.lua").read_text(encoding="utf-8")
    failed = runtime.execute(source)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
