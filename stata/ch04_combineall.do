* ch04_combineall.do -- stack two vintages whose column names changed.
* The two blocks printed in Chapter 4 ("When column names change between
* years"), run as printed, then the third vintage of Exercise 6.
* Requires: combineall, from SSC:
*   ssc install combineall, replace
* Works in a temporary folder, so it leaves nothing in code/, and returns to
* the starting folder at the end.
clear all
set varabbrev off
version 16.0
local start "`c(pwd)'"

* c(tmpdir) ends with a separator on macOS, so trim it before joining a name.
local tmp "`c(tmpdir)'"
if inlist(substr("`tmp'", -1, 1), "/", "\") local tmp = substr("`tmp'", 1, strlen("`tmp'") - 1)
local work "`tmp'/ch04_combineall"
capture mkdir "`work'"
cd "`work'"
* start clean, so a rerun matches a first run
foreach f in cars_2019 cars_2020 cars_2021 {
    capture erase "cars/`f'.csv"
}
capture erase "built/cars_panel.dta"
capture erase "map.csv"

* ---- block 1, as printed: build the inputs ----------------------------------
sysuse auto, clear
capture mkdir cars
capture mkdir built
export delimited using "cars/cars_2019.csv", replace
rename price price_usd
export delimited using "cars/cars_2020.csv", replace
file open map using "map.csv", write replace
file write map "oldname,newname,firstyear,lastyear" _n
file write map "price_usd,price,2020," _n
file close map

* ---- block 2, as printed: stack them ----------------------------------------
combineall using "built/cars_panel",        ///
    cmethod(append) directory("cars/")      ///
    map("map.csv") replace
use "built/cars_panel.dta", clear
char list price[source]
tabulate year

* the claims the text makes about this output
assert _N == 148
count if year == 2019
assert r(N) == 74
count if year == 2020
assert r(N) == 74
assert "`: char price[source]'" == "price_usd (cars_2020.csv, 2020)"
assert !missing(price)

* ---- Exercise 6: a third vintage --------------------------------------------
sysuse auto, clear
rename price price_usd
rename mpg mpg_city
export delimited using "cars/cars_2021.csv", replace
file open map using "map.csv", write append
file write map "mpg_city,mpg,2021," _n
file close map
* rerun the second block as printed, then read the new source
combineall using "built/cars_panel",        ///
    cmethod(append) directory("cars/")      ///
    map("map.csv") replace
use "built/cars_panel.dta", clear
char list price[source]
tabulate year
char list mpg[source]
assert _N == 222
assert !missing(price) & !missing(mpg)
assert "`: char mpg[source]'" == "mpg_city (cars_2021.csv, 2021)"

cd "`start'"
di "CH04_COMBINEALL_OK"
