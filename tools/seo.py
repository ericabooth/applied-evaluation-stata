#!/usr/bin/env python3
"""Add search and citation tags to every rendered page in _site/. build.sh runs this after Quarto.

    description, canonical address, and link-preview tags     every page
    schema.org details (JSON-LD)                               book, chapters, articles, authors
    Google Scholar citation tags                               the book page, and, once the book is
                                                               out, each chapter page with its PDF
    Search Console and Bing verification                       the home page, from _data/book.yml

Page descriptions come from the page's own "description:" or from _data/descriptions.yml.
Nothing that does not exist yet is claimed: the DOI, store links, and chapter PDFs are added only
when _data/book.yml has released: true. To test the chapter PDFs before then:

    .venv/bin/python tools/seo.py --chapter-pdfs /some/folder

Author: Eric A. Booth."""
import datetime
import html
import json
import pathlib
import re
import sys

import yaml

ROOT = pathlib.Path(__file__).resolve().parents[1]
SITE = ROOT / "_site"
CFG = yaml.safe_load((ROOT / "_data/book.yml").read_text())
DESC = yaml.safe_load((ROOT / "_data/descriptions.yml").read_text())
BASE = CFG["site_url"].rstrip("/") + "/"
FULL = f"{CFG['title']}: {CFG['subtitle']}"
PUB = datetime.datetime.strptime(CFG["pubdate"], "%d %B %Y").date()
OUT = bool(CFG["released"])
BOOK_ID, SITE_ID = BASE + "#book", BASE + "#website"
MAX_MB = 5  # Google Scholar does not index larger files
START, END = "<!-- seo:start -->", "<!-- seo:end -->"


def front_matter(rel):
    q = ROOT / (rel + ".qmd")
    if not q.exists():
        return {}
    m = re.match(r"---\n(.*?)\n---\n", q.read_text(), re.S)
    return yaml.safe_load(m.group(1)) if m else {}


def description(rel, fm):
    if rel in DESC:
        return DESC[rel]
    if fm.get("description"):
        d = " ".join(str(fm["description"]).split())
        if len(d) > 170:  # keep whole sentences
            keep = ""
            for s in re.split(r"(?<=[.?!])\s+", d):
                if len(keep) + len(s) > 170:
                    break
                keep = (keep + " " + s).strip()
            d = keep or d[:160].rsplit(" ", 1)[0] + "..."
        return d
    m = re.match(r"exercises/ch(\d+)$", rel)
    if m:
        return (f"Exercises for Chapter {int(m.group(1))}, {fm['subtitle']}, with hints and worked "
                "answers in Stata.")
    return ""


def people(ids=False):
    out = []
    for name, anchor in (("Eric A. Booth", "eric-a.-booth"), ("Elizabeth Teas", "elizabeth-teas")):
        out.append({"@type": "Person", "@id": f"{BASE}about/authors.html#{anchor}", "name": name})
    return [{"@id": p["@id"]} for p in out] if ids else out


def book_node():
    b = {"@type": "Book", "@id": BOOK_ID, "name": CFG["title"], "alternateName": FULL,
         "url": BASE + "about/book.html", "image": BASE + "assets/img/cover-front.jpg",
         "description": " ".join(CFG["description"].split()), "author": people(),
         "publisher": {"@type": "Organization", "name": CFG["publisher"]["name"],
                       "url": CFG["publisher"]["url"]},
         "datePublished": PUB.isoformat(), "inLanguage": "en", "isAccessibleForFree": True,
         "license": "https://creativecommons.org/licenses/by-nc-sa/4.0/",
         "about": ["Program evaluation", "Stata", "Applied statistics", "Causal inference",
                   "Reproducible research"],
         "workExample": [{"@type": "Book", "@id": BASE + "#paperback", "name": FULL,
                          "bookFormat": "https://schema.org/Paperback",
                          "isbn": CFG["isbn_paperback"].replace("-", ""),
                          "numberOfPages": CFG["pages"], "bookEdition": CFG["edition"],
                          "datePublished": PUB.isoformat(), "inLanguage": "en"}]}
    if CFG.get("lccn"):
        b["identifier"] = [{"@type": "PropertyValue", "propertyID": "LCCN", "value": CFG["lccn"]}]
    if OUT:
        b["sameAs"] = "https://doi.org/" + CFG["doi"]
        b["identifier"].append({"@type": "PropertyValue", "propertyID": "DOI", "value": CFG["doi"]})
        shop = next((s["url"] for s in CFG["stores"] if s["id"] == "amazon"), "")
        if shop:
            b["workExample"][0]["offers"] = {"@type": "Offer", "url": shop, "priceCurrency": "USD",
                                             "price": CFG["price"].lstrip("$")}
    return b


