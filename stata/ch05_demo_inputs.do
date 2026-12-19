*==============================================================================*
* ch05_demo_inputs.do  --  Chapter 5: the demo inputs of the surveymap,
* cxchangelog, and datadictionary examples, written to the current folder.
* SIMULATED data. Sections 1 and 2 are copied from the packages' own test
* files (test_cxchangelog.do and test_datadictionary.do in their GitHub
* repositories). Those files write the same data to a scratch folder and delete
* it when they finish, so this file writes it where the chapter's blocks look:
*   crosswalk_w3.xlsx, crosswalk_prior.xlsx   12 concepts over 3 waves
*   staff_survey_w1.dta, _w2.dta, _w3.dta     staff-wellbeing waves 2019-2023
*   followup.dta                              the 900-person follow-up survey
*                                             of "Telling refusals apart"
*   staff.dta                                 the labeled staff extract of
*                                             "Sending data out and getting it
*                                             back labeled"
* No API key or platform access required.
*==============================================================================*
version 16
clear all
set more off

*------------------------------------------------------------------------------*
* 1. Three-wave crosswalk for cxchangelog: one wording change in wave 2 (c05),
*    one item added in wave 2 (c12), one item dropped in wave 3 (c09)
*------------------------------------------------------------------------------*
clear
set obs 12
gen str8 concept_id = "c" + string(_n, "%02.0f")
expand 3
bysort concept_id: gen wave = _n
gen str80 q_text = "Wording for " + concept_id + " (baseline)"
* one wording change in wave 2, persisting into wave 3: c05
replace q_text = "Wording for c05, revised in wave 2" ///
    if concept_id == "c05" & wave >= 2
* one item added in wave 2: c12 was not fielded in wave 1
drop if concept_id == "c12" & wave == 1
* one item dropped in wave 3: c09
drop if concept_id == "c09" & wave == 3
gen str40 options = "1 Yes/2 No"
replace options = "1 Yes/2 No/3 Not sure" if concept_id == "c03" & wave >= 2
gen str8 study = cond(real(substr(concept_id, 2, .)) <= 6, "core", "module")
assert _N == 34
export excel using "crosswalk_w3.xlsx", firstrow(variables) replace

* prior vintage: identical except c05's wave-2 rewording is not yet recorded
preserve
replace q_text = "Wording for c05 (baseline)" if concept_id == "c05" & wave == 2
export excel using "crosswalk_prior.xlsx", firstrow(variables) replace
restore

*------------------------------------------------------------------------------*
* 2. Three staff-wellbeing waves for datadictionary (2019, 2021, 2023)
*------------------------------------------------------------------------------*
set seed 20260714
* ---- wave 1 (2019) ----
clear
set obs 180
gen int id = _n
gen byte q1 = runiformint(1, 5)
label variable q1 "Overall job satisfaction (1-5)"
label define agree4 1 "Strongly disagree" 2 "Disagree" 3 "Agree" 4 "Strongly agree"
gen byte q2 = runiformint(1, 4)
label values q2 agree4
label variable q2 "I feel supported by my supervisor"
label define yesno 0 "No" 1 "Yes"
gen byte q3 = runiformint(0, 1)
label values q3 yesno
label variable q3 "Considered leaving job in past year"
gen byte q4 = runiformint(1, 4)
label values q4 agree4
label variable q4 "My workload is manageable"
gen byte q5 = runiformint(1, 10)
label variable q5 "Self-rated wellbeing (1-10)"
gen byte _oc = runiformint(1, 6)
gen str9 occupation = cond(_oc == 1, "Teacher",              ///
    cond(_oc == 2, "teacher", cond(_oc == 3, "Nurse",        ///
    cond(_oc == 4, "nurse", cond(_oc == 5, "Admin", "Counselor")))))
drop _oc
label variable occupation "Occupation (free text)"
gen hours = round(rnormal(42, 6), .5)
replace hours = . if runiform() < .08
format hours %5.1f
label variable hours "Weekly work hours (self-report)"
note q2: Core supervisor-support item; fielded every wave.
note hours: Self-reported average weekly hours.
char q2[srctag] "staff_survey_w1.dta"
char hours[srctag] "staff_survey_w1.dta"
char q2[module] "core"
label data "Staff wellbeing survey, wave 1 (2019)"
save "staff_survey_w1.dta", replace

* ---- wave 2 (2021): q4 dropped, q6 added, pandemic missingness in hours ----
clear
set obs 210
gen int id = _n
gen byte q1 = runiformint(1, 5)
label variable q1 "Overall job satisfaction (1-5)"
label define agree4 1 "Strongly disagree" 2 "Disagree" 3 "Agree" 4 "Strongly agree"
gen byte q2 = runiformint(1, 4)
label values q2 agree4
label variable q2 "I feel supported by my supervisor"
label define yesno 0 "No" 1 "Yes"
gen byte q3 = runiformint(0, 1)
label values q3 yesno
label variable q3 "Considered leaving job in past year"
gen byte q5 = runiformint(1, 10)
label variable q5 "Self-rated wellbeing (1-10)"
gen byte q6 = runiformint(1, 4)
label values q6 agree4
label variable q6 "I feel burned out at work"
gen byte _oc = runiformint(1, 6)
gen str9 occupation = cond(_oc == 1, "Teacher",              ///
    cond(_oc == 2, "teacher", cond(_oc == 3, "Nurse",        ///
    cond(_oc == 4, "nurse", cond(_oc == 5, "Admin", "Counselor")))))
