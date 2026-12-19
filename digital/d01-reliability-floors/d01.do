*==============================================================================*
* d01.do  --  Digital chapter D1: Reliability and reporting floors for your
*             own quality measures.  Extends Chapter 7 (Section 7.3 and
*             Applied Example 7.1) of Booth and Teas, Applied Program
*             Evaluation Using Stata (Applied Evidence Press, 2027).
*
* Every number printed in D1 comes from this file, and the asserts stop the
* run if a number drifts.  The parts follow the chapter's order:
* (0) setup: rateshrink 0.2.0 or later must be installed
* (A) Applied Example 7.1 rerun: the 99 simulated counties of Chapter 7
* (B) the synthetic program scorecard used in the rest of D1
* (1) when a raw rate misleads: the raw bottom-five list
* (2) fitting the prior and reading reliability, site by site
* (3) reliability against the Adams statistic, on both measures
* (4) setting the floor from last year's data
* (5) the probability that a site's true rate is below a benchmark
* (6) worked example: one year of the scorecard
* (E) exercise answers
*
* DATA.  Part (A) reruns the simulated counties of Applied Example 7.1.  All
* other data are SYNTHETIC: a made-up training program with 60 sites,
* generated below with a fixed seed.  No real program, site, or person is
* described.  Because the data are simulated, the file knows each site's true
* rate (true_c, true_a); the chapter uses true rates only in checks that say
* so, because no real scorecard has them.
*
* Runs on Stata 16.1 and later.  Requires rateshrink 0.2.0 or later:
*   local gh "https://raw.githubusercontent.com/ericabooth"
*   net install rateshrink, from("`gh'/rateshrink-stata-public/main/") replace
* Writes two files to the working folder: d01_sites.dta (the simulated
* scorecard) and d01_scorecard.csv (the published table of part 6).
*==============================================================================*

version 16
clear all
set varabbrev off
set more off

*--- (0) Setup ----------------------------------------------------------------*
capture which rateshrink
if _rc {
    display as error "d01.do needs rateshrink 0.2.0 or later; see the header"
    exit 199
}
* rateshrink 0.1.x has no minrel(); stop with a clear message if it is old
quietly {
    clear
    set obs 3
    gen n = 20
    gen y = _n
    capture rateshrink, success(y) denominator(n) generate(t) minrel(0.5)
}
if _rc {
    display as error "rateshrink is older than 0.2.0; reinstall it (see the header)"
    exit 199
}

*--- (A) Applied Example 7.1 rerun: 99 simulated counties ---------------------*
* The block of ch07_trust.do part (c), so D1 starts from the book's numbers:
* M = 120.6, a 0.5 floor at 121 cases, 32 counties under it, 9 of them passed
* by the Adams statistic, 3 counties flagged.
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
assert abs(r(alpha) + r(beta) - 120.6) < 0.05
assert r(minn) == 121
local minn = r(minn)
count if n < `minn'
assert r(N) == 32
count if n < `minn' & adams >= 0.5
assert r(N) == 9
count if pbelow >= 0.9
assert r(N) == 3

*--- (B) The synthetic scorecard: 60 sites, two measures, two years -----------*
* simulated: a training program with 60 sites, one program year
*   n       enrollees this year (8 to 400, most small)
*   y_comp  enrollees who completed the program   (true rates near 0.57)
*   y_appr  enrollees placed in an apprenticeship (true rates near 0.08)
*   n0, y0_comp, y0_appr  last year: same true rates, caseloads within 20%
clear
set seed 20261219
set obs 60
gen site    = _n
gen n       = 8 + int(392*runiform()^2)
gen true_c  = rbeta(12, 9)
gen true_a  = rbeta(4, 46)
gen y_comp  = rbinomial(n, true_c)
gen y_appr  = rbinomial(n, true_a)
gen n0      = max(5, round(n*(0.8 + 0.4*runiform())))
gen y0_comp = rbinomial(n0, true_c)
gen y0_appr = rbinomial(n0, true_a)
gen double raw_c = y_comp/n
gen double raw_a = y_appr/n
label variable n      "Enrollees this year"
label variable true_c "TRUE completion rate (simulation only)"
label variable true_a "TRUE apprenticeship rate (simulation only)"
summarize n, detail
assert r(N) == 60 & r(min) == 9 & r(max) == 391 & r(p50) == 118
count if n < 30
assert r(N) == 17
count if y_appr == 0
assert r(N) == 4
save d01_sites.dta, replace

