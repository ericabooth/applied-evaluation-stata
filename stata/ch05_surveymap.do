* ch05_surveymap.do -- item nonresponse: refusal or routing?
* Two items in a workforce follow-up survey look equally badly answered.
* One is the instrument working correctly; the other is a question people
* refuse. -misstable- cannot tell them apart; -surveymap- can.
* Requires: surveymap (ssc install surveymap; see 01_install.do).
* Globals normally live in code/00_control.do; they are defined here only if
* missing, so this file also runs on its own from the code/ folder. It works
* in a temporary folder and returns to the starting folder at the end.
if "$figures" == "" global figures "`c(pwd)'/figures"
capture mkdir "$figures"
* Globals keep their values for the whole Stata session, so show the
* folders in use: if one points at an older copy of the project, reset it.
display as text "ch05_surveymap.do: folders in use: figures=$figures"
clear all
set varabbrev off
version 16.0

* c(tmpdir) ends with a separator on macOS, so joining a name to it makes a
* doubled slash that some path handling downstream does not survive.  Trim it.
local tmp "`c(tmpdir)'"
if inlist(substr("`tmp'", -1, 1), "/", "\") local tmp = substr("`tmp'", 1, strlen("`tmp'") - 1)
local code "`c(pwd)'"
local work "`tmp'/ch05_surveymap"
capture mkdir "`work'"
cd "`work'"

* ---- the follow-up survey: ch05_demo_inputs.do simulates it -----------------
* (a 6-month follow-up with two skip patterns; it also writes the crosswalks,
* staff waves, and staff extract of the next sections, which this file does
* not use)
do "`code'/ch05_demo_inputs.do"

* ---- 1. the naive read: two items, both look broken ------------------------
use followup.dta, clear
misstable summarize wage hh_income

* ---- 2. the box's sequence, as printed: scan, draw, band, export -----------
use followup.dta, clear
surveymap, branch(employed) out("followup_journal.tsv") replace
surveymap draw                       // the flow map, in your browser
surveymap band, saving("bands.png")  // one column per item, any length
surveymap export, saving("tracker.xlsx") replace

* ---- 3. the decomposition -------------------------------------------------
* branch() names the gate; surveymap reads routing from the responses.
surveymap, branch(employed) out("followup_journal.tsv") replace

* what the receipt establishes, as assertions
assert r(K_items) == 8
assert r(N)       == 900
assert r(N_gates) == 1
* every respondent is counted in exactly one of answered/declined/not shown
assert r(N_unbalanced) == 0

* ---- 4. two denominators: the receipt's and a flow-map lane's --------------
* the inputs: wage answers, the sample, the employed lane
quietly count if !missing(wage)
local n_answered = r(N)
local N = _N
quietly count if employed == 1
local nlane = r(N)
* what the receipt reports, for item v of N respondents in scope
local pct = 100 * `n_answered' / `N'          //  wage: 100 * 457 / 900 = 50.8%

* what a lane of the flow map reports, for a lane of size nlane
local rt  = 100 * `n_answered' / `nlane'      //  wage: 100 * 457 / 514 = 88.9%
display "wage: " %4.1f `pct' "% of the sample, " %4.1f `rt' "% of the employed"
assert abs(`pct' - 50.8) < .05 & abs(`rt' - 88.9) < .05


* ---- 5. the two figures ----------------------------------------------------
* the band chart: one column per item, any instrument length, one page. The
* figure's caption states the denominator, so note() leaves the small print out.
surveymap band, saving("ch05_surveymap_band.png") note(" ") replace

* the flow map: structure rather than length.  Three columns keep the text
* legible on a printed page; the browser page shows the whole map.
preserve
    keep employed wage hh_income
    label variable hh_income "Income"   // short enough for its box
    quietly surveymap, branch(employed) out("short_journal.tsv") replace
    * width(3000) gives a print-resolution PNG; surveymap before 0.8.7 has
    * no width() and draws at its fixed 2000 px, so fall back to that.
    capture surveymap draw, export(png) saving("ch05_surveymap_flow") replace ///
        width(3000)
    if _rc surveymap draw, export(png) saving("ch05_surveymap_flow") replace
restore

* the browser page keeps every item and every number on hover
* surveymap draw, export(html) saving("followup_map.html")

* copy the two book figures next to the others
copy "ch05_surveymap_band.png" "$figures/ch05_surveymap_band.png", replace
copy "ch05_surveymap_flow.png" "$figures/ch05_surveymap_flow.png", replace

* ---- 6. a delivered file with id, sampling, admin, and verbatim columns ----
* (after the figures, because this scan writes its own journal). The follow-up
* file has an identifier, resp_id, but none of the other columns, so the
* printed block adds a stand-in for each of those.
preserve
    generate byte sample_stratum = mod(resp_id, 3)
    generate byte interviewer = mod(resp_id, 7)
    generate str30 why_text = "open-ended answer" if consent == 1
    surveymap, branch(employed) nostrings ///
        exclude(resp_id sample_stratum interviewer) replace
    assert r(K_items) == 7 & r(N_unbalanced) == 0
restore

* back to the folder the file started in (code/)
cd "`code'"
di as res "ch05_surveymap.do: ALL CHECKS PASSED"
