*==============================================================================*
* ch03_getcensus.do  --  Chapter 3: Census data with getcensus
* Pulls the five-year ACS median household income table (B19013) for every
* Texas county, 2019-2023 releases, as printed in the chapter, then finds a
* table code with the catalog search.
*
* Needs a free Census API key stored as a global in profile.do:
*   global censuskey "YOUR_KEY"     (Appendix A; never paste it in shared code)
* Without the key this file prints a message and stops cleanly.
* One-time install: ssc install getcensus
*==============================================================================*
version 16                     // written for Stata 16 or newer
capture which getcensus
if _rc ssc install getcensus

if `"$censuskey"' == "" {
    display as text "ch03_getcensus.do: no censuskey global is set, so the " ///
        "ACS pull is skipped." _n ///
        "Request a free key at api.census.gov/data/key_signup.html and " ///
        "store it in profile.do (Appendix A)."
    exit
}

*--- The chapter's pull: five-year ACS, every Texas county, five releases -----*
* sample(5) asks for the five-year ACS; getcensus defaults to the one-year
* file, which skips counties under 65,000 people and has no standard 2020
* release.
getcensus B19013, years(2019/2023) sample(5) ///
    geography(county) statefips(48) clear

describe, short
tab year
* One county to check against data.census.gov (first benchmark check):
list year name b19013_001e if county == "453", noobs abbreviate(12)

*--- Find a table code without leaving Stata ----------------------------------*
* getcensus requires years() on every call, the catalog included:
getcensus catalog, year(2023) sample(5) search(poverty) clear
describe, short

di "DONE"
