# ch15_deposit.R  --  Chapter 15: the R colleague's lines, as printed
# Run it from inside the deposit folder that ch15_deposit.do writes
# (nlsw88_deposit), because the setup script reads its files from there:
#   cd <the folder ch15_deposit.do prints>/nlsw88_deposit
#   Rscript <path to code>/ch15_deposit.R
# ch15_deposit.do runs it this way when R is installed. The setup script needs
# only base R; the last line uses the haven package to show the labels.
# Rscript prints each line's value, as R does at its prompt.
source("setup/nlsw88_setup.R")        # creates the data frame nlsw88
attr(nlsw88$union, "question")
attr(nlsw88$wage, "notes")
table(haven::as_factor(nlsw88$union), useNA = "ifany")
