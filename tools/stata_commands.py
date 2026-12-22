#!/usr/bin/env python3
"""Read the Stata commands in the book's printed blocks, for the site's command index.

Only Stata input is read: a session's lines after the ". " prompt, and the input lines of a do-file
block. Printed output, folder trees, prompts, and the lines inside mata:, python:, and input ... end are
skipped. A prefix (quietly, by, svy:, frame x:, if ...) is read together with the command after it.

Every word found must be in _data/commands.yml, which lists the commands and their abbreviations as
Stata itself reports them (tools/check_commands.do writes the check). An unknown word raises an error,
so a line of output cannot enter the index as a command. Author: Eric A. Booth.
"""
import pathlib
import re

import yaml

SITE = pathlib.Path(__file__).resolve().parents[1]
LANGS = yaml.safe_load(open(SITE / "_data/block_languages.yml"))
_list = SITE / "_data/commands.yml"
LIST = yaml.safe_load(open(_list)) if _list.exists() else {}
COMMANDS = LIST.get("commands") or {}
ALIASES = LIST.get("abbreviations") or {}

WORD = re.compile(r"[A-Za-z_]\w*")
# a prefix that ends in a colon, with whatever it needs before the colon
COLON = re.compile(r"(by|bysort|bys|svy|frame|eststo|bootstrap|simulate|statsby|mi|xi|nestreg|stepwise|version|"
                   r"rolling|jackknife|permute)\b")


def language(bid, text):
    """(language, number of input lines or None)."""
    v = LANGS.get(bid)
    if v:
        name, _, n = str(v).partition(" ")
        return name, int(n) if n else None
    first = [l for l in text.split("\n") if l.strip()][:3]
    return ("session", None) if any(l.startswith(". ") for l in first) else ("stata", None)


def _strip_comment(s):
    """Drop a // or /// comment that is outside quotes."""
    out, q = [], False
    for i, ch in enumerate(s):
        if ch == '"':
            q = not q
        if not q and s.startswith("//", i) and (i == 0 or s[i - 1].isspace()):
            break
        out.append(ch)
    return "".join(out).rstrip()


def statements(text, lang, n=None):
    """The logical input lines of a block, with continuations joined and comments removed."""
    lines = text.split("\n")[:n] if n else text.split("\n")
    out, cur = [], None
    for raw in lines:
        s = raw.rstrip()
        if lang == "session":
            if s.startswith(". "):
                s = s[2:]
            elif s.startswith("> ") and cur is not None:
                s = s[2:]
            elif cur is None:
                continue
        t = s.strip()
        if cur is None and (not t or t.startswith(("*", "//", "/*", "}"))) and not t.startswith("} "):
            continue
        more = bool(re.search(r"(^|\s)///", s))
        body = _strip_comment(re.sub(r"(^|\s)///.*$", " ", s)).strip()
        cur = f"{cur} {body}" if cur is not None else body
        if not more:
            if cur.strip():
                out.append(cur.strip())
            cur = None
    if cur:
        out.append(cur.strip())
    return out


def _colon(s):
    """Index just after the first colon outside quotes, parentheses, and macros."""
    depth, q = 0, False
    for i, ch in enumerate(s):
        if ch == '"':
            q = not q
        elif not q and ch in "([":
            depth += 1
        elif not q and ch in ")]":
            depth -= 1
        elif not q and depth == 0 and ch == ":":
            return i + 1
    return None


def _after_if(s):
    """The command after 'if expression' on one line, or ''. The expression ends where a word follows a
    complete operand: that word starts the command."""
    if s.rstrip().endswith("{"):
        return ""
    i, operand = 0, False
    while i < len(s):
        ch = s[i]
        if ch.isspace():
            i += 1
        elif ch == '"':
            i, operand = s.index('"', i + 1) + 1, True
        elif ch == "`":
            i, operand = s.index("'", i) + 1, True
        elif ch in "=!<>&|+-*/^~":
            i, operand = i + 1, False
        elif ch in "([":
            depth, j = 1, i + 1
            while depth and j < len(s):
                depth += (s[j] in "([") - (s[j] in ")]")
                j += 1
            i, operand = j, True
        else:
            if operand:
                return s[i:]
            m = re.match(r"[\w.$]+", s[i:])
            i, operand = i + (m.end() if m else 1), True
    return ""


def words(s, defined):
    """The command words of one logical line, prefixes included."""
    found = []
    while s:
        s = s.lstrip("} ").strip()
        m = WORD.match(s)
        if not m:
            break
        w, rest = m.group(0), s[m.end():].strip()
        if w == "else":
            s = rest.lstrip("{ ")
            continue
        if w == "end" or w in defined:
            break
        found.append(w)
        if w == "if":
            s = _after_if(rest)
        elif w in ("quietly", "qui", "noisily", "noi", "capture", "cap"):
            s = rest.lstrip(":{ ")
        elif COLON.match(w):
            c = _colon(rest)
            s = rest[c:].strip() if c else ""
        else:
            break
    return found


def commands_in(bid, text, strict=True):
    """The commands used in one printed block, by full name."""
    lang, n = language(bid, text)
    if lang not in ("stata", "session"):
        return []
    out, inside, defined = [], None, set()
    for s in statements(text, lang, n):
        if inside:
            if re.match(r"end\b", s):
                inside = None
            continue
        ws = words(s, defined)
        for w in ws:
            if w == "program":
                m = re.match(r".*?program\s+(?:define\s+)?(\w+)", s)
                if m and m.group(1) != "drop":
                    defined.add(m.group(1))
            full = ALIASES.get(w, w)
            if strict and full not in COMMANDS:
                raise SystemExit(f"{bid}: '{w}' starts a line but is not in _data/commands.yml: {s[:80]}\n"
                                 "Add the block to _data/block_languages.yml if it is not Stata input, or the "
                                 "command to _data/commands.yml after checking it in Stata.")
            if full not in out:
                out.append(full)
        if re.match(r"(mata|python)\s*:?\s*$", s) or (ws and ws[-1] == "input" and ":" not in s):
            inside = ws[-1] if ws else "mata"
    return out
