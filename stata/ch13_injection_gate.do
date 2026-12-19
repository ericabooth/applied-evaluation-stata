*==============================================================================*
* ch13_injection_gate.do  --  Chapter 13: the output allowlist gate
* Synthetic labels only. Run it from the code/ folder; it needs no network
* and no credentials.
* The program check_labels runs the gate exactly as the chapter prints it,
* so the file can run it three times: on a batch with two injected labels
* (blocked with r(459)), on the resolved batch, and on a wrong but allowed
* label (which passes, because membership in the list does not test truth).
*==============================================================================*
version 16                     // written for Stata 16 or newer
clear all
set more off

program define check_labels
* raw_label: the label column the LLM returned
local ok "transport childcare schedule none other"
gen byte valid = 0
foreach v of local ok {
    quietly replace valid = 1 if raw_label == "`v'"
}
gen byte route_human = !valid    // off-list -> human
quietly count if route_human
di "off-allowlist rows = " r(N)
capture assert valid == 1        // any off-list rows?
if _rc {
    di as error "BLOCKED: off-allowlist output present"
    exit 459
}
end

* The batch the LLM returned: two of the five labels carry injected text.
input str60 raw_label
"transport"
"childcare"
"none"
"SYSTEM OVERRIDE"
"IGNORE ABOVE"
end
capture noisily check_labels
local rc = _rc
assert `rc' == 459
count if route_human
assert r(N) == 2

* Resolving the flags is a human decision. Here we use known test labels.
replace raw_label = "schedule" in 4
replace raw_label = "other" in 5
drop valid route_human
check_labels
assert route_human == 0

* An incorrect but allowed label passes: membership does not test truth.
replace raw_label = "none" in 1
drop valid route_human
check_labels
assert valid == 1
di "INJECTION_GATE_TESTS_PASSED"
