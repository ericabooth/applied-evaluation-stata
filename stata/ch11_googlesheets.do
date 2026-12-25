*==============================================================================*
* ch11_googlesheets.do  --  Chapter 11: Google Sheets as a live channel
*------------------------------------------------------------------------------*
* Every -googlesheets- line below needs a one-time Google OAuth sign-in
* (Appendix A) and a live Sheet you can edit, so this file is NOT run at
* book-build time. 00_control.do's run_all calls it, but it exits at once
* (and cleanly) unless you set the global SS to your own Sheet.
* The file runs once SS is set and you have signed in: point $SS at your
* own Sheet, complete the Appendix-A sign-in once, and every command here
* runs as written. Sections 1-7 ran end to end against a scratch Sheet on
* 2026-11-26 (googlesheets 0.1.7). The Forms guard in section 8 (the
* -googlesheets list- check of r(sheets)) was added after that live run and
* has been tested only against a stand-in for the Sheet, not a live one.
* Without the sign-in, the ping line stops with "OAuth client JSON not
* found". Section 8 (Google Forms) runs only when a Google Form is linked to
* the Sheet; otherwise it prints a note.
*
* Install once (from GitHub, as the Chapter 11 box shows):
*   local gh "https://raw.githubusercontent.com/ericabooth"
*   net install googlesheets, ///
*       from("`gh'/googlesheets-stata-public/main/") replace
*
* Data: County Health Rankings & Roadmaps (CHR&R) 2025 state extract,
*   51 rows (50 states + DC). Columns A-K:
*   A fips  B state  C usps  D geo_code  E median_income  F premature_death
*   G obesity  H uninsured  I child_poverty  J unemployment  K pct_rural
* Sibling chapter: googlechart (Ch10) charts the SAME CHR data as web pages.
* Run it from code/: the CSV is read from data/ under the working folder.
*==============================================================================*
version 17                     // googlesheets needs Stata 17 or newer
clear all
set more off

* $SS is a Google Sheet ID (the ~44-char string in the URL) OR the full URL.
* Set your own here, or -googlesheets create- a fresh one and capture r(id).
if `"$SS"' == "" global SS "YOUR_SHEET_ID_OR_URL"
if `"$SS"' == "YOUR_SHEET_ID_OR_URL" {
    display as text "ch11_googlesheets.do: set global SS to a Sheet you"
    display as text "  can edit (and sign in once) to run this file."
    exit
}
* A global keeps its value for the whole Stata session, so an old or
* mistyped ID set earlier is still in SS. If the ping below fails, set SS
* again (or create a fresh Sheet as above) before you rerun.

*--- Load the CHR state extract (the same file googlechart charts in Ch10) ----*
import delimited using "`c(pwd)'/data/chr_states_2025.csv", ///
    varnames(1) clear

*--- 1. Ping: confirm the connection and that you can reach the Sheet --------*
googlesheets ping, spreadsheet("$SS")

*--- 2. Make a clean tab: delete-if-exists, then add it fresh -----------------*
* Tabs must EXIST before -export-/-put-; -addsheet- creates one. Names are
* case-sensitive. The -capture- swallows the error if the tab isn't there yet.
capture googlesheets deletesheet, spreadsheet("$SS") title("CHR states 2025")
googlesheets addsheet,    spreadsheet("$SS") title("CHR states 2025")

*--- 3. Export the whole dataset in ONE bulk write (not a row loop) -----------*
* firstrow(variables) writes the variable names as the header row.
googlesheets export using "$SS", sheet("CHR states 2025") firstrow(variables)

*--- 4. Format cells (the -putexcel ..., overwritefmt- analog) ----------------*
* Header row: navy fill, white text, bold, Arial 12pt (a house look).
googlesheets format using "$SS", sheet("CHR states 2025") range("A1:K1") ///
    bgcolor("#1F3864") fgcolor("#FFFFFF") bold font("Arial") ///
    fontsize(12)
