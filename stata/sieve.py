# sieve.py: stream a rate file and keep only some billing codes
import gzip, io, sys, urllib.request, ijson
from sfi import Data

url, keep, rows = sys.argv[1], set(sys.argv[2:]), []
with urllib.request.urlopen(url) as r:
    src = io.BufferedReader(r)
    if src.peek(2)[:2] == b"\x1f\x8b":    # gzip, whatever the name
        src = gzip.GzipFile(fileobj=src)  # decompress in memory
    for item in ijson.items(src, "in_network.item", use_float=True):
        if item["billing_code"] in keep:  # the sieve
            for nr in item["negotiated_rates"]:
                for p in nr["negotiated_prices"]:
                    rows.append([item["billing_code"],
                        p["negotiated_type"], p["negotiated_rate"]])
Data.addVarStr("code", 8)
Data.addVarStr("ntype", 12)
Data.addVarDouble("rate")
Data.addObs(len(rows))
Data.store(["code", "ntype", "rate"], None, rows)
