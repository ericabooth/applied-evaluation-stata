*==============================================================================*
* ch13_tripwires.do  --  Chapter 13: checks that test themselves
* (a) the guard: a signature of the raw data, saved once and confirmed
*     before every run
* (b) tripcheck on the raw-data checks in 110_checks.do: eight defects
*     planted one at a time; two are missed until the wage check gets a range
* (c) driftcheck on the twenty notes with checked barrier codes: the later
*     batch agrees on 16 of 20 and stops the run
* Needs: tripcheck and driftcheck (both on SSC). 01_install.do
* installs both, and the lines below install either one if it is missing.
* Works in a scratch folder, ch13_tripwires, under Stata's temporary folder,
* so it leaves nothing in code/, and returns to the folder you started in,
* also when a line fails.
*==============================================================================*
version 16                     // written for Stata 16 or newer
clear all
set more off

local gh "https://raw.githubusercontent.com/ericabooth"
foreach pkg in tripcheck driftcheck {
    capture which `pkg'
    if _rc capture noisily ssc install `pkg', replace
    if _rc net install `pkg', from("`gh'/`pkg'-stata-public/main/") replace
}

* c(tmpdir) ends with a separator on macOS, so trim it before joining a name.
local here "`c(pwd)'"
local tmp "`c(tmpdir)'"
if inlist(substr("`tmp'", -1, 1), "/", "\") local tmp = substr("`tmp'", 1, strlen("`tmp'") - 1)
local work "`tmp'/ch13_tripwires"
capture mkdir "`work'"
cd "`work'"
display as text "working in `work'"

capture noisily {

    *--- (a) The guard -----------------------------------------------------------*
    * once, when the raw data arrive (a rerun of this file removes the old
    * signature first, because datasignature will not overwrite it)
    capture erase raw_nlsw88.dtasig
    sysuse nlsw88, clear
    datasignature set, saving(raw_nlsw88)

    * 000_guard.do  (the control file runs it first)
    sysuse nlsw88, clear
    datasignature confirm using raw_nlsw88

    * the guard stops a run when the raw data change
    replace wage = wage + 1 in 1
    capture noisily datasignature confirm using raw_nlsw88
    assert _rc == 9

    *--- (b) tripcheck on the raw-data checks -------------------------------------*
    * 110_checks.do, as printed
    file open f using "110_checks.do", write replace text
    file write f "* 110_checks.do  (checks on the raw data)" _n
    file write f "isid idcode" _n
    file write f "assert _N == 2246" _n
    file write f "assert wage > 0" _n
    file write f "assert inlist(married, 0, 1)" _n
    file close f

    sysuse nlsw88, clear
    tripcheck data using 110_checks.do, auto vars(wage)
    assert r(N) == 8 & r(caught) == 6
    assert "`r(missedlist)'" == "4 5"

    * the wage line with a range: all eight defects are caught
    file open f using "110_checks.do", write replace text
    file write f "* 110_checks.do  (checks on the raw data)" _n
    file write f "isid idcode" _n
    file write f "assert _N == 2246" _n
    file write f "assert inrange(wage, 1, 50)" _n
    file write f "assert inlist(married, 0, 1)" _n
    file close f
    tripcheck data using 110_checks.do, auto vars(wage)
    assert r(N) == 8 & r(caught) == 8

    * the extract's wage range that the text quotes
    summarize wage
    assert r(min) > 1 & r(min) < 1.01
    assert r(max) > 40.7 & r(max) < 41

    *--- (c) driftcheck on the notes with checked codes -------------------------*
    net get driftcheck, from("`gh'/driftcheck-stata-public/main/") replace

    * once: the twenty notes with checked codes
    import delimited using driftcheck_key.csv, clear
    driftcheck freeze using notes_ref, replace ///
        note("barrier codes checked by hand, p03.txt")

    * each new batch: the codes the LLM returned this time
    import delimited using driftcheck_rerun.csv, clear
    capture noisily driftcheck labels barrier using notes_ref, id(id) ///
        minagree(0.95)
    assert _rc == 9
    driftcheck labels barrier using notes_ref, id(id) minagree(0.95) nostop
    assert r(same) == 16 & r(changed) == 3 & r(missing) == 1
    assert abs(r(agree) - 0.80) < 1e-12
    assert abs(r(kappa) - 0.801) < 0.0005
}
local rc = _rc
cd "`here'"
if `rc' exit `rc'
di "DONE"
