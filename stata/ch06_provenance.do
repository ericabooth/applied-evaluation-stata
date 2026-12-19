* ch06_provenance.do -- the provenance workflow, end to end
* Three yearly wage files arrive in three formats, one column renamed
* midstream.  The workflow: scaffold, stack and harmonize, tag, document,
* let a reviewer correct the metadata, fold the corrections back, and
* prove the panel answers the provenance question.  The parts follow the
* order in which the chapter prints them: 1 the two short examples of the
* chapter's earlier sections, then 2 to 8 the worked example.
* Requires: projectbuilder, convertanything, combineall, srctag/srcfind,
* datadictionary (all from SSC; see 01_install.do).
clear all
set varabbrev off
version 16.0
* the file works in a scratch folder and returns here at the end
local home "`c(pwd)'"

* ---- 1. The two short examples printed first in the chapter ---------------
* 1a. Section "Where did this number come from?": stamp two variables at
*     import, then answer the provenance question.
clear
set obs 5
generate q_wage  = 1000 * _n
generate q_hours = 40
srctag q_wage q_hours, source(TWC wage file) vintage(2026q2)
srcfind TWC
assert r(n) == 2

* 1b. Section "Checking changes in extract structure": the rulebook on a
*     clean 200-row extract runs silently; one illegal status code stops it.
clear
set seed 20261205
set obs 100
generate long id = _n
expand 2
bysort id: generate int year = 2023 + _n
generate byte status = 1 + floor(3 * runiform())
generate double wage = round(20000 + 30000 * runiform())
* --- the rulebook: stop with a message on bad data ---
confirm numeric variable id year status wage
isid id year
assert inlist(status, 1, 2, 3)
assert wage > 0 & wage < 500000 if !missing(wage)
replace status = 7 in 15
capture noisily assert inlist(status, 1, 2, 3)
assert _rc == 9

* ---- 2. setup: three annual releases, three formats, one renamed column -----
* Run this part to follow the chapter.  It changes to a scratch folder in
* Stata's temporary directory (so nothing is written to the book tree), simulates
* the three releases in drop/, and writes the rename map renames.csv.
local work "`c(tmpdir)'/ch06_provenance"
capture mkdir "`work'"
cd "`work'"
* the three releases arrive in drop/; projectbuilder makes TWCwages/ itself
capture mkdir "drop"
set seed 20260808
quietly {
    clear
    set obs 40
    generate int  id    = _n
    generate wage  = round(18 + 6 * runiform(), .01)
    generate hours = round(28 + 14 * runiform())
    export delimited using "drop/wages_2019.csv", replace
    replace wage  = round(wage  * 1.03, .01)
    replace hours = min(hours + 1, 40)
    export excel using "drop/wages_2020.xlsx", firstrow(variables) replace
    replace wage = round(wage * 1.04, .01)
    rename hours hrs_weekly            // the 2021 release renames the column
    save "drop/wages_2021.dta", replace
}

* the rename map: one row, windowed to the year the new name applies
tempname mh
file open `mh' using "renames.csv", write text replace
file write `mh' "oldname,newname,firstyear,lastyear" _n
file write `mh' "hrs_weekly,hours,2021,2021" _n
file close `mh'

* ---- 3. ORGANIZE: one command builds the project ----------------------------
* The first run makes the call the chapter prints.  A plain call on a folder
* that already exists stops with error 602, so a rerun uses the rebuild
* option, as the chapter says to do; rebuild also converts the raw files
* again, which the combineall step below needs (replace refreshes the
* numbered do-files as well).
mata: st_local("have_project", strofreal(direxists("TWCwages/01_raw")))
if !`have_project' {
    projectbuilder TWCwages, data("drop")                        ///
        description("TWC annual wage extracts, one row per worker per year") ///
        topic("wages") publicfacing(no) timeline("annual")       ///
        outcomes(wage hours) over(year)
}
else {
    projectbuilder TWCwages, data("drop") replace rebuild        ///
        description("TWC annual wage extracts, one row per worker per year") ///
        topic("wages") publicfacing(no) timeline("annual")       ///
        outcomes(wage hours) over(year)
}
assert r(nraw) == 3

* the auto-pass appended naively, so the 2021 rename is now a hole:
* hours is missing for every 2021 row.  Prove the drift is real.
use "TWCwages/02_cleaned/TWCwages_analytic.dta", clear
count if missing(hours)
assert r(N) == 40                     // 2021's rows lost their hours

* ---- 4. COMBINE, this time harmonized ---------------------------------------
* One edit fixes it: rerun the stack with the rename map.  combineall
* extracts the year from each filename, applies the windowed rename, and
* stamps each renamed variable's origin in char[source].
type renames.csv
combineall using "TWCwages/02_cleaned/TWCwages_analytic",                 ///
    cmethod(append) directory("TWCwages/01_raw/_converted")               ///
    filetype(dta) map("renames.csv") replace

use "TWCwages/02_cleaned/TWCwages_analytic.dta", clear
quietly count if missing(hours)
assert r(N) == 0                      // the hole is gone
confirm variable year
local s : char hours[source]
assert strpos(`"`s'"', "hrs_weekly") > 0    // combineall documented the rename

* ---- 5. TAG: add what the stamps lack, then sign ----------------------------
srctag wage hours, agency(TWC) dataset(annual wage extract) vintage(2019-2021)
srctag id, source(assigned at intake) notes(stable across years)
srctag year, source(derived by combineall from the filenames)
srctag sign
save, replace

* ---- 6. DOCUMENT: a codebook for people, a relabel file for the data --------
datadictionary, excel("TWCwages/_documentation/TWCwages_codebook.xlsx") replace
datadictionary, dofile("TWCwages/_code/310_relabel.do") replace
confirm file "TWCwages/_documentation/TWCwages_codebook.xlsx"

* ---- 7. HUMAN REVIEW: a reviewer corrects the metadata itself ---------------
* Export the tags, one row per variable per tag ...
srcfind , all noreport saving("TWCwages/_documentation/lineage.dta", replace)
* ... the reviewer fixes a wrong vintage in that file.  srctag keeps
* the vintage twice (source_vintage and the structured src_vintage), so the
* reviewer corrects both rows ...
* the reviewer's fix: the four vintage rows name the quarters
preserve
use "TWCwages/_documentation/lineage.dta", clear
replace value = "2019q1-2021q4" ///
    if inlist(charname, "source_vintage", "src_vintage")
quietly count if value == "2019q1-2021q4"
assert r(N) == 4                      // two variables, two vintage rows each
save "TWCwages/_documentation/lineage.dta", replace
restore
* ... and the edits fold back in: guarded, receipted, then re-signed
srctag apply using "TWCwages/_documentation/lineage.dta", replace
assert r(n_applied) == 2
srctag sign
save, replace
* regenerate what the corrections made stale
datadictionary, excel("TWCwages/_documentation/TWCwages_codebook.xlsx") replace
datadictionary, dofile("TWCwages/_code/310_relabel.do") replace

* ---- 8. ANSWER: the panel explains itself -----------------------------------
srcfind TWC
assert r(n) == 2
local vv : char wage[source_vintage]
assert `"`vv'"' == "2019q1-2021q4"
* the completeness contract: nothing untagged, nothing stale
srcfind , untagged noreport
assert r(n) == 0
srctag verify
assert r(match) == 1

* analysis-ready: declare the panel
xtset id year
assert "`r(panelvar)'" == "id"

* back to the folder the file started in
cd "`home'"

di as res "ch06_provenance.do: ALL CHECKS PASSED"
