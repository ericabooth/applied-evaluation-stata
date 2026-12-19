#!/usr/bin/env python3
# crosscheck_book.py: compare the RENDERED site (_site) with the book itself, independently of
# build_from_book.py. Run after build.sh:  .venv/bin/python tools/crosscheck_book.py [detail]
# Expected leftovers: trailing spaces on 6 output lines (site trims them), site-only lines
# ("Get this chapter's files", index intros), and resolved cross-reference numbers.
#   code blocks  == the verbatim blocks in the chapter source (blocks.json, freshly extracted)
#   block pages  == the printed page where the block starts in the book PDF
#   prose        (chapter openers, notes, cautions, exercises, applied examples) appears in the PDF text
import json, re, sys, pathlib, unicodedata, collections
from bs4 import BeautifulSoup
from pypdf import PdfReader

SITE = pathlib.Path.home() / "Documents/ClaudeProjects/applied-evaluation-stata/_site"
BOOK = pathlib.Path.home() / "Documents/GitHub/Book Manuscript:Applied Evaluation-Stata"
BLOCKS = {b["id"]: b for b in json.load(open(pathlib.Path.home() / "Documents/ClaudeProjects/book_codecheck_2026-12/harness/blocks.json"))}
PDF = BOOK / "StataBook_main.pdf"

def norm(t):
    t = unicodedata.normalize("NFKC", t)
    t = t.replace("’", "'").replace("‘", "'").replace("“", '"').replace("”", '"')
    t = t.replace("–", "-").replace("—", "-").replace("−", "-").replace(" ", " ")
    t = re.sub(r"(\w)-\n(\w)", r"\1\2", t)          # rejoin words hyphenated at line ends
    t = re.sub(r"\s+", " ", t)
    return t.lower()

r = PdfReader(str(PDF))
labels = r.page_labels
ptext = [p.extract_text() or "" for p in r.pages]
book = norm("\n".join(ptext))
book_nohy = book.replace("-", "")
words = re.findall(r"[a-z0-9]+", book)
shingles = {" ".join(words[i:i + 5]) for i in range(len(words) - 4)}

# second reference: the LaTeX source with commands stripped (PDF extraction splits inline code and
# interleaves margin notes, so a paragraph counts as present if either reference holds it)
src = ""
for f in sorted((BOOK / "LaTeXBookCode/src/chapters").glob("*.tex")):
    t = f.read_text()
    t = re.sub(r"(?m)(?<!\\\\)%.*$", "", t)
    t = re.sub(r"\\(?:index|label|ref|cref|pageref|cite[a-z]*)\{[^}]*\}", " ", t)
    t = t.replace("\\_", "_").replace("\\%", "%").replace("\\$", "$").replace("\\&", "&").replace("\\#", "#")
    t = re.sub(r"\\[a-zA-Z]+\*?(\[[^\]]*\])?", " ", t)
    t = re.sub(r"[{}~]", " ", t).replace("``", '"').replace("''", '"')
    src += " " + t
swords = re.findall(r"[a-z0-9]+", norm(src))
sshingles = {" ".join(swords[i:i + 5]) for i in range(len(swords) - 4)}

def coverage(s):
    w = re.findall(r"[a-z0-9]+", norm(s))
    if len(w) < 5:
        return 1.0 if " ".join(w) in " ".join(words) else 0.0
    sh = [" ".join(w[i:i + 5]) for i in range(len(w) - 4)]
    return max(sum(x in shingles for x in sh), sum(x in sshingles for x in sh)) / len(sh)

issues = collections.defaultdict(list)