*--- (1) When a raw rate misleads: the raw bottom-five list -------------------*
sort raw_c site
format raw_c %5.3f
list site n y_comp raw_c in 1/5, noobs
assert site[1] == 24 & n[1] == 10 & y_comp[1] == 1
assert site[2] == 20 & n[2] == 259
assert site[3] == 48 & n[3] == 14
assert site[4] == 8  & n[4] == 29
assert site[5] == 3  & n[5] == 149
* binomial standard error of a raw rate near 0.55 at n = 10 and n = 300
display "SE at n = 10: " %5.3f sqrt(.55*.45/10) ///
    "   SE at n = 300: " %5.3f sqrt(.55*.45/300)
assert abs(sqrt(.55*.45/10)  - 0.157) < 0.0005
assert abs(sqrt(.55*.45/300) - 0.029) < 0.0005
sort site

*--- (2) Fitting the prior and reading reliability ----------------------------*
rateshrink, success(y_comp) denominator(n) generate(eb_c) ///
    ci(90) rel(rel_c) id(site)
scalar a_c    = r(alpha)
scalar b_c    = r(beta)
scalar M_c    = r(alpha) + r(beta)
scalar pbar_c = r(mean)
assert abs(a_c - 13.88) < 0.005 & abs(b_c - 11.99) < 0.005
assert abs(M_c - 25.87) < 0.005
assert abs(pbar_c - 0.537) < 0.0005
assert abs(r(meanrel) - 0.711) < 0.0005
assert r(maxunit) == "site = 24"
* the identity: reliability is the weight on the site's own rate
assert abs(rel_c - n/(n + M_c)) < 1e-9
gen double w = (eb_c - pbar_c)/(raw_c - pbar_c) if raw_c != pbar_c
assert abs(w - rel_c) < 1e-9 if !missing(w)
drop w
format eb_c eb_c_lb eb_c_ub rel_c %5.3f
list site n raw_c eb_c eb_c_lb eb_c_ub rel_c ///
    if inlist(site, 24, 20, 48, 8, 3), noobs
assert abs(eb_c - 0.415) < 0.0005 & abs(rel_c - 0.279) < 0.0005 if site == 24
assert abs(eb_c_lb - 0.284) < 0.0005 & abs(eb_c_ub - 0.551) < 0.0005 if site == 24
assert abs(eb_c - 0.301) < 0.0005 & abs(rel_c - 0.909) < 0.0005 if site == 20
count if rel_c < 0.5
assert r(N) == 14
count if rel_c >= 0.7
assert r(N) == 37

* a second estimate of the prior by maximum likelihood (the method paper's
* R code fits the beta-binomial by maximum likelihood; rateshrink uses
* moments).  The log likelihood is the beta-binomial, with alpha = exp(la)
* and beta = exp(lb) so both stay positive.
mlexp (lngamma(y_comp + exp({la})) + lngamma(n - y_comp + exp({lb}))     ///
     - lngamma(n + exp({la}) + exp({lb})) - lngamma(exp({la}))           ///
     - lngamma(exp({lb})) + lngamma(exp({la}) + exp({lb}))               ///
     + lngamma(n + 1) - lngamma(y_comp + 1) - lngamma(n - y_comp + 1))
scalar Mml_c = exp(_b[la:_cons]) + exp(_b[lb:_cons])
display "completion: maximum-likelihood M = " %6.2f Mml_c
assert abs(Mml_c - 30.95) < 0.01
display "site 24 reliability under the ML prior: " %5.3f 10/(10 + Mml_c)
assert abs(10/(10 + Mml_c) - 0.244) < 0.0005
* spread of the true completion rates under the fitted prior
scalar sd_c = sqrt(a_c*b_c/((a_c + b_c)^2*(a_c + b_c + 1)))
display "completion: prior sd " %6.4f sd_c
assert abs(sd_c - 0.0962) < 0.00005

*--- (3) Reliability against the Adams statistic ------------------------------*
* completion (rates near the middle)
rateshrink, success(y_comp) denominator(n) generate(tmp) adams(adams_c)
assert abs(r(meanadams) - 0.719) < 0.0005
drop tmp
gen gap_c = adams_c - rel_c
count if abs(gap_c) <= 0.05
assert r(N) == 56
format adams_c %5.3f
list site n y_comp raw_c rel_c adams_c if abs(gap_c) > 0.05, noobs
assert abs(gap_c - 0.228) < 0.0005 if site == 24
correlate rel_c adams_c
assert abs(r(rho) - 0.988) < 0.0005

* apprenticeship (a low-rate measure)
rateshrink, success(y_appr) denominator(n) generate(eb_a) ///
    rel(rel_a) adams(adams_a) id(site)
