*==============================================================================*
* 00_control.do  --  Master control file
* Applied Program Evaluation Using Stata  (Booth & Teas)
*
* WHY THIS FILE EXISTS
*   One place to set every path and preference for the whole project. Change the
*   root once, here, and every downstream do-file follows. Flip run_all to 1 to
*   rebuild the project end to end, in order, from raw download to final figure.
*
* HOW TO USE
*   1. Edit the single global "root" below to point at this project folder.
*   2. Run this file once at the start of a session to load the paths, OR
*   3. Set run_all to 1 to run the main chapter do-files in order. A few run
*      on their own (listed under section 4).
*==============================================================================*

clear all
version 18                     // pin the language version so code behaves the same next year
set more off                   // never pause for -more-
set varabbrev off              // abbreviations invite silent errors; require full names
set linesize 90

*--- 1. THE ONE PLACE YOU EDIT: the project root -----------------------------*
global root "REPLACE/WITH/YOUR/PATH"     // <-- EDIT THIS ONE LINE

*--- 2. Standard subfolders (derived from root; leave these alone) ------------*
global raw     "$root/raw"        // untouched downloads live here
global clean   "$root/clean"      // analysis-ready datasets
global code    "$root/code"       // the do-files (this folder)
global output  "$root/output"     // logs and tables
global figures "$root/figures"    // exported graphs

* Stop here, not three do-files later, if the root line was not edited.
mata: st_local("ok", strofreal(direxists("$root")))
if !`ok' {
    display as error "root does not exist: $root"
    exit 601
}

* Create any missing folder (safe to run every time).
foreach f in raw clean output figures {
    capture mkdir "${`f'}"
}

*--- 3. Project-wide preferences ----------------------------------------------*
set scheme stcolor                 // one graphics style project-wide (Stata's default since 18)
* Frozen package copies (Chapter 2, "Keeping package versions fixed"): Stata
* searches $root/ado before the machine's own installs. The folder may stay
* empty until you freeze the toolchain at a milestone.
adopath ++ "$root/ado"   // project ados win first
quietly mata: mata mlib index  // find Mata libraries stashed there
* The ten commands kept in subfolders of code/ (Appendix C). Run this file
* from code/, as code/README.md says, so c(pwd) is code/.
foreach t in reachcheck surveypull nonresponse loebias ///
    surveytracker likertscale ai_privacy_gate llmsieve ///
    faircheck rawsweep {
    adopath ++ "`c(pwd)'/`t'"
}

*--- 4. Optional: run the whole pipeline, in order ----------------------------*
* Leave at 0 to just load these globals. Flip to 1 to rebuild everything.
local run_all 0     // flip to 1 to rebuild everything
if `run_all' {
    do "$code/01_install.do"
    do "$code/ch01_reach.do"
    do "$code/ch02_benchmark.do"
    * ch02_projectbuilder.do builds demo projects; run it on its own:
    * do "$code/ch02_projectbuilder.do"
    do "$code/20_ch03_apis.do"
    do "$code/ch03_webapi.do"
    do "$code/ch03_educationdata.do"
    do "$code/ch03_getcensus.do"        // skips with a message if no censuskey
    do "$code/ch03_bls_unemployment.do"
    do "$code/ch04_chr.do"
    do "$code/ch05_monitoring.do"
    do "$code/ch06_longitudinal.do"
    do "$code/ch07_trust.do"
    do "$code/ch08_did.do"
    do "$code/ch08_oaxaca.do"
    do "$code/ch09_graphs.do"
    do "$code/ch10_smallmult.do"
    do "$code/ch10_googlechart.do"
    capture which sparkta2              // optional package (01_install.do)
    if !_rc do "$code/ch10_sparkta2.do"
    do "$code/ch11_tables.do"
    do "$code/ch11_googlesheets.do"
    do "$code/ch12_portal.do"
    capture which dashboardbuilder      // optional package (01_install.do)
    if !_rc do "$code/ch12_dashboardbuilder.do"
    do "$code/ch13_backbone.do"
    do "$code/ch13_parallel.do"
    do "$code/ch13_validation.do"
    do "$code/ch14_kanon.do"
    do "$code/ch15_bench.do"
    do "$code/ch15_deposit.do"
}
* Run these on their own, each from code/:
* - ch02_projectbuilder.do, ch04_combineall.do, ch05_datadictionary.do,
*   ch05_surveymap.do, ch06_mergemap.do, and ch06_provenance.do build demo
*   projects and files in a temporary folder, then return to code/.
* - ch04_convert.do writes a practice partner drop and an R file into $raw,
*   which a real project's raw/ should not hold, and needs R for its last step.
* - ch05_demo_inputs.do writes its demo files to the current folder.
* - ch15_examples.do points PLUS at a throwaway folder while it installs the
*   dsload package, and it starts with clear all.
* - ch06_frames.do, ch06_reshapehelper.do, ch08_subgroups.do,
*   ch13_claims.do, and ch13_injection_gate.do are stand-alone examples.
* - capstone_chr.do (Appendix E) downloads its own file.
* - ch04_stream.do needs Python 3 with ijson and an internet connection.
* - ch13_tripwires.do works in a temporary folder and needs tripcheck and
*   driftcheck.
* - app_driftcheck.do draws the figures of Appendix F.
