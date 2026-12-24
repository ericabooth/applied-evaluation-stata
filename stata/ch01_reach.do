*==============================================================================*
* ch01_reach.do  --  Chapter 1: the embedded evaluator
* Runs the chapter's three code blocks in reading order:
*   1. the compact codebook of nlsw88 (installed with Stata);
*   2. the opening rural-reach exhibit from SIMULATED enrollment (seed
*      20260704): for five host sites, a committed target rural share and an
*      observed share, drawn side by side. This is the concrete Monday
*      exhibit behind the foundation officer's Thursday email;
*   3. one real number, Austin's county private-sector weekly wage, from the
*      BLS QCEW (needs an internet connection, no API key).
*==============================================================================*

* Paths: in the full project these come from code/00_control.do. They are
* defined here (only if missing) so this file also runs standalone.
version 16                     // written for Stata 16 or newer
if "$figures" == "" {
    global root "`c(pwd)'"
    global figures "$root/figures"
    capture mkdir "$figures"
}
* Globals keep their values for the whole Stata session, so show the
* folders in use: if one points at an older copy of the project, reset it.
display as text "ch01_reach.do: folders in use: root=$root figures=$figures"

*--- 1. Audit a new export: the compact codebook -----------------------------*
sysuse nlsw88, clear
codebook idcode age race wage, compact

*--- 2. Simulate five host sites: target vs observed rural share ---------------*
* Simulated data. The fixed seed makes the exhibit rebuild identically.
clear
set seed 20260704
set obs 5
gen site = ""
replace site = "Bluff"    in 1
replace site = "Cedar"    in 2
replace site = "Delta"    in 3
replace site = "Elm"      in 4
replace site = "Fork"     in 5

* Each site committed to a target rural share matched to its catchment (sites
* in more rural regions committed to more). Observed share is the target
* plus site-level noise; with this seed two sites clear the bar and three fall
* short (Fork by 10 points, Cedar by 3, Bluff by 1).
gen target = .
replace target = 35 in 1
replace target = 45 in 2
replace target = 40 in 3
replace target = 55 in 4
replace target = 50 in 5
gen noise = rnormal(0, 12)
summarize noise, meanonly
replace noise = noise - r(mean)   // center so gaps straddle zero
gen observed = round(target + noise)
replace observed = 0   if observed < 0
replace observed = 100 if observed > 100
drop noise
di "SIMULATED  obs = " _N
list site target observed, clean noobs

*--- 3. Figure: observed vs target rural share by site (as printed) ----------*
graph bar (asis) target observed, ///
    over(site, label(labsize(small))) ///
    bar(1, color(gs10)) bar(2, color(navy)) ///
    blabel(bar, format(%3.0f)) ///
    ytitle("Percent of enrollees who are rural") ///
    yscale(range(0 70)) ///
    legend(order(1 "Target" 2 "Observed")) ///
    title("Rural enrollment share by site (simulated)", ///
        size(medium)) ///
    note("Simulated data, seed 20260704.", ///
        size(small)) ///
    graphregion(margin(l=2 r=6)) ysize(4) xsize(7.2)
graph export "$figures/ch01_reach.png", ///
    replace width(2400)
di "FIGURE_SAVED"

*--- 4. One real number: the QCEW recipe (internet, no API key) --------------*
* Ownership code 5 is private, industry code 10 is all industries, so the
* keep line leaves one row for Travis County (FIPS 48453), 2023 Q1.
local url "https://data.bls.gov/cew/data/api"
import delimited "`url'/2023/1/area/48453.csv", ///
    clear varnames(1) stringcols(1 3)
keep if own_code == 5 & industry_code == "10"
list area_fips avg_wkly_wage, clean noobs abbreviate(13)
assert _N == 1

di "DONE"
