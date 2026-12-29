#!/usr/bin/env python3
"""Verify portable project gates, asset passport coverage and release blocking."""
import json
from pathlib import Path
import subprocess
import sys

ROOT=Path(__file__).resolve().parent.parent
def load(p): return json.loads((ROOT/p).read_text())
def run(*args): return subprocess.run([sys.executable,*map(str,args)],capture_output=True,text=True)
checks=0
def expect(v, detail):
    global checks
    checks+=1
    if not v: raise AssertionError(detail)

for skill in ("make-game","studio-resource-router"):
    a=ROOT/".agents/skills"/skill/"SKILL.md"
    c=ROOT/".claude/skills"/skill/"SKILL.md"
    expect(a.read_bytes()==c.read_bytes(),f"{skill} provider parity")
r=run(ROOT/".studio/resource-router.py","--root",ROOT,"--check")
expect(r.returncode==0,r.stdout+r.stderr)
r=run(ROOT/".studio/resource-router.py","--root",ROOT,"--task","all")
expect(r.returncode==0,r.stderr)
routes=json.loads(r.stdout)
expect(len(routes["routes"])==7,"all 7 relevant modes")
expect(all(q["native_first"] for q in routes["routes"]),"native-first routing")
for q in routes["routes"]:
    expect(all(r["status"]=="candidate" and r["android_verified"] is False for r in q["candidates_for_review"]),"no silent resource promotion")
state=load("game-workflow.json")
expect("concept" in state["stages"] and bool(state["stages"]["concept"]["passed_commit"]),"concept evidence")
prototype=state["stages"].get("prototype",{})
if prototype.get("passed_commit"):
    expect(bool(prototype.get("owner_approval")) and bool(prototype.get("evidence",{}).get("playtest")),"approved prototype evidence exists")
else:
    r=run(ROOT/".studio/scripts/game-workflow.py","--root",ROOT,"require","release")
    expect(r.returncode!=0 and "prototype" in r.stdout,"release gating before approval")
p=load("docs/ASSET_PASSPORTS.json")
ids={item["asset_id"] for item in p["records"]}
expect(len(ids)==len(p["records"]),"unique asset identifiers")
import re
v=(ROOT/"ui/village_view.gd").read_text()
keys=re.findall(r'"([^"]+)"',re.search(r'ART_KEYS\s*:=\s*\[([^\]]+)\]',v).group(1))
expect(set(keys)<=ids,"passport covers all runtime art keys")
for item in p["records"]:
    if item["asset_id"] in keys:
        expect("public redistribution not verified" in item["rights"],"rights boundary")
expect(bool(p["compatibility"]["mobile_evidence"]),"mobile evidence state recorded")
print(f"FABLESTEAD_STUDIO_ADOPTION {checks} checks, 0 failures")
