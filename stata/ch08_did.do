*==============================================================================*
* ch08_did.do  --  Chapter 8: from differences to defensible claims
* The parts follow the order in which the chapter prints them:
* (a) Cut-score flip demo. (b) Median-split margin note.
* (c) SIMULATED staggered adoption: 60 units, 12 periods, cohorts at t=5,9
*     plus a never-treated group; dynamic effect growing 2 -> 9 (t=5 cohort).
*     Naive TWFE (reghdfe) vs Callaway-Sant'Anna (csdid) against a KNOWN truth.
* (d) Event-study figure from csdid (pre-trend read).
* (e) Every peerpick call the chapter prints or quotes, in a
*     scratch folder in Stata's temporary directory.
* (f) ROI Monte Carlo -> tornado horizontal-bar chart.
* (g) The same ROI Monte Carlo as one roisim call.
* Parts (a), (c), (d), and (f) are SIMULATED with seed 20260704 and labeled
* simulated in the text. Parts (b) and (e) use real data (nlsw88, auto,
* grunfeld, and peerpick's Texas county file); part (g) simulates with
* roisim's own seed() option.
* Runs on Stata 16 or newer. Part (c) also checks the official commands the
* chapter's notes cite, on the releases that have them: xtdidregress needs
* Stata 17, estat bdecomp and xthdidregress need Stata 18, and xtreg, fe
* absorb() needs Stata 19.
* Packages assumed preinstalled (01_install.do): reghdfe, ftools, peerpick,
* roisim, and csdid 2.0 or later. csdid 2.0 (2.0.3 on SSC,
* November 2026) moved five defaults; the options below pin the comparison group (never
* treated), the base period (varying), and analytical pointwise standard
* errors, so the printed numbers do not depend on those defaults.
*==============================================================================*
* Paths: in the full book project, code/00_control.do sets these globals.
* They are defined here (only if missing) so this file also runs standalone.
if "$root"    == "" global root    "`c(pwd)'"
if "$raw"     == "" global raw     "$root/raw"
if "$clean"   == "" global clean   "$root/clean"
if "$figures" == "" global figures "$root/figures"
capture mkdir "$raw"
capture mkdir "$clean"
capture mkdir "$figures"
* Globals keep their values for the whole Stata session, so show the
* folders in use: if one points at an older copy of the project, reset it.
display as text "ch08_did.do: folders in use: root=$root raw=$raw clean=$clean figures=$figures"

version 16
clear all
set more off

* The freeze checks (assert) stop the file when a result differs from the
* number the chapter prints. Those numbers hold only for the seeds and
* inputs as written, so set freeze to 0 before you change a seed
* (exercise 2) or the gain's standard deviation (exercise 5). If you run
* one part of the file without this line, the checks still run.
local freeze 1

*==============================================================================*
* (a) Cut-score flip demo: two parallel forms, reliability .85, cut at p60.
*     Printed in ch08 "Analyzing the score and reporting the label".
*==============================================================================*
clear
set seed 20260704
set obs 5000
gen true  = rnormal(0, 1)
gen formA = true + rnormal(0, sqrt(1/.85 - 1))
gen formB = true + rnormal(0, sqrt(1/.85 - 1))
corr formA formB
_pctile formA, p(60)
scalar cut = r(r1)
gen byte profA = formA >= cut
gen byte profB = formB >= cut
count if profA != profB
* freeze: the chapter prints 876 of 5,000
if "`freeze'" != "0" {
    assert r(N) == 876
}
gen dist = abs(formA - cut)
gen byte flip = profA != profB
summarize flip if dist < .5
summarize flip if dist >= 1.5
di "CUTSCORE_FLIP_OK"

*==============================================================================*
* (b) Margin note in the cut-score section: a median split of hourly wages
*     on nlsw88, R-squared on schooling (raw wage, split, log wage).
*==============================================================================*
sysuse nlsw88, clear
quietly regress wage grade
local r2_raw = e(r2)
quietly summarize wage, detail
gen byte above = wage > r(p50)
quietly regress above grade
local r2_split = e(r2)
gen lnwage = ln(wage)
quietly regress lnwage grade
local r2_log = e(r2)
di "R2 raw = " %5.3f `r2_raw' "  split = " %5.3f `r2_split' ///
   "  log = " %5.3f `r2_log' "  split cost vs log = " %4.1f 100*(1 - `r2_split'/`r2_log') "%"
