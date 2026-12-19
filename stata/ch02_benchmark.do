*==============================================================================*
* ch02_benchmark.do  --  Chapter 2: a speed benchmark you can rerun
* Expands nlsw88 to ~2 million rows, then times native collapse vs
* gtools gcollapse, and native egen vs gegen, at two group counts
* (38 groups and 200,000 groups), 5 runs each, with Stata's timers.
* Then times one regression with 200,000 fixed effects three ways:
* areg, xtreg fe, and the community command reghdfe.
* Also demonstrates the chapter's dated-log discipline.
* Timings in the book: Apple-silicon Mac (M1 Max), StataNow/MP 19.5 in batch,
* held to one core with -set processors 1-, which is what Stata/SE uses.
*==============================================================================*
* Paths: in the full project these come from code/00_control.do. They are
* defined here (only if missing) so this file also runs standalone from code/.
version 16                     // written for Stata 16 or newer
if "$output" == "" | "$figures" == "" {
    global root    "`c(pwd)'"
    global output  "$root/output"
    global figures "$root/figures"
}
capture mkdir "$output"
capture mkdir "$figures"
* Globals keep their values for the whole Stata session, so show the
* folders in use: if one points at an older copy of the project, reset it.
display as text "ch02_benchmark.do: folders in use: root=$root output=$output figures=$figures"

clear all
set more off
set varabbrev off
set seed 20260704
* The book assumes Stata/SE, which runs on one core. On Stata/MP, hold the
* timings to one core so they match what an SE user will see, and give the
* machine its cores back at the end.
local ncpu = c(processors)
capture set processors 1

*--- The dated log: one pattern that makes every run auditable ----------------*
local today : display %tdCY-N-D date("$S_DATE", "DMY")
capture log close bench
log using "$output/ch02_benchmark_`today'.log", name(bench) replace text

*--- Build a 2-million-row file from a dataset installed with Stata -----------*
sysuse nlsw88, clear
expand 891                       // 2,246 x 891 = 2,001,186 rows
gen long gid = mod(_n, 200000)   // a 200,000-group identifier
di as txt "Rows in memory: " as res %12.0fc _N

*--- Benchmarks 1-2: collapse vs gcollapse at 38 and 200k groups ---------------*
* preserve/restore runs OUTSIDE the timers, so we time only the command.
timer clear
forvalues i = 1/5 {
    preserve
    timer on 1
    collapse (mean) wage hours, by(industry union)
    timer off 1
    restore

    preserve
    timer on 2
    gcollapse (mean) wage hours, by(industry union)
    timer off 2
    restore

    preserve
    timer on 3
    collapse (mean) wage hours, by(gid)
    timer off 3
    restore

    preserve
    timer on 4
    gcollapse (mean) wage hours, by(gid)
    timer off 4
    restore
}

*--- Benchmarks 3-4: egen vs gegen, group means back onto the rows -------------*
forvalues i = 1/5 {
    timer on 5
    egen m38_`i' = mean(wage), by(industry union)
    timer off 5

    timer on 6
    gegen g38_`i' = mean(wage), by(industry union)
    timer off 6

    timer on 7
    egen m2k_`i' = mean(wage), by(gid)
    timer off 7

    timer on 8
    gegen g2k_`i' = mean(wage), by(gid)
    timer off 8

    assert abs(m38_`i' - g38_`i') < 1e-6   // same answer, or no deal
    assert abs(m2k_`i' - g2k_`i') < 1e-6
    drop m38_`i' g38_`i' m2k_`i' g2k_`i'
}

*--- Benchmark 5: one regression, 200,000 fixed effects, three commands ------*
* Same model each way: wage on hours and ttl_exp, absorbing gid.
* xtset runs once, outside the timers, so xtreg is timed on the fit alone.
quietly xtset gid
forvalues i = 1/5 {
    timer on 9
    quietly areg wage hours ttl_exp, absorb(gid)
    timer off 9
    local b_areg = _b[hours]

    timer on 10
    quietly xtreg wage hours ttl_exp, fe
    timer off 10
    local b_xtreg = _b[hours]

    timer on 11
    quietly reghdfe wage hours ttl_exp, absorb(gid)
    timer off 11
    local b_hdfe = _b[hours]

    assert reldif(`b_areg', `b_xtreg') < 1e-6     // same coefficient
    assert reldif(`b_areg', `b_hdfe')  < 1e-6
}

*--- Report means per run and speedups ----------------------------------------*
timer list
quietly timer list
forvalues t = 1/11 {
    local t`t' = r(t`t')/5
}
di as txt "collapse  38 grp   native vs gtools: " ///
    as res %5.2f `t1' " vs " %5.2f `t2' "  (x" %4.1f `t1'/`t2' ")"
di as txt "collapse  200k grp native vs gtools: " ///
    as res %5.2f `t3' " vs " %5.2f `t4' "  (x" %4.1f `t3'/`t4' ")"
di as txt "egen mean 38 grp   native vs gtools: " ///
    as res %5.2f `t5' " vs " %5.2f `t6' "  (x" %4.1f `t5'/`t6' ")"
di as txt "egen mean 200k grp native vs gtools: " ///
    as res %5.2f `t7' " vs " %5.2f `t8' "  (x" %4.1f `t7'/`t8' ")"
di as txt "regression, 200k FE: areg " as res %5.2f `t9' ///
    as txt "  xtreg fe " as res %5.2f `t10' as txt "  reghdfe " as res %5.2f `t11'

*--- Timing figure: seconds per run, native vs gtools ----------------------*
preserve
clear
set obs 8
gen byte eng  = 1 + mod(_n+1, 2)      // odd rows native, even gtools
gen byte task = ceil(_n/2)
gen sec = .
forvalues r = 1/8 {
    replace sec = `t`r'' in `r'
}
label define eng 1 "native" 2 "gtools"
label values eng eng
label define task 1 "collapse, 38 groups"       ///
                  2 "collapse, 200,000 groups"  ///
                  3 "egen mean, 38 groups"      ///
                  4 "egen mean, 200,000 groups"
label values task task

graph hbar (asis) sec, ///
    over(eng, label(labsize(small))) ///
    over(task, label(labsize(small))) asyvars ///
    bar(1, color(navy)) bar(2, color(maroon)) ///
    blabel(bar, format(%9.2f) size(small)) ///
    legend(rows(1) size(small) region(lstyle(none))) ///
    ytitle("Seconds per run (mean of 5)", size(small)) ///
    title("Native vs. gtools on 2 million rows", ///
        size(medium)) ///
    graphregion(margin(l=2 r=6)) ysize(4.2) xsize(7.2)
graph export "$figures/ch02_benchmark.png", ///
    replace width(2400)
di "FIGURE_SAVED"
restore

capture set processors `ncpu'
log close bench
di "DONE"
