#!/usr/bin/env python3
"""Check the rendered site in _site/: every internal link and image resolves, no conversion
placeholders, template text, or raw citation keys leaked, every entry of the command index is a Stata
command listed in _data/commands.yml, every net get line names a package the site serves, no section is
empty, no em or en dashes reached the pages, and no status wording (test counts,
"in preparation", "to come") is left. It also counts the fill-in marks (class "fill", in gold) where
the authors still supply text: bios, reviews, answers, a store link.

    .venv/bin/python tools/check_site.py              # internal checks; fill-in marks are listed
    .venv/bin/python tools/check_site.py --external   # also request each external link once
    .venv/bin/python tools/check_site.py --publish    # also fail while any fill-in mark remains

Exits 1 on any problem. Author: Eric A. Booth.
"""
import concurrent.futures
import html
import html.parser
import json
import pathlib
import re
import sys
import urllib.parse
import urllib.request

import yaml

SITE = pathlib.Path(__file__).resolve().parents[1] / "_site"
COMMANDS = yaml.safe_load(open(SITE.parent / "_data/commands.yml"))["commands"]
SERVED = {p.stem for p in (SITE / "stata").glob("*.pkg")}
problems, external, fills, descriptions = [], {}, {}, {}
# status phrases only; the book's own text uses "planned" and "not yet" in other senses
STATUS = re.compile(r"\b(in preparation|to come(?=[.,;)])|none yet|coming soon|to be (?:set|announced)|preview build|"
                    r"test scripts? pass|passing on|scripts passed|(?:are|is) planned|"
                    r"not yet (?:available|published|scheduled|tested)|live at publication|will replace this)\b", re.I)


# text that should never reach a reader: template wording, conversion leftovers, notes to ourselves
LEFTOVER = re.compile(r"\bGENERATED\b|(?i:lorem ipsum)|\bTODO\b|\bTBD\b|\bFIXME\b|\bXXX\b|thechapter|\\(?:begin|end|textbf|emph|cite\w*|path|mbox)\b|"
                      r"(?<![\w`./])@[a-z]+\d{4}\w*|\[(?:name|title|text|bio|url|link|date|reviewer)[^\]]*\]|\?\?|:::|\{\.\w+|"
                      r"(?i:goes here|placeholder text|insert (?:text|link|name) here|click here)")


class Links(html.parser.HTMLParser):
    def __init__(self):
        super().__init__()
        self.refs = []

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        for k in ("href", "src"):
            if a.get(k) and tag in ("a", "img", "link", "script"):
                self.refs.append(a[k])


