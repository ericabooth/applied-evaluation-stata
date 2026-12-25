*==============================================================================*
* ch14_kanon.do  --  Chapter 14: sharing data and results safely
* Demonstrates re-identification risk on sysuse nlsw88, treated as an
* administrative caseload stand-in. Computes k-anonymity over four ordinary
* quasi-identifiers, shows how coarsening industry raises k, and illustrates
* primary + complementary small-cell suppression in a two-way table.
* Also builds the cell-size histogram (ch14_kdist.png).
*
* The parts follow the order in which the chapter prints them. Run it from
* the code/ folder. Parts 6, 7, and 8 put the repository's copies of
* suppress, synthgen, and rawsweep first on the ado-path; without those
* folders, the installed copies run.
*
* Prerequisites (once), from the authors' GitHub as 01_install.do does:
*   local gh "https://raw.githubusercontent.com/ericabooth"
*   foreach p in riskscan suppress synthgen {
*       net install `p', from("`gh'/`p'-stata-public/main/") replace
*   }
*   rawsweep is in code/rawsweep (part 8 puts that folder on the ado-path).
*
* Globals: in the full project $figures comes from code/00_control.do. Defined
* here only if missing so this file also runs standalone.
*==============================================================================*
version 16                     // written for Stata 16 or newer
clear all
set more off
set seed 20260704   // no simulation here; fixed for reproducibility

if "$root" == ""    global root "`c(pwd)'"
if "$figures" == "" global figures "$root/figures"
capture mkdir "$figures"
* Globals keep their values for the whole Stata session, so show the
* folders in use: if one points at an older copy of the project, reset it.
display as text "ch14_kanon.do: folders in use: root=$root figures=$figures"

*--- 1. Load the stand-in and count people per quasi-identifier cell -----------*
sysuse nlsw88, clear
di "N_TOTAL = " _N

* Four quasi-identifiers any partner file would plausibly include.
egen cell = group(race married collgrad industry), missing
bysort cell: gen k = _N
label var k "people sharing this quasi-id cell"

quietly tabulate cell
di "DISTINCT_CELLS = " r(r)

*--- 2. The headline count: how many people are one of a kind? -----------------*
count if k==1
di "K1_PEOPLE = " r(N)

*--- 3. Bin cells by size and count both cells and people ----------------------*
gen kbin = 1 + (k>1) + (k>4) + (k>10)
label define kb 1 "k=1 (unique)" 2 "k=2-4" ///
    3 "k=5-10" 4 "k>10", replace
label values kbin kb

di "--- PEOPLE PER BIN ---"
tabulate kbin

preserve
    bysort cell: keep if _n==1
    di "--- CELLS PER BIN ---"
    tabulate kbin
restore

*--- 3b. The packaged command reproduces the hand computation ----------------*
* riskscan installs from the authors' GitHub (01_install.do). It runs on the
* person-level file, so it comes after the restore above.
* These counts are for industry. For Exercise 2, change industry to
* occupation here and in the egen line of part 1, and delete the assert.
riskscan race married collgrad industry
assert r(cells) == 103 & r(k1) == 24 & r(below) == 87
* The release gate of Exercise 6:
if r(below) > 0 display "release held: " r(below) " records in thin cells"

*--- 4. Figure: distribution of cell sizes (histogram) ------------------------*
* Plot how many CELLS have each size k. Truncate the long right tail at 30 so
* the dangerous small-k region is readable; the note states the truncation.
* First the command as the chapter prints it:
preserve
    bysort cell: keep if _n==1
    gen kplot = min(k, 30)  // pool cells of 30+ at the right
    histogram kplot, discrete frequency ///
        xtitle("Cell size k")
