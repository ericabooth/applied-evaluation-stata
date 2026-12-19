*==============================================================================*
* ch06_frames.do
* Companion to Chapter 6, Section "Where should all these files be stored?":
* the isid check of "First ask what one row represents", then every number
* printed in "Using frames to keep a second dataset open at the same time".
*
* The question: how does each woman's wage compare with the average in her own
* industry? Two levels are involved (women, industries), which is the case
* frames handle without duplicating rows.
*
* Requires: Stata 16 or later (frames were introduced in Stata 16).
*==============================================================================*
version 16.0
clear all
set more off

*--- One row per what? Check the level with isid -----------------------------*
* A simulated roster of 400 students, one row each: all three lines pass.
clear
set obs 400
generate long studentid = 1000 + _n
generate int schoolyear = 2025
isid studentid                  // one row per student?
isid studentid schoolyear       // one row per student-year?
duplicates report studentid     // if not, how bad is it?

* The same roster over two school years: studentid alone no longer
* identifies the rows, so isid stops with r(459); the pair does.
expand 2
bysort studentid: replace schoolyear = 2023 + _n
capture noisily isid studentid
assert _rc == 459
isid studentid schoolyear
duplicates report studentid     // 400 students, two copies each
assert r(unique_value) == 400 & r(N) == 800

*--- Level 1: one row per woman ----------------------------------------------*
sysuse nlsw88, clear
keep idcode industry wage union
drop if missing(industry)          // 14 dropped
count                              // 2,232 women
assert r(N) == 2232

*--- Level 2: one row per industry, built in its own frame -------------------*
frame put industry wage, into(indlevel)
frame indlevel {
    collapse (mean) ind_wage = wage (count) n_women = wage, by(industry)
    format ind_wage %6.2f
    list in 1/4, noobs abbrev(12)  // printed in the book
    count                          // 12 industries
    assert r(N) == 12
    assert n_women[1] == 17 & n_women[2] == 4 & n_women[3] == 29 & n_women[4] == 367
}

*--- Link the levels, then pull across only what is needed -------------------*
* frlink does not combine the data: it records which row of indlevel each
* woman's row corresponds to. frget then copies named variables across.
frlink m:1 industry, frame(indlevel)
frget ind_wage n_women, from(indlevel)
assert !missing(ind_wage)          // "all observations ... matched"

*--- The comparison the team actually asked for ------------------------------*
gen above = wage > ind_wage if !missing(wage, ind_wage)
label define ab 0 "at or below" 1 "above"
label values above ab
tabulate above                     // 1,442 at or below / 790 above

count if above == 1
assert r(N) == 790
count if above == 0
assert r(N) == 1442

di "DONE"
