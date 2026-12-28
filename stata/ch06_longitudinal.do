*==============================================================================*
* ch06_longitudinal.do  --  Chapter 6: longitudinal data you can trust
* Builds what the chapter needs from real and simulated data, in the order
* the chapter prints it:
*   (1) a tiny fuzzy-merge demo: soundex + birth-year blocking on two
*       simulated rosters, with a note that Jaro-Winkler needs an SSC package.
*   (2) the nearest-date join with nearmrg (ssc install nearmrg)
*   (3) xtset / xtdescribe on the nlswork panel (webuse) (verbatim excerpt)
*   (4) the attrition-on-observables check (leavers vs stayers at entry)
*   (5) a wage-quartile transition matrix                (real numbers -> table)
*   (6) percent-missing-by-variable bar chart, ~200 obs  (ch06_missmap.png)
*   (7) Exercise 2: which panel commands need the time variable
*
* Globals note: in the full project $root and $figures come from
* code/00_control.do.  Each is defined here only if missing, so the control
* file's values win under run_all and this file also runs standalone.
*==============================================================================*

version 16                     // written for Stata 16 or newer
if "$root" == "" global root "`c(pwd)'"
if "$figures" == "" global figures "$root/figures"
capture mkdir "$figures"
* Globals keep their values for the whole Stata session, so show the
* folders in use: if one points at an older copy of the project, reset it.
display as text "ch06_longitudinal.do: folders in use: root=$root figures=$figures"
* The rosters, the spells file, and the plain chart are saved in a scratch
* folder, ch06_longitudinal, in Stata's temporary directory (type
* -display c(tmpdir)- to see where that is), so nothing is written to code/.
* The file returns to the starting folder at the end.  Parts 1 and 2 start
* with their own setup lines, which change to the same scratch folder, so a
* reader can run just those lines to follow the chapter.
local home "`c(pwd)'"
local tmp "`c(tmpdir)'"
if inlist(substr("`tmp'", -1, 1), "/", "\") local tmp = substr("`tmp'", 1, strlen("`tmp'") - 1)
local work "`tmp'/ch06_longitudinal"
capture mkdir "`work'"
cd "`work'"

set seed 20260704
set linesize 80                 // the width the chapter's output blocks use

*=============================================================================*
* (1) Fuzzy merge: soundex + birth-year blocking on two tiny rosters           *
*=============================================================================*
* Two simulated files describe the same six people with no shared key: names
* are entered inconsistently and one birth year is a typo. We block on birth
* year and compare soundex codes within block. Soundex is built into Stata;
* it collapses a surname to a phonetic code so "Smith" meets "Smyth".
*
* ---- 1a. setup: run from here through "save rosterB, replace" -------------
* To follow the chapter, run these lines and then type its first block.  They
* change to the scratch folder ch06_longitudinal in Stata's temporary
* directory and save the two rosters there as rosterA and rosterB.
local tmp "`c(tmpdir)'"
if inlist(substr("`tmp'", -1, 1), "/", "\") local tmp = substr("`tmp'", 1, strlen("`tmp'") - 1)
capture mkdir "`tmp'/ch06_longitudinal"
cd "`tmp'/ch06_longitudinal"
clear
input str12 lname_a int byear
"SMITH" 1975
"JOHNSON" 1980
"ZHANG" 1975
"OBRIEN" 1988
"GARCIA" 1990
"NGUYEN" 1980
end
save rosterA, replace

clear
input str12 lname_b int byear
"SMYTHE" 1975
"JONSON" 1980
"CHANG" 1975
"O'BRIEN" 1988
"GARSIA" 1990
"WINGUYEN" 1981
end
save rosterB, replace

* ---- 1b. the chapter's first block -----------------------------------------
* Code roster A, then clean and code roster B (strip punctuation, uppercase,
* then soundex). Block on birth year: -joinby- forms candidate pairs only
* among rows that agree on byear, so we never compare people born in
* different years. Then flag pairs whose soundex codes agree.
use rosterA, clear
gen id_a  = _n
gen sdx_a = soundex(lname_a)
save rosterA_sdx, replace
use rosterB, clear
gen id_b    = _n
gen clean_b = upper(subinstr(lname_b, "'", "", .))
gen sdx_b   = soundex(clean_b)
joinby byear using rosterA_sdx        // block on birth year
gen soundex_hit = (sdx_a == sdx_b)
sort id_a id_b
di "Candidate pairs after birth-year blocking: " _N
list lname_a lname_b byear sdx_a sdx_b ///
    soundex_hit, clean noobs

* the three rows printed in the chapter: two recovered matches and the
* missed link
list lname_a lname_b byear sdx_a sdx_b soundex_hit       ///
    if inlist(lname_a, "SMITH", "JOHNSON", "NGUYEN") &   ///
       inlist(lname_b, "SMYTHE", "JONSON"), clean noobs abbreviate(11)

* Accept a match when it survives both gates: same block AND same
* soundex code. NGUYEN is never accepted: its partner's birth year is
* a typo (1981 vs 1980), so blocking drops the true pair. That is
* the honest cost of blocking on a field that can be mistyped.
di "ACCEPTED matches (block AND soundex agree):"
list lname_a lname_b byear if soundex_hit==1, ///
    clean noobs

*=============================================================================*
* (2) Nearest-date join: attach each payment to the latest spell on or before *
*=============================================================================*
* Requires nearmrg (ssc install nearmrg). Two toy files: program spells (two
* per person, one starting after the payment) and one payment per person.
*
* ---- 2a. setup: run from here through "drop p" -----------------------------
* To follow the chapter, run these lines and then type the nearmrg block.
* They change to the scratch folder ch06_longitudinal in Stata's temporary
* directory, save the spells file there as spells, and leave the payment
* file in memory.
local tmp "`c(tmpdir)'"
if inlist(substr("`tmp'", -1, 1), "/", "\") local tmp = substr("`tmp'", 1, strlen("`tmp'") - 1)
capture mkdir "`tmp'/ch06_longitudinal"
cd "`tmp'/ch06_longitudinal"
clear
input id str9 s
1 "05jan2026"
1 "10jan2026"
2 "02feb2026"
2 "20mar2026"
3 "11jun2026"
3 "02jul2026"
end
gen startdate = date(s, "DMY")
format startdate %td
drop s
save spells, replace

clear
input id str9 p
1 "09jan2026"
2 "24mar2026"
3 "30jun2026"
end
gen paydate = date(p, "DMY")
format paydate %td
drop p

* ---- 2b. the chapter's block, as printed ------------------------------------
nearmrg id using spells, nearvar(paydate=startdate) ///
    lower genmatch(spellstart) keep(match)
format spellstart %td
gen days = paydate - spellstart
list id paydate spellstart days, noobs abbreviate(10)
assert days == 4 in 1
assert days == 19 in 3

*=============================================================================*
* (3) A panel from Stata's website: xtset and xtdescribe                       *
*=============================================================================*
* nlswork loads from Stata's website (webuse): young women followed across survey years, the
* textbook panel. -xtset- declares the panel (id) and time (year) dimensions;
* -xtdescribe- reports its shape and how balanced it is.
webuse nlswork, clear
xtset idcode year
xtdescribe, patterns(0)         // the block printed in the chapter
xtdescribe                      // with the pattern block the text describes

*=============================================================================*
* (4) Is attrition selective? Leavers vs stayers at their first observation   *
*=============================================================================*
webuse nlswork, clear
bysort idcode (year): gen first  = (_n == 1)
bysort idcode (year): gen leaver = (year[_N] < 88)
ttest ln_wage if first & year == 68, by(leaver)   // 1.45 vs 1.43
ttest grade   if first & year == 68, by(leaver)   // 11.9 vs 11.7 grades
count if first & year == 68 & leaver              // 805 of 1,375 women
assert r(N) == 805

* A short record is not the same as leaving: three or fewer rows picks up
* late entrants and women who are still present in the final wave.
bysort idcode: gen T_i = _N
gen short = (T_i <= 3)
ttest ln_wage if first, by(short)                 // 1.55 vs 1.48
count if first & short
assert r(N) == 1529
count if first & short & !leaver
assert r(N) == 407
count if first & short & year >= 80
assert r(N) == 553

*=============================================================================*
* (5) Wage-quartile transition matrix                                          *
*=============================================================================*
* A fresh copy of the panel, declared as in part (3), so the matrix starts
* from the data part (3) describes.
webuse nlswork, clear
xtset idcode year
* Where do workers go? Cut log wage into quartiles of the POOLED observations
* (all years together), then compare each worker's quartile now with her
* quartile at her next recorded observation (which may be years later). The
* row-percent table is a Markov transition matrix: read across a row to see
* where workers who started in that quartile ended up.
xtile wq = ln_wage, nq(4)
bysort idcode (year): gen wq_next = wq[_n+1]
label define Q 1 "Q1 (low)" 2 "Q2" 3 "Q3" 4 "Q4 (high)"
label values wq wq_next Q
tab wq wq_next, row nofreq
local n_pairs = r(N)
* The panel is xtset, so -xttrans- prints the same table in one line. It also
* pairs each row with the worker's next recorded observation.
xttrans wq
assert r(n_trans) == `n_pairs'

*=============================================================================*
* (6) Missingness on 200 sampled observations                                 *
*=============================================================================*
* misstable reports the pattern (which variables go missing together); a
* sorted bar chart of percent missing per variable shows the magnitude at a
* glance. The two blocks below are the ones printed in the chapter; the graph
* adds the title, subtitle, note, axis labels, font sizes, and figure size.
webuse nlswork, clear
set seed 20260704
keep idcode year ln_wage hours tenure union wks_ue msp
sample 200, count
misstable patterns ln_wage hours ///
    tenure union wks_ue msp, frequency
count if missing(ln_wage, hours, tenure, union, wks_ue, msp)
assert r(N) == 108              // casewise deletion: 108 of the 200 rows

* The pattern table above shows which variables go missing TOGETHER; this
* bar chart shows how MUCH each is missing, the magnitude the pattern table
* leaves off a common scale. Percent missing per variable -> a tiny dataset
* -> a sorted horizontal bar.
local vars ln_wage hours tenure union wks_ue msp
tempname M
tempfile mm
postfile `M' str12 varname double pctmiss using "`mm'", replace
foreach v of local vars {
    quietly count if missing(`v')
    post `M' ("`v'") (100*r(N)/_N)
}
postclose `M'
use "`mm'", clear
list varname pctmiss, clean noobs        // canonical numbers for the caption
assert pctmiss == 30 if varname == "union"
assert pctmiss == 23 if varname == "wks_ue"
* the chart as printed in the chapter, exported to the current folder
* (the scratch folder); the dressed version below goes to $figures
graph hbar (mean) pctmiss, ///
    over(varname, sort(1) descending) ///
    bar(1, color(maroon)) ///
    blabel(bar, format(%3.0f)) ///
    ytitle("percent of 200 sampled rows missing")
graph export "ch06_missmap.png", replace width(2400)
* the version in the book, with title, subtitle, note, axis labels, font
* sizes, and figure size
graph hbar (mean) pctmiss, ///
    over(varname, sort(1) descending) ///
    bar(1, color(maroon)) ///
    blabel(bar, format(%3.0f) size(small)) ///
    ytitle("percent of 200 sampled rows missing", ///
        size(small)) ///
    ylabel(0(10)30, labsize(small)) ///
    title("Where the gaps are: percent missing by variable", ///
        size(medium)) ///
    subtitle("nlswork panel, 200 sampled rows", ///
        size(small)) ///
    note("A 200-row sample (seed 20260704). The gaps concentrate in union and wks_ue, so casewise" ///
        "deletion would drop rows mostly because of those two; the others are complete or nearly so.", ///
        size(small)) ///
    graphregion(margin(l=2 r=4)) ///
    ysize(4.2) xsize(7.2)
graph export "$figures/ch06_missmap.png", ///
    replace width(2400)
di "MISSMAP_SAVED"

* Neither view shows WHEN the gaps occur. Count the nonmissing values of each
* variable by year: union has no values in 1968, 1969, or 1975.
webuse nlswork, clear
tabstat ln_wage hours union if year <= 75, ///
    by(year) statistics(n) nototal
count if inlist(year, 68, 69, 75)
assert r(N) == 4748
assert missing(union) if inlist(year, 68, 69, 75)
quietly count if missing(ln_wage)
assert r(N) == 0
* a regression that includes union leaves those years out without a warning
regress ln_wage hours union
tabulate year if e(sample)
count if e(sample) & inlist(year, 68, 69, 75)
assert r(N) == 0
* why a year can go missing: one file stores the variable as text, and
* -append, force- replaces the text with missing values
preserve
keep if year == 71
tostring hours, replace
tempfile textyear
save "`textyear'"
restore, preserve
keep if year == 70
capture append using "`textyear'"
assert _rc == 106              // without force, append stops
append using "`textyear'", force
tabstat hours, by(year) statistics(n) nototal
count if !missing(hours) & year == 71
assert r(N) == 0
* the repair: convert the text to numbers, then append again
use "`textyear'", clear
destring hours, replace
save "`textyear'", replace
restore, preserve
keep if year == 70
append using "`textyear'"
count if !missing(hours) & year == 71
assert r(N) == 1851
restore

*=============================================================================*
* (7) Exercise 2: which panel commands need the time variable                  *
*=============================================================================*
* With the unit alone declared, -xtreg, fe- runs, because it only needs to
* know which rows belong to the same woman. -xtdescribe-, -xttrans-, and the
* lag operator need the time order and stop. A constant "time" variable is
* refused at the -xtset- line.
webuse nlswork, clear
xtset idcode
xtreg ln_wage tenure, fe
capture noisily xtdescribe     // "must specify timevar; use xtset"
assert _rc == 459
xtile wq = ln_wage, nq(4)
capture noisily xttrans wq     // "t() required"
assert _rc == 198
capture noisily generate dw = D.ln_wage   // "time variable not set"
assert _rc == 111
generate t = 1
capture noisily xtset idcode t // "repeated time values within panel"
assert _rc == 451

* back to the folder the file started in
cd "`home'"

di "DONE"
