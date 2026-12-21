# Companion code for Applied Program Evaluation Using Stata

Each chapter's worked examples, and the complete project in Appendix E, are do-files here.
They use public downloads that need no login (most with a single
`import delimited` from a URL), example datasets that come with Stata, or data
the do-file simulates with a fixed seed. These files produced the chapters' figures.
The companion website, <https://ericabooth.github.io/applied-evaluation-stata/>, has a page for each chapter
that lists its do-files, and worked answers to the exercises.

## Setup (once)

The do-files were run on Stata 19 (StataNow 19.5). Each one opens with a
`version` line naming the Stata release it was written for, from 16 to 18;
run it on that release or a newer one. `00_control.do` needs Stata 18 or later.

1. Put this project folder anywhere on your machine.
2. Open `00_control.do` and edit the single `global root` line to point at the
   project folder. That is the only path you ever edit.
3. Run `01_install.do` once. It installs the community-contributed packages
   and the authors' packages that these do-files call, from SSC or from the
   authors' GitHub, including `statashiny`, `dashboardbuilder`, `webdoc2`,
   `mergemap`, and, on Stata 17 or later, `googlesheets` and `sparkta2`.
   `ch12_dashboardbuilder.do` needs `dashboardbuilder` 1.3.5 or later, and
   SSC still has 1.3.1, so `01_install.do` installs that package from the
   authors' GitHub and replaces any older copy. The Chapter 12 box and the
   header of `ch12_dashboardbuilder.do` give the same lines.

## The fourteen book packages

Thirteen tools the book teaches were built alongside it, each in its own
`<name>-stata-public/` folder one level up from this one: `projectbuilder`
(scaffold a project, ingest data, rebuild docs on every refresh),
`combineall` (append/merge/convert a whole folder, with vintage-aware
harmonization), `cxchangelog` (cross-wave survey codebooks), `datadictionary`
(over-time codebook: per-wave stats, missingness, value-label diffs,
five-sheet Excel export), `undummy`
(recombine one-hot columns into one categorical), `reshapehelper`
(diagnose the data and suggest the likely `reshape` command, never running
it), `rateshrink`
(empirical-Bayes rate stabilization), `conformalpred` (split-conformal
prediction intervals), `hlmr2` (Nakagawa multilevel R-squared), `roisim` (Monte Carlo ROI with tornado export),
`suppress` (small-cell + complementary suppression), `riskscan`
(k-anonymity scan), and `synthgen` (rank-preserving synthetic stand-ins).
Each folder contains the ado, a SMCL help file, a `test_<name>.do` battery that
runs on synthetic data or Stata's example data, and installation files.
`projectbuilder`, `combineall`, `datadictionary`, and `reshapehelper` are on
SSC; the other nine install from the authors' GitHub (`<name>-stata-public`
repositories). `01_install.do` installs all fourteen.

`projectbuilder` composes the others: it calls `convertanything` to turn a
raw drop into `.dta`, then `combineall` to append those into the analytic
file, then writes a documentation site (prettier when `webdoc2` is present).
Each is optional and degrades gracefully if it is not installed.

The folders inside `code/` (`reachcheck`, `surveypull`, `nonresponse`,
`loebias`, `surveytracker`, `likertscale`, `ai_privacy_gate`, `llmsieve`,
`faircheck`, `rawsweep`) contain ten smaller commands, each with a help file and
a test battery; the do-files that use them add their folder to the ado-path.
To add all ten for a session, run the `adopath` loop printed in Appendix C
from this `code/` folder; `00_control.do` runs the same loop.
`code/srctag` contains a copy of `srctag`/`srcfind`, which is also on SSC
(`ssc install srctag`). `code/dsload` contains the finished `dsload` package that
Chapter 15 builds (`dsload.ado`, `dsload.sthlp`, `dsload.pkg`, and
`stata.toc`); `ch15_examples.do` copies those four files to a temporary
folder and installs the package from there into a throwaway ado folder.

## Running an example

Start Stata in this `code/` folder, or `cd` to it first. The do-files look
in the working folder for their inputs, the data in `data/`, and the commands in
the subfolders below, so a run from the project folder above
`code/` fails. Then either:

