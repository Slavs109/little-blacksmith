#!/usr/bin/env python3
"""Validate an exact release-candidate passport or compare equivalent measurements."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import re
import sys

GATES=("build","lint_static","unit_regression","gameplay_regression","signature_continuity",
       "upgrade_save","emulator_install_launch","maestro","visual_gameplay_review",
       "performance_budget","security_permissions","verified_artifact")
METRICS={"apk_bytes":("lower",5), "startup_ms":("lower",10),
         "p95_frame_ms":("lower",10), "peak_ram_mib":("lower",10),
         "fps":("higher",10)}
CONDITIONS=("device","engine","build_variant","graphics_profile","scenario",
            "scene_seed","measurement_method")

def digest(path):
    h=hashlib.sha256()
    with path.open("rb") as f:
        for b in iter(lambda:f.read(1024*1024),b""): h.update(b)
    return h.hexdigest()

def valid_sha(s,n):
    return isinstance(s,str) and re.fullmatch(r"[a-f0-9]{"+str(n)+r"}",s) is not None

def nonempty(s):
    return isinstance(s,str) and bool(s.strip())

def validate_passport(p,apk,expected_repo,expected_commit,expected_run,expected_attempt):
    errors=[]
    def require(ok,msg):
        if not ok:errors.append(msg)
    if not isinstance(p,dict):return ["passport must be an object"]
    require(p.get("schema_version")==1,"unsupported schema")
    require(p.get("release_class")=="production","only a production candidate can pass")
    require(p.get("repository")==expected_repo and re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+",expected_repo),"repository mismatch")
    require(valid_sha(expected_commit,40) and p.get("source_commit")==expected_commit,"source commit mismatch")
    require(type(expected_run)==int and expected_run>0 and p.get("run_id")==expected_run,"run ID mismatch")
    require(type(expected_attempt)==int and expected_attempt>0 and p.get("attempt")==expected_attempt,"attempt mismatch")
    require(nonempty(p.get("branch")),"branch missing")
    require(nonempty(p.get("version")),"version missing")
    require(nonempty(p.get("reviewer")),"reviewer identity missing")
    require(nonempty(p.get("reviewed_at")),"review timestamp missing")
    artifact=p.get("artifact")
    if not isinstance(artifact,dict):artifact={}
    require(apk.is_file() and not apk.is_symlink() and apk.suffix.lower()==".apk","candidate APK missing, not APK, or symlink")
    require(artifact.get("filename")==apk.name,"APK filename mismatch")
    require(valid_sha(artifact.get("sha256"),64),"invalid APK checksum")
    if apk.is_file() and not apk.is_symlink():
        require(artifact.get("sha256")==digest(apk),"APK bytes do not match passport")
        require(type(artifact.get("bytes"))==int and artifact.get("bytes")==apk.stat().st_size and apk.stat().st_size>0,"APK size mismatch")
    cert=p.get("signing")
    if not isinstance(cert,dict):cert={}
    require(valid_sha(cert.get("certificate_sha256"),64),"invalid certificate fingerprint")
    require(cert.get("certificate_sha256")==cert.get("expected_certificate_sha256"),"signing certificate continuity mismatch")
    require(cert.get("production_identity") is True,"production signing identity not attested")
    gates=p.get("gates")
    if not isinstance(gates,dict):gates={}
    for gate in GATES:
        g=gates.get(gate)
        if not isinstance(g,dict):
            errors.append("missing mandatory gate: "+gate);continue
        require(g.get("status")=="pass","mandatory gate not passed: "+gate)
        require(nonempty(g.get("evidence")),"missing evidence reference: "+gate)
        require(g.get("source_commit")==expected_commit and g.get("run_id")==expected_run and g.get("attempt")==expected_attempt,"stale or mismatched gate evidence: "+gate)
    issues=p.get("findings")
    if not isinstance(issues,list):errors.append("findings list missing");issues=[]
    for i,f in enumerate(issues):
        if not isinstance(f,dict):errors.append(f"invalid finding {i}");continue
        require(f.get("priority") in ("P0","P1","P2","P3"),f"invalid priority: finding {i}")
        require(f.get("status") in ("resolved","verified_false_positive","open","deferred"),f"invalid finding status {i}")
        if f.get("priority") in ("P0","P1") or f.get("release_blocking") is True:
            require(f.get("status") in ("resolved","verified_false_positive"),f"unresolved blocking finding {i}")
        if f.get("status") in ("resolved","verified_false_positive"):
            require(nonempty(f.get("verification")),f"missing closure proof: finding {i}")
    require(p.get("actual_visual_review") is True,"actual visual/gameplay review not attested")
    require(p.get("preview_or_deferred_tests") is False,"preview or deferred tests cannot qualify")
    return errors

def compare(base,current):
    if not isinstance(base,dict) or not isinstance(current,dict):return {"status":"unknown","reason":"invalid measurements"}
    if (not all(nonempty(base.get(k)) and base.get(k)==current.get(k) for k in CONDITIONS)
        or not nonempty(base.get("repository")) or base.get("repository")!=current.get("repository")):
        return {"status":"unknown","reason":"different or missing comparison conditions"}
    for x in (base,current):
        if not valid_sha(x.get("commit"),40) or not nonempty(x.get("evidence")):
            return {"status":"unknown","reason":"missing source or evidence"}
    rows=[]
    for key,(direction,limit) in METRICS.items():
        old=base.get("metrics",{});new=current.get("metrics",{})
        a=old.get(key) if isinstance(old,dict) else None;b=new.get(key) if isinstance(new,dict) else None
        if type(a) not in (float,int) or type(b) not in (float,int) or not math.isfinite(a) or not math.isfinite(b) or a<=0 or b<=0:
            rows.append({"metric":key,"status":"unknown"});continue
        change=(b-a)*100/a
        regression=change if direction=="lower" else -change
        rows.append({"metric":key,"baseline":a,"candidate":b,"change_pct":round(change,2),
                     "default_review_threshold_pct":limit,"status":"regression_lead" if regression>limit else "within_default_threshold"})
    return {"status":"review_required","metrics":rows,"note":"Illustrative triage thresholds, not a release verdict. Approved project budgets and measurement variance override defaults."}

def fingerprint(repository,subsystem,scenario,defect):
    """Stable identifier for confirmed same defect, not for raw log text."""
    chunks=[" ".join(x.casefold().split()) for x in (repository,subsystem,scenario,defect)]
    if any(not c for c in chunks):raise ValueError("all fingerprint fields required")
    return hashlib.sha256("\0".join(chunks).encode()).hexdigest()[:24]

def main():
    p=argparse.ArgumentParser(description=__doc__);sub=p.add_subparsers(dest="command",required=True)
    a=sub.add_parser("validate");a.add_argument("passport",type=Path);a.add_argument("apk",type=Path);a.add_argument("--repository",required=True);a.add_argument("--commit",required=True);a.add_argument("--run",required=True,type=int);a.add_argument("--attempt",required=True,type=int)
    a=sub.add_parser("compare");a.add_argument("baseline",type=Path);a.add_argument("candidate",type=Path)
    a=sub.add_parser("fingerprint");a.add_argument("repository");a.add_argument("subsystem");a.add_argument("scenario");a.add_argument("defect")
    args=p.parse_args()
    try:
        if args.command=="validate":
            errors=validate_passport(json.loads(args.passport.read_text()),args.apk,args.repository,args.commit,args.run,args.attempt)
            print(json.dumps({"status":"blocked" if errors else "passport_checks_passed","errors":errors,
              "note":"Validates structure and exact APK bytes; does not authenticate reviewer or independently verify external gate claims, signing certificate, visual review or publication."},indent=2))
            return int(bool(errors))
        if args.command=="compare":
            print(json.dumps(compare(json.loads(args.baseline.read_text()),json.loads(args.candidate.read_text())),indent=2));return 0
        print(fingerprint(args.repository,args.subsystem,args.scenario,args.defect));return 0
    except (ValueError,OSError,TypeError) as e:
        print("Invalid or unavailable evidence: "+str(e),file=sys.stderr);return 2

if __name__=="__main__":sys.exit(main())
