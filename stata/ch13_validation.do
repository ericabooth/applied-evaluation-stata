*==============================================================================*
* ch13_validation.do  --  Chapter 13: validation and governance for AI-assisted work
* The parts follow the order in which the chapter prints them:
* (a) ai_privacy_gate on 12 simulated case notes, and five known misses
* (b) gold-standard validation: 150 hand labels vs ~85% model, Cohen's kappa
* (c) llmsieve on four answers coded in two passes
* (d) figure ch13_agreement.png: agreement by barrier category
* (e) multi-model consensus: 3 models, agreement share, routing action
* (f) the convergence delta written in Mata
* (g) fairness audit: simulated risk scores + group offset, cutoff,
*     selection rates and the four-fifths ratio
* (h) faircheck: the error-rate view of the simulation in (g)
* Every dataset here is simulated or typed in; the random draws in (b), (d),
* (e), (g), and (h) use seed 20260704, as the chapter says. Part (e) continues
* the random-number stream of part (b): part (b) saves its data and its
* random-number state, and part (e) restores both, so parts (c) and (d) in
* between do not change the counts the chapter prints.
* Run it from the code/ folder: parts (a), (c), and (h) load the chapter's
* commands from the ai_privacy_gate, llmsieve, and faircheck folders there.
*==============================================================================*
version 16                     // written for Stata 16 or newer
clear all

* In the full book project the globals come from code/00_control.do; they
* are set here only if missing, so this file also runs standalone.
if "$root" == ""    global root    "`c(pwd)'"
if "$figures" == "" global figures "$root/figures"
capture mkdir "$figures"
* Globals keep their values for the whole Stata session, so show the
* folders in use: if one points at an older copy of the project, reset it.
display as text "ch13_validation.do: folders in use: root=$root figures=$figures"

*==============================================================================*
* (a) ai_privacy_gate demo: 12 simulated case notes, 9 seeded with PII
*     Printed in ch13 "A gate the pipeline cannot skip".
*==============================================================================*
adopath ++ "`c(pwd)'/ai_privacy_gate"
clear
input str244 notes
"Client reports progress on transportation barrier this week."
"Follow up scheduled; SSN 123-45-6789 recorded at intake."
"Call back at (512) 555-1234 after Tuesday."
"Emailed jane.doe@example.org the schedule."
"DOB 03/14/1987 confirmed against roster."
"Lives at 4412 Maple Street since March."
"MRN: 88471 transferred from the clinic."
"No barriers reported; attended all sessions."
"Second contact 512-555-9876 belongs to the sister."
"Prefers morning appointments; no changes."
"Case# 100234 flagged for review by supervisor."
"Discussed goals; nothing identifying shared."
end
gen str60 comments = "clean text here"
replace comments = "reach me at bob@test.io" in 10
ai_privacy_gate notes comments, genflag(pii)
assert r(rows) == 9
preserve
ai_privacy_gate notes comments, action(mask)
* the re-run passes only if the mask held:
ai_privacy_gate notes comments, action(stop)
assert r(rows) == 0
restore
assert pii == 1 if strpos(notes, "123-45-6789")   // the originals are back
di "AIGATE_DEMO_OK"

* Known false negatives: the gate is a pattern screen, not de-identification.
clear
input str244 notes
"Maria Alvarez requested a callback."
"The only welder in Marfa missed the appointment."
"Call five one two, five five five, one two three four."
"Date of birth is March fourteenth, nineteen eighty-seven."
"Badge code TXA88471 was copied from the roster."
end
ai_privacy_gate notes, genflag(pattern_hit) noreport
assert r(rows) == 0
assert pattern_hit == 0
di "AIGATE_LIMIT_TESTS_PASSED: contextual review is still required"