- run `00_control.do` to load the paths, then run any chapter do-file, or
- open `00_control.do`, set `local run_all 1`, and run it to rebuild the main
  pipeline in order. The file lists the few do-files that run on their own.

The Appendix D examples run from their own folders: `cd` to
`appendix_d/prams/` or `appendix_d/staar/` before you run them.

## Files

| File | Chapter | What it does |
|------|---------|--------------|
| `00_control.do` | 2 | Master control: sets all paths and preferences in one place; can run the whole pipeline in order. |
| `01_install.do` | 2 | One-time install of the packages the book uses. |
| `ch01_reach.do` | 1 | The chapter's three blocks: the compact `codebook` of `nlsw88`; simulated rural reach at five host sites against their targets, drawn as the one-page-answer bar figure; and one real number, the Travis County private-sector weekly wage from the BLS QCEW (internet, no API key). |
| `ch02_benchmark.do` | 2 | Expands `nlsw88` to about 2 million rows; times `collapse` vs `gcollapse` and `egen` vs `gegen` at 38 and 200,000 groups, then one regression with 200,000 fixed effects by `areg`, `xtreg, fe`, and `reghdfe`, all held to one core as Stata/SE runs; writes a dated log. |
| `ch02_projectbuilder.do` | 2 | Scaffolds a project two ways with `projectbuilder`: data-on-disk (Method A) and scaffold-now/`rebuild`-on-refresh (Method B); chains `convertanything` -> `combineall` into the analytic file. Works in a folder in Stata's temporary directory, which it clears first; run it on its own. |
| `20_ch03_apis.do` | 3 | Downloads BLS QCEW county wages without an API key; builds the wage-comparison figure. |
| `ch03_webapi.do` | 3 | JSON APIs in one line with `webapi` (jsonplaceholder, CDC). Needs standard-library Python and no API key. |
| `ch03_educationdata.do` | 3 | Urban Institute CCD enrollment (no API key needed); Texas state-year enrollment trend. |
| `ch03_getcensus.do` | 3 | Five-year ACS county income panel with `getcensus` (needs a free `censuskey`; skips with a message without one). |
| `ch03_bls_unemployment.do` | 3 | Monthly state unemployment rates from the BLS LAUS API with `webapi`, without an API key; asserts the October 2025 gap. |
| `ch04_chr.do` | 4 | Downloads the County Health Rankings analytic CSV (one `local yr` sets the release); drops the label row and renames the munged names; Texas county scatter and the five highest-need counties. |
| `ch04_combineall.do` | 4 | The two-vintage `combineall` sketch as printed (builds `cars/`, `built/`, and `map.csv` from `auto`), then Exercise 6's third vintage. Needs `combineall` from SSC. Works in a temporary folder. |
| `ch04_convert.do` | 4 | Builds a practice partner drop in `$raw/partner_drop` (a CSV with dollar amounts stored as text, a two-sheet workbook, and a `.dta` file) and runs the printed `convertanything` call, which writes `$raw/_converted`. When R is installed, it writes `$raw/partner_model_frame.Rdata` with `Rscript` and runs the printed `importr` call; without R that step is skipped with a message. Run on its own, it sets `$raw` to a `ch04_convert_raw` folder under Stata's temporary folder, so nothing is written to `code/`, and its last line prints where the files are. Needs `convertanything` and `importr` from SSC. |
| `ch04_stream.do` | 4 | The streaming sieve in the box: runs `sieve.py` with `python script` on CMS's example in-network rate file (7 KB, internet), decompressing in memory when the file is gzipped and keeping two billing codes; asserts the four prices the text describes. Needs Python 3 with `ijson` (`pip install ijson`); run from `code/`. |
| `sieve.py` | 4 | The Python file printed in the box; `ch04_stream.do` runs it. |
| `ch05_monitoring.do` | 5 | Simulated survey response monitoring, in the chapter's order: the Google Form template, skipped until you replace its KEY; the `undummy` round trip, skipped with a message when `undummy` is not installed; control chart and alert list; `surveytracker`; a Likert battery (alpha, `likertscale`, percent agree); careless-response screens; then `reachcheck`, `nonresponse`, `loebias`, and the `surveypull` dry runs. Adds those commands' subfolders to the ado-path, so run it from `code/`. |
| `ch05_datadictionary.do` | 5 | Runs the chapter in order: A. the `cxchangelog` cross-wave codebook; B. the two `datadictionary` codebooks (`auto`, then the three staff waves); C. the label round trip (`dofile()` relabel file, export `nolabel`, re-import, re-ingestion receipt, and the `dictionary()` infile read). Calls `ch05_demo_inputs.do` for its inputs. Run it from `code/`; it works in a temporary folder and returns to `code/` at the end. |
| `ch05_demo_inputs.do` | 5 | Simulates the chapter's demo inputs in the current folder: `followup.dta` (the `surveymap` follow-up survey), `crosswalk_w3.xlsx` and `crosswalk_prior.xlsx` (`cxchangelog`), `staff_survey_w1.dta` to `_w3.dta` (the `datadictionary` waves), and `staff.dta`, the labeled staff extract of the label round trip. `ch05_surveymap.do` and `ch05_datadictionary.do` call it from their temporary folders; run on its own from `code/`, it writes those files into `code/`. |
| `ch05_surveymap.do` | 5 | Refusal or routing: `surveymap` receipt on a simulated follow-up survey, plus the band chart and flow map figures. Works in a temporary folder and calls `ch05_demo_inputs.do`, so run it from `code/`. |
| `ch06_mergemap.do` | 6 | Where the rows went: `mergemap` scans and runs a three-step build (2,400 roster rows to 1,293) and draws the linking step. Needs `mergemap` from SSC. Works in a temporary folder. |
| `ch06_provenance.do` | 6 | The chapter's two short `srctag` examples and the rulebook that stops on an illegal status code; then the provenance workflow end to end: `projectbuilder`, `combineall` with a rename map, `srctag`/`srcfind`, `datadictionary`, a reviewer's correction folded back with `srctag apply`. Works in a temporary folder. |
| `ch06_frames.do` | 6 | The `isid` checks of "First ask what one row represents" on a simulated student roster (one year, then two, where `studentid` alone stops with r(459)), then every number of the frames section: each woman's wage against her own industry's average in `nlsw88`, from an industry-level frame linked with `frlink`, without duplicating rows. Needs Stata 16 or later. |
| `ch06_longitudinal.do` | 6 | Fuzzy merge; nearest-date join with `nearmrg`; `nlswork` panel description; attrition check (leavers vs stayers at entry); wage-quartile transition matrix; percent-missing-by-variable bar chart; Exercise 2. Works in a temporary folder; parts 1 and 2 begin with setup lines to run before the chapter's linkage and `nearmrg` blocks. |
| `ch06_reshapehelper.do` | 6 | `reshapehelper` on a grant file (reproduces the chapter figure), a duplicate-blocked widening, and a doubly-wide two-step reshape; runs each suggestion via `$reshapehelper_cmd`. |
| `ch07_trust.do` | 7 | Seven parts in chapter order: (a) reliability alpha; (b) NHANES II design weights; (c) empirical-Bayes shrinkage (`rateshrink`), then reliability against the Adams statistic, a caseload floor, and the probability of a rate below a benchmark for 99 simulated counties; (d) power curve; (e) split-conformal prediction intervals (`conformalpred`); (f) prediction-powered correction of a prevalence built on imperfect labels; (g) ICC and Nakagawa R-squared (`hlmr2`). |
| `ch08_did.do` | 8 | (a) cut-score flip; (b) median-split note; (c) simulated staggered adoption: naive TWFE vs `csdid`, and the same numbers from the official commands the chapter's notes cite, on the releases that have them; (d) event study; (e) every `peerpick` call the chapter prints or quotes, including the policy twins, in a temporary folder; (f) ROI Monte Carlo and tornado chart; (g) the same Monte Carlo as one `roisim` call. Freeze checks stop the file if a package version or a printed number changes (set `local freeze 0` to experiment). Part (e) needs the network (`net get` copies `peerpick`'s example data) and uses the Texas county file, `auto`, and `grunfeld`. Saves the tornado chart's input as `clean/ch08_tornado_swings.dta`, which the chapter's tornado block reads. Needs `reghdfe`, `csdid` 2.0 or later, `peerpick`, and `roisim` (01_install.do). |
| `ch08_subgroups.do` | 8 | Simulated program with six subgroups: subgroup estimates and their shrinkage toward the pool. |
| `ch08_oaxaca.do` | 8 | Blinder-Oaxaca decomposition of the White-Black wage gap in `nlsw88`; `oaxaca` + `coefplot`; explained vs unexplained with tripwires. |
| `ch09_graphs.do` | 9 | Before/after data-ink pair; three statplot summaries (needs statplot 1.3.3 or later); Likert chart; coefficient plot, plus the same plot rendered for a slide, the report, and an appendix (`coef_slide.png`, `coef_report.png`, `coef_appendix.png`); annotated run chart. Saves the Likert input data as `clean/ch09_likert_input.dta`, which the chapter's Likert block reads. |
| `ch10_smallmult.do` | 10 | QCEW quarterly wage small-multiples ("spark wall") for six Texas counties. |
| `ch10_googlechart.do` | 10 | Six `googlechart` interactive HTML charts: geo, bar, scatter, an animated bubble, and a searchable table on CHR&R state data (the bubble's 2016-2023 years are simulated to show the Play button), and a diverging Likert bar (`divbar`) on typed-in survey shares. Builds offline without an API key; needs Stata 17 or later. |
| `ch10_sparkta2.do` | 10 | Two `sparkta2` offline maps of the 254 Texas counties (uninsured-rate choropleth, child poverty by uninsured bivariate) from the CHR 2024 file that `ch04_chr.do` saves; needs `sparkta2` installed and Stata 17 or later. |
| `ch11_tables.do` | 11 | Simulated participant earnings; builds the LaTeX earnings table the manuscript reads with `\input`, and the same table through `putexcel`. |
| `ch11_googlesheets.do` | 11 | `googlesheets` workflow on CHR data (export, format, put matrix, native live charts). Runs only after the Appendix A sign-in and once you set `global SS` to your own Sheet; otherwise it prints a message and stops. |
| `ch12_dashboardbuilder.do` | 12 | Two `dashboardbuilder` KPI dashboards (two-minute build; benchmark explorer with selector/refvalue) into `dashboards/`; self-contained HTML, no CDN; tripwires guard the (rawsum) reference row. Needs `dashboardbuilder` 1.3.5 or later, from the authors' GitHub (SSC has 1.3.1; see Setup step 3); with an older copy it stops and prints the GitHub install lines. |
| `ch12_portal.do` | 12 | Part A writes a small simulated `sites.dta` and runs the chapter's webdoc skeleton on it (needs `webdoc`). Parts B to E keep the other suite listings (webdoc2, statashiny, the footer stamp, and the webapi/googlesheets to googlechart/statashiny to webdoc2 pipeline) inside `if 0` blocks, because they need the packages and open a browser. Part F scaffolds the portal folder and a stamped README with no packages or network. Works in a `ch12_portal` folder under Stata's temporary folder. |
| `ch13_backbone.do` | 13 | The Stata-as-backbone loop, meant for a batch run from `code/`: (a) an LLM-proposed step (`120_clean.do`) made trustworthy by `assert` tripwires, with the two wrong guesses replayed; (b) the option-name test of "Testing for the machines you do not have" (it passes on StataNow 19.5 and gives rc 9 on Stata 16.1); (c) `test_paths.do`, written to a `ch13_paths` folder under Stata's temporary folder, whose path the file prints, for the shell test the chapter runs there. |
| `ch13_parallel.do` | 13 | Parallel patterns: a bootstrap split into four chunks, run one after another here and combined to 1,000 replicates. The header gives the shell lines that run the chunks at once and the fan-out review harness that judges each run by its log, not its exit code. Works in a `ch13_parallel` folder under Stata's temporary folder, where it writes and keeps `boot_worker.do` and `boot_combine.do` for the parallel launch, and prints that folder's path. |
| `ch13_claims.do` | 13 | Evidence ledger: saved results checked against the numbers the prose states, a numbers file the report reads, and DOI-record checks of reference titles (needs internet for that part). |
| `ch13_validation.do` | 13 | Simulated AI validation, in the chapter's order: `ai_privacy_gate`, kappa, `llmsieve`, the agreement figure, multi-model consensus, the convergence delta in Mata, the four-fifths fairness check, and `faircheck`. The three commands load from their subfolders, so run it from `code/`. |
| `ch13_injection_gate.do` | 13 | Tests the output allowlist: rejected labels stop the checked program, resolved labels pass, and an incorrect allowed label demonstrates the gate's limit. |
| `ch13_tripwires.do` | 13 | Checks that test themselves: (a) a `datasignature` guard on the raw data, saved once and confirmed before each run; (b) `tripcheck` plants eight defects in the data, one at a time, and the raw-data checks miss two until the wage check gets a range; (c) `driftcheck` compares a later batch of LLM codes for twenty notes with the checked codes and stops the run at 16 of 20. Works in a `ch13_tripwires` folder under Stata's temporary folder. |
| `ch14_kanon.do` | 14 | k-anonymity on `nlsw88` as an admin stand-in; a `riskscan` count checked against the hand count; the cell-size figure; coarsening; small-cell suppression with `suppress` and the coarsened table; a `synthgen` synthetic stand-in; a `rawsweep` intake manifest (run it from `code/`). |
| `ch15_bench.do` | 15 | Mata vs loop vs vectorized timing benchmark (one processor core, as in Stata/SE). |
| `ch15_deposit.do` | 15 | `datadeposit` on an `nlsw88` extract: a deposit for Stata, R, Python, and Excel users, `verify`, the R and Python readers' lines, and a version 2 that names its parent. Works in a `ch15_deposit` folder under Stata's temporary folder and prints its path at the end. Needs `datadeposit` (01_install.do); R is optional. |
| `ch15_deposit.R`, `ch15_deposit.py` | 15 | The R and Python colleagues' lines, as printed. Each runs from inside `nlsw88_deposit`; `ch15_deposit.do` runs both there (R when it is installed; the Python setup script needs `pandas`). |
| `ch15_examples.do` | 15 | The chapter's `dsload` skeleton and help-file example; the finished package in `dsload/`, installed with `net install` into a throwaway PLUS folder (with PERSONAL pointed at an empty folder, so a `dsload.ado` of your own cannot hide it); the `writeinput` example; and the `rateshrink` worked passage; then `tripcheck` plants the five faults of `rateshrink_faults.txt` in a copy of `rateshrink.ado` and the test battery catches all five. Needs `writeinput`, `rateshrink`, and `tripcheck` and installs any that is missing. Run it from `code/`; it works in a temporary folder and returns to `code/`, also after an error. |
| `appendix_d/prams/prams_2022_analysis.do` | App. D | Example D.1: the CDC PRAMS 2022 workbook (included), ingest to an ecological regression, forest plot, and coefficient plot. |
| `appendix_d/staar/staar_redesign.do` | App. D | Example D.2: Texas STAAR proficiency before and after the 2023 redesign, from the included 1.6 MB extract `staar_slice.zip`; panel, trend figures, and fixed-effects contrasts. Set `local rebuild 1` to rebuild the extract from the full download. |
| `appendix_d/staar/staar_build_slice.do` | App. D | Rebuilds `staar_slice.csv` from the Education Data Center's full Texas files (one 470 MB zip, 7.0 GB unzipped), reading one year at a time. |
| `capstone_chr.do` | App. E | The capstone, one complete project: County Health Rankings 2024, from download to finished report, with an optional `peerpick` peer benchmark. Works in a `capstone_chr` folder under Stata's temporary folder (the download, cleaned extract, figure, and log) and prints its path at the end. |
| `app_driftcheck.do` | App. F | The three figures of the appendix on checking LLM answers against a frozen reference: replicate runs of two LLM versions (flip map), reference size and the change rate a clean rerun cannot rule out, and the tolerance rule for numbers. Simulated data; needs no packages. |

Numbering leaves gaps so new steps slot in without renaming the rest. Every
chapter figure built from data is produced by one of these files.

## Data note

A few small data files are committed (in `raw/`, `clean/`, and `data/`) so
that some examples and figures rebuild offline; everything else downloads at run
time from public sources. Appendix D's STAAR example reads a 1.6 MB extract in
`appendix_d/staar/` instead of the 470 MB source zip. Census ACS pulls via `getcensus` need a free API key; setup is in Appendix A of the book.
The BLS unemployment pull does not need an API key (without one, the BLS API allows 25 requests a day).
