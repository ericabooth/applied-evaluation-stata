*==============================================================================*
* ch04_convert.do  --  Chapter 4: converting whatever arrives in the shared
* drive. Builds a small practice partner drop and an R data file in $raw, then
* runs the two calls printed in "Converting whatever arrives in the shared
* drive": convertanything on $raw/partner_drop, and importr on
* $raw/partner_model_frame.Rdata.
* SIMULATED inputs: the drop has a CSV whose dollar amounts are stored as
* text, a workbook with two worksheets, and a .dta file.
* Requires: convertanything and importr, which the file installs from SSC if
* they are missing. The R data file is written with Rscript, so the importr step runs only when R is
* installed; without R it is skipped with a message.
*==============================================================================*

* Paths: in the full project $raw comes from code/00_control.do. Run on its
* own, the file sets $raw to a folder in Stata's temporary directory, so it
* leaves nothing in code/. Either way, the last line prints where the files
* are, and the printed blocks typed later in the same session find them.
version 16
set varabbrev off
if "$raw" == "" {
    * c(tmpdir) ends with a separator on macOS, so trim it before joining
    local tmp "`c(tmpdir)'"
    if inlist(substr("`tmp'", -1, 1), "/", "\") {
        local tmp = substr("`tmp'", 1, strlen("`tmp'") - 1)
    }
    global raw "`tmp'/ch04_convert_raw"
}
* Globals keep their values for the whole Stata session, so show the
* folders in use: if one points at an older copy of the project, reset it.
display as text "ch04_convert.do: folders in use: raw=$raw"

*--- 1. The practice drop: three formats, two subfolders ----------------------*
capture mkdir "$raw"
capture mkdir "$raw/partner_drop"
capture mkdir "$raw/partner_drop/2023"
capture mkdir "$raw/partner_drop/2024"
capture mkdir "$raw/partner_drop/2024/agencyA"
* a CSV with a dollar amount stored as text
file open fh using "$raw/partner_drop/2023/enroll.csv", write replace
file write fh "District Name,Enrolled,Budget USD" _n
file write fh `"North ISD,1200,"$1,200""' _n
file write fh `"South ISD,950,"$3,400""' _n
file close fh
* a workbook with two worksheets and mixed-case headers
sysuse auto, clear
keep make price mpg
rename (make price mpg) (Make Price MPG)
export excel using "$raw/partner_drop/2024/agencyA/budget.xlsx", ///
    sheet("cars") firstrow(variables) replace
keep in 1/3
export excel using "$raw/partner_drop/2024/agencyA/budget.xlsx", ///
    sheet("notes", modify) firstrow(variables)
* a .dta with uppercase names and a variable stored larger than it needs
sysuse census, clear
keep state pop
rename (state pop) (STATE POP)
gen double SMALL = 1
save "$raw/partner_drop/legacy.dta", replace
clear

*--- 2. The printed call: convert the whole drop ------------------------------*
capture which convertanything
if _rc ssc install convertanything, replace
convertanything using "$raw/partner_drop", recursive ///
    saving("$raw/_converted") replace clear         ///
    cleannames compress

* what the text says comes out: the same subfolders, cleaned names
confirm file "$raw/_converted/2023/enroll.dta"
confirm file "$raw/_converted/2024/agencyA/budget.dta"
confirm file "$raw/_converted/legacy.dta"
use "$raw/_converted/legacy.dta", clear
confirm variable state pop small
use "$raw/_converted/2023/enroll.dta", clear
assert _N == 2
describe

*--- 3. An R data frame from a partner, read with importr ---------------------*
* Rscript writes the file in $raw; the file name contains no path, so the R
* command works the same on every operating system.
capture erase "$raw/partner_model_frame.Rdata"
local start "`c(pwd)'"
cd "$raw"
shell Rscript -e "partner_model_frame <- data.frame(id = 1:5, score = c(2.5, 3, 4.5, 1, 5), site = c('A','B','A','C','B')); save(partner_model_frame, file = 'partner_model_frame.Rdata')"
cd "`start'"

capture confirm file "$raw/partner_model_frame.Rdata"
if _rc {
    display as txt "Rscript did not run, so there is no R file to read;" ///
        " install R (on Windows, also add its bin folder to the PATH)" ///
        " to try the importr call."
}
else {
    capture which importr
    if _rc ssc install importr, replace
    * the printed call
    importr using "$raw/partner_model_frame.Rdata", clear
    describe
    assert _N == 5
}

display as txt "The practice drop and the converted files are in $raw"
di "CH04_CONVERT_OK"
