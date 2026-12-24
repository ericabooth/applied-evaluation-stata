*==============================================================================*
* ch10_smallmult.do  --  Chapter 10: building interactive charts & infographics
* Builds a "spark wall": six tiny quarterly-wage sparklines for six Texas
* counties, 2019q1-2024q4, from the BLS QCEW open-data CSV files. One panel
* per county, minimal axes, so a reader scans the whole portfolio at a glance.
* This is a direct callback to Chapter 3: every file downloads with
* -import delimited- from a public URL, and no API key is required.
*==============================================================================*
* Globals normally live in code/00_control.do; they are defined here so this
* file runs standalone. Point them at your own project folders.
version 16                     // written for Stata 16 or newer
global raw     "`c(pwd)'/raw"
global clean   "`c(pwd)'/clean"
global figures "`c(pwd)'/figures"
capture mkdir "$raw"
capture mkdir "$clean"
capture mkdir "$figures"

*--- Six Texas metro counties: FIPS codes -------------------------------------*
* Travis(Austin) Harris(Houston) Dallas Bexar(SanAntonio) Tarrant(FtWorth) ElPaso
local counties 48453 48201 48113 48029 48439 48141

*--- Loop county x year x quarter over the QCEW area CSVs ----------------------*
* QCEW posts one CSV per county-year-quarter at a stable URL. -capture- swallows
* a missing quarter (the newest quarters lag) so one 404 skips one quarter in one
* panel, not the whole run. Keep the total private-sector row: own_code 5, industry_code 10.
* The loop below is the one printed in the chapter, line for line.
tempfile master
local first 1
foreach fips of local counties {
  forvalues yr = 2019/2024 {
    forvalues q = 1/4 {
      local url ///
        "https://data.bls.gov/cew/data/api/`yr'/`q'/area/`fips'.csv"
      capture import delimited "`url'", ///
        clear varnames(1) stringcols(1 3)
      if _rc continue
      keep if own_code == 5 & industry_code == "10"
      keep area_fips year qtr avg_wkly_wage
      if `first' save "`master'", replace
      else       append using "`master'"
      save "`master'", replace
      local first 0
    }
  }
}
use "`master'", clear

*--- Build a continuous quarter index for the x-axis --------------------------*
gen tq = yq(year, qtr)
format tq %tq
destring avg_wkly_wage, replace force

*--- The wall as printed in the chapter: one panel per FIPS code -------------*
twoway line avg_wkly_wage tq, ///
    lcolor(navy) lwidth(medthin) ///
    by(area_fips, legend(off) rows(2) ///
       note("Source: BLS QCEW")) ///
    ytitle("") xtitle("") ///
    ylabel(, nogrid labsize(vsmall)) ///
    xlabel(, nogrid labsize(vsmall))
graph export "$figures/ch10_sparkwall.png", ///
    replace width(2400)
* The styled figure below replaces this file with county names as headers.

*--- Label counties for the panel headers -------------------------------------*
gen county = ""
replace county = "Travis (Austin)"      if area_fips=="48453"
replace county = "Harris (Houston)"     if area_fips=="48201"
replace county = "Dallas"               if area_fips=="48113"
replace county = "Bexar (San Antonio)"  if area_fips=="48029"
replace county = "Tarrant (Ft. Worth)"  if area_fips=="48439"
replace county = "El Paso"              if area_fips=="48141"
* A county added to the counties local without a name line above keeps its
* FIPS code as its panel header.
replace county = area_fips if county == ""
sort county tq

*--- Save the analysis-ready panel & report how many rows landed --------------*
save "$clean/qcew_tx_spark_panel.dta", replace
count
di "PANEL_ROWS=" r(N)

*--- The spark wall: one tiny line per county, minimal axes -------------------*
* by() makes the small multiples; we strip the axes to sparkline density so the
* eye reads the shape, not the gridlines. All six panels share one y-scale
* (the by() default), so the gap in wage levels between counties stays visible.
* The title counts the counties and reads the quarter span from the data, so
* a refresh changes only the counties local and the forvalues range.
quietly tabulate county
local ncounty = r(r)
local numwords "one two three four five six seven eight nine ten eleven twelve"
local nword = cond(`ncounty' <= 12, word("`numwords'", `ncounty'), "`ncounty'")
quietly summarize tq
local span = string(r(min), "%tq") + "-" + string(r(max), "%tq")
twoway line avg_wkly_wage tq, lcolor(navy) lwidth(medthin) ///
    by(county, ///
        title("Private-sector weekly wage, `nword' Texas counties, `span'", size(medium)) ///
        note("Source: BLS QCEW quarterly area CSVs (public). All panels share one y-scale.", size(medsmall)) ///
        legend(off) graphregion(margin(l=2 r=6)) rows(2)) ///
    ytitle("") xtitle("") ///
    ylabel(, nogrid labsize(medsmall) angle(0)) ///
    xlabel(, nogrid labsize(medsmall) format(%tqCCYY)) ///
    subtitle(, size(medsmall))
graph export "$figures/ch10_sparkwall.png", replace width(2400)
di "FIGURE_SAVED"
di "DONE"
