*==============================================================================*
* ch15_examples.do  --  Chapter 15: the dsload, writeinput, and rateshrink
*                       examples, run as printed
* (1) the dsload skeleton, then the example from its help file
* (2) the finished package in code/dsload (dsload.ado, dsload.sthlp,
*     dsload.pkg, stata.toc), installed with net install into a throwaway
*     PLUS folder, with PERSONAL pointed at an empty throwaway folder so a
*     dsload.ado of your own cannot hide it; your ado folders are left as
*     they were
* (3) the writeinput example: two rows of auto written to mwe.do, then rerun
* (4) the rateshrink worked passage, with the values the box quotes
* (5) tripcheck plants the five faults of rateshrink_faults.txt in a copy of
*     rateshrink.ado and runs test_rateshrink.do after each; all five are
*     caught (the 0.1.2 battery caught two)
* The timing benchmark is ch15_bench.do, and the deposit is ch15_deposit.do.
* Needs: writeinput, rateshrink, and tripcheck (all on SSC). 01_install.do installs all three, and the lines below install any
* that is missing.
* Run it from code/, or after 00_control.do (it then finds code/ as $code).
* Works in a temporary folder, so it leaves nothing in code/, and returns to
* the folder you started in, also when a line fails.
*==============================================================================*
version 16                     // written for Stata 16 or newer
clear all
set more off

* the package folder: code/dsload
local here "`c(pwd)'"
local pkgdir "`here'/dsload"
if `"$code"' != "" local pkgdir "$code/dsload"
confirm file "`pkgdir'/dsload.pkg"

capture which writeinput
if _rc ssc install writeinput, replace
local gh "https://raw.githubusercontent.com/ericabooth"
capture which rateshrink
if _rc capture noisily ssc install rateshrink, replace
if _rc net install rateshrink, ///
    from("`gh'/rateshrink-stata-public/main/") replace
capture which tripcheck
if _rc capture noisily ssc install tripcheck, replace
if _rc net install tripcheck, ///
    from("`gh'/tripcheck-stata-public/main/") replace

* c(tmpdir) ends with a separator on macOS, so trim it before joining a name.
local tmp "`c(tmpdir)'"
if inlist(substr("`tmp'", -1, 1), "/", "\") local tmp = substr("`tmp'", 1, strlen("`tmp'") - 1)
local work "`tmp'/ch15_examples"
capture mkdir "`work'"
cd "`work'"

* Everything below runs inside one capture noisily block, so an error in any
* section returns you to the folder you started in before the file stops.
capture noisily {

    *--- (1) The dsload skeleton, as printed -----------------------------------
    capture program drop dsload
    *! dsload 1.0.0  load project controls + verify paths
    program define dsload
        version 16
        syntax using/, [Controls(string) Verify]
        // `using' contains the data path; `controls'
        // the settings file; `verify' is a flag.
        confirm file `"`using'"'
        if "`controls'" != "" run `"`controls'"'
        use `"`using'"', clear
        if "`verify'" != "" assert _N > 0
    end

    * The help file's example, as printed in dsload.sthlp
    sysuse auto, clear
    save data.dta, replace
    dsload using data.dta, verify
    assert _N == 74

    * using/ is required: without it, dsload stops with r(100)
    capture dsload
    assert _rc == 100

    * c() and v are the shortest spellings the syntax line allows
    file open f using ctrl.do, write replace
    file write f `"global ctrl_ran "yes""' _n
    file close f
    clear
    dsload using data.dta, c(ctrl.do) v
    assert "$ctrl_ran" == "yes" & _N == 74

    *--- (2) The finished package: net install from its folder -----------------
    * Copy the four files to the temporary folder and install from there, into a
    * throwaway PLUS folder, as Exercise 3 suggests (a clean ado-path). PERSONAL
    * comes before PLUS on the ado-path, so a dsload.ado you saved in PERSONAL
    * (as the chapter suggests for the skeleton) would hide the installed copy.
    * PERSONAL therefore points at an empty throwaway folder too, and the check
    * below confirms that Stata finds dsload in the throwaway PLUS.
    capture mkdir pkg
    foreach f in stata.toc dsload.pkg dsload.ado dsload.sthlp {
        copy "`pkgdir'/`f'" "pkg/`f'", replace
    }
    * If any line fails, PLUS and PERSONAL go back to your own folders before the
    * error stops the file (and the outer block returns you to the start folder).
    local plus0 "`c(sysdir_plus)'"
    local personal0 "`c(sysdir_personal)'"
    capture mkdir plus_demo
    capture mkdir personal_demo
    sysdir set PLUS "`work'/plus_demo/"
    sysdir set PERSONAL "`work'/personal_demo/"
    capture noisily {
        capture program drop dsload
        net install dsload, from("`work'/pkg") replace
        which dsload
        findfile dsload.ado
        assert strpos(`"`r(fn)'"', "plus_demo") > 0
        confirm file "`work'/plus_demo/d/dsload.ado"
        confirm file "`work'/plus_demo/d/dsload.sthlp"
        clear
        dsload using data.dta, verify
        assert _N == 74
        * Stata looks for stata.toc first: the work folder has none, so
        * net install from it stops with r(601)
        capture net install dsload, from("`work'") replace
        assert _rc == 601
        capture program drop dsload
        ado uninstall dsload
    }
    local rc = _rc
    sysdir set PLUS "`plus0'"
    sysdir set PERSONAL "`personal0'"
    if `rc' exit `rc'

    *--- (3) writeinput: a minimal working example, as printed -----------------
    sysuse auto, clear
    keep in 1/2
    keep make price mpg
    writeinput make price mpg using mwe.do, replace
    type mwe.do
    * the file rebuilds the two rows exactly
    do mwe.do
    assert _N == 2
    assert make[1] == "AMC Concord" & price[1] == 4099 & mpg[1] == 22
    assert make[2] == "AMC Pacer" & price[2] == 4749 & mpg[2] == 17

    *--- (4) rateshrink: the worked passage, as printed ------------------------
    clear
    set seed 20260706
    set obs 50
    gen n = 5 + int(495*runiform()^2)
    gen y = rbinomial(n, rbeta(8, 32))
    rateshrink, success(y) denominator(n) ///
        generate(pshrunk) ci(95) rel(reliab)
    display r(meanrel)

    * the values the box quotes
    assert abs(r(meanrel) - 0.480) < 0.0005
    assert abs(r(maxmove) - 0.206) < 0.0005
    gen double raw = y/n
    summarize raw, meanonly
    display "mean of the unit rates: " %5.3f r(mean)
    assert abs(r(mean) - 0.21) < 0.005
    gen double move = abs(pshrunk - raw)
    gsort -move
    list n y raw pshrunk reliab in 1, noobs
    assert raw[1] == 0
    summarize reliab if n == 208, meanonly
    assert abs(r(mean) - 0.65) < 0.005
    summarize reliab if n == 9, meanonly
    assert abs(r(mean) - 0.07) < 0.005

    *--- (5) tripcheck: do the rateshrink tests catch planted faults? ---------
    local gh "https://raw.githubusercontent.com/ericabooth"
    local rs "`gh'/rateshrink-stata-public/v0.1.3"
    foreach f in rateshrink.ado test_rateshrink.do ///
        rateshrink_faults.txt {
        copy "`rs'/`f'" `f', replace
    }
    tripcheck code using rateshrink.ado, ///
        tests(test_rateshrink.do) faults(rateshrink_faults.txt)
    assert r(N) == 5 & r(caught) == 5
}
local rc = _rc
cd "`here'"
if `rc' exit `rc'
di "DONE"
