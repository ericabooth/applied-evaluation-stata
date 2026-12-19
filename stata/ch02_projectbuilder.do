*==============================================================================*
* ch02_projectbuilder.do  --  Chapter 2: scaffolding a project in one command
* Applied Program Evaluation Using Stata  (Booth & Teas)
*
* projectbuilder builds the folder tree, the numbered do-file pipeline, and a
* documentation site for a data project. It supports the two ways a project
* actually starts:
*
*   METHOD A  the data already exists (a folder of files, or a source URL)
*   METHOD B  scaffold now, data later; rerun with -rebuild- on every refresh
*
* Everything below runs offline on small synthetic files (typed in, or made
* from sysuse auto). Nothing here needs a key. Method B gives a placeholder
* URL on the reserved .example domain, which never resolves: the download
* attempt fails, and the fetch is written into 100_data_download.do instead.
*
* It also runs the chapter's -rebuild- call, the dated-log lines, and the
* tracking-spine fragment inside the CountyBudgets demo project.
*
* Install once (projectbuilder is on SSC as of 2026-07):
*   ssc install projectbuilder
* Optional, and used automatically when present (each step degrades gracefully):
*   ssc install combineall
*   ssc install convertanything
*   ssc install descsave                       // Excel codebook in 300_labels.do
*==============================================================================*
version 16                     // written for Stata 16 or newer
clear all
set more off

*--- A sandbox to build in; everything below stays inside it -----------------*
* Built in Stata's own temporary directory so this file never leaves anything
* in your project folder, and cleared first so the file is rerunnable:
* -projectbuilder- refuses to overwrite an existing project (error 602), which
* is the guard Chapter 2 describes, so a leftover demo would stop a second run.
* The file starts from the folder you run it in and returns there at the end,
* so the next do-file in the same session still runs from code/.
local home "`c(pwd)'"
local demo "`c(tmpdir)'/projectbuilder_demo"
* direxists() works on every OS; confirm file "dir/." fails on Windows.
mata: st_local("isdir", strofreal(direxists(st_local("demo"))))
if `isdir' {
    if lower("`c(os)'") == "windows" {
        local wdemo : subinstr local demo "/" "\", all   // cmd reads / as a switch
        shell rmdir /s /q "`wdemo'"
    }
    else shell rm -rf "`demo'"
}
capture mkdir "`demo'"
cd "`demo'"

*==============================================================================*
* THE BOOK'S WORKED EXAMPLE (Section "A worked example: the folder of
* spreadsheets a partner sent") -- the exact call printed in Chapter 2.
*------------------------------------------------------------------------------*
* Two synthetic county-budget CSVs, one per fiscal year, in a folder called
* drop/ inside the working directory. data("drop") is read relative to it.
*==============================================================================*
capture mkdir "`demo'/drop"
clear
input str12 dept double total_spend
"Health"      1250000
"Parks"        640000
"Libraries"    410000
"Transport"   2300000
end
gen int fy = 2024
export delimited using "`demo'/drop/budget_fy2024.csv", replace
replace fy = 2025
replace total_spend = round(total_spend*1.03)
export delimited using "`demo'/drop/budget_fy2025.csv", replace
clear
projectbuilder CountyBudgets,                 ///
    data("drop")                              ///
    description("County budget CSVs, one per FY") ///
    outcomes(total_spend) over(dept)          ///
    publicfacing(unsure)
return list

* The refresh call of Section "Refreshing the project later with one call".
* It reconverts 01_raw/, reappends the analytic file, and sets r(rebuilt) to
* 1 because the project already exists.
projectbuilder CountyBudgets, rebuild
display as result "CountyBudgets: rebuilt = " r(rebuilt)

