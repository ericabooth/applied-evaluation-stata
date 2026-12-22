#!/usr/bin/env python3
"""Typeset a digital chapter's page as the PDF it offers for download.

    .venv/bin/python tools/digital_pdf.py d01-reliability-floors

Run it after any edit to digital/<name>/index.qmd. It copies the page to a temporary folder, turns links to
other site pages into full addresses, and writes digital/<name>/<dNN>.pdf. Author: Eric A. Booth.
"""
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile

SITE = pathlib.Path(__file__).resolve().parents[1]
URL = "https://ericabooth.github.io/applied-evaluation-stata/"
name = sys.argv[1]
stem = name.split("-")[0]
page = SITE / "digital" / name / "index.qmd"
_, head, body = page.read_text(encoding="utf-8").split("---\n", 2)
title, subtitle = (re.search(rf'^{k}: "(.*)"$', head, re.M).group(1) for k in ("title", "subtitle"))
download = f"[Download the PDF of this chapter]({stem}.pdf)"
if download not in body:
    sys.exit(f"{page}: the download line is missing")
body = body.replace(download, f"Online version: <{URL}digital/{name}/>")
body = re.sub(r"\]\(\.\./\.\./([\w/.-]+)\.qmd", lambda m: f"]({URL}{m.group(1)}.html", body)
body = re.sub(rf"\]\(({stem}[\w.]*)\)", rf"]({URL}digital/{name}/\1)", body)
front = f"""---
title: "{title}"
subtitle: "{subtitle}"
author: "Eric A. Booth and Elizabeth Teas"
format:
  pdf:
    documentclass: article
    papersize: letter
    pdf-engine: lualatex
    geometry: margin=1in
    toc: true
    toc-depth: 3
    colorlinks: true
    code-overflow: wrap
    syntax-definitions: [stata.xml]
execute: {{enabled: false}}
---
"""
with tempfile.TemporaryDirectory() as td:
    td = pathlib.Path(td)
    shutil.copy(SITE / "styles/stata.xml", td)
    (td / f"{stem}.qmd").write_text(front + body, encoding="utf-8")
    r = subprocess.run([str(SITE / ".venv/bin/quarto"), "render", f"{stem}.qmd", "--to", "pdf"], cwd=td,
                       capture_output=True, text=True)
    if not (td / f"{stem}.pdf").is_file():
        sys.exit("PDF failed:\n" + (r.stdout + r.stderr)[-2500:])
    shutil.copy(td / f"{stem}.pdf", page.parent / f"{stem}.pdf")
print(f"wrote digital/{name}/{stem}.pdf")