def crumbs(rel, title):
    items = [("Home", BASE)]
    parts = rel.split("/")
    if len(parts) > 1 and not (len(parts) == 2 and parts[1] == "index"):
        top = front_matter(parts[0] + "/index")
        if top.get("title"):
            items.append((top["title"], f"{BASE}{parts[0]}/index.html"))
    items.append((title, f"{BASE}{rel}.html"))
    return {"@type": "BreadcrumbList", "itemListElement": [
        {"@type": "ListItem", "position": i, "name": n, "item": u} for i, (n, u) in enumerate(items, 1)]}


def chapter_pdfs(dest):
    """One PDF per chapter and appendix, cut from the book PDF at its bookmarks. Returns {key: path}."""
    from pypdf import PdfReader, PdfWriter
    from pypdf.generic import ArrayObject, NameObject
    paths = yaml.safe_load((ROOT / "tools/paths.yml").read_text())
    src = PdfReader(str(pathlib.Path(paths["book_repo"]) / "StataBook_main.pdf"))
    marks = []

    def walk(items, depth):
        for x in items:
            if isinstance(x, list):
                if depth < 1:
                    walk(x, depth + 1)
            else:
                marks.append((depth, src.get_destination_page_number(x), str(x.title)))
    walk(src.outline, 0)
    keys = iter([f"ch{i:02d}" for i in range(1, 16)] + [f"app{c}" for c in "abcdefg"])
    dest.mkdir(parents=True, exist_ok=True)
    made = {}
    for i, (depth, first, title) in enumerate(marks):
        if depth != 1:
            continue
        key = next(keys)
        want = re.sub(r"^(\d+|Appendix [A-G])\. ", "", front_matter(f"chapters/{key}")["title"])
        if want.casefold() != " ".join(title.split()).casefold():
            sys.exit(f"seo.py: bookmark '{title}' does not match {key}, '{want}'")
        w = PdfWriter()
        for n in range(first, marks[i + 1][1]):
            page = w.add_page(src.pages[n])
            if "/Annots" in page:  # links to pages outside this chapter would go nowhere
                keep = [a for a in page["/Annots"] if a.get_object().get("/A", {}).get("/S") == "/URI"]
                page[NameObject("/Annots")] = ArrayObject(keep)
        w.add_metadata({"/Title": f"{want}. In {CFG['title']}", "/Author": "Eric A. Booth and Elizabeth Teas"})
        w.compress_identical_objects(remove_duplicates=True, remove_unreferenced=True)
        out = dest / f"{key}.pdf"
        with open(out, "wb") as f:
            w.write(f)
        mb = out.stat().st_size / 1e6
        print(f"  {key}.pdf  {marks[i + 1][1] - first} pp  {mb:.1f} MB" + ("  OVER LIMIT" if mb > MAX_MB else ""))
        made[key] = out
    if len(made) != 22:
        sys.exit(f"seo.py: made {len(made)} chapter PDFs, expected 22")
    return made


def meta(name, value, attr="name"):
    return f'<meta {attr}="{name}" content="{html.escape(str(value), quote=True)}">'


def citation_tags(rel, title, pdfs):
    tags = []
    if rel == "about/book":
        tags = [meta("citation_title", FULL)]
    elif pdfs and rel.startswith("chapters/") and rel.split("/")[1] in pdfs:
        tags = [meta("citation_title", title), meta("citation_inbook_title", FULL),
                meta("citation_pdf_url", f"{BASE}{rel}.pdf")]
    if not tags:
        return []
    tags += [meta("citation_author", a) for a in CFG["authors_cite"]]
    tags += [meta("citation_publication_date", PUB.strftime("%Y/%m/%d")),
             meta("citation_publisher", CFG["publisher"]["name"]),
             meta("citation_isbn", CFG["isbn_paperback"]), meta("citation_language", "en"),
             meta("citation_public_url", f"{BASE}{rel}.html")]
    if OUT and rel == "about/book":
        tags.append(meta("citation_doi", CFG["doi"]))
    return tags