*==============================================================================*
* LOGGING AND THE TRACKING SPINE (Sections "Logging every run to leave a
* paper trail" and "Keeping a tracking spine to record your decisions")
*------------------------------------------------------------------------------*
* The lines a stage do-file opens and closes with, run here as the 200_clean
* stage of the new project: $output points at its 03_output/ folder for this
* section only. The spine gets its header row once, then one row per run.
*==============================================================================*
local output_was "$output"
global output "`demo'/CountyBudgets/03_output"
local today : display %tdCY-N-D date("$S_DATE", "DMY")
capture log close mylog
log using "$output/clean_`today'.log", name(mylog) replace text

capture confirm file "$output/spine.csv"
local new = _rc                // nonzero: no spine yet
file open spine using "$output/spine.csv", write append
if `new' file write spine ///
    "date,stage,item,decision,evidence,status" _n
file write spine ///
    "`today',200_clean,duplicate ids," ///
    "kept latest per id,dedup_check.log,open" _n
file close spine

capture log close mylog
type "$output/spine.csv"
global output "`output_was'"

*==============================================================================*
* METHOD A -- the data already exists on disk
*------------------------------------------------------------------------------*
* A partner drops a folder of yearly CSVs on you. Point projectbuilder at it:
* it copies them into 01_raw/, converts them to .dta in 01_raw/_converted/
* (convertanything), appends them into 02_cleaned/ (combineall), and writes the
* documentation site. One command, and the project is real.
*==============================================================================*
capture mkdir "`demo'/incoming"
sysuse auto, clear
keep make price mpg weight foreign
export delimited using "`demo'/incoming/cars_2019.csv", replace
replace price = round(price*1.04)
export delimited using "`demo'/incoming/cars_2020.csv", replace

projectbuilder CarPrices,                                        ///
    data("`demo'/incoming")                                      ///
    description("Dealer price extracts, one file per model year") ///
    topic("prices, vehicles") publicfacing(unsure)               ///
    timeline("annual, each October")                             ///
    outcomes(price) over(foreign)                                ///
    descsave

display as result "Method A: raw files = " r(nraw) ///
    "; converted = " r(nconverted) "; project at " r(path)

*==============================================================================*
* METHOD B -- scaffold now, data later, rebuild on every refresh
*------------------------------------------------------------------------------*
* More often you open the project before the agency sends anything. Scaffold
* the empty shell, put the request in motion, and when the files land you drop
* them into 01_raw/ and rerun with -rebuild-. That single command re-converts,
* re-appends, and regenerates the docs. Every quarterly refresh is one rebuild.
*==============================================================================*
projectbuilder VendorFeed,                                       ///
    description("Monthly vendor extract; agency emails the file") ///
    url("https://data.agency.example/monthly.csv")               ///
    topic("procurement") publicfacing(no) timeline("monthly")

display as result "Method B: scaffolded empty, raw files = " r(nraw)

* ... weeks pass; the first extract arrives. Drop it into 01_raw/ ...
sysuse auto, clear
keep make price mpg
export delimited using "`demo'/VendorFeed/01_raw/vendor_2026m01.csv", replace

* ... and rebuild. Nothing you edited in _code/ is touched.
projectbuilder VendorFeed, rebuild
display as result "Method B after 1st drop: raw = " r(nraw) ///
    "; rebuilt = " r(rebuilt)

* Next month's file is just another drop and another rebuild.
sysuse auto, clear
keep make price mpg
replace price = round(price*1.02)
export delimited using "`demo'/VendorFeed/01_raw/vendor_2026m02.csv", replace
projectbuilder VendorFeed, rebuild
display as result "Method B after 2nd drop: raw = " r(nraw)

*--- What you get either way --------------------------------------------------*
* 01_raw/            the files exactly as they arrived, never edited
* 01_raw/_converted/ one .dta per raw file (convertanything)
* 02_cleaned/        the appended analytic file (combineall)
* _code/             000_control.do + the numbered 100..600 pipeline
* _documentation/    Readme.md and website/index.html, stamped and rebuilt
*
* The generated 300_labels.do exports an Excel codebook with descsave. Its
* commented-out srctag/srcfind block, once you switch it on, tags each
* variable with the raw-data folder it came from, so a year from now you can answer
* "where did this number come from?" without opening a spreadsheet.

cd "`home'"
display as result "Done. Open " ///
    "`demo'/VendorFeed/_documentation/website/index.html"
