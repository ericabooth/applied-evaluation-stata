*==============================================================================*
* ch03_bls_unemployment.do  --  Chapter 3: state unemployment without an API key
* Pulls the monthly unemployment rate for Texas, California, and New York,
* 2016-2025, from the BLS Local Area Unemployment Statistics (LAUS) API with
* -webapi-, stacks the three replies into one long panel, and saves it.
* No key: the public (v1) API allows 25 requests a day and 10 years per
* request. These are the same series FRED republishes as TXUR, CAUR, NYUR.
* One-time install: ssc install webapi  (needs python3 on the PATH; python on Windows)
*==============================================================================*
* Globals normally live in code/00_control.do; they are defined here only if
* missing, so this file also runs on its own from the code/ folder.
if "$clean" == "" global clean "`c(pwd)'/clean"
capture mkdir "$clean"
* Globals keep their values for the whole Stata session, so show the
* folders in use: if one points at an older copy of the project, reset it.
display as text "ch03_bls_unemployment.do: folders in use: clean=$clean"

version 16
set varabbrev off

*--- The printed block (Section "Downloading BLS economic series") ----------*
* Monthly unemployment rate, 2016-2025: Texas, California, New York.
* LAUS series ID: LASST + state FIPS + 0000000000003 (rate, seas. adjusted).
local url "https://api.bls.gov/publicAPI/v1/timeseries/data/"
local yrs `""startyear":"2016","endyear":"2025""'
tempfile panel
clear
save "`panel'", emptyok
foreach s in 48 06 36 {
    local id "LASST`s'0000000000003"
    webapi post using "`url'", records("Results.series.0.data") ///
        body(`"{"seriesid":["`id'"],`yrs'}"') clear
    generate str2 statefips = "`s'"
    append using "`panel'"
    save "`panel'", replace
}
generate mdate = ym(year, real(substr(period, 2, 2)))
format mdate %tm
destring value, generate(urate) force
keep statefips mdate urate
order statefips mdate urate
sort mdate statefips
list if inlist(mdate, tm(2020m4), tm(2025m10)), sepby(mdate) noobs abbreviate(9)

*--- Checks before the panel is trusted -----------------------------------------*
assert _N == 360                        // 3 states x 120 months
count if missing(urate)
assert r(N) == 3                        // October 2025: no BLS estimate (see text)
assert missing(urate) == (mdate == tm(2025m10))
label variable urate "Unemployment rate, seasonally adjusted (BLS LAUS)"
label variable mdate "Month"
note: Pulled from the BLS LAUS API on `c(current_date)'; BLS revises past months.
save "$clean/laus_state_unemployment.dta", replace
di "DONE"
