#!/usr/bin/env python3
"""Run by Quarto before each render. A Quarto listing with no items breaks the page's listing
script, so the Talks listings are switched on only once a talk page exists in learn/talks/; until then the Talks page is a draft
(left out of the site) and the hub page has no Talks section.
Standard library only (Quarto may run this with any python3). Author: Eric A. Booth."""
import pathlib

SITE = pathlib.Path(__file__).resolve().parents[1]
TALKS = [p for p in (SITE / "learn/talks").glob("*.qmd") if p.name != "index.qmd"]

HUB_BLOCK = """  - id: talks
    contents: ["talks/*.qmd", "!talks/index.qmd"]
    type: table
    fields: [date, title, categories]
    sort: "date desc"
    sort-ui: false
    filter-ui: false
"""
TALKS_BLOCK = """listing:
  contents: "*.qmd"
  type: table
  fields: [date, title, categories]
  sort: "date desc"
  sort-ui: false
  filter-ui: false
"""
DRAFT = "draft: true\n"   # Quarto leaves a draft page out of the site, its search, and the sidebar
SECTION = """
## Talks

Slides, do-files, and recordings where they exist.

::: {#talks}
:::
"""


def front_matter_toggle(path, block, want):
    text = path.read_text()
    head, sep, body = text.partition("\n---\n")  # head lacks the newline before the closing ---
    head += "\n"
    has = block in head
    if want and not has:
        head += block
    elif not want and has:
        head = head.replace(block, "")
    return text, head.rstrip("\n") + sep + body


def write_if_changed(path, old, new):
    if new != old:
        path.write_text(new)


hub = SITE / "learn/index.qmd"
old, new = front_matter_toggle(hub, HUB_BLOCK, bool(TALKS))
write_if_changed(hub, old, new)

talks = SITE / "learn/talks/index.qmd"
old, new = front_matter_toggle(talks, TALKS_BLOCK, bool(TALKS))
_, new2 = front_matter_toggle(talks, DRAFT, not TALKS) if new == old else (None, None)
if new2 is not None:
    new = new2
else:
    head, sep, body = new.partition("\n---\n")
    head = head.replace("\n" + DRAFT.rstrip("\n"), "") if TALKS else (head if DRAFT in head + "\n" else head + "\n" + DRAFT.rstrip("\n"))
    new = head + sep + body
write_if_changed(talks, old, new)

# the hub page shows its Talks section only when there is a talk to list
hub_text = hub.read_text()
if TALKS and SECTION not in hub_text:
    hub_text = hub_text.rstrip("\n") + "\n" + SECTION
elif not TALKS and SECTION in hub_text:
    hub_text = hub_text.replace(SECTION, "")
write_if_changed(hub, hub.read_text(), hub_text)
