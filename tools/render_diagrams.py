"""Render the book's drawn figures (TikZ diagrams and boxed output) to PNG for the site.

The generator shows a book figure on the site only when the book includes an image file.
The book's diagrams are drawn in TikZ, so this script typesets each one with the book's own
document class and preamble (same fonts, colours, styles, and text width), one figure per
page with no caption, crops each page, and writes assets/figures/diagram-<label>.png.

A figure is re-rendered only when its LaTeX body changes (hashes in assets/figures/diagrams.json).

    .venv/bin/python tools/render_diagrams.py          # render new or changed diagrams
    .venv/bin/python tools/render_diagrams.py --all    # render every diagram again
"""
import hashlib
import json
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile

import yaml

SITE = pathlib.Path(__file__).resolve().parents[1]
BOOK = pathlib.Path(yaml.safe_load(open(SITE / "tools/paths.yml"))["book_repo"])
TEXDIR = BOOK / "LaTeXBookCode"
CHDIR = TEXDIR / "src/chapters"
OUT = SITE / "assets/figures"
MANIFEST = OUT / "diagrams.json"
FILES = sorted(p for p in CHDIR.glob("[1-6][0-9]_*.tex"))


def group(s, i):
    """Return the brace group that opens at s[i] and the index after it."""
    depth = 0
    for j in range(i, len(s)):
        if s[j] == "{" and (j == 0 or s[j - 1] != "\\"):
            depth += 1
        elif s[j] == "}" and s[j - 1] != "\\":
            depth -= 1
            if depth == 0:
                return s[i + 1:j], j + 1
    raise ValueError("unbalanced braces")


def strip_cmd(body, name):
    """Remove \\name[opt]{arg} (balanced) from body."""
    out, i = [], 0
    pat = re.compile(r"\\" + name + r"\*?(\[[^\]]*\])?\{")
    while True:
        m = pat.search(body, i)
        if not m:
            out.append(body[i:])
            return "".join(out)
        out.append(body[i:m.start()])
        _, i = group(body, m.end() - 1)


def has_image(body):
    g = re.search(r"\\includegraphics(\[[^\]]*\])?\{([^}]+)\}", body)
    if not g:
        return False
    path = g.group(2)
    return any(c.is_file() for c in [TEXDIR / path, TEXDIR / "images" / path, TEXDIR / (path + ".png"),
                                     TEXDIR / "images" / (path + ".png")])


def drawn_figures():
    figs = []
    for f in FILES:
        tex = f.read_text(encoding="utf-8")
        for env in ["figure", "figure*", "marginfigure"]:
            for m in re.finditer(r"\\begin\{" + re.escape(env) + r"\}(\[[^\]]*\])?(.*?)\\end\{" + re.escape(env) + r"\}",
                                 tex, re.S):
                body = m.group(2)
                lab = re.search(r"\\label\{(fig:[^}]+)\}", body)
                if not lab or has_image(body):
                    continue
                clean = strip_cmd(strip_cmd(strip_cmd(body, "caption"), "label"), "marginnote")
                figs.append(dict(label=lab.group(1), env=env, body=clean.strip(),
                                 hash=hashlib.md5((env + clean).encode()).hexdigest()))
        # a drawing inside an Applied Example box (tools/build_from_book.py shows it on the example's page)
        for m in re.finditer(r"\\begin\{appliedexample\}(.*?)\\end\{appliedexample\}", tex, re.S):
            lab = re.search(r"\\label\{(ae:[^}]+)\}", m.group(1))
            pic = re.search(r"\\begin\{tikzpicture\}.*?\\end\{tikzpicture\}", m.group(1), re.S)
            if lab and pic:
                figs.append(dict(label=lab.group(1), env="figure", body=pic.group(0),
                                 hash=hashlib.md5(pic.group(0).encode()).hexdigest()))
    return figs


def main():
    every = "--all" in sys.argv
    old = json.loads(MANIFEST.read_text()) if MANIFEST.is_file() else {}
    figs = drawn_figures()
    todo = [f for f in figs if every or old.get(f["label"]) != f["hash"]
            or not (OUT / png_name(f["label"])).is_file()]
    print(f"{len(figs)} drawn figures in the book; {len(todo)} to render")
    if todo:
        render(todo)
    new = {f["label"]: f["hash"] for f in figs if (OUT / png_name(f["label"])).is_file()}
    MANIFEST.write_text(json.dumps(new, indent=1, sort_keys=True) + "\n")
    # remove renders of figures the book no longer has
    keep = {png_name(f["label"]) for f in figs}
    for p in OUT.glob("diagram-*.png"):
        if p.name not in keep:
            p.unlink()


def png_name(label):
    return "diagram-" + re.sub(r"[^A-Za-z0-9-]", "-", label) + ".png"


def render(todo):
    pre = (TEXDIR / "src/00_preamble.tex").read_text(encoding="utf-8")
    pages = []
    for f in todo:
        # the box is as wide as the book sets this kind of figure: the text block for a figure,
        # text plus margin for a figure*, the margin column for a marginfigure
        width = {"figure": "\\textwidth", "figure*": "\\fullpagewidth", "marginfigure": "\\marginparwidth"}[f["env"]]
        pages.append("\\thispagestyle{empty}\\noindent\\hspace*{1cm}\\begin{minipage}[t]{%s}\\centering\n%s\n"
                     "\\end{minipage}\n\\clearpage" % (width, f["body"]))
    # an oversized blank page, so nothing a diagram draws past the text block is clipped before the crop
    doc = (pre + "\n\\begin{document}\n\\pagestyle{empty}\\mainmatter\n"
           "\\pdfpagewidth=60cm \\pdfpageheight=90cm \\hoffset=1cm \\voffset=1cm\n" + "\n".join(pages) + "\n\\end{document}\n")
    with tempfile.TemporaryDirectory() as td:
        td = pathlib.Path(td)
        (td / "dg.tex").write_text(doc, encoding="utf-8")
        shutil.copy(TEXDIR / "main.aux", td / "dg.aux")  # resolves \ref inside diagrams on the first pass
        # the book path contains a colon, which TEXINPUTS reads as a separator: link it under the temp folder
        (td / "book").symlink_to(TEXDIR)
        env = dict(os.environ, TEXINPUTS=f"{td}/book//:")
        r = subprocess.run(["pdflatex", "-interaction=nonstopmode", "dg.tex"], cwd=td, env=env,
                           capture_output=True, text=True)
        pdf = td / "dg.pdf"
        if not pdf.is_file():
            sys.exit("pdflatex failed:\n" + r.stdout[-3000:])
        errs = re.findall(r"^! .*$", r.stdout, re.M)
        if errs:
            print("LaTeX reported:", *sorted(set(errs))[:8], sep="\n  ")
        subprocess.run(["pdfcrop", "--margins", "6", "dg.pdf", "dgc.pdf"], cwd=td, capture_output=True, check=True)
        n = len(todo)
        for i, f in enumerate(todo, 1):
            stem = td / f"p{i:03d}"
            subprocess.run(["pdftoppm", "-png", "-r", "220", "-f", str(i), "-l", str(i), "-singlefile",
                            "dgc.pdf", str(stem)], cwd=td, check=True)
            shutil.move(str(stem) + ".png", OUT / png_name(f["label"]))
        print(f"rendered {n} diagram(s) into {OUT.relative_to(SITE)}/")


if __name__ == "__main__":
    main()
