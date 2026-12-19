#!/usr/bin/env python3
"""Run by Quarto after each render: use a middle dot, not Quarto's en dash, between the page and
site names in <title> and the social-card titles. Author: Eric A. Booth."""
import pathlib
import re

site = pathlib.Path(__file__).resolve().parents[1] / "_site"
for p in site.rglob("*.html"):
    t = p.read_text(errors="replace")
    n = re.sub(r"(<title>[^<]*?) – ", r"\1 · ", t)
    n = re.sub(r'(<meta (?:property|name)="(?:og|twitter):title" content="[^"]*?) – ', r"\1 · ", n)
    if n != t:
        p.write_text(n)