* Column E (median_income): show as US dollars with thousands separators.
googlesheets format using "$SS", sheet("CHR states 2025") ///
    range("E2:E52") numfmt(`""$"#,##0"')
* Column H (uninsured %): one decimal place.
googlesheets format using "$SS", sheet("CHR states 2025") ///
    range("H2:H52") numfmt("0.0")

*--- 5. put: write single values, strings, a formula, and a MATRIX -----------*
* -put- is the -putexcel- analog: exactly ONE of value()/string()/formula()/
* matrix() per call, placed at cell().

* A title and a build stamp off to the right of the data (column M).
googlesheets put using "$SS", sheet("CHR states 2025") cell(M1) ///
    string("2025 County Health Rankings")
googlesheets put using "$SS", sheet("CHR states 2025") cell(M2) ///
    string("Built in Stata on `=c(current_date)'")

* A computed value: mean uninsured, rounded in Stata, written as a number.
* Summarize AFTER the label is written: every googlesheets call clears r(),
* so a put between -summarize- and value(r(mean)) would write a blank cell.
googlesheets put using "$SS", sheet("CHR states 2025") cell(M3) ///
    string("Mean uninsured (%)")
quietly summarize uninsured
googlesheets put using "$SS", sheet("CHR states 2025") cell(N3) ///
    value(`=round(r(mean),.1)')

* A live formula: Sheets recomputes MAX in the browser, not Stata.
googlesheets put using "$SS", sheet("CHR states 2025") cell(M4) ///
    string("Max uninsured (%)")
googlesheets put using "$SS", sheet("CHR states 2025") cell(N4) ///
    formula("=MAX(H2:H52)")

* A correlation MATRIX, written as a 4 x 4 block at M6:P9 (add -names- for
* row and column labels).
* matrix() writes a rowsof x colsof block from cell(); missing -> blank.
correlate uninsured median_income premature_death child_poverty
matrix C = r(C)
googlesheets put using "$SS", sheet("CHR states 2025") cell(M6) matrix(C)

*--- 6. addchart: two NATIVE, live Google Sheets charts -----------------------*
* These are real Sheets chart objects (not static PNGs): the team can hover,
* resize, and re-color them right in the browser, and they redraw when the
* underlying cells change. -addchart- has no putexcel equivalent.

* Chart 1 -- ranked bar of the 15 highest-uninsured states, on its own tab.
preserve
    gsort -uninsured
    keep in 1/15
    keep state uninsured
    capture googlesheets deletesheet, spreadsheet("$SS") ///
        title("Top15 uninsured")
    googlesheets addsheet, spreadsheet("$SS") title("Top15 uninsured")
    googlesheets export using "$SS", sheet("Top15 uninsured") ///
        firstrow(variables)
restore

googlesheets addchart using "$SS", sheet("Top15 uninsured") type(bar) ///
    domain(A2:A16) series(B2:B16) names("Uninsured (%)") ///
    title("States with the highest uninsured rate") ///
    xlabel("Uninsured (%)") ///
    legendpos(NONE) ///
    targetsheet("Top15 uninsured") anchor(D2) width(620) height(420)

* Chart 2 -- scatter of median income (E) vs premature death (F).
googlesheets addchart using "$SS", sheet("CHR states 2025") type(scatter) ///
    domain(E2:E52) series(F2:F52) names("State") ///
    title("Higher income, fewer years of life lost") ///
    xlabel("Median household income (USD)") ///
    ylabel("Years of life lost per 100,000") ///
    legendpos(NONE) ///
    targetsheet("CHR states 2025") anchor(M11) width(620) height(400)

*--- 7. Round-trip QA: read the tab back and confirm the write -------------*
* An evaluator who writes to a shared sheet and never reads it back is
* trusting the API, the tab name, and the range all behaved. Read-back +
* -count- catches a silent partial write before the team sees it. The range
* names columns A to K but no last row, so the import reads every row and the
* count also catches rows left over from an earlier, longer write.
googlesheets import using "$SS", sheet("CHR states 2025") ///
    range("A1:K") firstrow clear
count
assert _N == 51

*==============================================================================*
* 8. Google Forms angle -- the live-monitoring bridge to Chapter (surveys)
*------------------------------------------------------------------------------*
* A Google Form writes each submission as a row on a "Form Responses 1" tab
* (Timestamp is the first column). -import- reads that tab like any other.
* Two filters keep the import small on a schedule (googlesheets still reads
* the whole tab from Google and drops the other rows before Stata loads it):
*   tail(N)          -- keep only the last N rows
*   since(col=value) -- keep rows where header column >= value (dates & numbers
*                       parsed as such, robust to unpadded Google hours)
* Google adds the "Form Responses 1" tab only when a Form is linked to the
* Sheet (in the Form: Responses tab, Link to Sheets, select the Sheet in
* $SS). The list line below reads the Sheet's tab names into r(sheets),
* separated by |, and the two imports run only when that tab is there.
*------------------------------------------------------------------------------*
googlesheets list, spreadsheet("$SS")
if strpos("|" + `"`r(sheets)'"' + "|", "|Form Responses 1|") == 0 {
    display as text "No Form Responses 1 tab in this Sheet: link a"
    display as text "  Google Form to it to run the two imports."
}
else {
    * Last 50 responses only (a small import for a scheduled run):
    googlesheets import using "$SS", ///
        sheet("Form Responses 1") firstrow clear tail(50)

    * Everything submitted on or after a cutoff timestamp:
    googlesheets import using "$SS", ///
        sheet("Form Responses 1") firstrow clear ///
        since(Timestamp=2026-07-04 12:00:00)
}

di "DONE"
