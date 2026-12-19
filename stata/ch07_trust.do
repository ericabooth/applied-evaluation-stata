*==============================================================================*
* ch07_trust.do  --  Chapter 7: making numbers trustworthy
* The parts follow the chapter's order:
* (a) reliability of a simulated 6-item engagement scale
* (b) design weights: NHANES II high blood pressure, weighted vs unweighted
* (c) empirical-Bayes shrinkage of 50 simulated site rates, by hand and with
*     rateshrink (figure ch07_shrink.png), then reliability versus the Adams
*     statistic, a caseload floor, and P(rate < benchmark) for 99 counties
* (d) power for a two-arm design, read at the budget line (ch07_power.png)
* (e) split-conformal prediction intervals on nlsw88, by hand and with
*     conformalpred (ch07_conformal.png)
* (f) prediction-powered inference: correct a prevalence built on imperfect
*     labels
* (g) variance split: the ICC from -mixed- and Nakagawa R2 from -hlmr2-
* Simulated blocks set their own seeds and are labeled simulated in the text.
* Requires rateshrink, conformalpred, and hlmr2 (see 01_install.do).
*==============================================================================*
* Globals normally come from code/00_control.do; they are defined here only
* if missing, so this file also runs on its own.
if "$root" == "" global root "`c(pwd)'"
if "$clean" == "" global clean "$root/clean"
if "$figures" == "" global figures "$root/figures"
capture mkdir "$clean"
capture mkdir "$figures"
* Globals keep their values for the whole Stata session, so show the
* folders in use: if one points at an older copy of the project, reset it.
display as text "ch07_trust.do: folders in use: root=$root clean=$clean figures=$figures"

version 16
clear all

*--- (a) Reliability: simulate a 6-item scale, one weak item ------------------*
* 400 caregivers, latent engagement, five real items, one dud (item6).
* simulated: 400 caregivers, one weak item (item6)
set seed 20260704
set obs 400
gen latent = rnormal()
forvalues j = 1/5 {
    gen item`j' = round(3 + latent + rnormal(0, 1))
    replace item`j' = 1 if item`j' < 1
    replace item`j' = 5 if item`j' > 5
}
gen item6 = round(3 + 0.15*latent + rnormal(0, 1))
replace item6 = 1 if item6 < 1
replace item6 = 5 if item6 > 5
alpha item1-item6, item
assert abs(r(alpha) - .7576) < .00005
alpha item1-item5
assert abs(r(alpha) - .7939) < .00005

*--- (b) Weights that restore the population: NHANES II -----------------------*
webuse nhanes2f, clear
mean highbp
svyset psuid [pweight=finalwgt], strata(stratid)
svy: mean highbp
assert abs(_b[highbp] - .3687) < .00005
* why: oversampled groups (older adults) have more hypertension
mean age
svy: mean age

*--- (c) Shrinkage: 50 simulated sites, beta-binomial moment estimator --------*
* simulated: 50 sites, caseloads 5-500, rates ~ 0.20
clear
set seed 20260704
set obs 50
gen site  = _n
gen n     = 5 + int(495*runiform()^2)        // caseloads 5-500, most small
gen ptrue = rbeta(8, 32)                     // mean .20, sd .062
gen y     = rbinomial(n, ptrue)
gen praw  = y/n
* Empirical-Bayes (beta-binomial) shrinkage, moment estimator:
quietly summarize praw
scalar pbar = r(mean)
scalar s2   = r(Var)
gen sampv   = pbar*(1 - pbar)/n
quietly summarize sampv
scalar tau2 = max(s2 - r(mean), 1e-6)        // between-site variance
scalar M    = pbar*(1 - pbar)/tau2 - 1       // prior sample size
gen pshrunk = (y + M*pbar)/(n + M)
di "grand mean = " %5.3f pbar " ; prior sample size M = " %5.1f M
assert abs(pbar - .195) < .0005 & abs(M - 32.4) < .05

* the three most-moved sites
gen move    = pshrunk - praw
gen absmove = abs(move)
gsort -absmove
format praw pshrunk move %6.3f
list site n praw pshrunk move in 1/3, noobs
assert site[1] == 26 & n[1] == 7 & y[1] == 0