for page in sorted(SITE.rglob("*.html")):
    rel = page.relative_to(SITE)
    if str(rel).startswith(("site_libs", "google")):      # library files; the search-console proof of ownership
        continue
    text = page.read_text(errors="replace")
    body = re.sub(r"<(script|style)\b.*?</\1>", "", text, flags=re.S)
    for bad in ("ZZREF", "ZZVERB", "\\texttt", "\\ref{", "\\emph"):
        if bad in body:
            problems.append(f"{rel}: leftover {bad}")
    # page ranges in reference entries keep the en dash, as in the book's own bibliography
    body_nb = re.sub(r'<div[^>]*class="csl-entry".*?</div>', " ", body, flags=re.S)
    main = re.search(r"<main\b.*?</main>", body, re.S)
    main = main.group(0) if main else ""
    if len(re.sub(r"<[^>]+>|\s", "", main)) < 80:
        problems.append(f"{rel}: page has no content")
    for note in re.findall(r"<!--(.*?)-->", main, re.S):
        problems.append(f"{rel}: comment in the page: {' '.join(note.split())[:60]}")
    for h in re.findall(r"<section[^>]*>\s*<h[1-6][^>]*>(.*?)</h[1-6]>\s*</section>", main, re.S):
        problems.append(f"{rel}: empty section '{re.sub('<[^>]+>', '', h).strip()}'")
    for alt in re.findall(r'<img[^>]*\balt="([^"]*)"', main) + re.findall(r'data-description="([^"]*)"', main):
        if re.search(r"`|\*\w|(?<!\w)@\w|\$\\|\\\w", html.unescape(alt)):
            problems.append(f"{rel}: markup in an image description: {alt[:70]}")
    for w in re.findall(r"net get (apeus\w*)", re.sub(r"<[^>]+>", "", main)):
        if w not in SERVED:
            problems.append(f"{rel}: net get {w}: no such package in stata/")
    if str(rel) == "resources/commands.html":
        names = re.findall(r"<tr[^>]*>\s*<td[^>]*><code>([^<]+)</code>", main)
        problems += [f"{rel}: '{w}' is not in _data/commands.yml" for w in names if w not in COMMANDS]
        if len(names) != len(set(names)) or len(names) < 100:
            problems.append(f"{rel}: {len(names)} entries, {len(set(names))} different")
    visible = re.sub(r"<pre.*?</pre>|<code.*?</code>|<[^>]+>", " ", body_nb, flags=re.S)
    # search tags (tools/seo.py): one description per page, none repeated, and valid JSON-LD
    src = SITE.parent / rel.with_suffix(".qmd")
    if src.exists() and "\ndraft: true" not in src.read_text() and str(rel) != "404.html":
        ds = re.findall(r'<meta name="description" content="([^"]*)"', text)
        if len(ds) != 1 or not 40 <= len(html.unescape(ds[0])) <= 175:
            problems.append(f"{rel}: needs one search description of 40 to 175 characters (_data/descriptions.yml)")
        elif ds[0] in descriptions:
            problems.append(f"{rel}: same search description as {descriptions[ds[0]]}")
        else:
            descriptions[ds[0]] = str(rel)
        if text.count('rel="canonical"') != 1:
            problems.append(f"{rel}: needs one canonical address")
        for block in re.findall(r'<script type="application/ld\+json">(.*?)</script>', text, re.S):
            try:
                json.loads(block)
            except ValueError as e:
                problems.append(f"{rel}: search details are not valid JSON ({e})")
    n_fill = len(re.findall(r'class="fill\b', body))
    if n_fill:
        fills[str(rel)] = n_fill
    m = LEFTOVER.search(html.unescape(visible))
    if m:
        t = html.unescape(visible)
        problems.append(f"{rel}: leftover text near '{' '.join(t[max(0, m.start() - 30):m.end() + 30].split())}'")
    m = STATUS.search(visible)
    if m:
        problems.append(f"{rel}: status wording '{m.group(0)}'")
    for ch, name in (("—", "em dash"), ("–", "en dash")):
        if ch in visible:
            i = visible.index(ch)
            problems.append(f"{rel}: {name} near '{visible[max(0, i - 40):i + 20].strip()}'")
    p = Links()
    p.feed(text)
    for ref in p.refs:
        u = urllib.parse.urlparse(ref)
        if u.scheme in ("http", "https"):
            external.setdefault(ref.split("#")[0], set()).add(str(rel))
            continue
        if u.scheme or ref.startswith(("#", "mailto:", "javascript:", "data:")):
            continue
        path = urllib.parse.unquote(u.path)
        if path.startswith("/applied-evaluation-stata/"):
            path = path[len("/applied-evaluation-stata"):]  # the GitHub Pages project path
        target = (SITE / path.lstrip("/")) if path.startswith("/") else (page.parent / path)
        if path.endswith("/") or target.is_dir():
            target = target / "index.html"
        if not target.exists():
            problems.append(f"{rel}: broken link {ref}")

def answer(url):
    """None if the address answers, else the error (a server that refuses HEAD is asked again with GET)."""
    if url.startswith("https://doi.org/"):      # publishers refuse scripts, so ask the DOI registry itself
        url = "https://doi.org/api/handles/" + url[len("https://doi.org/"):]
    for method in ("HEAD", "GET"):
        try:
            req = urllib.request.Request(url, method=method, headers={"User-Agent": "site-link-check"})
            urllib.request.urlopen(req, timeout=20)
            return None
        except Exception as e:  # noqa: BLE001
            err = getattr(e, "code", e)
    return err


if "--external" in sys.argv:
    # issue forms need sign-in; validation links are checked against the repo by the generator
    urls = [u for u in sorted(external) if not ("github.com" in u and ("/issues/new" in u or "/blob/main/validation/" in u))]
    with concurrent.futures.ThreadPoolExecutor(8) as pool:
        for url, err in zip(urls, pool.map(answer, urls)):
            if err is not None:
                problems.append(f"external {url}: {err} (on {sorted(external[url])[0]})")

# every worked example, exercise page, and digital chapter is in the side menu (_quarto.yml lists them one by one)
home = (SITE / "index.html").read_text()
menu = home[home.index('id="quarto-sidebar"'):home.index("<main")]
for p in sorted([*SITE.glob("worked-examples/a*.html"), *SITE.glob("exercises/ch*.html"), *SITE.glob("digital/d*/index.html")]):
    link = str(p.relative_to(SITE))
    if link not in menu and link.removesuffix("index.html") not in menu:
        problems.append(f"{link}: not in the side menu (add it to _quarto.yml)")

n = len(list(SITE.rglob("*.html")))
if fills:
    total = sum(fills.values())
    msg = f"{total} fill-in mark(s) on {len(fills)} page(s): " + ", ".join(
        f"{k} ({v})" for k, v in sorted(fills.items(), key=lambda kv: -kv[1])[:8]) + (" ..." if len(fills) > 8 else "")
    if "--publish" in sys.argv:
        problems.append(msg)
    else:
        print(msg)
if problems:
    print(f"{len(problems)} problem(s) in {n} pages:")
    for x in problems[:80]:
        print("  " + x)
    sys.exit(1)
print(f"site check passed: {n} pages, every internal link and image resolves"
      + (f", {len(external)} external links answered" if "--external" in sys.argv else ""))