* freeze: the margin note prints 0.106, 0.158, and 8.7 percent
if "`freeze'" != "0" {
    assert abs(`r2_raw' - 0.106) < 0.0005 & abs(`r2_split' - 0.158) < 0.0005
    assert abs(100*(1 - `r2_split'/`r2_log') - 8.7) < 0.05
}
di "MEDIANSPLIT_OK"

*--- (c) Simulate a staggered rollout with a KNOWN truth ----------------------*
* 60 units, 12 periods. Cohort 1 (units 1-20) adopts at t=5; cohort 2
* (units 21-40) adopts at t=9; units 41-60 are never treated (cohort 0).
* The treatment effect is dynamic: 2 in the first exposed period, +1 each
* period after (exposure 0 -> effect 2; the t=5 cohort reaches exposure 7 ->
* effect 9 by the final period, while the late t=9 cohort tops out at 5).
clear
set seed 20260704
set obs 60
gen unit   = _n
gen cohort = cond(unit<=20, 5, cond(unit<=40, 9, 0))
gen unit_fe = rnormal(0, 2)

expand 12
bysort unit: gen period = _n
* One time effect per period, drawn in a fixed sort order, so the panel is
* the same whatever ran before this file.
sort period unit
by period: gen double time_fe = rnormal(0, 1) if _n == 1
by period: replace time_fe = time_fe[1]
sort unit period

gen exposure = cond(cohort==0, ., period - cohort)
gen treated  = cohort>0 & period>=cohort
gen effect   = cond(treated, 2 + exposure, 0)
gen y = 5 + unit_fe + time_fe + effect + rnormal(0, 1)

* The truth, by construction: mean effect over all treated unit-periods.
quietly summarize effect if treated
scalar true_att = r(mean)
di "---TRUE ATT (BY CONSTRUCTION)---"
di "true ATT = " %5.3f true_att

save "$clean/ch08_panel.dta", replace

*--- (c) Naive two-way fixed-effects: one dummy, one number (biased) ----------*
di "---NAIVE TWFE (reghdfe)---"
reghdfe y treated, absorb(unit period) vce(cluster unit)
scalar twfe_b  = _b[treated]
scalar twfe_se = _se[treated]

*--- (c) Callaway-Sant'Anna: clean comparison group, then aggregate -----------*
di "---CSDID SIMPLE AGGREGATION---"
csdid y, ivar(unit) time(period) gvar(cohort) method(dr) ///
    nevertreated base_period(varying) analytical pointwise
estat simple
matrix T = r(table)
scalar cs_b  = T[1,1]
scalar cs_se = T[2,1]
* freeze: the chapter prints 3.40 (0.24) and 4.62 (0.28)
if "`freeze'" != "0" {
    assert abs(twfe_b - 3.40) < 0.005 & abs(twfe_se - 0.24) < 0.005
    assert abs(cs_b - 4.62) < 0.005 & abs(cs_se - 0.28) < 0.005
}

di "---THREE NUMBERS SIDE BY SIDE---"
di "true ATT  = " %5.3f true_att
di "TWFE      = " %5.3f twfe_b  "  (se " %4.3f twfe_se ")"
di "csdid     = " %5.3f cs_b    "  (se " %4.3f cs_se ")"

*--- (c) The same numbers from official Stata ---------------------------------*
* The chapter's notes say official commands reproduce both estimates: xtreg
* with period dummies, or with absorb(period) since Stata 19, gives the naive
* 3.40; in Stata 18 and later, estat bdecomp splits it into its 2x2
* comparisons, and xthdidregress with estat aggregation gives the clean 4.62.
* Releases without those commands skip them.
xtset unit period
xtreg y treated i.period, fe vce(cluster unit)
assert reldif(_b[treated], twfe_b) < 1e-6 & reldif(_se[treated], twfe_se) < 1e-6
if c(stata_version) >= 19 {
    xtreg y treated, fe absorb(period) vce(cluster unit)
    assert reldif(_b[treated], twfe_b) < 1e-6
    assert reldif(_se[treated], twfe_se) < 1e-6
}
if c(stata_version) >= 18 {
    xtdidregress (y) (treated), group(unit) time(period)
    estat bdecomp
    matrix BD = r(atet_comp_b)
    matrix BW = r(atet_comp_w)
    * the weights follow from the design: 2/3, 1/6, and 1/6
    assert abs(BW[1,1] - 2/3) < 1e-4 & abs(BW[1,2] - 1/6) < 1e-4
    assert abs(BW[1,3] - 1/6) < 1e-4
    * the components add up to the naive estimate
    matrix S = BW*BD'
    assert reldif(S[1,1], twfe_b) < 1e-6
    * freeze: the chapter prints 4.29, 3.52, and -0.24
    if "`freeze'" != "0" {
        assert abs(BD[1,1] - 4.29) < 0.005 & abs(BD[1,2] - 3.52) < 0.005
        assert abs(BD[1,3] + 0.24) < 0.005
    }
    xthdidregress aipw (y) (treated), group(unit)
    estat aggregation
    matrix A = r(table)
    * freeze: the same 4.62 (0.28) as csdid on this panel
    if "`freeze'" != "0" {
        assert abs(A[1,1] - cs_b) < 0.0005 & abs(A[2,1] - cs_se) < 0.0005
    }
    estat aggregation, dynamic graph
    matrix D = r(table)
    * freeze: exposure 0 and 7 match the event-study figure (1.8 and 8.6)
    if "`freeze'" != "0" {
        assert abs(D[1,8] - 1.81) < 0.005 & abs(D[1,15] - 8.60) < 0.005
    }
    drop _did_cohort
}

*--- (d) Event study: aggregate by time since treatment, plot -----------------*
di "---CSDID EVENT AGGREGATION---"
csdid y, ivar(unit) time(period) gvar(cohort) method(dr) ///
    nevertreated base_period(varying) analytical pointwise
estat event
* csdid 2.0's csdid_plot draws a quick look and takes no styling options;
* csdid_plot, saving() exports the numbers behind it, which we draw with twoway.
csdid_plot
csdid_plot, saving("$clean/ch08_event_plot") replace
preserve
use "$clean/ch08_event_plot", clear
assert _N == 15
twoway (rbar ci_low ci_high x if series=="Pre",  barwidth(0.7)            ///
            fcolor(eltblue%60) lwidth(none))                              ///
       (rbar ci_low ci_high x if series=="Post", barwidth(0.7)            ///
            fcolor(cranberry%35) lwidth(none))                            ///
       (scatter estimate x if series=="Pre",  msymbol(O) mcolor(ebblue))  ///
       (scatter estimate x if series=="Post", msymbol(O) mcolor(cranberry)), ///
    yline(0, lcolor(black) lpattern(dash))                               ///
    xline(-0.5, lcolor(gs8) lpattern(shortdash))                         ///
    title("Event study: effect by time since treatment",                 ///
        size(medium))                                                    ///
    ytitle("Estimated effect (outcome units)", size(small))              ///
    xtitle("Periods since treatment", size(small))                       ///
    note("Simulated: 60 units, 12 periods, cohorts at t=5 and t=9,"     ///
        "never-treated controls; true effect grows 2 to 9.",            ///
        size(small))                                                    ///
    legend(order(3 "Pre-treatment (should be flat near 0)"               ///
        4 "Post-treatment (the estimated effect)")                       ///
        rows(2) size(small) position(3)                                  ///
        region(lstyle(none)))                                            ///
    graphregion(margin(l=2 r=6)) ysize(4.2) xsize(7.0)
graph export "$figures/ch08_event.png", replace width(2400)
restore
di "FIGURE_EVENT_SAVED"

*==============================================================================*
* (e) Comparison pools and policy twins: every peerpick call that Chapter 8
*     prints or quotes, in the order of the text, with freeze checks on the
*     numbers the text reports. 01_install.do installs peerpick and roisim
*     (part (g)). Real data.
*     This part works in a scratch folder, ch08_peerpick, in Stata's
*     temporary directory (type -display c(tmpdir)- to see where that is).
*     net get copies peerpick's example files there (tx_counties.dta, two
*     more datasets, an example do-file, nine test do-files with a runner,
*     and an HTML simulator), and the ledger() call writes ledger/twins.csv
*     there, so none of them is written to code/. The part returns to the
*     starting folder at the end.
*     The chapter's numbers come from peerpick 0.3.1 (26 December 2026) and
*     its example file, and roisim 0.1.3. You may have a newer release of
*     either. The first check stops the file only if a copy is older. The
*     checks after it stop the file if one of the chapter's numbers changes.
*==============================================================================*
local home "`c(pwd)'"
local tmp "`c(tmpdir)'"
if inlist(substr("`tmp'", -1, 1), "/", "\") local tmp = substr("`tmp'", 1, strlen("`tmp'") - 1)
capture mkdir "`tmp'/ch08_peerpick"
cd "`tmp'/ch08_peerpick"

* freeze: the releases the chapter's numbers come from, or newer ones
if "`freeze'" != "0" {
    foreach pv in "peerpick 0.3.1" "roisim 0.1.3" {
        gettoken pkg ver : pv
        local ver = strtrim("`ver'")
        quietly findfile `pkg'.ado
        mata: st_local("line1", cat(st_global("r(fn)"))[1])
        local have 0
        local want 0
        if regexm(`"`line1'"', "version ([0-9]+)\.([0-9]+)\.([0-9]+)") {
            local have = 10000*real(regexs(1)) + 100*real(regexs(2)) ///
                + real(regexs(3))
        }
        if regexm("`ver'", "([0-9]+)\.([0-9]+)\.([0-9]+)") {
            local want = 10000*real(regexs(1)) + 100*real(regexs(2)) ///
                + real(regexs(3))
        }
        assert `want' > 0 & `have' >= `want'
        if `have' > `want' {
            display as text "Note: the chapter used `pkg' `ver', and your copy is newer."
            display as text "If a check below stops this file, the newer release changed a result."
        }
    }
}

local gh "https://raw.githubusercontent.com/ericabooth"
* the example data that ssc install peerpick, all copies; if SSC does not list
* peerpick yet, they come from the authors' repository
capture net get peerpick, from("http://fmwww.bc.edu/repec/bocode/p/") replace
if _rc net get peerpick, from("`gh'/peerpick-stata-public/main/") replace

* Webb County among ten metro peers (Mahalanobis distance)
use tx_counties, clear
* freeze: the example file as of 9 November 2026 (unchanged in 0.3.1): all
* 254 Texas counties; Webb's percent Hispanic is 95; the four metro counties
* nearest it on that factor are the border counties Cameron, El Paso,
* Hidalgo, and Maverick
if "`freeze'" != "0" {
    assert _N == 254
    datasignature
    assert "`r(datasignature)'" == "254:16(82528):4294832764:2009678257"
    quietly summarize hisp if fips5 == "48479"
    assert abs(r(mean) - 95) < 0.5
    preserve
    keep if metro == 1 & fips5 != "48479"
    gsort -hisp
    forvalues i = 1/4 {
        assert inlist(fips5[`i'], "48061", "48141", "48215", "48323")
    }
    assert border == 1 in 1/4
    assert hisp[5] < hisp[4] - 10
    * Webb lies above every metro candidate on percent Hispanic
    assert hisp[1] < 95.1
    restore
}
peerpick pov lpop hisp medage, id(fips5) focal(48479) ///
    name(county_name) strata(metro) k(10) outcome(unins)
* freeze: Webb 36.2, peers average 29.4, gap 6.8 (2.6 to 11.0), percent
* Hispanic -1.02; S and the standardized differences use the 253 counties
* with an uninsured rate; the units line: Loving set aside for a missing
* uninsured rate, 167 outside the metro pool, 75 not picked, 10 peers; the
* check lines: Webb outside the candidates' range on percent Hispanic, and
* two counties outside the metro pool are multivariate outliers
if "`freeze'" != "0" {
    matrix B = r(balance)
    assert r(k) == 10 & abs(r(focal_y) - 36.2) < 0.05
    assert abs(r(peer_y) - 29.4) < 0.05 & abs(r(gap) - 6.8) < 0.05
    assert abs(r(lb) - 2.6) < 0.05 & abs(r(ub) - 11.0) < 0.05
    assert abs(B[rownumb(B, "hisp"), colnumb(B, "stddiff")] + 1.02) < 0.005
    assert "`r(covariance)'" == "sample" & r(N) == 253 & r(N_scope) == 254
    assert r(pruned_missing) == 1 & r(N_stratum) == 167
    assert r(N_notpicked) == 75 & r(n_outliers) == 2
    assert "`r(checks)'" == "outliers range"
    assert strpos("`r(checks_text)'", "hisp") > 0
    quietly count if pp_status == 5
    assert r(N) == 1
    quietly count if pp_status == 5 & strpos(county_name, "Loving") == 1
    assert r(N) == 1
}
* the peers one at a time: only the four border counties would pick Webb
peerpick peers, mutual
* freeze: the border peers' rates run from 29.0 to 38.8 percent, the other
* six from 21.9 to 28.0
if "`freeze'" != "0" {
    quietly count if pp_peer == 1 & border == 1
    assert r(N) == 4
    quietly summarize unins if pp_peer == 1 & border == 1
    assert abs(r(min) - 29.0) < 0.05 & abs(r(max) - 38.8) < 0.05
    quietly summarize unins if pp_peer == 1 & border == 0
    assert r(N) == 6
    assert abs(r(min) - 21.9) < 0.05 & abs(r(max) - 28.0) < 0.05
}
* the other methods side by side, and how well each method's peers predict
* the rates of the other metro counties
peerpick compare, group(border)
peerpick validate, outcome(unins) k(10) group(border)

* the same comparison under other settings
peerpick spec, k(5 10 15) distance(all) dropone
* freeze: thirty specifications, gap from 0.3 to 16.7, and the 16.7 only in
* the one specification that drops percent Hispanic
if "`freeze'" != "0" {
    assert r(n_spec) == 30
    assert abs(r(gap_min) - 0.3) < 0.05 & abs(r(gap_max) - 16.7) < 0.05
    matrix S = r(specs)
    local g = colnumb(S, "gap")
    local d = colnumb(S, "dropped")
    local nmax 0
    forvalues i = 1/`=rowsof(S)' {
        if S[`i', `g'] > 16.65 {
            assert S[`i', `d'] == 1
            local ++nmax
        }
    }
    assert `nmax' == 1
}
peerpick placebo
* freeze: 4.3 percent of the 253 placebo gaps (Webb included) are at least as large
if "`freeze'" != "0" {
    assert r(n_placebo) == 253
    assert abs(100*r(share_ge) - 4.3) < 0.05
}
peerpick stability
* freeze: dropping percent Hispanic leaves an overlap of 0.18 (three of the
* ten peers remain) and moves the gap to 13.0; dropping any other factor
* leaves most of the list in place
if "`freeze'" != "0" {
    matrix F = r(dropfactor)
    local j = colnumb(F, "jaccard")
    assert abs(F[rownumb(F, "hisp"), `j'] - 0.18) < 0.005
    assert F[rownumb(F, "hisp"), colnumb(F, "shared")] == 3
    assert abs(F[rownumb(F, "hisp"), colnumb(F, "gap")] - 13.0) < 0.05
    foreach f in pov lpop medage {
        assert F[rownumb(F, "`f'"), `j'] > .5
    }
}

* the pruning rules: report by default, drop on request, with a ledger file
use tx_counties, clear
peerpick pov lpop hisp medage, id(fips5) focal(48479) ///
    name(county_name) strata(metro) k(10) outcome(unins) ///
    prune(size(pop 10000) outliers) ledger(webb_peers.csv, replace)
* freeze: each rule's count is on the units line and in r(status), and the
* ledger has one row per county
if "`freeze'" != "0" {
    matrix St = r(status)
    assert St[rownumb(St, "outlier"), 1] == r(pruned_outlier)
    assert St[rownumb(St, "size"), 1] == r(pruned_size)
    local nscope = r(N_scope)
    preserve
    import delimited using webb_peers.csv, clear varnames(1)
    assert _N == `nscope'
    confirm variable pp_status pp_reason pp_date
    restore
}

* the pool: all counties instead of metro counties
use tx_counties, clear
peerpick pov lpop hisp medage, id(fips5) focal(48479) ///
    name(county_name) k(10) outcome(unins)
* freeze: the gap falls to 3.5
if "`freeze'" != "0" {
    assert abs(r(gap) - 3.5) < 0.05
}

* the method: a dashboard's typology cell (same rural-urban code and border
* status)
use tx_counties, clear
peerpick, id(fips5) focal(48479) method(typology) ///
    strata(rucc border) outcome(unins)
* freeze: four counties, gap 1.0 with an interval that spans zero
if "`freeze'" != "0" {
    assert r(k) == 4 & abs(r(gap) - 1.0) < 0.05
    assert r(lb) < 0 & r(ub) > 0
}

* policy twins on the auto data
sysuse auto, clear
peerpick mpg price weight, id(make) focal("Volvo 260") k(3)
* the colon runs an extended macro function: take word 1
local nearest : word 1 of `r(peers)'
display "nearest twin: `nearest'"
* freeze: Peugeot 604 (0.57), Linc. Versailles (0.90), Audi 5000 (1.01),
* nearest first in r(peers); the Volvo is itself a multivariate outlier
if "`freeze'" != "0" {
    assert `"`nearest'"' == "Peugeot 604"
    local t2 : word 2 of `r(peers)'
    local t3 : word 3 of `r(peers)'
    assert `"`t2'"' == "Linc. Versailles" & `"`t3'"' == "Audi 5000"
    assert strpos("`r(checks)'", "focal_outlier") > 0
    quietly summarize pp_dist if pp_rank == 1
    assert abs(r(mean) - 0.57) < 0.005
    quietly summarize pp_dist if pp_rank == 2
    assert abs(r(mean) - 0.90) < 0.005
    quietly summarize pp_dist if pp_rank == 3
    assert abs(r(mean) - 1.01) < 0.005
}

* the margin note: a collinear covariate is left out of the distance after
* a printed note, and the ranking and distances do not change
sysuse auto, clear
generate price2 = 2*price
peerpick mpg price price2 weight, id(make) focal("Volvo 260") k(3)
if "`freeze'" != "0" {
    local t1 : word 1 of `r(peers)'
    local t3 : word 3 of `r(peers)'
    assert `"`t1'"' == "Peugeot 604" & `"`t3'"' == "Audi 5000"
    assert strpos("`r(checks)'", "collinear") > 0
    quietly summarize pp_dist if pp_rank == 1
    assert abs(r(mean) - 0.57) < 0.005
    quietly summarize pp_dist if pp_rank == 3
    assert abs(r(mean) - 1.01) < 0.005
}

* the ledger file: peerpick checks the path first, so without a ledger
* folder ledger(ledger/twins.csv) stops with error 603 before any work; with
* one (capture mkdir ledger), it writes one row for every car
capture erase "ledger/twins.csv"
capture rmdir "ledger"
sysuse auto, clear
capture noisily peerpick mpg price weight, id(make) ///
    focal("Volvo 260") k(3) ledger(ledger/twins.csv)
local rc = _rc
if "`freeze'" != "0" {
    assert `rc' == 603
    capture confirm variable pp_peer
    assert _rc != 0
}
capture mkdir ledger
peerpick mpg price weight, id(make) focal("Volvo 260") k(3) ///
    ledger(ledger/twins.csv)
import delimited using ledger/twins.csv, clear varnames(1)
list make pp_status_text pp_rank pp_dist if pp_rank < ., noobs
* freeze: 74 rows (the Volvo, three twins, and 70 cars not picked), with
* the covariates, the method, and the full date beside them
if "`freeze'" != "0" {
    assert _N == 74
    confirm variable pp_status pp_status_text pp_reason pp_rank pp_dist ///
        pp_factors pp_method pp_date
    assert pp_status_text == "focal" if make == "Volvo 260"
    assert make == "Peugeot 604" if pp_rank == 1
    assert make == "Linc. Versailles" if pp_rank == 2
    assert make == "Audi 5000" if pp_rank == 3
    quietly count if pp_status_text == "candidate, not picked"
    assert r(N) == 70
    assert pp_method == "knn" & pp_factors == "mpg price weight"
    assert strtrim(pp_date) == strtrim("`c(current_date)'")
}

* strata() and caliper(): the units line counts the candidates each rule
* removed; stability re-picks the list with one covariate removed at a time
sysuse auto, clear
peerpick mpg price weight, id(make) focal("Volvo 260") k(3) ///
    strata(foreign) caliper(1)
if "`freeze'" != "0" {
    assert r(N_stratum) == 52 & r(pruned_distance) == 20
    assert strpos("`r(prune_text)'", "beyond the caliper") > 0
}
peerpick stability
if "`freeze'" != "0" {
    confirm matrix r(dropfactor)
}

* twins with the outcome's pre-policy path: firm 1 of the Grunfeld data
webuse grunfeld, clear
peerpick mvalue kstock, id(company) focal(1) method(trajectory) ///
    time(year) outcome(invest) pre(1935 1944) k(3)
* freeze: firms 2, 3, and 4; market value -2.2; every pre-period
* investment year below -1.2
if "`freeze'" != "0" {
    assert "`r(peers)'" == "2 3 4"
    matrix B = r(balance)
    local c = colnumb(B, "stddiff")
    assert abs(B[rownumb(B, "mvalue"), `c'] + 2.2) < 0.05
    local ninv 0
    forvalues i = 1/`=rowsof(B)' {
        local rn : word `i' of `: rownames B'
        if strpos("`rn'", "invest") {
            assert B[`i', `c'] < -1.2
            local ++ninv
        }
    }
    assert `ninv' == 10
}

* back to the folder the file started in
cd "`home'"

*--- (f) ROI Monte Carlo -----------------------------------------------------*
* Price the training program: annual per-participant earnings gain, per-seat
* cost, a persistence horizon of 3-5 years, and a discount rate 2-7%. Draw
* each input 10,000 times and summarize the resulting ROI distribution.
clear
set seed 20260704
local reps 10000
set obs `reps'
gen roi = .
forvalues i = 1/`reps' {
    local gain  = rnormal(3000, 900)    // annual $ gain
    local cost  = rnormal(4200, 400)    // $ per seat
    local years = 3 + int(3*runiform()) // 3-5 yr persistence
    local disc  = 0.02 + 0.05*runiform()
    local pv = 0
    forvalues t = 1/`years' {
        local pv = `pv' + `gain'/(1+`disc')^`t'
    }
    quietly replace roi = (`pv'-`cost')/`cost' in `i'
}
di "---ROI DISTRIBUTION---"
summarize roi, detail
* freeze: the chapter prints median 1.47, p10 0.40, p90 2.86
if "`freeze'" != "0" {
    assert abs(r(p50) - 1.47) < 0.005 & abs(r(p10) - 0.40) < 0.005
    assert abs(r(p90) - 2.86) < 0.005
}

*--- (f) Tornado: one-at-a-time sensitivity, low/high swing per input ---------*
* Center each input; move ONE input to its low/high plausible bound with the
* others held at center; record the ROI swing (high ROI - low ROI).
* Centers: gain 3000, cost 4200, years 4, disc 0.045.
clear
capture program drop roi_at
program define roi_at, rclass
    args gain cost years disc
    local pv = 0
    local yr = round(`years')
    forvalues t = 1/`yr' {
        local pv = `pv' + `gain'/(1+`disc')^`t'
    }
    return scalar roi = (`pv' - `cost')/`cost'
end

* plausible low/high bounds per input (roughly the 10th/90th pct of each draw)
* gain:  1850 .. 4150   cost: 3690 .. 4710   years: 3 .. 5   disc: .025 .. .065
roi_at 1850 4200 4 0.045
scalar gain_lo = r(roi)
roi_at 4150 4200 4 0.045
scalar gain_hi = r(roi)
roi_at 3000 3690 4 0.045
scalar cost_hi = r(roi)
roi_at 3000 4710 4 0.045
scalar cost_lo = r(roi)
roi_at 3000 4200 3 0.045
scalar yr_lo = r(roi)
roi_at 3000 4200 5 0.045
scalar yr_hi = r(roi)
roi_at 3000 4200 4 0.025
scalar disc_hi = r(roi)
roi_at 3000 4200 4 0.065
scalar disc_lo = r(roi)

clear
set obs 4
gen str18 input = ""
gen swing = .
replace input = "Earnings gain"       in 1
replace swing = abs(gain_hi - gain_lo) in 1
replace input = "Persistence (yrs)"    in 2
replace swing = abs(yr_hi - yr_lo)     in 2
replace input = "Per-seat cost"        in 3
replace swing = abs(cost_hi - cost_lo) in 3
replace input = "Discount rate"        in 4
replace swing = abs(disc_hi - disc_lo) in 4
gsort -swing
di "---TORNADO SWINGS (ROI range per input)---"
list input swing, noobs
* the chapter's two graph commands start from this file
save "$clean/ch08_tornado_swings", replace

use "$clean/ch08_tornado_swings", clear
* the plain chart as printed in the chapter (not exported)
graph hbar (asis) swing, over(input, sort(1) descending) ///
    title("Tornado: what moves the ROI")
* the version in the book, with the bar color, value labels, axis title,
* note, and sizing, exported as the chapter's figure
graph hbar (asis) swing, over(input, sort(1) descending               ///
        label(labsize(small)))                                        ///
    bar(1, color(navy)) blabel(bar, format(%4.2f))                    ///
    ytitle("Swing in ROI (low bound to high bound)", size(small))     ///
    title("Tornado: what moves the ROI", size(medium))               ///
    note("Hypothetical inputs: each input alone swept low to high, others at" ///
        "center. Longer bar = input the debate should focus on.",   ///
        size(small) linegap(1.5))                                    ///
    graphregion(margin(l=2 r=6)) ysize(3.6) xsize(7.2)
graph export "$figures/ch08_tornado.png", replace width(2400)
di "FIGURE_TORNADO_SAVED"


*==============================================================================*
* (g) roisim: the ROI Monte Carlo of part (f) as one command. The version
*     check at the start of part (e) covers roisim too.
*==============================================================================*
roisim, effect(3000) se(900)      ///
    costlow(3800) costhigh(4600)  ///
    discountrange(0.02 0.07)      ///
    horizonrange(3 5)             ///
    reps(10000) seed(20260706)
display "median ROI = " r(p50)
display "Pr(ROI>0)  = " r(prpos)
* freeze: median 1.48, break-even probability 0.97; the tornado sweep ranks
* effect first, then horizon, with cost and discount far behind
if "`freeze'" != "0" {
    assert abs(r(p50) - 1.48) < 0.005 & abs(r(prpos) - 0.97) < 0.005
    matrix T = r(tornado)
    assert "`: rownames T'" == "effect horizon cost discount"
    local s = colnumb(T, "swing")
    assert T[1, `s'] > T[2, `s'] & T[2, `s'] > T[3, `s']
    assert T[3, `s'] > T[4, `s']
    assert T[3, `s'] < .5*T[2, `s'] & T[4, `s'] < .5*T[2, `s']
}

* exercise 6: the same options without reps(), which defaults to 10,000
roisim, effect(3000) se(900) costlow(3800) costhigh(4600) ///
    discountrange(0.02 0.07) horizonrange(3 5) seed(20260706)
* freeze: r(p50) near the hand-coded median of 1.47
if "`freeze'" != "0" {
    assert abs(r(p50) - 1.47) < 0.02 & r(reps) == 10000
}

di "PEERS_ROISIM_OK"
di "DONE"
