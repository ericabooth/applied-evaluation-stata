*==============================================================================*
* 01_install.do  --  One-time package setup
* Applied Program Evaluation Using Stata  (Booth & Teas)
*
* Installs the community-contributed packages the book relies on. Run once per machine.
* Everything here is free; -capture- lets the file rerun without error if a
* package is already installed.
*==============================================================================*

*--- Community packages from SSC ----------------------------------------------*
* usepackage (Booth, SSC) finds, verifies, and installs a named list of
* packages in one call. It does not check versions. Installed here the
* ordinary way; see help usepackage.
* reghdfe needs ftools and require, so the list includes both; csdid is used by
* ch08_did.do (drdid is kept for readers on csdid 1.x).
version 16                     // written for Stata 16 or newer
foreach pkg in estout coefplot gtools ftools require reghdfe usepackage ///
    oaxaca drdid csdid {
    capture which `pkg'
    if _rc ssc install `pkg', replace
}

*--- Public-data access packages ----------------------------------------------*
* getcensus     : American Community Survey pulls (needs a free Census API key)
*                 and the jsonio package
* educationdata : Urban Institute Education Data Portal (no key); needs libjson
capture which jsonio
if _rc ssc install jsonio, replace             // getcensus dependency
capture which getcensus
if _rc ssc install getcensus, replace
capture which educationdata
if _rc ssc install educationdata, replace
capture findfile libjson.mlib                  // libjson is a Mata library, not an ado
if _rc ssc install libjson, replace            // educationdata dependency

*--- The book's own packages on SSC -------------------------------------------*
* Twenty of the authors' packages were on SSC in December 2026 (Appendix C
* lists them).
* These are the ones the companion do-files call:
*   webapi        ch03_webapi.do (and the guarded ch12 portal build)
*   googlechart   ch10_googlechart.do, ch12_portal.do
*   statplot      ch09_graphs.do (with N. J. Cox)
*   nearmrg       ch06_longitudinal.do
*   srctag        ch06_provenance.do (installs srcfind too)
*   projectbuilder, combineall, datadictionary, reshapehelper (built for the book)
foreach pkg in webapi googlechart statplot nearmrg srctag ///
    projectbuilder combineall datadictionary reshapehelper {
    capture which `pkg'
    if _rc ssc install `pkg', replace
}
* The rest of the authors' SSC packages the chapters teach:
*   statashiny (Ch 12), convertanything and importr (Ch 4; importr needs R
*   with haven, or Python with pyreadr, pyreadstat, and pandas, to run), surveymap (Ch 5), and
*   editanything and writeinput (Ch 15). dashboardbuilder (Ch 12) installs
*   from GitHub below.
foreach pkg in statashiny convertanything ///
    importr surveymap editanything writeinput {
    capture which `pkg'
    if _rc ssc install `pkg', replace
}

* Appendix C prints one loop for 18 of the authors' SSC packages
* that install with ssc install, validemail included, which no companion
* do-file calls. Set all_ssc to 1 to run that loop as printed.
local all_ssc 0
if `all_ssc' {
foreach pkg in webapi googlechart statashiny            ///
    projectbuilder combineall convertanything           ///
    datadictionary reshapehelper statplot srctag        ///
    surveymap nearmrg validemail writeinput             ///
    editanything usepackage importr mergemap {
    capture which `pkg'
    if _rc ssc install `pkg', replace
}
}

*--- The book's own packages on GitHub ----------------------------------------*
* Nine of the packages built for this book, plus peerpick (Chapter 8 and
* Appendix E), tripcheck and driftcheck (Chapters 13 and 15), and datadeposit
* (ch15_deposit.do), install from the authors' GitHub with one net line each.
local gh "https://raw.githubusercontent.com/ericabooth"
foreach pkg in cxchangelog rateshrink conformalpred hlmr2 roisim ///
    suppress riskscan undummy synthgen peerpick tripcheck driftcheck {
    capture which `pkg'
    if _rc net install `pkg', from("`gh'/`pkg'-stata-public/main/") replace
}
* googlesheets (Chapter 11) also installs from GitHub, as its box shows. It
* needs Stata 17 or later and the one-time sign-in of Appendix A. The check
* looks for one of its helper files, so an incomplete earlier copy is replaced.
if c(stata_version) >= 17 {
    capture which _gs_expandtilde
    if _rc net install googlesheets, ///
        from("`gh'/googlesheets-stata-public/main/") replace
}
* dashboardbuilder (Chapter 12) also installs from GitHub here. SSC has the
* same version, 1.3.5, and Chapter 12 needs 1.3.5 or later. The check reads
* the version line of any installed copy, so an older SSC copy is replaced.
local dbver 0
capture findfile dashboardbuilder.ado
if !_rc {
    tempname fh
    file open `fh' using "`r(fn)'", read text
    file read `fh' line
    file close `fh'
    if regexm(`"`line'"', "version ([0-9]+)\.([0-9]+)\.([0-9]+)") {
        local dbver = 10000*real(regexs(1)) + 100*real(regexs(2)) ///
            + real(regexs(3))
    }
}
if `dbver' < 10305 net install dashboardbuilder, ///
    from("`gh'/dashboardbuilder-stata-public/main/") replace
* The R and Python versions of datadeposit are in the same repository, so its
* name has no -stata-public suffix. R is optional (it writes the .rds copy).
capture which datadeposit
if _rc net install datadeposit, from("`gh'/datadeposit/main/") replace

* webdoc2 (Chapters 2, 12) needs Ben Jann's webdoc first. These are the lines of
* the projectbuilder box in Chapter 2. The net get line copies the editable
* header.html into the current folder. Move that copy to a folder on your
* adopath, such as PERSONAL, if you want projectbuilder's builddocs page to
* use it; webdoc2 on its own has the same header built in.
capture which webdoc2
if _rc {
    capture which webdoc
    if _rc ssc install webdoc
    net install webdoc2, from("`gh'/webdoc2-stata-public/main/") replace
    net get     webdoc2, from("`gh'/webdoc2-stata-public/main/") replace
}
* mergemap (Chapter 6):
capture which mergemap
if _rc ssc install mergemap, replace
* sparkta2 (Chapter 10) needs Stata 17 or later. The first call of each kind
* (county map, district map, chart) downloads the JavaScript and boundary
* files it needs into PLUS.
if c(stata_version) >= 17 {
    capture which sparkta2
    if _rc net install sparkta2, from("`gh'/sparkta2-stata-public/main/") replace
}

*--- Record what the GitHub installs gave you ---------------------------------*
* The GitHub packages install from each repository's main branch, which has
* no release tag, so a later install can bring a newer version. -which- prints
* the version line of each; note them, and freeze the files in $root/ado at a
* milestone (Chapter 2, "Keeping package versions fixed").
foreach pkg in cxchangelog rateshrink conformalpred hlmr2 roisim ///
    suppress riskscan undummy synthgen peerpick tripcheck driftcheck ///
    dashboardbuilder datadeposit {
    capture noisily which `pkg'
}

di as result "Package setup complete."
