*==============================================================================*
* ch13_backbone.do  --  Chapter 13: Stata as the backbone for LLM work
* Demonstrates the "propose -> run in batch -> the log (with assert) decides"
* loop. Run this from the shell, in the code/ folder, so the run is real and
* logged (swap stata-se for the executable your license installs):
*     stata-se -b do ch13_backbone.do
* (a) the 120_clean.do step with its tripwires
* (b) test_options.do: the option-name test of "Testing for the machines
*     you do not have"
* (c) writes test_paths.do, the short test the chapter runs from the shell
*     with the home and temporary folders pointed at scratch folders. It
*     goes to a folder under Stata's temporary folder, ch13_paths, so
*     nothing is written into code/; the run prints the folder's path.
*==============================================================================*
version 16                     // written for Stata 16 or newer
clear all

*--- (a) A step the LLM proposed, made trustworthy by tripwires ---------------*
* assert statements are one-line contracts: state what must be true, and if it
* is not, Stata halts with r(9) instead of continuing with wrong data.
* 120_clean.do
sysuse nlsw88, clear
gen byte lowpay = wage < 5 if !missing(wage) // LLM's step
assert !missing(lowpay)         // no silent missings
assert inlist(lowpay, 0, 1)     // strictly binary
isid idcode                     // still one row per worker
count if lowpay
assert r(N) == 757      // expected count, per checklist
di as result "STEP 120 PASSED"
* The expected count is justified in TODO.md; the log, not the LLM, confirms
* it. While drafting the book, the first two guesses (132, then 278) each hit
* this tripwire. Replay them: each prints "assertion is false" and fails
* with r(9). Typed alone, as in the chapter, the r(9); line follows the
* message; here capture noisily keeps the run going, and the next line
* checks the return code.
capture noisily assert r(N) == 132
assert _rc == 9
capture noisily assert r(N) == 278
assert _rc == 9
assert r(N) == 757              // the true count

*--- (b) test_options.do: run it under every Stata version you have ----------*
* The printed test ends with rcof, which stops the run on Stata 16.1. Here
* capture noisily keeps the file going, so the log shows the result on any
* release: the PASS line on StataNow 19.5, rc 9 on Stata 16.1.
capture program drop optdemo
program define optdemo
    syntax , [PLOT2STyle]
    display as text "option accepted"
end
capture noisily rcof "noisily optdemo, plot2style" == 0
if _rc == 0 display as result "PASS: the option is accepted"
else display as result "Stata " c(stata_version) " rejects plot2style (rc " _rc ")"

* The fix: every letter after the minimum abbreviation in lowercase.
capture program drop optdemo2
program define optdemo2
    syntax , [PLOT2style]
    display as text "option accepted"
end
rcof "noisily optdemo2, plot2style" == 0
display as result "PASS: PLOT2style is accepted on every release"

*--- (c) test_paths.do: where tempfiles and saves to ~ land ------------------*
* This part writes the test file to a scratch folder, ch13_paths, under
* Stata's temporary folder, and prints that folder's path. The chapter then
* runs it from a shell in that folder (macOS or Linux):
*     cd "<the path printed below>"
*     mkdir -p fakehome "tmp dir"
*     HOME="$PWD/fakehome" TMPDIR="$PWD/tmp dir/" stata-se -b do test_paths.do
* In test_paths.log, the tempfile path should name "tmp dir", and the save
* to ~ should write fakehome/test_paths_probe.dta, not a file in your home.
* c(tmpdir) ends with a separator on macOS, so trim it before joining a name.
local tmp "`c(tmpdir)'"
if inlist(substr("`tmp'", -1, 1), "/", "\") local tmp = substr("`tmp'", 1, strlen("`tmp'") - 1)
local paths "`tmp'/ch13_paths"
capture mkdir "`paths'"
* (the backslashes keep the macro names in the file instead of expanding them)
file open tp using "`paths'/test_paths.do", write replace text
file write tp "* test_paths.do: where do tempfiles and saves to ~ land?" _n
file write tp "version 16" _n
file write tp `"display "tmpdir: \`c(tmpdir)'""' _n
file write tp "tempfile t" _n
file write tp "sysuse auto, clear" _n
file write tp `"save "\`t'""' _n
file write tp `"display "tempfile: \`t'""' _n
file write tp `"save "~/test_paths_probe.dta", replace"' _n
file write tp `"display "PASS: test_paths.do finished""' _n
file close tp
type "`paths'/test_paths.do"
display as text "test_paths.do is in: `paths'"

di "DONE"