scalar a_a = r(alpha)
scalar b_a = r(beta)
scalar M_a = r(alpha) + r(beta)
assert abs(a_a - 6.95) < 0.005 & abs(b_a - 70.20) < 0.005
assert abs(M_a - 77.15) < 0.005 & abs(r(mean) - 0.090) < 0.0005
assert abs(r(meanrel) - 0.530) < 0.0005 & abs(r(meanadams) - 0.597) < 0.0005
format raw_a rel_a adams_a %5.3f
list site n y_appr raw_a rel_a adams_a if adams_a > rel_a + 0.3, noobs
count if adams_a > rel_a + 0.3
assert r(N) == 5
count if y_appr == 0 & adams_a == 1
assert r(N) == 4
assert abs(rel_a - 0.496) < 0.0005 & abs(adams_a - 0.860) < 0.0005 if site == 26
count if rel_a < 0.5
assert r(N) == 26
count if rel_a < 0.5 & adams_a >= 0.5
assert r(N) == 5
count if rel_a < 0.5 & adams_a >= 0.5 & y_appr == 0
assert r(N) == 4
* Both statistics are signal over signal plus noise.  sig2 is the variance
* of the fitted prior; vbar is the prior's average of p(1 - p).  They differ
* only in the noise term: vbar/n for rel(), the site's own raw_a(1 - raw_a)/n
* for adams().
scalar sig2 = a_a*b_a/((a_a + b_a)^2*(a_a + b_a + 1))
scalar vbar = a_a*b_a/((a_a + b_a)*(a_a + b_a + 1))
assert abs(rel_a   - sig2/(sig2 + vbar/n)) < 1e-9
assert abs(adams_a - sig2/(sig2 + raw_a*(1 - raw_a)/n)) < 1e-9
display "apprenticeship: prior sd " %6.4f sqrt(sig2) "   vbar " %6.4f vbar
display "signal " %7.5f sig2 "   noise at n = 9: rel() " %7.5f vbar/9 ///
    "   Adams with one placement " %7.5f (1/9)*(8/9)/9
assert abs(sig2 - 0.00105) < 0.000005 & abs(vbar/9 - 0.00899) < 0.000005
assert abs((1/9)*(8/9)/9 - 0.01097) < 0.000005
assert abs(sqrt(sig2) - 0.0324) < 0.00005 & abs(vbar - 0.0809) < 0.00005

