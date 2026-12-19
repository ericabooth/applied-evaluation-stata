*==============================================================================*
* ch13_parallel.do  --  Chapter 13: going parallel without losing the log
* It works in a scratch folder, ch13_parallel, under Stata's temporary
* folder, and prints that folder's path, so nothing is written into code/.
* There it writes two small do-files, runs them, and keeps them for the
* parallel launch:
*   boot_worker.do   one chunk of a bootstrap of the tenure coefficient;
*                    arguments: chunk number, replicates, seed; each chunk
*                    writes boot_<chunk>.dta and its own log, boot_<chunk>.log
*   boot_combine.do  stacks the four chunk files and asserts 1,000 replicates
*
* PATTERN 1: split a slow bootstrap across instances. This file runs the four
*   chunks one after another so it works on its own. To run them at once,
*   cd in a shell to the folder this file prints, launch the worker there
*   (swap stata-se for the executable your license installs), then run the
*   combine step:
*     for t in 1 2 3 4; do
*       stata-se -b do boot_worker.do $t 250 $((1000+t)) &
*     done; wait
*     stata-se -b do boot_combine.do
*   Each chunk has its own seed, so the result is the same either way.
*
* PATTERN 2: fan out code review. A shell harness that runs every test file
*   in parallel and judges each by its LOG (batch Stata exits 0 even on error):
*     for f in *.do; do
*       stata-se -b do "$f" >/dev/null 2>&1 &
*     done; wait
*     for f in *.do; do
*       log=${f%.do}.log
*       grep -qE '^r\([0-9]+\);' "$log" \
*          && echo "FAIL $f" || echo "pass $f"
*     done
*==============================================================================*
version 16                     // written for Stata 16 or newer
clear all

*--- the scratch folder: everything below is written there --------------------*
* c(tmpdir) ends with a separator on macOS, so trim it before joining a name.
local home "`c(pwd)'"
local tmp "`c(tmpdir)'"
if inlist(substr("`tmp'", -1, 1), "/", "\") local tmp = substr("`tmp'", 1, strlen("`tmp'") - 1)
local work "`tmp'/ch13_parallel"
capture mkdir "`work'"
quietly cd "`work'"

*--- the worker: one chunk of the bootstrap, saved as its own do-file --------*
* (the backslashes keep the macro names in the file instead of expanding them)
file open w using "boot_worker.do", write replace text
file write w "* boot_worker.do: one chunk of a bootstrap of the tenure" _n
file write w "* coefficient. Arguments: chunk number, replicates, seed." _n
file write w "version 16" _n
file write w "args tag reps seed" _n
file write w "* the four instances share the batch log name boot_worker.log," _n
file write w "* so each chunk also keeps a log of its own" _n
file write w `"log using "boot_\`tag'.log", replace text name(chunk)"' _n
file write w "set seed \`seed'" _n
file write w "sysuse nlsw88, clear" _n
file write w `"postfile buf double b using "boot_\`tag'.dta", replace"' _n
file write w "forvalues r = 1/\`reps' {" _n
file write w "    preserve" _n
file write w "        bsample" _n
file write w "        quietly regress wage tenure grade age" _n
file write w "        post buf (_b[tenure])" _n
file write w "    restore" _n
file write w "}" _n
file write w "postclose buf" _n
file write w `"di "chunk \`tag' done: \`reps' replicates, seed \`seed'""' _n
file write w "log close chunk" _n
file close w

*--- the combine step, also its own do-file ----------------------------------*
file open w using "boot_combine.do", write replace text
file write w "* boot_combine.do: stack the four chunks, read off SE and 95% CI" _n
file write w "version 16" _n
file write w "clear" _n
file write w "forvalues t = 1/4 {" _n
file write w `"    append using "boot_\`t'.dta""' _n
file write w "}" _n
file write w "assert _N == 1000             // 4 workers x 250 replicates" _n
file write w "summarize b" _n
file write w "local se = r(sd)" _n
file write w "_pctile b, p(2.5 97.5)" _n
file write w `"di as result "reps=" _N "  SE=" %5.3f \`se' ///"' _n
file write w `"    "  95%CI=[" %5.3f r(r1) ", " %5.3f r(r2) "]""' _n
file close w
type boot_worker.do
type boot_combine.do

*--- run the four chunks (in parallel from the shell; one by one here) -------*
forvalues t = 1/4 {
    do boot_worker.do `t' 250 `=1000+`t''
}

*--- combine: stack the four files, read off SE and 95% CI -------------------*
do boot_combine.do
* real run: reps=1000  SE=0.019  95%CI=[0.112, 0.187]
assert abs(r(r1) - 0.112) < 0.0005 & abs(r(r2) - 0.187) < 0.0005

* tidy up the chunk files; boot_worker.do and boot_combine.do stay in the
* scratch folder for the parallel launch
forvalues t = 1/4 {
    capture erase "boot_`t'.dta"
}
display as text "boot_worker.do and boot_combine.do are in: `work'"
quietly cd "`home'"
di "DONE"
