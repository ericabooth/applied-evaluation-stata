#!/bin/bash
# build.sh: regenerate the pages that come from the book, then render the site into _site/.
#   bash build.sh            # generate + render
#   bash build.sh --render   # render only (after editing a hand-written page)
set -euo pipefail
cd "$(dirname "$0")"
[ -x .venv/bin/quarto ] || { python3 -m venv .venv && .venv/bin/pip install -q quarto-cli pyyaml fonttools brotli pypdf; }
# the printed code blocks come from an extract of the chapters, so make it again first
[ "${1:-}" = "--render" ] || { python3 ../book_codecheck_2026-12/harness/extract.py && .venv/bin/python tools/render_diagrams.py && .venv/bin/python tools/build_from_book.py; }
.venv/bin/quarto render --quiet
.venv/bin/python tools/seo.py
.venv/bin/python tools/check_site.py