*--- (4) Setting the floor from last year's data ------------------------------*
* The plan sets two targets before this year's rates are seen: reliability
* 0.5 (under it a rate is shown pooled) and 0.7 (needed to be ranked).
* minrel() turns each target into a caseload, from last year's prior (0) and,
* for comparison, from this year's (1).
foreach m in comp appr {
    foreach t in 5 7 {
        quietly rateshrink, success(y0_`m') denominator(n0) ///
            generate(tmp) minrel(0.`t')
        scalar floor0_`m'_`t' = r(minn)
        scalar M0_`m' = r(alpha) + r(beta)
        drop tmp
        quietly rateshrink, success(y_`m') denominator(n) ///
            generate(tmp) minrel(0.`t')
        scalar floor1_`m'_`t' = r(minn)
        drop tmp
    }
}
display "last year's M:    completion " %6.2f M0_comp ///
    "   apprenticeship " %6.2f M0_appr
display "last year floors: completion " floor0_comp_5 " and " floor0_comp_7 ///
    "   apprenticeship " floor0_appr_5 " and " floor0_appr_7
display "this year floors: completion " floor1_comp_5 " and " floor1_comp_7 ///
    "   apprenticeship " floor1_appr_5 " and " floor1_appr_7
assert abs(M0_comp - 21.48) < 0.005 & abs(M0_appr - 120.29) < 0.005
assert floor0_comp_5 == 22  & floor0_comp_7 == 51
assert floor0_appr_5 == 121 & floor0_appr_7 == 281
assert floor1_comp_5 == 26  & floor1_comp_7 == 61
assert floor1_appr_5 == 78  & floor1_appr_7 == 181
* the same caseload by hand: n >= M r/(1 - r)
assert floor0_comp_7 == ceil(M0_comp*0.7/0.3)
assert floor0_appr_7 == ceil(M0_appr*0.7/0.3)
* sites under each floor this year
foreach f in 22 51 121 281 26 61 78 181 {
    quietly count if n < `f'
    display "sites with n < `f': " r(N)
}
count if n < 22
assert r(N) == 12
count if n < 51
assert r(N) == 20
count if n < 121
assert r(N) == 30
count if n < 281
assert r(N) == 44
count if n < 61
assert r(N) == 23
count if n < 78
assert r(N) == 26
count if n < 181
assert r(N) == 36

* how far each rate is from the truth, by caseload band (SIMULATION ONLY:
* true_c is known here and never in a real scorecard)
gen band = cond(n < 22, 1, cond(n < 51, 2, 3))
label define band 1 "under 22" 2 "22 to 50" 3 "51 or more"
label values band band
gen err_raw = abs(raw_c - true_c)
gen err_eb  = abs(eb_c  - true_c)
tabstat err_raw err_eb, by(band) statistics(mean n) format(%5.3f) nototal
foreach b in 1 2 3 {
    quietly summarize err_raw if band == `b'
    scalar er`b' = r(mean)
    quietly summarize err_eb if band == `b'
    scalar ee`b' = r(mean)
}
assert abs(er1 - 0.082) < 0.0005 & abs(ee1 - 0.058) < 0.0005
assert abs(er2 - 0.092) < 0.0005 & abs(ee2 - 0.056) < 0.0005
assert abs(er3 - 0.026) < 0.0005 & abs(ee3 - 0.025) < 0.0005

*--- (5) The probability that a site's true rate is below a benchmark ---------*
* The contract sets a completion benchmark of 0.45.
rateshrink, success(y_comp) denominator(n) generate(tmp) ///
    threshold(0.45) pbelow(pb_c)
drop tmp
* by hand: the posterior is Beta(y + alpha, n - y + beta)
assert abs(pb_c - ibeta(y_comp + a_c, n - y_comp + b_c, 0.45)) < 1e-9
format pb_c %5.3f
count if raw_c < 0.45
assert r(N) == 11
list site n y_comp raw_c eb_c rel_c pb_c if raw_c < 0.45, noobs
count if pb_c >= 0.9
assert r(N) == 4
assert pb_c >= 0.9 if inlist(site, 3, 6, 14, 20)
count if pb_c >= 0.9 & n < 51
assert r(N) == 0
assert abs(pb_c - 0.670) < 0.0005 if site == 24
assert abs(pb_c - 0.693) < 0.0005 if site == 8
* against the truth (SIMULATION ONLY)
gen byte raw_below  = raw_c  < 0.45
gen byte true_below = true_c < 0.45
tabulate true_below raw_below
count if true_below
assert r(N) == 10
count if raw_below & true_below
assert r(N) == 7
count if raw_below & !true_below
assert r(N) == 4
count if pb_c >= 0.9 & true_below
assert r(N) == 4

* apprenticeship benchmark 0.05
rateshrink, success(y_appr) denominator(n) generate(tmp) ///
    threshold(0.05) pbelow(pb_a)
drop tmp
count if raw_a < 0.05
assert r(N) == 15
count if pb_a >= 0.9
assert r(N) == 0

*--- (6) Worked example: one year of the scorecard ----------------------------*
* Rules written in last year's plan, for completion:
*   n < 22       pooled: shrunken rate shown with a caution, not ranked
*   22 to 50     caution: raw and shrunken rates shown, not ranked
*   51 or more   ranked on the shrunken rate
*   flag         ranked, and P(true completion < 0.45) >= 0.9
gen str7 status = cond(n < 22, "pooled", cond(n < 51, "caution", "ranked"))
tabulate status
count if status == "pooled"
assert r(N) == 12
count if status == "caution"
assert r(N) == 8
count if status == "ranked"
assert r(N) == 40
egen rank_c = rank(eb_c) if status == "ranked", unique
gen byte flag = status == "ranked" & pb_c >= 0.9
sort rank_c
list site n raw_c eb_c eb_c_lb eb_c_ub pb_c flag if rank_c <= 5, noobs
assert site[1] == 20 & site[2] == 3 & site[3] == 14 & site[4] == 6 & site[5] == 39
assert abs(pb_c[5] - 0.316) < 0.0005
count if flag
assert r(N) == 4
* the flag count does not change between thresholds 0.8 and 0.9
count if status == "ranked" & pb_c >= 0.8
assert r(N) == 4
* the raw bottom five that are also in the ranked bottom five
count if inlist(site, 24, 20, 48, 8, 3) & rank_c <= 5
assert r(N) == 2
* the three small sites from the raw bottom five, as the scorecard shows them
sort site
list site n raw_c eb_c eb_c_lb eb_c_ub pb_c status ///
    if inlist(site, 24, 48, 8), noobs
assert abs(eb_c_lb - 0.322) < 0.0005 & abs(eb_c_ub - 0.578) < 0.0005 if site == 48
assert abs(eb_c_lb - 0.310) < 0.0005 & abs(eb_c_ub - 0.527) < 0.0005 if site == 8
* this year's own prior would have set the ranking floor at 61, not 51
count if status == "ranked" & n < floor1_comp_7
assert r(N) == 3
* TRUE ranks (SIMULATION ONLY): site 20 is truly lowest, site 24 second
egen true_rank = rank(true_c), unique
assert true_rank == 1 if site == 20
assert true_rank == 2 if site == 24
* the published table
preserve
keep site n y_comp raw_c eb_c eb_c_lb eb_c_ub rel_c pb_c status rank_c flag
order site n y_comp raw_c eb_c eb_c_lb eb_c_ub rel_c pb_c status rank_c flag
export delimited using d01_scorecard.csv, replace
restore

*--- (E) Exercise answers -----------------------------------------------------*
* E1: caseload for reliability 0.8 on completion, by hand and with minrel()
display "E1: M*0.8/0.2 = " %6.2f M_c*0.8/0.2
rateshrink, success(y_comp) denominator(n) generate(tmp) minrel(0.8)
assert r(minn) == 104 & ceil(M_c*4) == 104
drop tmp
count if n < 104
assert r(N) == 28

* E2: site 38 has 0 apprenticeships among 9 enrollees.  With one placement:
scalar e2_rel   = 9/(9 + M_a)
scalar e2_adams = sig2/(sig2 + (1/9)*(8/9)/9)
display "E2: rel " %5.3f e2_rel "   Adams with one placement " %5.3f e2_adams
assert abs(e2_rel - 0.104) < 0.0005
assert abs(e2_adams - 0.087) < 0.0005
assert adams_a == 1 & abs(rel_a - 0.104) < 0.0005 if site == 38

* E3: drop the ranking requirement and flag at P >= 0.6
count if pb_c >= 0.6
assert r(N) == 6
list site n raw_c pb_c status true_c if pb_c >= 0.6 & status != "ranked", noobs
count if pb_c >= 0.6 & status != "ranked"
assert r(N) == 2
assert true_below == 1 if pb_c >= 0.6

* E4: apprenticeship, the sites closest to the 0.9 rule
format pb_a %5.3f
list site n y_appr raw_a pb_a if pb_a >= 0.7, noobs
assert abs(pb_a - 0.8992) < 0.00005 if site == 51
summarize pb_a
assert abs(r(max) - 0.8992) < 0.00005
display "site 51 to two decimals: " %4.2f pb_a[51] "   to four: " %6.4f pb_a[51]

* E5: floors from the maximum-likelihood prior
mlexp (lngamma(y_appr + exp({la})) + lngamma(n - y_appr + exp({lb}))     ///
     - lngamma(n + exp({la}) + exp({lb})) - lngamma(exp({la}))           ///
     - lngamma(exp({lb})) + lngamma(exp({la}) + exp({lb}))               ///
     + lngamma(n + 1) - lngamma(y_appr + 1) - lngamma(n - y_appr + 1))
scalar Mml_a = exp(_b[la:_cons]) + exp(_b[lb:_cons])
display "ML M: completion " %6.2f Mml_c "   apprenticeship " %6.2f Mml_a
display "ML 0.7 floors: completion " ceil(Mml_c*7/3) ///
    "   apprenticeship " ceil(Mml_a*7/3)
assert abs(Mml_a - 52.69) < 0.01
assert ceil(Mml_c*7/3) == 73 & ceil(Mml_a*7/3) == 123
count if n >= 51 & n < 73
assert r(N) == 5

* E6: the 99 counties of Applied Example 7.1 with a ranking floor of 0.7
clear
set seed 20261205
set obs 99
gen county = _n
gen n = 15 + int(1200*runiform()^3)
gen y = rbinomial(n, rbeta(6, 74))
rateshrink, success(y) denominator(n) generate(pshrunk) ///
    minrel(0.7) threshold(0.05) pbelow(pbelow)
display "E6: 0.7 floor = " r(minn)
local minn7 = r(minn)
assert `minn7' == 282
count if n >= `minn7'
assert r(N) == 50
count if pbelow >= 0.9 & n >= `minn7'
assert r(N) == 3
* counties that pass the 0.5 floor (121) but not the 0.7 floor (282)
count if n >= 121 & n < `minn7'
assert r(N) == 17

display as result "d01.do finished: all asserts passed"