save "$clean/ch07_sites_shrunk.dta", replace

* figure: raw vs shrunken, sized by caseload, 45-degree line.  First the
* plot as printed in the chapter, then the version exported for the book,
* which adds the titles, legend, note, and marker line widths.
quietly summarize praw
local pmax = ceil(r(max)*20)/20
local pb   = pbar
twoway (function y = x, range(0 `pmax')                   ///
            lcolor(gs10) lpattern(dash))                  ///
       (scatter pshrunk praw [aweight=n],                 ///
            msymbol(Oh) mcolor(navy)),                    ///
    yline(`pb', lcolor(cranberry) lpattern(shortdash))
twoway (function y = x, range(0 `pmax') lcolor(gs10) lpattern(dash)) ///
       (scatter pshrunk praw [aweight=n], msymbol(Oh) mcolor(navy)   ///
           mlwidth(medthick)),                                       ///
    yline(`pb', lcolor(cranberry) lpattern(shortdash))               ///
    xtitle("Raw completion rate (successes / caseload)",             ///
        size(small))                                                 ///
    ytitle("Shrunken (EB) rate", size(small))                        ///
    title("Shrinkage pulls small sites toward the mean",             ///
        size(medium))                                                ///
    legend(order(2 "Site (marker area = caseload)"                   ///
        1 "No shrinkage (y = x)") rows(1) size(small)                ///
        position(6) region(lstyle(none)))                            ///
    note("Simulated: 50 sites, caseloads 5-500 (most small)," ///
        "true rates centered at 0.20. Red short-dashed line: grand mean.", ///
        size(small))                                                ///
    graphregion(margin(l=2 r=6)) ysize(3.6) xsize(7.2)
graph export "$figures/ch07_shrink.png", replace width(2400)

* the same fit in one command, on a fresh draw of 50 sites
* simulated: 50 sites
clear
set seed 20260706
set obs 50
gen n = 5 + int(495*runiform()^2)
gen y = rbinomial(n, rbeta(8, 32))
rateshrink, success(y) denominator(n) ///
    generate(pshrunk) ci(95) rel(reliab)
* the chapter prints alpha 24.4, beta 89.1, prior N 113.5, mean rel 0.48
assert abs(r(alpha) - 24.4) < 0.05
assert abs(r(beta) - 89.1) < 0.05
assert abs(r(meanrel) - 0.48) < 0.005
* Exercise 6: each site's reliability is n/(n + alpha + beta)
assert abs(reliab - n/(n + r(alpha) + r(beta))) < 1e-6

* reliability versus the Adams (2009) statistic on a low-rate measure,
* the caseload for a 0.5 floor, and P(true rate < 0.05) per county
* simulated: 99 counties, a low-rate quality measure
clear
set seed 20261205
set obs 99
gen county = _n
gen n = 15 + int(1200*runiform()^3)
gen y = rbinomial(n, rbeta(6, 74))
rateshrink, success(y) denominator(n) generate(pshrunk) ///
    rel(rel) adams(adams) minrel(0.5)                   ///
    threshold(0.05) pbelow(pbelow)
* the chapter prints M = 120.6 and a minimum caseload of 121
assert abs(r(alpha) + r(beta) - 120.6) < 0.05
assert r(minn) == 121
local minn = r(minn)
format rel adams pbelow %5.2f
list county n y rel adams pbelow if adams > rel + 0.3, noobs clean
* the six rows the chapter prints: counties 5, 6, 45, 75, 83, 90
count if adams > rel + 0.3
assert r(N) == 6
count if adams > rel + 0.3 & inlist(county, 5, 6, 45, 75, 83, 90)
assert r(N) == 6
assert n == 15 & y == 0 & adams == 1 & abs(rel - 0.11) < 0.005 ///
    & abs(pbelow - 0.24) < 0.005 if county == 6
assert n == 81 & y == 1 & abs(rel - 0.40) < 0.005 ///
    & abs(adams - 0.79) < 0.005 & abs(pbelow - 0.56) < 0.005 if county == 90
assert n == 132 & y == 2 & abs(rel - 0.52) < 0.005 ///
    & abs(adams - 0.83) < 0.005 & abs(pbelow - 0.73) < 0.005 if county == 83
* 32 counties under the caseload; Adams passes 9 of them, 4 with y = 0
count if n < `minn'
assert r(N) == 32
count if n < `minn' & adams >= 0.5
assert r(N) == 9
count if n < `minn' & adams >= 0.5 & y == 0
assert r(N) == 4
* 28 raw rates under 0.05; 3 counties with P(true < 0.05) >= 0.9, each
* with a raw rate under 0.05 and at least 286 cases
count if y/n < 0.05
assert r(N) == 28
count if pbelow >= 0.9
assert r(N) == 3
count if pbelow >= 0.9 & y/n >= 0.05
assert r(N) == 0
summarize n if pbelow >= 0.9, meanonly
assert r(min) == 286

*--- (d) Power: two-arm design, read the curve at the budget line -------------*
* Job-readiness score, control mean 50, sd 10; candidate gains 2, 3, 4 pts.
power twomeans 50 (52 53 54), sd(10) n(300) ///
    table(N delta power)
* the minimum detectable effect at 80 percent power (about 3.2 points)
power twomeans 50, sd(10) n(300) power(0.8)

* figure: first the call as printed in the chapter, then the version
* exported for the book, which adds the titles, legend, note, and line styling
power twomeans 50 (52 53 54), sd(10) n(100(20)500) ///
    graph(ydimension(power) xdimension(N)          ///
        yline(0.8, lpattern(dash))                 ///
        xline(300, lcolor(cranberry) lpattern(shortdash)))
power twomeans 50 (52 53 54), sd(10) n(100(20)500)                   ///
    graph(ydimension(power) xdimension(N)                            ///
        plotopts(lwidth(medthick))                                   ///
        yline(0.8, lcolor(gs8) lpattern(dash))                       ///
        xline(300, lcolor(cranberry) lpattern(shortdash))            ///
        title("Power to detect a 2-, 3-, or 4-point gain",           ///
            size(medium))                                            ///
        subtitle("")                                                 ///
        ytitle("Power", size(small))                                 ///
        xtitle("Total sample size (both arms)", size(small))         ///
        legend(title("Treated-arm mean (control = 50)",              ///
            size(small)) rows(1) size(small) position(6)             ///
            region(lstyle(none)))                                    ///
        note("Two-sample means test, sd = 10, alpha = 0.05." ///
            "Vertical line: budgeted N = 300.", size(small))       ///
        graphregion(margin(l=2 r=6)) ysize(4.6) xsize(6.4))
graph export "$figures/ch07_power.png", replace width(2400)

*--- (e) Split-conformal prediction intervals on nlsw88 ------------------------*
* The recipe by hand, as printed in the chapter, before the one-command call.
sysuse nlsw88, clear
set seed 20260706
quietly regress wage grade tenure
generate byte train = runiform() < 0.5 if e(sample)
* fit on the training half, score the calibration half
regress wage grade tenure if train == 1
predict double yhat
generate double absres = abs(wage - yhat) if train == 0
* the half-width is the k-th smallest calibration residual
count if !missing(absres)
local k = ceil(0.9 * (r(N) + 1))
sort absres
display "Q = " %5.2f absres[`k']
assert `k' == 978
assert abs(absres[`k'] - 5.77) < 0.005

* the same band in one call
sysuse nlsw88, clear
conformalpred, command(regress wage grade tenure) ///
    alpha(0.1) seed(20260706)
assert abs(r(Q) - 5.77) < 0.005

* figure: observed against predicted wage, with the band.  Only the 2,229
* respondents with bounds count; a missing bound would otherwise compare as
* +infinity and be scored "outside".
gen double fit = (cp_lower + cp_upper)/2
gen byte outside = wage < cp_lower | wage > cp_upper if !missing(cp_lower)
quietly summarize outside
assert r(N) == 2229
local pctout = 100*r(mean)
twoway (scatter wage fit if outside==0, msymbol(oh) mcolor(navy%40) msize(small)) ///
       (scatter wage fit if outside==1, msymbol(x)  mcolor(cranberry) msize(small)) ///
       (line cp_lower fit, sort lcolor(gs6) lpattern(dash)) ///
       (line cp_upper fit, sort lcolor(gs6) lpattern(dash)), ///
    legend(order(1 "inside the band" 2 "outside the band") ///
        ring(0) position(11) cols(1) size(small) region(lstyle(none))) ///
    ytitle("observed hourly wage") xtitle("predicted hourly wage") ///
    graphregion(color(white)) ysize(4.2) xsize(6.4)
graph export "$figures/ch07_conformal.png", replace width(2400)
di "PCT_OUTSIDE " %4.1f `pctout'
assert abs(`pctout' - 8.2) < 0.05

*--- (f) Prediction-powered inference: correct an estimate built on labels ----*
* Validating the labels (Chapter 13) certifies the LABELS; this block corrects
* the ESTIMATE built from them. 5,000 notes, true transport prevalence 0.30;
* the labeling process under-detects transport (sensitivity 0.70) and rarely
* invents it (specificity 0.95), so the machine-label prevalence is biased low.
* The fix (Angelopoulos et al. 2023, Science): estimate on ALL machine labels,
* then add back the human-minus-machine gap measured on a RANDOM gold subset.
clear
set seed 20260704
set obs 5000
gen byte transport = runiform() < 0.30           // truth (human coding)
gen byte ml = cond(transport, runiform() < 0.70, runiform() >= 0.95)
gen byte gold = _n <= 150                         // random: obs order is random
                                                  // by construction here; in
                                                  // practice draw with sample

* naive: treat 5,000 machine labels as if they were the data
quietly summarize ml
local p_naive = r(mean)
local se_naive = sqrt(`p_naive'*(1-`p_naive')/_N)

* The block printed in the chapter.  The gold notes are part of all N, so
* the covariance term enters; the variance is for iid notes, with no
* finite-population target.
quietly summarize ml                   // all machine labels
local p_ml_all = r(mean)
local N = r(N)
local v_ml = r(Var)
gen diff = transport - ml if gold      // human minus machine
quietly summarize diff
local p_corr = `p_ml_all' + r(mean)
local v_gap = r(Var)/r(N)
quietly correlate ml diff if gold, covariance
local cov_md = r(cov_12)
local se_corr = sqrt(`v_ml'/`N' + `v_gap' ///
                     + 2*`cov_md'/`N')
display %5.3f `p_ml_all' "  " %5.3f `p_corr' "  [" ///
    %5.3f `p_corr'-1.96*`se_corr' ", " ///
    %5.3f `p_corr'+1.96*`se_corr' "]"
assert !missing(`se_corr')             // a negative variance would be missing
di "Nested-sample covariance = " %9.6f `cov_md'

quietly summarize transport
di as txt "true prevalence (all 5,000, for reference): " as res %5.3f r(mean)
di as txt "naive ML estimate:  " as res %5.3f `p_naive' ///
    as txt "  95% CI [" as res %5.3f `p_naive'-1.96*`se_naive' ///
    as txt ", " as res %5.3f `p_naive'+1.96*`se_naive' as txt "]"
di as txt "PPI corrected:      " as res %5.3f `p_corr' ///
    as txt "  95% CI [" as res %5.3f `p_corr'-1.96*`se_corr' ///
    as txt ", " as res %5.3f `p_corr'+1.96*`se_corr' as txt "]"

* the chapter prints 0.234, 0.288, and the interval [0.232, 0.343]
assert abs(`p_ml_all' - .234) < .0005
assert abs(`p_corr' - .288) < .0005
* tripwires: the naive CI misses the truth; the corrected CI covers it
assert `p_naive' + 1.96*`se_naive' < 0.30
assert (`p_corr'-1.96*`se_corr') < 0.30 & 0.30 < (`p_corr'+1.96*`se_corr')

*--- (g) Variance split: the ICC and the Nakagawa R2 ---------------------------*
sysuse nlsw88, clear
mixed wage grade age || industry:
estat icc
assert abs(r(icc2) - 0.089) < 0.0005
hlmr2
* the chapter prints marginal 0.107 and conditional 0.186
assert abs(r(r2_m) - 0.107) < 0.0005
assert abs(r(r2_c) - 0.186) < 0.0005

di "DONE"
