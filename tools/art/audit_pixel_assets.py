#!/usr/bin/env python3
"""Profile-agnostic entry point for Shuangqiao pixel asset compliance audits."""

from __future__ import annotations

import os
import sys

ART_DIR = os.path.dirname(os.path.abspath(__file__))
if ART_DIR not in sys.path:
    sys.path.insert(0, ART_DIR)

from align_master_palette_64 import main as _align_main  # noqa: E402


def main() -> None:
    argv = list(sys.argv[1:])
    has_mode = any(
        a in (
            "--preview",
            "--apply",
            "--preview-outlines",
            "--seal-characters",
            "--preview-objects",
            "--seal-objects",
            "--audit",
            "--audit-file",
        )
        for a in argv
    )
    if not has_mode:
        argv.insert(0, "--audit")
    _align_main(argv)


if __name__ == "__main__":
    main()
