*==============================================================================*
* app_driftcheck.do  --  Appendix: checking LLM answers against a frozen
* reference.  Builds the appendix's three figures from simulated data.
* (a) flip map: 20 checked records, 10 replicate runs of one LLM version and
*     10 runs of a later version; tiles mark answers that differ from the
*     reference
* (b) reference size: the largest change rate that a rerun with no changed
*     answers cannot rule out, by the number of reference records
* (c) tolerance band: the rule driftcheck values uses for numbers
* Runs on its own (figures go to the current folder) or from 00_control.do
* (figures go to $figures).  Needs no packages.
*==============================================================================*
version 16
clear all
set more off
if `"$figures"' == "" global figures "."
capture set scheme stcolor      // Stata 18 and newer; older releases keep their default

*--- (a) Flip map ---------------------------------------------------------------*
* Each record has a reference code.  In runs 1-10 (version A) any answer
* differs from the reference with probability 0.04, the LLM's run-to-run
* variation.  In runs 11-20 (version B) the same variation applies, and in
* addition records whose reference code is "other" move to "none" with
* probability 0.8: drift concentrated in one category.
clear
set seed 20261220
set obs 20
generate byte record = _n
generate byte code = 1 + mod(_n - 1, 5)
label define code 1 "transport" 2 "childcare" 3 "schedule" 4 "none" 5 "other"
label values code code
expand 20
bysort record: generate byte run = _n
generate byte differs = runiform() < 0.04
replace differs = 1 if run > 10 & code == 5 & runiform() < 0.8

* agreement with the reference in each run, printed above its column
bysort run: egen double agree = mean(1 - differs)
preserve
keep run agree
duplicates drop
local labs ""
forvalues r = 1/20 {
    summarize agree if run == `r', meanonly
    local a = strtrim(string(100*r(mean), "%3.0f"))
    local labs `labs' `r' "`a'"
}
restore

* record labels: number and reference code, records sorted by code
sort code record
egen byte row = group(code record)
local ylabs ""
forvalues i = 1/20 {
    quietly levelsof record if row == `i', local(rec)
    quietly levelsof code if row == `i', local(cd)
    local cl : label code `cd'
    local ylabs `ylabs' `i' "`rec' `cl'"
}
twoway (scatter row run if !differs, msymbol(square) msize(medlarge) ///
            mcolor(gs14) mlcolor(gs14) xaxis(1 2)) ///
       (scatter row run if differs, msymbol(square) msize(medlarge) ///
            mcolor(navy) mlcolor(navy)), ///
    xline(10.5, lpattern(dash) lcolor(maroon)) ///
    xlabel(1(1)20, labsize(small)) ///
    xlabel(`labs', axis(2) labsize(small) noticks) ///
    xtitle("Run", size(medsmall)) ///
    xtitle("Percent of records that agree with the reference", axis(2) size(medsmall)) ///
    ylabel(`ylabs', angle(0) labsize(small) noticks nogrid) ///
    yscale(reverse) ytitle("") ///
    text(21.4 5.5 "Version A: 10 replicate runs", size(medsmall)) ///
    text(21.4 15.5 "Version B", size(medsmall)) ///
    yscale(range(0.5 21.8)) ///
    legend(order(2 "Answer differs from the reference" 1 "Same answer") ///
        rows(1) size(medsmall) position(6)) ///
    xsize(7.2) ysize(4.4) graphregion(margin(l=1 r=3 t=1 b=1))
graph export "$figures/app_driftcheck_flipmap.png", replace width(2400)

*--- (b) Reference size ---------------------------------------------------------*
* If every one of n records agrees, change rates up to 1 - 0.05^(1/n) cannot
* be ruled out (one-sided 95% exact bound).
clear
set obs 191
generate n = _n + 9
generate double bound = 100 * (1 - 0.05^(1/n))
generate str6 lab = string(bound, "%3.1f") + "%" if inlist(n, 20, 30, 50, 100)
twoway (line bound n, lcolor(navy) lwidth(medthick)) ///
       (scatter bound n if lab != "", mcolor(navy) msize(medium) ///
            mlabel(lab) mlabposition(1) mlabsize(medium) mlabcolor(black)), ///
    xlabel(10 20 30 50 100 150 200, labsize(medium)) ///
    ylabel(0(5)30, angle(0) labsize(medium) format(%2.0f)) ///
    xtitle("Records in the reference", size(medium)) ///
    ytitle("Change rate not ruled out (%)", size(medium)) ///
    legend(off) xsize(4.6) ysize(3.4) graphregion(margin(l=1 r=5 t=2 b=1))
graph export "$figures/app_driftcheck_refsize.png", replace width(2400)

*--- (c) Tolerance band ---------------------------------------------------------*
* driftcheck values passes a value when |now - ref| <= tol * max(1, |ref|).
* With tol = 0.01 the band is 0.01 wide for reference values under 1 and 1%
* of the value above 1.  Sixty simulated values: most reruns differ by a
* fraction of the band, four by more.
clear
set seed 20261221
set obs 60
generate double ref = 10^(-2 + 6*runiform())
generate double diff = 0.01 * max(1, ref) * (0.03 + 0.87*runiform())
replace diff = 0.01 * max(1, ref) * (2 + 3*runiform()) in 1/4
generate byte outside = diff > 0.01 * max(1, ref)
generate double r_ = 10^(-2 + 6*(_n - 1)/59)
generate double band = 0.01 * max(1, r_)
generate double floor_ = 1e-4
twoway (rarea floor_ band r_, color(navy%12) lwidth(none)) ///
       (line band r_, lcolor(navy) lwidth(medthick)) ///
       (scatter diff ref if !outside, mcolor(gs8) msize(small) msymbol(circle)) ///
       (scatter diff ref if outside, mcolor(maroon) msize(medium) msymbol(diamond)), ///
    xscale(log) yscale(log range(1e-4 200)) ///
    xlabel(.01 "0.01" 1 "1" 100 "100" 10000 "10,000", labsize(medium)) ///
    ylabel(1e-4 "0.0001" .01 "0.01" 1 "1" 100 "100", angle(0) labsize(medium)) ///
    xtitle("Reference value", size(medium)) ///
    ytitle("|now - reference|", size(medium)) ///
    text(0.035 0.02 "flat: absolute", size(medium) placement(e)) ///
    text(4 120 "rising: relative", size(medium) placement(w)) ///
    legend(order(2 "Tolerance 0.01 x max(1, |reference|)" 3 "Within" 4 "Outside: stops the run") ///
        rows(3) size(medium) position(6)) ///
    xsize(4.6) ysize(3.4) graphregion(margin(l=1 r=5 t=2 b=1))
graph export "$figures/app_driftcheck_tolerance.png", replace width(2400)