restore
* Then the styled figure: the same histogram with a title, a note, colors,
* fuller axis titles, and an x-axis label that marks the pooled bin as 30+.
* If you changed the quasi-identifiers in part 1 (Exercise 2), the figure is
* saved as ch14_kdist_exercise.png, so the book's ch14_kdist.png is kept.
egen _qcheck = group(race married collgrad industry), missing
capture assert cell == _qcheck
local figname = cond(_rc, "ch14_kdist_exercise", "ch14_kdist")
local qilist = cond(_rc, "the quasi-identifiers you chose", "race, married, collgrad, industry")
drop _qcheck
preserve
    bysort cell: keep if _n==1        // one row per distinct cell
    gen kplot = min(k, 30)
    histogram kplot, discrete frequency ///
        fcolor(navy%60) lcolor(navy) ///
        xlabel(0(5)25 30 "30+", labsize(small)) ///
        xtitle("Cell size k (people sharing the cell)", ///
            size(small)) ///
        ytitle("Number of cells", size(small)) ///
        title("Re-identification exposure: quasi-id cell sizes", ///
            size(medium)) ///
        note("Source: nlsw88 stand-in over `qilist'. Cells of 30+ people pooled at the right." ///
            "The tall spike at small k is the unique and near-unique records.", size(small)) ///
        graphregion(margin(l=2 r=6)) ysize(4) xsize(7.2)
    graph export "$figures/`figname'.png", replace width(2400)
restore
di "FIGURE_SAVED"

*--- 5. Coarsen industry to 3 groups, recount k=1 -----------------------------*
* Goods = Ag/Mining/Construction/Manufacturing; Services = trade through
* professional; Public = public administration.
recode industry (1/4=1 "Goods") ///
    (5/11=2 "Services") (12=3 "Public"), ///
    gen(ind3)
egen cell3 = group(race married collgrad ind3), missing
bysort cell3: gen k3 = _N

count if k3==1
di "K1_PEOPLE_COARSE = " r(N)
quietly tabulate cell3
di "DISTINCT_CELLS_COARSE = " r(r)

*--- 6. Two-way table for the suppression example -----------------------------*
* Restrict to the goods-producing sub-industries, where small cells appear:
* college graduates in agriculture and construction, and nongraduates in
* mining, are the thin cells a public release must suppress. This is the
* table shown before/after in the text.
di "--- SUPPRESSION SOURCE TABLE (collgrad x goods industry) ---"
tabulate collgrad industry if industry<=4

* Demonstrate primary + complementary suppression with a tiny algorithm on the
* 2x4 goods table. Threshold: blank positive cells < 5 (primary). Then, in any row or
* column that has exactly one blank against a visible total, blank a second cell
* (complementary) so the total can no longer be differenced to the hidden value.
preserve
    keep if industry<=4
    contract collgrad industry, freq(n)
    fillin collgrad industry
    replace n = 0 if missing(n)
    gen byte primary = n > 0 & n < 5
    di "--- PRIMARY BLANKS (0<n<5) ---"
    list collgrad industry n if primary, clean noobs
    * Complementary pass: in any column with exactly one blanked cell, the
    * visible cell plus the column total reveals the blank, so blank the
    * smallest still-visible cell in that column too.
    bysort industry: egen colprim = total(primary)
    * In a 2-row column with exactly one primary blank, the single remaining
    * visible cell is recoverable from the column total, so blank it too --
    * but only if it is at least the threshold. A zero (or any cell below
    * the threshold) cannot serve as cover: a column whose total is itself
    * below the threshold (Mining, total 4) cannot be protected this way.
    gen byte comp = (colprim==1 & !primary & n >= 5)
    bysort industry: egen colcomp = total(comp)
    gen byte unprotected = (colprim==1 & colcomp==0)
    di "--- COMPLEMENTARY BLANKS ---"
    list collgrad industry n if comp, clean noobs
    di "--- COLUMNS SUPPRESSION CANNOT PROTECT ---"
    list collgrad industry n if unprotected, clean noobs
    gen byte shown = !(primary | comp)
    di "--- FINAL SHOWN/BLANK GRID ---"
    list industry collgrad n shown, clean noobs sepby(industry)
restore

