*==============================================================================*
* ch10_sparkta2.do  --  Chapter 10: an offline county map with sparkta2
* Applied Program Evaluation Using Stata  (Booth & Teas)
*------------------------------------------------------------------------------*
* Two sparkta2 maps of the 254 Texas counties, built from the County Health
* Rankings extract that ch04_chr.do saves ($clean/chr2024_tx.dta). Each command
* writes ONE self-contained HTML file into `OUT'. With the -offline- option
* the D3 drawing code and the county boundaries are copied into the file, so
* the page opens with the network off.
*
* PREREQUISITES
*   1. Run ch04_chr.do first (it downloads CHR 2024 and saves the Texas file
*      in $clean; code/clean/chr2024_tx.dta is in the repository).
*   2. Install sparkta2 once (public repo, install verified 2026-11-10):
*        net install sparkta2, ///
*          from("https://raw.githubusercontent.com/ericabooth/sparkta2-stata-public/main/") replace
*      The first call of each kind (county map, district map, chart)
*      downloads the JavaScript and boundary files it needs into your PLUS
*      folder; later calls reuse them.
*==============================================================================*

version 17.0
clear all
set more off

*--- Paths --------------------------------------------------------------------*
* $clean comes from code/00_control.do in the full project; it is set here
* only if missing, so this file also runs standalone from code/.
if "$clean" == "" global clean "`c(pwd)'/clean"
* Globals keep their values for the whole Stata session, so show the
* folders in use: if one points at an older copy of the project, reset it.
display as text "ch10_sparkta2.do: folders in use: clean=$clean"
local OUT "`c(pwd)'/sparkta2_charts"
capture mkdir "`OUT'"
use "$clean/chr2024_tx.dta", clear
assert _N == 254
destring fips, replace            // sparkta2 pads a numeric id to 5 digits
isid fips                         // one row per county; a duplicate breaks the map
* The legend title and the hover-table rows take the variable labels.
label variable uninsured "Uninsured (%)"
label variable childpov  "Children in poverty (%)"
label variable yrslost   "Premature death (YPLL per 100,000)"

*==============================================================================*
* 1. CHOROPLETH -- uninsured rate by county
*------------------------------------------------------------------------------*
* id() is the county FIPS that joins each row to its boundary; name() is the
* hover label. classes(jenks) picks natural breaks and the legend prints the
* cut values. FIGURE: ch10_sp2_county.png
*==============================================================================*
sparkta2 uninsured, id(fips) name(cname)        ///
    type(choropleth) classes(jenks) scheme(blues) ///
    tooltipvars(childpov yrslost)                 ///
    search download datatable                     ///
    title("Uninsured rate by county, CHR 2024 release") ///
    note("Source: County Health Rankings & Roadmaps 2024.") ///
    width(960) height(620) offline noopen         ///
    export("`OUT'/01_county_uninsured.html")

*==============================================================================*
* 2. BIVARIATE -- child poverty against the uninsured rate
*------------------------------------------------------------------------------*
* Two variables and type(bivariate) give a 3 x 3 legend: a county is dark
* when it is high on both measures.
*==============================================================================*
sparkta2 childpov uninsured, id(fips) name(cname) type(bivariate) ///
    search download                                             ///
    title("Child poverty and uninsured rate, Texas counties, CHR 2024 release") ///
    note("Source: County Health Rankings & Roadmaps 2024.")     ///
    width(960) height(620) offline noopen                       ///
    export("`OUT'/02_county_bivariate.html")

display "SPARKTA2_OK"
