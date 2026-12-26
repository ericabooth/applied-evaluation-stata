*==============================================================================*
* ch12_portal.do  --  Chapter 12: publishing self-contained reports & portals
* Applied Program Evaluation Using Stata  (Booth & Teas)
*
* WHAT THIS FILE IS
*   The FULL PROJECT: "one evaluation, one folder." It sketches the whole
*   toolkit end to end -- data in (webapi / googlesheets) -> charts
*   (googlechart online, sparkta2 offline) -> an interactive dashboard
*   (statashiny) -> a Bootstrap-5 report shell (webdoc2) that wraps them all
*   into a single index.html. The googlechart page and the statashiny
*   dashboard load external libraries when opened, so those panels need an
*   internet connection at view time.
*
*   Part A runs the chapter's first listing, the webdoc skeleton. That
*   listing reads an analytic file, $clean/sites.dta, with one row per
*   participant: site (four labeled sites) and completed (0/1). In a real
*   report your own file takes its place; so that the listing runs as
*   printed, Part A first writes a small simulated file of that shape.
*   Part A needs webdoc (see 01_install.do and Chapter 12's box). Under
*   -do- the webdoc lines write nothing; save the listing as its own
*   do-file and build it with -webdoc do- to get report.html.
*
*   Parts B to E hold the chapter's other listings, line for line and in
*   the order the chapter prints them, inside `if 0 { ... }' blocks, so this
*   file never opens a browser tab (the statashiny -open- option does) and
*   never needs the analytic files the Part E sketch names. The listings
*   of Parts B to D run as printed once the packages are installed
*   (statashiny, webdoc, webdoc2; see 01_install.do and Appendix C); a
*   webdoc2 document is built with -webdoc2 file.do-, not -do-. Part E is a
*   sketch, not one continuous example: before each panel, load an analytic
*   file that contains the variables that panel names. The scaffolding
*   section at the bottom, Part F, needs no packages and no network: it
*   builds the portal skeleton and a stamped README so you can see the shape
*   of the deliverable before the tools fill it in.
*
*   WHERE THE FILES GO: the file works in a scratch folder under Stata's
*   temporary folder, ch12_portal, and returns to the starting folder at the
*   end, so nothing is written into code/. The last lines print the path.
*   $clean/sites.dta goes to $clean when 00_control.do has set it, and to
*   the scratch folder's clean/ otherwise.
*
* HOW TO USE
*   Read top to bottom for the pipeline. To scaffold a real portal folder,
*   copy the Paths section and the SCAFFOLD section (Part F) into your own
*   build do-file.
*==============================================================================*

clear all
version 16
set more off
set linesize 90

*--- Paths --------------------------------------------------------------------*
* Work in a scratch folder and come back at the end. c(tmpdir) ends with a
* separator on macOS, so trim it before joining a name.
local home "`c(pwd)'"
local tmp "`c(tmpdir)'"
if inlist(substr("`tmp'", -1, 1), "/", "\") local tmp = substr("`tmp'", 1, strlen("`tmp'") - 1)
local work "`tmp'/ch12_portal"
capture mkdir "`work'"
quietly cd "`work'"
* $clean normally comes from code/00_control.do; set here only if missing.
if "$clean" == "" global clean "`c(pwd)'/clean"
capture mkdir "$clean"
* Globals keep their values for the whole Stata session, so show the
* folders in use: if one points at an older copy of the project, reset it.
display as text "ch12_portal.do: folders in use: clean=$clean figures=$figures"
global portal "`c(pwd)'/site-portal"         // the one folder the client owns
capture mkdir "$portal"
global charts "$portal/charts"               // statashiny/googlechart HTML
capture mkdir "$charts"
global data    "$portal/data"                // inlined json the charts read
capture mkdir "$data"

*--- Version stamp: set ONCE per delivery, reused by every artifact below -----*
global version "v1.3"                         // bump per delivery (see Sec. versioning)


********************************************************************************
* PART A -- the webdoc skeleton (RUNS: needs -webdoc-)
*   A small simulated sites.dta (400 participants in four sites, seed 12),
*   then the chapter's skeleton line for line. Completion is higher at the
*   two urban sites, as the skeleton's closing sentence says.
********************************************************************************
clear
set seed 12
set obs 400
gen byte site = 1 + mod(_n - 1, 4)
label define site 1 "Urban North" 2 "Urban South" 3 "Rural East" 4 "Rural West"
label values site site
gen byte completed = runiform() < cond(site <= 2, .7, .5)
label var completed "Completed the program (0/1)"
save "$clean/sites.dta", replace
display as text "demonstration site file: $clean/sites.dta"

webdoc init report, replace ///
    header(bstheme)

webdoc put <h1>Q3 Site Outcomes</h1>
webdoc put <p>Enrollment and completion by site,
webdoc put rebuilt from the analytic file.</p>

webdoc stlog
    use "$clean/sites.dta", clear
    tabstat completed, by(site) stat(mean n)
webdoc stlog close

graph bar completed, over(site)
webdoc graph

webdoc put <p>Completion is highest at the two
webdoc put urban sites; see the bar above.</p>

webdoc close

* the closing sentence is fixed text: check it against this run's numbers
* (each urban site above each rural site)
forvalues u = 1/2 {
    forvalues r = 3/4 {
        quietly summarize completed if site == `u'
        local mu = r(mean)
        quietly summarize completed if site == `r'
        assert `mu' > r(mean)
    }
}
capture confirm file "report.html"
assert _rc != 0                 // under -do-, webdoc wrote nothing


********************************************************************************
* PART B -- webdoc2: a Bootstrap-5 report shell (DISPLAY-ONLY)
*   webdoc2 wraps Ben Jann's -webdoc-. wdinit opens (and injects the BS5
*   header), wputh1/wput write narrative, wd...wdclose logs a code block,
*   button...buttonclose makes a collapsible one, and `webdoc close' writes
*   the html. Build a webdoc2 file with -webdoc2 file.do-, not -do-. wdimg / wdiframe are the core embed commands: they
*   pull the suite's charts and dashboards into ONE page.
*   Needs the webdoc2 package (Ch12). Save a listing as its own do-file
*   and build it with -webdoc2 name.do-; under -do- it writes nothing.
*   Live example: https://ericabooth.github.io/Webdoc2_Example_Site/
********************************************************************************
if 0 {   // DISPLAY-ONLY: requires -webdoc2- (and -webdoc-)

    * --- quickstart (adapted from the package README) ---
    wdinit quickstart, replace
    wputh1 Quickstart
    wput   Generated from a 14-line do-file by webdoc2.
    wputh2 Run a regression and show it inline
    wd
    sysuse auto, clear
    regress price mpg weight
    wdclose
    wputh2 A second regression, collapsed by default
    button
    sysuse auto, clear
    regress price mpg weight foreign
    buttonclose
    webdoc close

    * --- the embed commands that wrap the suite into one page ---
    * wdimg embeds a static image (an exported Stata graph);
    * wdiframe embeds a whole interactive html (the statashiny
    * dashboard, a googlechart page, or a sparkta2 map) inside
    * a framed panel.
    global portal "`c(pwd)'/site-portal"
    capture mkdir "$portal"
    capture mkdir "$portal/charts"
    copy "$figures/ch10_sparkwall.png" ///
        "$portal/charts/sparkwall.png", replace
    wdinit "$portal/report", replace
    wputh1 Q3 Site Outcomes
    wput   Enrollment and completion from the analytic file.
    wdimg  "charts/sparkwall.png", ///
        caption("Weekly wage by county")
    wdiframe "charts/dashboard.html", ///
        height(640)
    webdoc close

}   // end DISPLAY-ONLY webdoc2


********************************************************************************
* PART C -- statashiny: an interactive dashboard with no server (DISPLAY-ONLY)
*   Workflow is always three moves: init -> add elements -> build.
*   Each element is keyed by an ID; `output()' places a widget, `input()'
*   places a control. `build export()' writes one .html file.
*   Needs the statashiny package (Ch12); kept in -if 0- because -open-
*   opens a browser tab.
*   Live example: https://ericabooth.github.io/StataShiny_Example_Site/
********************************************************************************
if 0 {   // DISPLAY-ONLY: requires -statashiny-

    * --- minimal example (as in the package README) ---
    sysuse auto, clear
    collapse (mean) price mpg weight length (count) n=price, by(foreign)

    statashiny, title("Auto Summary Table") replace     // 1. init the dashboard
    statashiny autotab, output(table) ///                // 2. add a searchable table
        label("Descriptives by Origin") ///
        vars(foreign price mpg weight length n)
    statashiny, build export("dashboard.html") open      // 3. build the html

    * --- richer version: value cards + a number input ---
    sysuse auto, clear
    summarize price, meanonly
    local p = round(r(mean))
    summarize mpg, meanonly
    local m = round(r(mean), .1)
    collapse (mean) price mpg (count) n=price, by(foreign)

    statashiny, title("Auto Outcomes") replace           // init
    * value cards: one headline number each (filled by calc() below)
    statashiny meanprice, output(val) ///
        label("Mean price") prefix("$")
    statashiny meanmpg,   output(val) ///
        label("Mean mpg")
    * a searchable table of the rows
    statashiny tbl, output(table) ///
        label("Means by origin") vars(foreign price mpg n)
    * a number input; it filters nothing until calc() JavaScript reads it
    statashiny mpgcut, input(num) label("MPG cutoff") ///
        val(20) min(10) max(40) step(1)
    * calc() JavaScript writes the Stata-computed means into the cards
    statashiny, calc( ///
        "document.getElementById('meanprice').innerHTML = `p';")
    statashiny, calc( ///
        "document.getElementById('meanmpg').innerHTML = `m';")
    statashiny, build ///                                 // build one .html
        export("dashboard.html") open

}   // end DISPLAY-ONLY statashiny


********************************************************************************
* PART D -- the footer stamp of the versioning section (DISPLAY-ONLY)
*   The webdoc put lines go inside a webdoc or webdoc2 document, before
*   -webdoc close-; on their own they have no open document to write to.
********************************************************************************
if 0 {   // DISPLAY-ONLY: belongs inside a webdoc or webdoc2 document

    * --- the footer stamp (versioning section) ---
    * These lines go inside a webdoc document, before -webdoc close-.
    * set once per delivery, at the top of the build:
    global version "v1.3"

    * stamp the report footer at build time:
    webdoc put <hr>
    webdoc put Version $version, built $S_DATE.
    webdoc put Rebuild: git checkout $version, then
    webdoc put webdoc2 600_report.do.
    webdoc close

}   // end DISPLAY-ONLY footer stamp


********************************************************************************
* PART E -- THE FULL PROJECT: one evaluation, one folder (DISPLAY-ONLY sketch)
*   The whole suite in sequence.
*   Guarded because it needs the whole suite installed and (for the live
*   ones) network + OAuth. webapi/googlesheets/googlechart/statashiny/webdoc2/
*   sparkta2 install as 01_install.do shows.
********************************************************************************
if 0 {   // DISPLAY-ONLY: full-suite orchestration

    * The four listings of the chapter's full project, line for line. Before each
    * chart, load the analytic file that contains its variables (the chapter says
    * so): the CDC extract pulled in stage 1 has no uninsured or completion rates.
    * A live team sheet (Ch11, needs OAuth, Appendix A) can replace stage 1:
    *   googlesheets import using "$SS", sheet("CHR states 2025") firstrow clear

    * 1. INGEST: public JSON in one line (no API key needed)
    webapi get using ///
        "https://data.cdc.gov/resource/bi63-dtpu.json", ///
        params("year=2017|cause_name=All causes") clear

    * 2a. CHART online: googlechart interactive page
    import delimited using ///
        "`c(pwd)'/data/chr_states_2025.csv", varnames(1) clear
    googlechart uninsured, name(geo_code) type(geo) ///
        georegion("US") georesolution("us-states") ///
        scheme(blues) download datatable ///
        title("Uninsured rate by state, CHR 2025 release") ///
        noopen export("$charts/geo_uninsured.html")

    * 2b. CHART offline: sparkta2 county map
    * (load your county file first: fips, county, completed)
    sparkta2 completed, id(fips) name(county) ///
        type(choropleth) scheme(blues) ///
        offline noopen ///
        export("$charts/county_map.html")

    * 3. INTERACTIVE: statashiny drill-down dashboard
    use "$clean/sites.dta", clear
    summarize completed, meanonly
    local rate = round(100*r(mean), .1)
    collapse (mean) completed, by(site)
    replace completed = 100*completed
    label variable completed "Completed (%)"
    statashiny, title("Site Outcomes") replace
    statashiny cards, output(val) ///
        label("Completion") suffix("%")
    statashiny tbl, output(table) label("By site") ///
        vars(site completed)
    statashiny, calc( ///
        "document.getElementById('cards').innerHTML = `rate';")
    statashiny, build export("$charts/dashboard.html")

    * 4. WRAP: webdoc2 assembles the one page
    wdinit "$portal/index", replace
    wputh1 Q3 Site Outcomes
    wput   Rebuilt from the analysis on $S_DATE.
    wputh2 Interactive dashboard
    wdiframe "charts/dashboard.html", height(640)
    wputh2 Uninsured by state
    wdiframe "charts/geo_uninsured.html", height(600)
    wputh2 Completion by county (offline map)
    wdiframe "charts/county_map.html", height(680)
    webdoc put <hr>
    wput Version $version, built $S_DATE.
    webdoc close

    * --- 5. (optional) PUBLISH to GitHub Pages ------------------------------*
    * The folder is already a website. To give the client a link, push
    * $portal to a repo and enable Pages (both example sites host this way):
    *   cd "$portal"
    *   git init && git add . && git commit -m "portal $version"
    *   git branch -M main
    *   git remote add origin <repo-url>
    *   git push -u origin main
    * then turn on Pages in the repo settings. Nothing here needs a server.

}   // end DISPLAY-ONLY full project


********************************************************************************
* PART F -- SCAFFOLD (TESTABLE: no packages, no network)
*   Builds the empty portal skeleton and a stamped README + landing page, so
*   the folder's shape exists before the tools above fill it. Parts A and F are
*   the two parts that run.
********************************************************************************

* stamp the folder name with the delivery version (Sec. versioning):
local stamped "`c(pwd)'/site-portal-$version"
capture mkdir "`stamped'"
capture mkdir "`stamped'/charts"
capture mkdir "`stamped'/data"

* a minimal landing page carrying the visible version-and-date stamp:
tempname idx
file open `idx' using "`stamped'/index.html", write replace
file write `idx' "<!doctype html><html><head>" _n
file write `idx' "<meta charset='utf-8'>" _n
file write `idx' "<title>Site Evaluation Portal</title>" _n
file write `idx' "</head><body>" _n
file write `idx' "<h1>Site Evaluation Portal</h1>" _n
file write `idx' "<p>Version $version, built $S_DATE.</p>" _n
file write `idx' "<ul>" _n
file write `idx' "<li><a href='report.html'>Narrative report</a></li>" _n
file write `idx' "<li><a href='charts/dashboard.html'>Dashboard</a></li>" _n
file write `idx' "</ul>" _n
file write `idx' "</body></html>" _n
file close `idx'

* placeholder pages, so the landing page's two links open before the full
* build (Parts A to E) writes the real report and dashboard:
foreach p in report.html charts/dashboard.html {
    local back = cond(strpos("`p'", "/"), "../index.html", "index.html")
    tempname ph
    file open `ph' using "`stamped'/`p'", write replace
    file write `ph' "<!doctype html><html><head><meta charset='utf-8'>" _n
    file write `ph' "<title>Not built yet</title></head><body>" _n
    file write `ph' "<p>The full build of ch12_portal.do writes this page.</p>" _n
    file write `ph' "<p><a href='`back''>Back to the portal</a></p>" _n
    file write `ph' "</body></html>" _n
    file close `ph'
}

* a README that records the rebuild instruction (the auditor's stamp):
tempname rd
file open `rd' using "`stamped'/README.md", write replace
file write `rd' "# Site Evaluation Portal ($version)" _n _n
file write `rd' "Built $S_DATE from ch12_portal.do." _n _n
file write `rd' "Rebuild: git checkout $version, then run" _n
file write `rd' "ch12_portal.do end to end." _n
file close `rd'

display as text "Scaffolded portal at: `stamped'"
display as text "Open index.html in any browser -- no server needed."

* back to the folder the file started in
quietly cd "`home'"

* end of ch12_portal.do
