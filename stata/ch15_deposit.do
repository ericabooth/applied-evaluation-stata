*==============================================================================*
* ch15_deposit.do  --  Chapter 15: hand an analysis file to a mixed-language team
* Writes a deposit of an nlsw88 extract with -datadeposit-: the data as csv,
* .dta, and .rds; a codebook; and setup scripts for Stata, R, and Python.
* Then checks the deposit, and shows how a second version records its parent.
* Data installed with Stata (sysuse nlsw88). No key, no external data.
* Needs: datadeposit (see 01_install.do). R is optional: without it the .rds
* copy is skipped and a note says so.
* Globals: none needed. Run it from code/ (or after 00_control.do). It works
* in the ch15_deposit folder of Stata's temporary folder, so it leaves nothing
* in code/: nlsw88_deposit and nlsw88_deposit_v2 are written there, and the
* last lines print the folder's path before returning to the start folder.
* The chapter's R and Python lines are in ch15_deposit.R and ch15_deposit.py.
* Each runs from inside nlsw88_deposit; this file runs them there after the
* deposit, the R file when R is installed and the Python file with python3
* (python on Windows; the Python setup script needs pandas, and says so if it
* is missing).
*==============================================================================*
version 16                     // written for Stata 16 or newer
clear all
set more off

local here "`c(pwd)'"
local codedir "`here'"
if `"$code"' != "" local codedir "$code"
confirm file "`codedir'/ch15_deposit.R"
* c(tmpdir) ends with a separator on macOS, so trim it before joining a name.
local tmp "`c(tmpdir)'"
if inlist(substr("`tmp'", -1, 1), "/", "\") local tmp = substr("`tmp'", 1, strlen("`tmp'") - 1)
local work "`tmp'/ch15_deposit"
capture mkdir "`work'"
cd "`work'"

*--- An analysis file with the documentation survey files usually have ------*
sysuse nlsw88, clear
keep idcode age race married collgrad union wage hours tenure

* question wording is stored in characteristics, as survey exports usually do
char union[question] "Are you covered by a union contract at work?"
char wage[question]  "What is your hourly pay, before taxes?"
notes wage: Hourly wage in 1988 dollars.

* For illustration only: treat one in three of the missing union answers as
* "Don't know", coded .d, so the file has a labeled extended missing code.
replace union = .d if missing(union) & mod(idcode, 3) == 0
label define unionlbl .d "Don't know", modify

*--- The deposit: the last line of the analysis do-file ----------------------*
datadeposit, to(nlsw88_deposit) authors("Evaluation team") replace ///
    title("NLSW 1988 extract for the wage team")

*--- Anyone can check it ------------------------------------------------------*
datadeposit verify nlsw88_deposit

*--- The R and Python colleagues' lines, run from inside the deposit ---------*
* The two files are copied beside the deposit first, so the shell lines need
* no path with spaces in it. Each file's output goes to a text file that
* -type- then shows.
copy "`codedir'/ch15_deposit.R" "ch15_deposit.R", replace
copy "`codedir'/ch15_deposit.py" "ch15_deposit.py", replace
cd nlsw88_deposit
capture confirm file "data/nlsw88.rds"
if _rc {
    display as txt "R was not found (no .rds in the deposit), so the R lines are skipped."
}
else {
    shell Rscript ../ch15_deposit.R > ../r_out.txt 2>&1
    type ../r_out.txt
}
* python3 on macOS and Linux; python on Windows
local py = cond(c(os) == "Windows", "python", "python3")
shell `py' ../ch15_deposit.py > ../py_out.txt 2>&1
type ../py_out.txt
cd ..

*--- A change becomes version 2, which names version 1 as its parent ---------*
* datadeposit will not overwrite a deposit unless you add replace. A rerun of
* this file has just rewritten version 1, so first remove the version 2 that
* the last run wrote (a draft nobody else has used). On a first run there is
* nothing to remove.
mata: st_local("old_v2", strofreal(direxists("nlsw88_deposit_v2")))
if `old_v2' {
    foreach sub in data metadata codebook setup {
        local fs : dir "nlsw88_deposit_v2/`sub'" files "*"
        foreach f of local fs {
            erase "nlsw88_deposit_v2/`sub'/`f'"
        }
        rmdir "nlsw88_deposit_v2/`sub'"
    }
    local fs : dir "nlsw88_deposit_v2" files "*"
    foreach f of local fs {
        erase "nlsw88_deposit_v2/`f'"
    }
    rmdir "nlsw88_deposit_v2"
}

* the three lines printed in the chapter
datadeposit use nlsw88_deposit, clear
replace wage = . if wage > 40
datadeposit, changes("Wages above 40 dollars an hour set to missing")
return list

display as result "The deposits are in `work'"
cd "`here'"
