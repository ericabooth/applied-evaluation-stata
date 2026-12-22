# Companion site: Applied Program Evaluation Using Stata

This folder contains the source and build scripts for the companion website for *Applied Program Evaluation Using Stata: A Practical
Workflow from Data to Deliverables* (Booth and Teas). The source is in the GitHub repository
[`ericabooth/applied-evaluation-stata`](https://github.com/ericabooth/applied-evaluation-stata),
and the built site is served by GitHub Pages at
<https://ericabooth.github.io/applied-evaluation-stata/> from the `gh-pages` branch. The book's
manuscript, do-files and data are in
[`ericabooth/Book-Manuscript-Applied-Evaluation-Stata`](https://github.com/ericabooth/Book-Manuscript-Applied-Evaluation-Stata).

Applied Evidence Press is the book's publisher and appears on the site as a third party, through
the store page and the footer. The site and its content belong to the authors.

Author: Eric A. Booth.

## Design and tone

The site is written for a reader of the finished book. It shows no test counts, run dates, or status
labels ("in preparation", "planned", "preview"), and every page reads as complete. Where the authors
still supply text, the page shows a **fill-in mark**: bracketed text in the book's placeholder gold
(`[Biography of Eric A. Booth]{.fill}` in the source). `check_site.py` lists the marks after every
build, and `check_site.py --publish` fails while any remain.

The look follows the book's interior rather than its cover: white pages, TeX Gyre Pagella (the
book's Palatino) for text, DejaVu Sans Mono (close to the book's Bera Mono) for code, hairline rules,
and the colors of the book's own boxes and figures: teal `#14776A` for links and notes, navy `#1A476F`
for the "rests on" warnings, and gold `#8A6D1F` for fill-in marks. The fonts are subset into
`assets/fonts/` with their licenses. The palette and type are in `styles/theme.scss`; the page
components are in `styles/site.css`. The version before this redesign is in
`../applied-evaluation-stata_snapshot_20261215_v1/`.

## Build and view it

```bash
bash build.sh            # regenerate the book-derived pages, render to _site/, check every link
bash build.sh --render   # render only, after you edit a hand-written page
bash preview.sh          # serve _site/ at http://127.0.0.1:4321
```

The generator reads local paths (the book repository, the code-check harness and the validation
results) from `tools/paths.yml`, which is not in the repository: copy `tools/paths.example.yml` to
`tools/paths.yml` and set the paths for your machine.

To publish, rebuild, then copy `_site/` to the `gh-pages` branch (with an empty `.nojekyll` file) and
push that branch.

The first run creates `.venv/` and installs Quarto (the `quarto-cli` Python package), PyYAML,
fonttools, brotli, and pypdf into it. A full render takes about a minute.

`build.sh` ends with `tools/check_site.py`, which fails if any internal link or image is broken,
if a placeholder token from the generator leaked into a page, if an em or en dash appears
outside code and reference entries, or if status wording ("in preparation", "to come", test counts)
reaches a page. It also fails on template text, comments left in a page, empty sections, markup in an
image description, a `net get` line for a package the site does not serve, and any entry of the
command index that is not in `_data/commands.yml`. It counts the fill-in marks. Add `--external` to test outside links, and
`--publish` before the site goes live.

## Search and citation tags

`build.sh` runs `tools/seo.py` after each render. It gives every page a search description, a canonical
address, link-preview tags, and schema.org details, and it adds Google Scholar citation tags to the
book page. Descriptions are in `_data/descriptions.yml`; add a line there for each new page, or give
the page its own `description:`. `check_site.py` fails if a page has none or repeats another's.

When `_data/book.yml` has `released: true`, the script also adds the DOI and the paperback link, cuts one
PDF per chapter from the book PDF into `chapters/`, and gives each chapter page its citation tags.
The Google and Bing verification codes go in `_data/book.yml`.

## What is generated and what is written by hand

`tools/build_from_book.py` reads the book repository (path set in `tools/paths.yml`) and writes the
pages listed below. Each generated page starts with a `GENERATED` comment; edit the generator, the
book, or `_data/`, never the page.

Six files in `_data/` hold what the book's source cannot supply. The build stops when one of them no
longer matches the book:

| File | What it holds |
|---|---|
| `commands.yml` | every command the printed blocks use, and where it comes from. A word in a Stata block that is not listed stops the build, so printed output cannot enter the command index. After adding one, run `tools/check_commands.py` with StataNow, which asks Stata about each entry |
| `block_languages.yml` | the printed blocks that are not Stata input (output, shell, Python, R, HTML, plain text) |
| `needs.yml` | the setup each chapter needs besides packages, and release tags the validation results do not give |
| `appendices.yml` | the opening text of each appendix page |
| `captions.yml`, `wording.yml` | site wording for captions and sentences that point around the printed page |

| Generated | From |
|---|---|
| `chapters/ch01.qmd` to `ch15.qmd`, `appa.qmd` to `appg.qmd`, `chapters/index.qmd` | chapter LaTeX, `blocks.json` (the printed code blocks), the book PDF (printed page numbers), and the 16.1 validation results, used only to tag the blocks that need a newer release ("Stata 17 or later") |
| `exercises/` | the exercise lists in each chapter, plus answers from `content/answers/` |
| `worked-examples/` | the Applied Example boxes |
| `resources/figures.qmd`, `resources/commands.qmd`, `resources/glossary.qmd`, `resources/book.bib` | the figures, the command index, the book's index (`main.ind`, as the index of terms), the bibliography |
| `packages/index.qmd` | `_data/packages.yml`, with chapter lists computed from the chapter text |
| `get-the-book.qmd`, `about/cite.qmd`, `about/librarians.qmd` | `_data/book.yml` |
| `stata/` (the `net from` folder) and `_variables.yml` | the companion do-files and the counts quoted across the site |

Everything else is written by hand: the home page, Start here, the digital chapters, workshops and
modules, updates, reviews, instructors, authors, templates, and the 404 page.

The generator merges every `bookval_runall_<release>.txt` file listed in
`tools/paths.yml`, oldest first, so a rerun of a few scripts updates the results on top of the last full run.
Rerun `bash build.sh` after a validation run so the release tags match it. Pages retired in the
redesign (the Tested code page and two pre-publication updates) are in `_retired/`, which Quarto skips.

## Adding content

- **A digital chapter.** Copy `digital/_template/` to `digital/dNN-short-name/` and fill it in, add it to the
  sidebar in `_quarto.yml`, then run `tools/digital_pdf.py dNN-short-name` to typeset its PDF (again after each edit). It is
  listed on the Digital chapters page and on the home page automatically. Folders whose names start
  with `_` are not published.
- **A workshop, module, or talk.** Copy `learn/_template.qmd` into `learn/workshops/`,
  `learn/modules/`, or `learn/talks/`. A Quarto listing with no items breaks the page's listing
  script, so `tools/prerender.py` (run before every render) keeps the Talks section off the Workshops page
  until the first talk page exists. Before that first talk, also take the `learn/talks/index.qmd` line out
  of the `render` list in `_quarto.yml` and add the page to the sidebar there.
- **An update or erratum.** Add a dated `.qmd` file to `updates/posts/`. It appears on the Updates
  page, on the home page, and in the RSS feed.
- **An exercise answer.** Add `content/answers/chNN/exKK.md` (and, if you want one,
  `exKK_hint.md`). The answer replaces the fill-in mark under its exercise. Run its code on Stata
  16.1 and 19.5 before adding it, as for the book's own blocks.
- **A quiz question.** Edit `content/quizzes/chNN.yml`. Each question has a stem, the options, the
  index of the right one (counting from 0), and the explanation shown after a correct answer.

## Still to fill in

Each of these shows a fill-in mark until it is supplied (`check_site.py` lists the pages):

- **Store links** in `_data/book.yml`. Until a store's `url` is set, Amazon, Barnes & Noble, and
  Google Play link to a search by the ISBN, and Leanpub shows a fill-in mark.

Two pages show what exists now and take more text when it arrives: Elizabeth Teas's biography in
`about/authors.qmd` (to match the book's About the Authors page) and further blurbs or reviews in `reviews.qmd`.

## Publishing

`tools/postrender.py` runs after every render and replaces the en dash Quarto puts between the
page and site names in browser titles with a middle dot.

GitHub Pages serves the `gh-pages` branch, which contains only the rendered `_site/` plus an empty
`.nojekyll` file. After `bash build.sh`, copy `_site/` into that branch and push it. Keep `_site/`,
`.venv/`, and `.quarto/` out of the `main` branch.

## License

The book's text and the site's prose are licensed CC BY-NC-SA 4.0. The code on the site, like the
book's companion code, is released under the MIT License.
