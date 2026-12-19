* ch06_mergemap.do -- where did the rows go?
* A roster of 2,400 program participants becomes a 1,293-row estimation
* sample.  The earnings merge gets the blame; the earnings merge matched 97
* percent.  -mergemap- reads the build and says which step actually did it.
* Requires: mergemap 0.5.6 or later, from SSC:
*   ssc install mergemap, replace
* Version 0.5.8 (on GitHub) draws Figure 6.2 at the 2400 px print width;
* earlier versions draw it at 1600 px.
* Globals normally live in code/00_control.do; they are defined here only if
* missing, so this file also runs on its own from the code/ folder.
if "$figures" == "" global figures "`c(pwd)'/figures"
* Globals keep their values for the whole Stata session, so show the
* folders in use: if one points at an older copy of the project, reset it.
display as text "ch06_mergemap.do: folders in use: figures=$figures"
* the file works in a scratch folder and returns here at the end
local home "`c(pwd)'"
capture mkdir "$figures"
clear all
set varabbrev off
version 16.0

* ---- 0. setup: a scratch folder, the raw files, and the build -------------
* Run this part to follow the chapter.  It changes to a scratch folder in
* Stata's temporary directory, simulates the three raw files in raw/, and
* writes the three build do-files into build/.
* c(tmpdir) ends with a separator on macOS, so trim it before joining a name.
local tmp "`c(tmpdir)'"
if inlist(substr("`tmp'", -1, 1), "/", "\") local tmp = substr("`tmp'", 1, strlen("`tmp'") - 1)
local work "`tmp'/ch06_mergemap"
capture mkdir "`work'"
cd "`work'"
foreach d in raw build {
    capture mkdir "`d'"
}
* Start from a clean build folder.  A scan reads the folder it is given, and
* re-running this file over the datasets the previous run saved there is a
* different scan from the one the chapter prints.
foreach f in annual_earnings analysis estimation {
    capture erase "build/`f'.dta"
}

* ---- 0a. the three raw files a workforce program hands you -----------------
set seed 20260829
quietly {
    * enrollment roster: one row per participant
    set obs 2400
    generate long  pid    = 700000 + _n
    generate str5  county = string(48000 + 1 + 2*int(254*runiform()), "%05.0f")
    generate int   cohort = 2022 + int(3*runiform())
    save raw/roster.dta, replace

    * quarterly wage records: several rows per participant, some blank
    clear
    set obs 9100
    generate long  pid = 700000 + 1 + int(2400*runiform())
    generate int   qtr = 1 + int(4*runiform())
    generate float earnings = round(exp(rnormal(8.6, .6)), 1)
    replace earnings = . if runiform() < 0.07
    save raw/wages.dta, replace

    * county lookup: covers 210 counties, and Texas has 254
    clear
    set obs 210
    generate str5 county = string(48000 + 1 + 2*_n, "%05.0f")
    generate byte rural  = runiform() < 0.45
    save raw/county_key.dta, replace
}

* ---- 0b. the build, as three numbered do-files -----------------------------
tempname fh
file open `fh' using "build/10_stack.do", write text replace
file write `fh' "* 10_stack.do -- one row per participant" _n ///
    `"use "raw/wages.dta", clear"' _n ///
    "drop if missing(earnings)" _n ///
    "collapse (sum) earnings, by(pid)" _n ///
    `"save "build/annual_earnings.dta", replace"' _n
file close `fh'

file open `fh' using "build/20_link.do", write text replace
file write `fh' "* 20_link.do -- attach earnings and county traits" _n ///
    `"use "raw/roster.dta", clear"' _n ///
    `"merge 1:1 pid using "build/annual_earnings.dta", keep(1 3) nogenerate"' _n ///
    `"merge m:1 county using "raw/county_key.dta", keep(match) nogenerate"' _n ///
    `"save "build/analysis.dta", replace"' _n
file close `fh'

file open `fh' using "build/30_analyze.do", write text replace
file write `fh' "* 30_analyze.do -- the estimation sample" _n ///
    `"use "build/analysis.dta", clear"' _n ///
    "drop if missing(earnings)" _n ///
    "keep if cohort >= 2023" _n ///
    `"save "build/estimation.dta", replace"' _n
file close `fh'

* ---- 1. scan: read the build without running it ----------------------------
* Nothing is executed.  This works on a project you have just inherited,
* on code that will not currently run, and on data you do not have.
mergemap build/                    // scan: executes nothing
assert r(N_events) == 12
* the same scan, with the files named in the order the build runs them
mergemap build/10_stack.do build/20_link.do build/30_analyze.do
assert r(N_events) == 12

* ---- 2. run: the same build, instrumented ----------------------------------
* The wrappers call the real commands and pass your options through, so the
* saved datasets come out identical.  What you gain is the counts.
mergemap run build/                // run: the same build, instrumented
mergemap draw, export(png) saving("pipeline") replace
mergemap detail 7                  // one join, in full

* the arithmetic the run establishes, as assertions
use build/estimation.dta, clear
assert _N == 1293
use build/analysis.dta, clear
assert _N == 1967          // 2,400 roster rows, less 433 the county merge cut

* the tolerance the chapter writes into the call: thresholds grade filters
* as well as joins, and the cohort filter removes 32.1 percent on purpose,
* so the stop threshold is above it
mergemap run build/, warn(.05) stop(.35)
assert r(N_stop) == 0 & r(N_warn) == 3

* ---- 3. the map ------------------------------------------------------------
* Each option of -draw- leaves out one kind of event; the line it prints
* names what it hid.
mergemap draw, joinsonly        // no filters, no transforms
mergemap draw, filesonly        // joins between named files only
mergemap draw if class == "join" & n_out < n_in   // only joins that lost rows
* horizontal wraps into rows of boxes and fits a page across; the default
* vertical layout runs down one, which suits a screen better than a page.
* The if is evaluated on the journal's own columns.  Drawing one do-file
* keeps the boxes large enough to read on a printed page; the receipt and
* the journal still hold all twelve events.
* width(2400) gives a print-resolution PNG; mergemap before 0.5.8 has no
* width() and draws at its fixed 1600 px, so fall back to that.
capture mergemap draw journal.tsv if dofile == "20_link.do", export(png) ///
    layout(horizontal) paths(base) saving("ch06_mergemap_flow") replace ///
    width(2400)
if _rc {
    mergemap draw journal.tsv if dofile == "20_link.do", export(png) ///
        layout(horizontal) paths(base) saving("ch06_mergemap_flow") replace
}

* one join, drawn as two toy tables and the rows it pairs.  Name the journal:
* -detail- falls back on the last one, and the run above moved that on.
mergemap detail 7 journal.tsv, draw

* copy the book figure next to the others
copy "ch06_mergemap_flow.png" "$figures/ch06_mergemap_flow.png", replace

* back to the folder the file started in
cd "`home'"

di as res "ch06_mergemap.do: ALL CHECKS PASSED"
