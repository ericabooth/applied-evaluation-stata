*==============================================================================*
* ch03_webapi.do  --  Chapter 3: JSON APIs in one line with webapi
* Every request here hits a live PUBLIC endpoint with NO API key.
* webapi shells out to the python3 already on your system path (python on
* Windows) and uses only Python's standard library: no pip install, and no
* Stata-Python configuration. Needs Stata 16 or later.
*
* Install once (on SSC):
*   ssc install webapi
*==============================================================================*
version 16                     // written for Stata 16 or newer

*--- 1. A public JSON array: nesting flattens automatically --------------------*
* address.city in the JSON arrives as the column addresscity.
webapi get using ///
    "https://jsonplaceholder.typicode.com/users", clear
describe, short
list id name addresscity in 1/3, noobs

*--- 2. Real health data without an API key: CDC national mortality (Socrata JSON) --------*
webapi get using ///
    "https://data.cdc.gov/resource/bi63-dtpu.json", ///
    params("year=2017|cause_name=All causes") clear
di "rows=" r(nrows) "  http=" r(http)
destring deaths, replace
gsort -deaths
list state deaths in 1/5, noobs

*--- 3. The $ trap: Socrata SoQL options start with $, which Stata eats --------*
* Stata reads $ as a global macro, so params("$limit=5") silently becomes
* params("=5"). Plain field filters (field=value, as in step 2) need no dollar
* sign. When you do need a SoQL option, type the dollar sign as \$ so it
* reaches the server intact:
webapi get using "https://data.cdc.gov/resource/bi63-dtpu.json", ///
    params("year=2017|\$limit=5") clear
di "rows returned with \$limit=5: " _N
* Without a limit or filter, Socrata returns only its default first 1,000 rows:
webapi get using "https://data.cdc.gov/resource/bi63-dtpu.json", clear
di "rows returned with no filter: " _N "  (truncated at the server default)"

*--- 4. Polling into a live panel (survey-monitoring pattern, Chapter 5) -------*
* every(#) seconds, times(#) snapshots; each stamped _poll and appended.
webapi get using ///
    "https://jsonplaceholder.typicode.com/todos/1", ///
    every(1) times(3) clear
list _poll id title, noobs

di "DONE"