*--- (b) Gold standard: 150 hand labels, model agrees ~85% of the time -------*
* Five barrier categories. Truth is the human gold standard; the model
* copies the truth 85% of the time and picks a random other label 15%.
clear                          // part (a) leaves its case notes in memory
set seed 20260704
set obs 150
gen truth = 1 + int(5 * runiform())          // 1..5 barrier categories
gen byte hit = runiform() < 0.85              // model agrees 85% of the time
gen model = truth
replace model = 1 + mod(truth + int(4*runiform()), 5) if !hit
label define bar 1 "transport" 2 "childcare" 3 "schedule" ///
    4 "none" 5 "other"
label values truth model bar

di "---KAP: model vs human gold standard---"
kap truth model
* kap's standard error is for the test of zero agreement, so the interval
* comes from a bootstrap. The random-number state is restored afterward so
* the blocks below keep the draws printed in the chapter.
local rngstate = c(rngstate)
set seed 20260704
bootstrap r(kappa), reps(2000): kap truth model
estat bootstrap, percentile
matrix P = e(ci_percentile)       // the chapter: 0.75 to 0.89
assert abs(P[1,1] - .748) < .0005 & abs(P[2,1] - .8907) < .0005
set rngstate `rngstate'
* part (e) continues from this data and from the random-number state in
* local rngstate; parts (c) and (d) come first in the chapter, so save the data
tempfile gold
save "`gold'"

*==============================================================================*
* (c) llmsieve demo: convergence delta on four two-pass answers
*==============================================================================*
adopath ++ "`c(pwd)'/llmsieve"
clear
input str60 pass1 str60 pass2
"transportation barrier"          "transportation barrier"
"childcare gap on Tuesdays"       "childcare gap on Tuesday"
"no barrier reported"             "no barrier reported"
"schedule conflict with work"     "client lost housing in March"
end
llmsieve pass1 pass2, gendelta(delta) genflag(review)
assert r(flagged) == 1
format delta %5.3f
list pass1 delta review, noobs clean
di "LLMSIEVE_DEMO_OK"

*--- (d) Optional figure: per-category agreement of model vs gold standard --*
* Rebuild the gold-standard frame to chart where the model agrees least.
clear
set seed 20260704
set obs 150
gen truth = 1 + int(5 * runiform())
gen byte hit = runiform() < 0.85
gen model = truth
replace model = 1 + mod(truth + int(4*runiform()), 5) if !hit
label define bar 1 "transport" 2 "childcare" 3 "schedule" ///
    4 "none" 5 "other"
label values truth bar
gen byte agree = truth==model
graph bar (mean) agree, over(truth, label(labsize(small))) ///
    ytitle("Share LLM matches gold standard") ///
    title("LLM-human agreement by barrier category", ///
        size(medium)) ///
    note("Simulated 150-note gold standard, seed 20260704", ///
        size(small)) ///
    bar(1, color(navy)) blabel(bar, format(%4.2f)) ///
    graphregion(margin(l=2 r=6))
graph export "$figures/ch13_agreement.png", replace width(2400)

