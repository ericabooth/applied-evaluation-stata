*==============================================================================*
* ch04_chr.do  --  Chapter 4: harvesting data when there is no API
* Downloads the County Health Rankings analytic file for the vintage set in
* -local yr- (2024 as printed; a plain CSV at a stable per-year URL that needs no
* API or key), cleans the label row and the munged variable names, keeps Texas
* counties, and builds (a) a premature-death vs child-poverty scatter and
* (b) a five-highest-need-counties table.
* The repository includes the 2024 file it downloaded (code/raw/chr2024.csv).
* When $raw has no chr`yr'.csv, the file copies that included copy into $raw
* if it exists, and downloads from the URL only when neither copy exists (for
* example, after you set yr to 2025). Run from code/, $raw is code/raw itself.
*==============================================================================*

* Paths: in the full project these come from code/00_control.do. They are
* defined here (only if missing) so this file also runs standalone.
* Each global is set only if it is empty, so 00_control.do's values win.
version 16                     // written for Stata 16 or newer
if "$root"    == "" global root    "`c(pwd)'"
if "$raw"     == "" global raw     "$root/raw"
if "$clean"   == "" global clean   "$root/clean"
if "$figures" == "" global figures "$root/figures"
* Globals keep their values for the whole Stata session, so show the
* folders in use: if one points at an older copy of the project, reset it.
display as text "ch04_chr.do: folders in use: root=$root raw=$raw clean=$clean code=$code figures=$figures"
foreach f in raw clean figures {
    capture mkdir "${`f'}"
}
* the folder with the repository's copy of the CHR file: code/raw
local shipped "`c(pwd)'/raw"
if "$code" != "" local shipped "$code/raw"

*--- 1. Download: one stable per-year URL, one -copy- -------------------------*
* One macro sets the vintage: change 2024 to 2025 here and everything
* below (URL, cached file, saved data, figure title) follows.
local yr   2024
local site "https://www.countyhealthrankings.org"
local path "sites/default/files/media/document"
capture confirm file "$raw/chr`yr'.csv"
if _rc {
    capture confirm file "`shipped'/chr`yr'.csv"
    if !_rc copy "`shipped'/chr`yr'.csv" "$raw/chr`yr'.csv"
    else copy "`site'/`path'/analytic_data`yr'.csv" ///
         "$raw/chr`yr'.csv", replace
}
di "DOWNLOAD_OK"

*--- 2. Import and inspect the damage ------------------------------------------*
import delimited "$raw/chr`yr'.csv", clear varnames(1)
di "IMPORT_OK  vars = " c(k) "  obs = " _N

* The file's first data row is a second, machine-readable label row, so every
* column imports as a string. Look at it, then drop it.
list statefipscode countyfipscode name in 1/3, clean noobs

* BEFORE: the names Stata munged from the long header phrases
describe prematuredeathrawvalue childreninpovertyrawvalue

drop in 1            // the label row
di "LABELROW_DROPPED  obs = " _N

*--- 3. Rename the munged names, keep what we need -----------------------------*
rename prematuredeathrawvalue    yrslost
rename childreninpovertyrawvalue childpov
rename uninsuredrawvalue         uninsured
rename digitfipscode             fips
rename stateabbreviation         state
keep fips state name yrslost childpov uninsured
destring yrslost childpov uninsured, replace

* AFTER: short names, numeric storage, original labels intact
describe yrslost childpov uninsured

*--- 4. Keep Texas: grab the state row's official values, then counties only ---*
* The CHR file also has national and state rows (county FIPS "000"); use the Texas
* state row for the figure's reference lines instead of recomputing a mean.
summarize yrslost if state=="TX" & name=="Texas"
local tx_yrslost = r(mean)
summarize childpov if state=="TX" & name=="Texas"
local tx_childpov = 100*r(mean)
summarize uninsured if state=="TX" & name=="Texas"
local tx_uninsured = 100*r(mean)

keep if state=="TX" & name!="Texas"
di "TX_COUNTIES  obs = " _N
assert _N==254

* Child poverty and uninsured arrive as proportions; report in percent.
replace childpov  = 100*childpov
replace uninsured = 100*uninsured
di "TX statewide: yrslost = " %6.0fc `tx_yrslost' ///
   "  childpov = " %4.1f `tx_childpov' ///
   "  uninsured = " %4.1f `tx_uninsured'

* CHR suppresses estimates too unstable to publish; count what we lost.
count if missing(yrslost)
di "MISSING_YRSLOST = " r(N)

*--- 5. A simple need index and the five highest-need counties ------------------*
egen zd = std(yrslost)
egen zp = std(childpov)
gen need = (zd + zp)/2
label var need "mean of z(yrslost) and z(childpov)"

gen cname = subinstr(name, " County", "", 1)
gsort -need
format yrslost %8.0fc
format childpov uninsured %4.1f
list cname yrslost childpov uninsured in 1/5, clean noobs

save "$clean/chr`yr'_tx.dta", replace

*--- 6. Summary figure: premature death vs child poverty --------------------*
gen mlab = cname if _n <= 5   // five highest-need
* label positions (clock): left by default, two moved into clear space. Cochran
* has other counties on every side, so its label goes below and to the right,
* on a short line.
gen byte mpos = 9
replace mpos = 3  if mlab == "Zavala"
replace mpos = 12 if mlab == "Duval"
gen ylab = yrslost - 2600 if mlab == "Cochran"
gen xlab = childpov + 2.4 if mlab == "Cochran"
gen near = mlab if mlab != "Cochran"
twoway (pcspike yrslost childpov ylab xlab, lcolor(maroon) lwidth(vthin)) ///
       (scatter ylab xlab, msymbol(none) mlabel(mlab) mlabsize(medium) ///
            mlabcolor(maroon) mlabposition(3) mlabgap(0)) ///
       (scatter yrslost childpov, msymbol(Oh) mcolor(navy%60) ///
            mlabel(near) mlabsize(medium) mlabcolor(maroon) mlabvposition(mpos)), ///
    legend(off) ///
    xline(`tx_childpov', lpattern(dash) lcolor(gs8)) ///
    yline(`tx_yrslost',  lpattern(dash) lcolor(gs8)) ///
    xlabel(0(10)50, format(%2.0f) labsize(medium)) ///
    ylabel(, labsize(medium)) ///
    xtitle("Children in poverty (%)", size(medium)) ///
    ytitle("Years of life lost before 75, per 100,000", size(medium)) ///
    title("Premature death vs child poverty, Texas counties, CHR `yr' release", ///
        size(medlarge)) ///
    note("Source: County Health Rankings `yr' analytic file."     ///
         "Dashed lines mark the official statewide values.", ///
        size(medium)) ///
    graphregion(margin(l=2 r=6)) ysize(4) xsize(7.2)
graph export "$figures/ch04_chr_scatter.png", replace width(2400)
di "FIGURE_SAVED"

di "DONE"
