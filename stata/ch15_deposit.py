# ch15_deposit.py  --  Chapter 15: the Python colleague's lines, as printed
# Run it from inside the deposit folder that ch15_deposit.do writes
# (nlsw88_deposit), because the setup script reads its files from there:
#   cd <the folder ch15_deposit.do prints>/nlsw88_deposit
#   python3 <path to code>/ch15_deposit.py
# ch15_deposit.do runs it this way. It needs pandas.
# At the python3 prompt, the last two printed lines show their values. A
# script does not show them, so the two print() lines below repeat them.
import runpy
df = runpy.run_path("setup/nlsw88_setup.py")["load"]()
df.attrs["datadeposit"]["questions"]["union"]
df.attrs["variable_value_labels"]["union"]
print(df.attrs["datadeposit"]["questions"]["union"])
print(df.attrs["variable_value_labels"]["union"])