* The packaged command, exactly as printed in the chapter.
adopath ++ "`c(pwd)'/../suppress-stata-public"
preserve
    * contract: one row per collgrad-industry cell, count in n
    contract collgrad industry if industry<=4, ///
        zero freq(n)
    suppress n, threshold(5) by(industry) ///
        complementary gens(n_pub)
    assert r(n_primary) == 3
    assert r(n_complementary) == 2
    assert r(n_unprotected) == 1
restore

* The coarsening exit for the goods table: merge the three small industries.
preserve
    keep if industry<=4
    gen byte goods2 = cond(industry==4, 2, 1)
    label define goods2 1 "Other goods" 2 "Manufacturing"
    label values goods2 goods2
    di "--- COARSENED GOODS TABLE ---"
    tabulate collgrad goods2
restore

*==============================================================================*
*--- 7. Synthetic stand-in with synthgen: same quasi-identifiers plus wage,
*     rank-preserving copula draw, and fidelity and source-match diagnostics.
*     Numbers frozen in the chapter prose.
*==============================================================================*
adopath ++ "`c(pwd)'/../synthgen-stata-public"
sysuse nlsw88, clear
synthgen race married collgrad industry wage, frame(synth) seed(20260730)
local sg_maxdmean = r(maxdmean)
local sg_maxdrho  = r(maxdrho)
local sg_dupes    = r(dupes)
di "SYNTHGEN maxdmean = " %5.3f `sg_maxdmean' ///
   "  maxdrho = " %5.3f `sg_maxdrho' "  dupes = " `sg_dupes'
assert `sg_maxdmean' < 0.10
assert `sg_maxdrho'  < 0.15
frame synth: quietly count
assert r(N) == 2246

* Compare exact matches with their frequency in the source. A match to a
* unique or rare source combination deserves closer disclosure review.
preserve
keep race married collgrad industry wage
bysort race married collgrad industry wage: gen long source_n = _N
bysort race married collgrad industry wage: keep if _n == 1
capture frame drop sg_source_cells
frame put race married collgrad industry wage source_n, into(sg_source_cells)
restore
frame synth: frlink m:1 race married collgrad industry wage, ///
    frame(sg_source_cells) generate(_source_match)
frame synth: frget source_n, from(_source_match)
frame synth: quietly count if source_n == 1
local sg_unique_matches = r(N)
frame synth: quietly count if inrange(source_n, 1, 4)
local sg_rare_matches = r(N)
assert `sg_unique_matches' <= `sg_rare_matches'
assert `sg_rare_matches' <= `sg_dupes'
di "SYNTHGEN source matches: unique = " `sg_unique_matches' ///
   "  source frequency 1-4 = " `sg_rare_matches'
frame drop sg_source_cells
di "SYNTHGEN_DEMO_OK"

*==============================================================================*
*--- 8. rawsweep demo: manifest of a simulated intake folder, PII flagged
*==============================================================================*
adopath ++ "`c(pwd)'/rawsweep"
* Build the folder under c(tmpdir) and run the command from there, so the
* printed call, directory("raw/intake"), is the one that runs.
local here "`c(pwd)'"
quietly cd "`c(tmpdir)'"
capture mkdir "raw"
capture mkdir "raw/intake"
local dir "raw/intake"
foreach f in referrals.csv notes.csv failed.csv {
    capture erase "`dir'/`f'"
}
file open h using "`dir'/referrals.tmp", write replace
file write h "id,site,score" _n "1,3,12" _n "2,5,9" _n
file close h
file open h using "`dir'/notes.tmp", write replace
file write h "id,note" _n `"1,"call 512-555-0173 re: schedule""' _n
file close h
* file write ends lines with CR LF on Windows; Unix line ends keep the byte
* counts the same as in the book on every system
foreach f in referrals notes {
    filefilter "`dir'/`f'.tmp" "`dir'/`f'.csv", from(\W) to(\U) replace
    erase "`dir'/`f'.tmp"
}
file open h using "`dir'/failed.csv", write replace
file close h
rawsweep, directory("raw/intake") pii clear
assert r(files) == 3
assert r(flagged) == 1
quietly cd "`here'"
di "RAWSWEEP_DEMO_OK"


di "DONE"
