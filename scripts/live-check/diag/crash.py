import json,sys
for f in sys.argv[1:]:
    h,b=open(f).read().split("\n",1); d=json.loads(b)
    im=d["usedImages"]; th=d["threads"][d["faultingThread"]]
    asi=[x for v in (d.get("asi") or {}).values() for x in v]
    print(d.get("exception",{}).get("type"),d.get("exception",{}).get("signal"),"|".join(asi)[:160],"launched",d.get("procLaunch","")[11:19],"died",d.get("captureTime","")[11:19])
    print("  thread",d["faultingThread"],th.get("queue"),"; "+" < ".join(im[x["imageIndex"]].get("name","?")[:14]+":"+x.get("symbol","?")[:60] for x in th["frames"][:18]))