def main():
    pdfs = chapter_pdfs(SITE / "chapters") if OUT else {}
    count = 0
    for page in sorted(SITE.rglob("*.html")):
        rel = page.relative_to(SITE).with_suffix("").as_posix()
        if rel.startswith("site_libs") or not (ROOT / (rel + ".qmd")).exists():
            continue
        t = page.read_text()
        t = re.sub(re.escape(START) + r".*?" + re.escape(END) + r"\n?", "", t, flags=re.S)
        fm = front_matter(rel)
        if fm.get("draft"):  # Quarto renders a draft as an empty page
            continue
        title = str(fm.get("title") or FULL)
        plain = re.sub(r"^(\d+|Appendix [A-G])\. ", "", title)
        d = description(rel, fm)
        url = BASE if rel == "index" else f"{BASE}{rel}.html"
        if rel == "404":
            new = [meta("robots", "noindex")]
        else:
            graph = []
            if rel == "index":
                graph = [{"@type": "WebSite", "@id": SITE_ID, "url": BASE, "name": CFG["title"],
                          "description": d, "about": {"@id": BOOK_ID}, "inLanguage": "en"}, book_node()]
                t = re.sub(r"<title>.*?</title>", f"<title>{html.escape(FULL)} | Booth and Teas</title>", t, count=1, flags=re.S)
                t = re.sub(r'(<meta (?:property|name)="(?:og|twitter):title" content=")[^"]*', lambda m: m[1] + html.escape(FULL), t)
            elif rel == "about/book":
                graph = [book_node()]
            elif rel == "about/authors":
                eric, liz = people()
                eric["sameAs"] = ["https://github.com/ericabooth"]
                graph = [eric, liz]
            elif re.match(r"chapters/(ch\d\d|app[a-g])$", rel):
                graph = [{"@type": "Chapter", "@id": url, "url": url, "name": plain, "description": d,
                          "author": people(), "isPartOf": {"@type": "Book", "@id": BOOK_ID, "name": CFG["title"]},
                          "inLanguage": "en"}]
            elif re.match(r"(how-to|worked-examples|digital/d\d+[^/]*|learn/modules)/", rel) and not (
                    rel.endswith("/index") and not rel.startswith("digital/d")):
                graph = [{"@type": "TechArticle", "@id": url, "url": url, "headline": title, "description": d,
                          "author": people(), "isPartOf": {"@id": SITE_ID}, "about": "Stata", "inLanguage": "en",
                          "isAccessibleForFree": True, "license": "https://creativecommons.org/licenses/by-nc-sa/4.0/"}]
            if rel != "index":
                graph.append(crumbs(rel, title))
            new = [meta("description", d), f'<link rel="canonical" href="{url}">',
                   meta("og:url", url, "property"),
                   meta("og:type", "book" if rel in ("index", "about/book") else "article", "property"),
                   meta("twitter:card", "summary_large_image")]
            new += citation_tags(rel, plain, pdfs)
            if rel == "index":
                for key, name in (("google_verification", "google-site-verification"), ("bing_verification", "msvalidate.01")):
                    if CFG.get(key):
                        new.append(meta(name, CFG[key]))
            ld = json.dumps({"@context": "https://schema.org", "@graph": graph}, ensure_ascii=False).replace("</", "<\\/")
            new.append(f'<script type="application/ld+json">{ld}</script>')
            t = re.sub(r'<meta name="description"[^>]*>\n?', "", t)
            t = re.sub(r'<meta name="twitter:card"[^>]*>\n?', "", t)
            t = re.sub(r'<link[^>]*rel="canonical"[^>]*>\n?', "", t)
            t = re.sub(r'(<meta (?:property|name)="(?:og|twitter):description" content=")[^"]*',
                       lambda m: m[1] + html.escape(d, quote=True), t)
            if rel.split("/")[-1] in pdfs and rel.startswith("chapters/"):
                t = t.replace("</main>", f'<p><a href="{rel.split("/")[1]}.pdf">Download this chapter as a PDF</a></p>\n</main>', 1)
        page.write_text(t.replace("</head>", START + "\n" + "\n".join(new) + "\n" + END + "\n</head>", 1))
        count += 1
    print(f"search tags written to {count} pages" + (f"; {len(pdfs)} chapter PDFs" if pdfs else ""))


if __name__ == "__main__":
    if "--chapter-pdfs" in sys.argv:
        chapter_pdfs(pathlib.Path(sys.argv[sys.argv.index("--chapter-pdfs") + 1]))
    else:
        main()
