*==============================================================================*
* ch04_stream.do  --  Chapter 4: streaming files too large to download whole.
* Runs the sieve printed in the box "Worked example: a streaming sieve run from
* Stata": sieve.py (in this folder) reads CMS's example in-network rate file,
* decompresses it in memory if it is gzipped, keeps two billing codes, and
* hands the matching prices to Stata.
* Requires: Python 3 set up for Stata and the ijson package (pip install
* ijson); internet access. Run it from code/, where sieve.py is.
*==============================================================================*

version 16
set varabbrev off
capture confirm file "sieve.py"
if _rc {
    display as error "ch04_stream.do: run this file from code/, where sieve.py is"
    exit 601
}
capture python: import ijson
if _rc {
    display as error "ch04_stream.do: the Python Stata uses has no ijson; run pip install ijson"
    exit 198
}

*--- The printed block --------------------------------------------------------*
clear
local u "https://raw.githubusercontent.com/CMSgov"
local u "`u'/price-transparency-guide/master/examples"
local f "in-network-rates-all-negotiated-types-sample.json"
python script sieve.py, args("`u'/in-network-rates/`f'" 27447 99285)
list, sepby(code) noobs

*--- Checks: the four prices the text describes -------------------------------*
assert _N == 4
assert code[1] == "27447" & ntype[1] == "fee schedule" & rate[1] == 8500
assert code[2] == "27447" & ntype[2] == "negotiated"   & rate[2] == 12000
assert code[3] == "99285" & ntype[3] == "percentage"   & rate[3] == 75.5
assert code[4] == "99285" & ntype[4] == "negotiated"   & rate[4] == 2500