drop _oc
label variable occupation "Occupation (free text)"
gen hours = round(rnormal(41, 7), .5)
replace hours = . if runiform() < .15
format hours %5.1f
label variable hours "Weekly work hours (self-report)"
note q2: Core supervisor-support item; fielded every wave.
note hours: Self-reported average weekly hours.
char q2[srctag] "staff_survey_w2.dta"
char hours[srctag] "staff_survey_w2.dta"
char q2[module] "core"
label data "Staff wellbeing survey, wave 2 (2021)"
save "staff_survey_w2.dta", replace

* ---- wave 3 (2023): q2 recoded to 5-pt agree5, q7 added, q1 reworded ----
clear
set obs 195
gen int id = _n
gen byte q1 = runiformint(1, 5)
label variable q1 "Overall satisfaction with job (1-5 scale)"
label define agree5 1 "Strongly disagree" 2 "Somewhat disagree" ///
    3 "Neither agree nor disagree" 4 "Somewhat agree" 5 "Strongly agree"
gen byte q2 = runiformint(1, 5)
label values q2 agree5
label variable q2 "I feel supported by my supervisor"
label define yesno 0 "No" 1 "Yes"
gen byte q3 = runiformint(0, 1)
label values q3 yesno
label variable q3 "Considered leaving job in past year"
gen byte q5 = runiformint(1, 10)
label variable q5 "Self-rated wellbeing (1-10)"
label define agree4 1 "Strongly disagree" 2 "Disagree" 3 "Agree" 4 "Strongly agree"
gen byte q6 = runiformint(1, 4)
label values q6 agree4
label variable q6 "I feel burned out at work"
gen byte q7 = runiformint(0, 1)
label values q7 yesno
label variable q7 "Would recommend this workplace to others"
gen byte _oc = runiformint(1, 6)
gen str9 occupation = cond(_oc == 1, "Teacher",              ///
    cond(_oc == 2, "teacher", cond(_oc == 3, "Nurse",        ///
    cond(_oc == 4, "nurse", cond(_oc == 5, "Admin", "Counselor")))))
drop _oc
label variable occupation "Occupation (free text)"
gen hours = round(rnormal(42, 6), .5)
replace hours = . if runiform() < .10
format hours %5.1f
label variable hours "Weekly work hours (self-report)"
note q2: Recoded from 4-point (agree4) to 5-point (agree5) in 2023.
note hours: Self-reported average weekly hours.
char q2[srctag] "staff_survey_w3.dta"
char hours[srctag] "staff_survey_w3.dta"
char q2[module] "core"
label data "Staff wellbeing survey, wave 3 (2023)"
save "staff_survey_w3.dta", replace

*------------------------------------------------------------------------------*
* 3. The six-month follow-up survey for surveymap (followup.dta)
*------------------------------------------------------------------------------*
clear
set seed 20260829
quietly {
    set obs 900
    generate int resp_id = 1000 + _n
    label variable resp_id "Respondent id"

    label define yn 0 "No" 1 "Yes"

    * a few break off at the door; everything below is asked of consenters
    generate byte consent = runiform() < 0.96
    label values consent yn
    label variable consent "Consented"

    generate byte employed = .
    replace employed = runiform() < 0.62 if consent == 1
    label values employed yn
    label variable employed "Working for pay"

    * asked ONLY of the employed: blanks here are routing
    generate int hours = .
    replace hours = round(rnormal(36, 8))     if employed == 1
    replace hours = .a if employed == 1 & runiform() < 0.04
    label variable hours "Weekly hours"

    generate float wage = .
    replace wage = round(17 + 6*runiform(), .25) if employed == 1
    replace wage = .a if employed == 1 & runiform() < 0.11
    label variable wage "Hourly wage"

    * asked ONLY of the not-employed
    generate byte searching = .
    replace searching = runiform() < 0.71 if employed == 0
    label values searching yn
    label variable searching "Looked for work"

    * asked of every consenter
    generate byte useful = .
    replace useful = 1 + int(5*runiform()) if consent == 1
    replace useful = .a if consent == 1 & runiform() < 0.03
    label variable useful "Training useful"

    * asked of every consenter, and heavily refused: blanks here are refusal
    generate long hh_income = .
    replace hh_income = round(exp(rnormal(10.6, .5))) if consent == 1
    replace hh_income = .a if consent == 1 & runiform() < 0.34
    label variable hh_income "Household income"

    compress
    save followup.dta, replace
}

*------------------------------------------------------------------------------*
* 4. A small labeled staff-wellbeing extract for the label round trip
*    (staff.dta): what starts life in Stata before it is sent out as a CSV
*------------------------------------------------------------------------------*
clear
set seed 20260714
set obs 180
gen int id = _n
label variable id "Respondent id"

gen byte q1 = runiformint(1, 5)
label variable q1 "Overall job satisfaction (1-5)"

label define agree4 1 "Strongly disagree" 2 "Disagree" 3 "Agree" 4 "Strongly agree"
gen byte q2 = runiformint(1, 4)
label values q2 agree4
label variable q2 "I feel supported by my supervisor"

gen byte q4 = runiformint(1, 4)
label values q4 agree4
label variable q4 "My workload is manageable"

gen str9 occupation = cond(mod(_n,3)==0, "Counselor", cond(mod(_n,3)==1, "Nurse", "Admin"))
label variable occupation "Occupation (free text)"

gen hours = round(rnormal(42, 6), .5)
replace hours = . if runiform() < .08
format hours %5.1f
label variable hours "Weekly work hours (self-report)"

note q2: Core supervisor-support item; fielded every wave.
char q2[srctag] "staff_survey_w1.dta"
char q2[module] "core"
save staff.dta, replace

clear
di as txt "wrote crosswalk_w3.xlsx, crosswalk_prior.xlsx, staff_survey_w1.dta," ///
    " staff_survey_w2.dta, staff_survey_w3.dta, followup.dta, staff.dta" ///
    " to `c(pwd)'"