# A + B: code blocks and their pages
seen = set()
for f in sorted((SITE / "chapters").glob("*.html")):
    soup = BeautifulSoup(f.read_text(), "html.parser")
    for head in soup.select("div.block-head"):
        bid = head.get("id")
        pre = head.find_next("pre")
        code = pre.get_text() if pre else ""
        seen.add(bid)
        want = BLOCKS.get(bid, {}).get("text")
        if want is None:
            issues["block not in book"].append(f"{f.name} {bid}")
            continue
        if code.rstrip("\n") != want.rstrip("\n"):
            a, b = code.rstrip("\n").split("\n"), want.rstrip("\n").split("\n")
            d = next((i for i in range(min(len(a), len(b))) if a[i] != b[i]), min(len(a), len(b)))
            issues["code differs from book"].append(f"{f.name} {bid} line {d+1}: site={a[d] if d < len(a) else '<end>'!r} book={b[d] if d < len(b) else '<end>'!r}")
        m = head.select_one(".bmeta")
        site_p = re.sub(r"\D", "", m.get_text()) if m and m.get_text().startswith("p.") else ""
        # where does the block start in the PDF? first two distinctive code lines
        lines = [l.strip() for l in want.split("\n") if len(l.strip()) > 12][:2]
        hits = [i for i, t in enumerate(ptext) if all(norm(l)[:60] in norm(t) for l in lines)] if lines else []
        if hits and site_p:
            labs = [labels[i] for i in hits]
            if site_p not in labs:
                issues["page number differs"].append(f"{bid}: site p. {site_p}, PDF page(s) {labs}")
missing = sorted(set(BLOCKS) - seen)
if missing:
    issues["book block missing from site"] += missing

# C + D: prose on chapter, exercise, and applied-example pages
def prose_of(f, scope_sel):
    soup = BeautifulSoup(f.read_text(), "html.parser")
    main = soup.select_one("main") or soup
    for x in main.select("pre, .quiz, .block-head, nav, .chapter-meta, .callout-note .callout-title-container, script, .fill, .quarto-title-meta, header"):
        x.decompose()
    out = []
    for p in main.select(scope_sel):
        t = p.get_text(" ", strip=True)
        if len(t.split()) >= 8:
            out.append(t)
    return out

SITE_TEXT = re.compile(r"^(Updates and errata lists|an internet connection|packages:|free API keys|Python 3 linked|"
                       r"Chapter \d+, .* book page|Appendix [A-F], .* book page|These are the exercises|Every printed block|Three questions on|Get this chapter's files|"
                       r"The chapter flags these|Try each one|Stata 1[6-9] or later|Book pages from|"
                       r"This page|On this page|Choose an answer)", re.I)
for kind, glob, sel in [("chapter text", "chapters/*.html", "p, li"),
                        ("exercise text", "exercises/*.html", "p, li"),
                        ("applied example text", "worked-examples/*.html", "p, li")]:
    n = 0
    for f in sorted(SITE.glob(glob)):
        for t in prose_of(f, sel):
            if SITE_TEXT.search(t) or "[Answer to Exercise" in t:
                continue
            n += 1
            c = coverage(t)
            if c < 0.85:
                issues[f"{kind} not found in book (coverage < 85%)"].append(f"{f.parent.name}/{f.name} [{c:.0%}] {t[:170]}")
    print(f"{kind}: {n} paragraphs checked")

for k, v in issues.items():
    print(f"\n== {k}: {len(v)}")
    for x in v[:60]:
        print("  ", x)
print("\nblocks on site:", len(seen), "book blocks:", len(BLOCKS))

# detail: for each prose miss, the runs of words neither reference holds
if len(sys.argv) > 1 and sys.argv[1] == "detail":
    for k, v in issues.items():
        if "text not found" not in k:
            continue
        for x in v:
            if "Get this chapter" in x or "/index.html" in x:
                continue
            f = x.split(" [")[0]
            t = None
            for full in prose_of(SITE / f, "p, li"):
                if full[:100] in x:
                    t = full
            if not t:
                continue
            w = re.findall(r"[a-z0-9_]+", norm(t))
            bad = [i for i in range(len(w) - 4) if " ".join(w[i:i+5]) not in shingles and " ".join(w[i:i+5]) not in sshingles]
            spans, cur = [], []
            for i in bad:
                if cur and i > cur[-1] + 1:
                    spans.append(cur); cur = []
                cur.append(i)
            if cur: spans.append(cur)
            print(f, "::", " | ".join(" ".join(w[s[0]:s[-1] + 5]) for s in spans)[:400])
