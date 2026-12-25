*==============================================================================*
* ch05_datadictionary.do  --  Chapter 5: the cross-wave codebook and the label
* round-trip across languages.
* SIMULATED data (set seed 20260714). Runs, in the chapter's order:
*   A. the cxchangelog example of "The cross-wave codebook" (inputs written by
*      ch05_demo_inputs.do),
*   B. the two datadictionary codebooks of "A codebook you can read at a
*      glance" (the auto data, then the three staff waves),
*   C. the round trip of "Sending data out and getting it back labeled":
*      datadictionary's dofile() and dictionary() options, where a labeled
*      Stata dataset leaves for another program as bare values, is edited, and
*      returns to be re-dressed by a generated relabel do-file that prints a
*      re-ingestion receipt.
* No API key or platform access required.
*
* PREREQUISITE (once): ssc install datadictionary, and cxchangelog from the
* authors' GitHub (both are in 01_install.do). Run from the code/ folder: the
* file works in a temporary folder and returns to code/ at the end.
*==============================================================================*
version 16
clear all
set more off

* Every output goes to a temporary folder, so nothing is written into code/.
* c(tmpdir) ends with a separator on macOS, so trim it before joining a name.
local code "`c(pwd)'"
local tmp "`c(tmpdir)'"
if inlist(substr("`tmp'", -1, 1), "/", "\") local tmp = substr("`tmp'", 1, strlen("`tmp'") - 1)
local work "`tmp'/ch05_datadictionary"
capture mkdir "`work'"
cd "`work'"

*------------------------------------------------------------------------------*
* A. The cross-wave codebook: the demo inputs, then the printed cxchangelog call
*    (ch05_demo_inputs.do also writes the staff waves of B and staff.dta of C)
*------------------------------------------------------------------------------*
do "`code'/ch05_demo_inputs.do"
cxchangelog using crosswalk_w3.xlsx, wave(wave)  ///
    concept(concept_id) wording(q_text)          ///
    options(options) study(study) summary        ///
    compare(crosswalk_prior.xlsx)                ///
    out(codebook_w3) replace
return list
assert r(n_concepts) == 12 & r(n_waves) == 3
assert r(n_added) == 1 & r(n_removed) == 1 & r(n_changes) == 1

*------------------------------------------------------------------------------*
* B. Two datadictionary codebooks, as printed
*------------------------------------------------------------------------------*
sysuse auto, clear
datadictionary, excel(auto_codebook) replace

local w "staff_survey_w1.dta staff_survey_w2.dta staff_survey_w3.dta"
datadictionary, files("`w'") wavenames("2019 2021 2023")      ///
    excel(staff_codebook) saving(staff_codebook) replace
return list
assert r(nchanges) == 6

*------------------------------------------------------------------------------*
* C1. The printed block: document the file AND write the relabel do-file (the
*     descsave idea), then export the NUMERIC CODES (nolabel) so value labels
*     can reattach, and quote every text value so a line break stays in its
*     cell. Share staff.csv + staff_extract_codebook.xlsx with a
*     collaborator. staff.dta is the labeled extract ch05_demo_inputs.do wrote.
*------------------------------------------------------------------------------*
use staff, clear
datadictionary, excel(staff_extract_codebook) ///
    dofile(staff_relabel) replace
export delimited using staff.csv, nolabel quote replace

*------------------------------------------------------------------------------*
* C2. ...a collaborator edits staff.csv in R / Python / Excel. Here we SIMULATE
*    two realistic edits: they rename a column and add a derived one.
*------------------------------------------------------------------------------*
import delimited using staff.csv, varnames(1) case(preserve) ///
    bindquote(strict) clear
rename q4 q4_manage          // renamed header
gen byte overworked = q4_manage <= 2   // a derived column they added
export delimited using staff_edited.csv, nolabel quote replace

*------------------------------------------------------------------------------*
* C3. Get the edited file back and re-dress it in one -do-. Read the receipt:
*    it names q4 (renamed) and q4_manage/overworked (added).
*------------------------------------------------------------------------------*
import delimited using staff_edited.csv, varnames(1) ///
    case(preserve) bindquote(strict) clear
do staff_relabel

* confirm the round-trip restored the labels on the columns that kept their names
local ll2 : value label q2
assert "`ll2'" == "agree4"
local vl2 : variable label q2
assert `"`vl2'"' == "I feel supported by my supervisor"
local st : char q2[srctag]
assert "`st'" == "staff_survey_w1.dta"
di as res _n "ch05_datadictionary.do: round-trip verified, labels restored."

*------------------------------------------------------------------------------*
* C4. The dictionary alternative: a typed one-step -infile- read (types +
*     variable labels only; whitespace-delimited, so export with tab + quote).
*------------------------------------------------------------------------------*
use staff, clear
datadictionary, dictionary(staff) replace
export delimited using staff.txt, delimiter(tab) nolabel quote replace
infile using staff.dct, clear
assert _N == 180
di as txt "dictionary read: " as res _N as txt " rows, " as res c(k) as txt " typed & labeled variables"

* tell the reader where to open the workbooks, then go back to code/
display as txt "workbooks and files are in `work'"
cd "`code'"
