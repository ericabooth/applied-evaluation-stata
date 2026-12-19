`expand 2 if ...` copies one row. Then try `reshape wide` with `i(idcode)` and `j(year)`, wrapped in `capture noisily`, and use `duplicates list idcode year` to find the clash Stata reports.