*--- (e) Multi-model consensus: three models over the same 150 notes --------*
* Model A is the 85% model of part (b). Models B and C are independent draws
* that each agree with truth ~80% and ~78% of the time. We report, per
* note, how many of the three agree with the modal label. The draws continue
* from where part (b) left the random-number stream.
use "`gold'", clear
set rngstate `rngstate'
gen mA = model
foreach m in B C {
    local p = cond("`m'"=="B", 0.80, 0.78)
    gen byte hit`m' = runiform() < `p'
    gen m`m' = truth
    replace m`m' = 1 + mod(truth + int(4*runiform()), 5) if !hit`m'
    label values m`m' bar
}
* how many of the three models back the modal (most common) label:
* count how many models share each model's label, take the row max.
gen byte cA = (mA==mA) + (mB==mA) + (mC==mA)
gen byte cB = (mA==mB) + (mB==mB) + (mC==mB)
gen byte cC = (mA==mC) + (mB==mC) + (mC==mC)
egen byte n_agree = rowmax(cA cB cC)
label define agr 3 "3/3 unanimous" 2 "2/3 majority" 1 "1/3 split"
label values n_agree agr
di "---CONSENSUS: how many of 3 models back the modal label---"
tab n_agree
* the chapter's triage table: 80 unanimous, 58 majority, 12 split
count if n_agree == 3
assert r(N) == 80
count if n_agree == 2
assert r(N) == 58
count if n_agree == 1
assert r(N) == 12

*==============================================================================*
* (f) The convergence delta in Mata: the two blocks of "Using edits between
*     LLM passes to flag answers for review"
*==============================================================================*
mata:
real scalar lev(string scalar a,
                string scalar b) {
    real scalar na, nb, i, j, c
    real matrix d
    na = ustrlen(a) ; nb = ustrlen(b)
    if (na==0) return(nb)
    if (nb==0) return(na)
    d = J(na+1, nb+1, 0)
    for (i=1; i<=na+1; i++) d[i,1] = i-1
    for (j=1; j<=nb+1; j++) d[1,j] = j-1
    for (i=2; i<=na+1; i++) {
      for (j=2; j<=nb+1; j++) {
        c = (usubstr(a,i-1,1)==
             usubstr(b,j-1,1) ? 0 : 1)
        d[i,j] = min((d[i-1,j]+1, d[i,j-1]+1,
                      d[i-1,j-1]+c))
      }
    }
    return(d[na+1,nb+1])
}
real scalar delta(string scalar a,
                  string scalar b) {
    real scalar m
    m = max((ustrlen(a), ustrlen(b)))
    if (m==0) return(0)
    return(lev(a,b)/m)
}
end

mata:
s1 = "Barrier: transportation, no bus route"
s2 = "Barrier: transportation; no bus route."
d1 = "Barrier: childcare, no daytime coverage"
d2 = "Barrier: scheduling conflict with shifts"
thr = 0.10
printf("stable   delta=%6.4f route=%s\n",
   delta(s1,s2),
   (delta(s1,s2)<=thr ? "ACCEPT" : "HUMAN"))
printf("divergent delta=%6.4f route=%s\n",
   delta(d1,d2),
   (delta(d1,d2)<=thr ? "ACCEPT" : "HUMAN"))
end
* the stable pair differs by 2 characters out of 38
mata: st_numscalar("L", lev(s1, s2))
assert scalar(L) == 2
di "MATA_DELTA_DEMO_OK"

*--- (g) Fairness audit: risk scores with a group offset, cutoff, 4/5 rule --*
* faircheck's logic in 12 lines. Two groups A and B; group B's latent
* risk is shifted down by a fixed offset, so an identical cutoff selects
* B at a lower rate. We compute selection rates and the four-fifths ratio.
clear
set seed 20260704
set obs 2000
gen byte groupB = runiform() < 0.5
gen risk = invlogit(rnormal(0,1) - 0.55*groupB)   // B shifted down
gen byte select = risk > 0.5                       // outreach cutoff
label define grp 0 "Group A" 1 "Group B"
label values groupB grp
di "---SELECTION RATE BY GROUP---"
tabstat select, by(groupB) stat(mean n) nototal
* four-fifths ratio: lower group's rate over higher group's rate
quietly summarize select if groupB==0
local rA = r(mean)
quietly summarize select if groupB==1
local rB = r(mean)
local ratio = min(`rA',`rB')/max(`rA',`rB')
di "4/5 ratio = " %5.3f `ratio' ///
    cond(`ratio' < 0.80, "  <-- ADVERSE IMPACT", "  ok")

*==============================================================================*
* (h) faircheck: the error-rate view of the four-fifths simulation in (g)
*==============================================================================*
adopath ++ "`c(pwd)'/faircheck"
clear
set seed 20260704
set obs 2000
gen byte groupB = runiform() < 0.5
gen risk = invlogit(rnormal(0,1) - 0.55*groupB)
gen byte select = risk > 0.5
label define grp 0 "Group A" 1 "Group B"
label values groupB grp
gen byte need = runiform() < risk
faircheck need select, by(groupB)
assert abs(r(tpr_gap) - .206) < .0005 & abs(r(fpr_gap) - .143) < .0005
assert abs(r(parity_ratio) - .549) < .0005
di "FAIRCHECK_DEMO_OK"

di "DONE"
