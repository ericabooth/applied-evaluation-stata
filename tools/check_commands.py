#!/usr/bin/env python3
"""Ask Stata about every entry of _data/commands.yml and compare its answers with the file.

    .venv/bin/python tools/check_commands.py /path/to/stata-mp

Run it with the book's packages installed (code/01_install.do) after adding a command. It checks that Stata
knows each command by its full name, that each abbreviation expands to the listed command, that an entry
marked Stata is not a package, and that each companion command has an ado-file and a help file in the book's
code/ folder. Author: Eric A. Booth.
"""
import pathlib
import subprocess
import sys
import tempfile

import yaml

SITE = pathlib.Path(__file__).resolve().parents[1]
CODE = pathlib.Path(yaml.safe_load(open(SITE / "tools/paths.yml"))["book_repo"]) / "code"
data = yaml.safe_load(open(SITE / "_data/commands.yml"))
cmds, abbr = data["commands"], data["abbreviations"]
combined = {"bysort", "bys"}    # by with its sort option: Stata keeps bysort as a name of its own
bad = []
for c, src in cmds.items():
    if src == "companion folder" and not all((CODE / c / f"{c}.{x}").is_file() for x in ("ado", "sthlp")):
        bad.append(f"{c}: no ado-file and help file in code/{c}")
ask = [c for c, s in cmds.items() if s != "companion folder"] + [a for a in abbr if a not in combined]
with tempfile.TemporaryDirectory() as d:
    do = pathlib.Path(d, "check.do")
    do.write_text(f"""file open o using "{d}/out.txt", write text
foreach w in {' '.join(ask)} {{
    capture unabcmd `w'
    local full = cond(_rc, "NOTFOUND", "`r(cmd)'")
    local where ""
    capture findfile `full'.ado
    if !_rc local where "`r(fn)'"
    file write o "`w'" _tab "`full'" _tab `"`where'"' _n
}}
file close o
""")
    subprocess.run([sys.argv[1], "-b", "do", str(do)], cwd=d, stdin=subprocess.DEVNULL)
    rows = [l.split("\t") for l in pathlib.Path(d, "out.txt").read_text().splitlines()]
for w, full, where in rows:
    official = "/ado/base/" in where or not where
    if full != abbr.get(w, w):
        bad.append(f"{w}: Stata says {full}, the file says {abbr.get(w, w)}")
    elif w in cmds and cmds[w].startswith("Stata") != official:
        bad.append(f"{w}: listed as {cmds[w]}, but Stata finds it at {where or 'built in'}")
if len(rows) != len(ask):
    bad.append(f"asked about {len(ask)} words, got {len(rows)} answers")
print("\n".join(bad) or f"all {len(cmds)} commands and {len(abbr)} abbreviations confirmed")
sys.exit(bool(bad))
