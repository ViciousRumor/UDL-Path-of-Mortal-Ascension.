"""Read only Test Helper reports. Never import, evaluate or print input as Lua."""
import argparse
import collections
import json
from pathlib import Path
import re
import sys
import zlib

ROOT = Path(__file__).resolve().parents[1] / "addon" / "UDLBlackLedgerTest"
CHECKS = (ROOT / "Checks.lua").read_text(encoding="utf8")
IDS = list(map(int, re.findall(r"^\{(\d+),", CHECKS, re.M)))
PROBES = (ROOT / "Probes.lua").read_text(encoding="utf8")


def names(key):
    return re.search(r"H\." + key + r" = names\(\[\[(.*?)\]\]", PROBES, re.S)[1].split()


def labels(key):
    return re.findall(r'"([^"]+)"', CHECKS.split("H." + key + " = {")[1].split("}")[0])


APIS, FIELDS = names("apiNames"), names("fieldNames")
EVENTS, SOURCES = labels("events"), labels("sources")
SCREENS = re.findall(r'"(\w+)"', re.search(r"^order = \{(.*)\}", (ROOT.parent / "UDLBlackLedger" / "Panel.lua").read_text(encoding="utf8"), re.M)[1]) + ["settings", "home"]
LEDGER = ROOT.parent / "UDLBlackLedger"
SCANS = re.findall(r'"(\w+)"', (LEDGER / "Panel.lua").read_text(encoding="utf8").split("G.SCANS = {", 1)[1].split("}", 1)[0])
PANEL_FILES = re.findall(r'"(\w+\.lua)"', (LEDGER / "PanelStart.lua").read_text(encoding="utf8").split("ns.PANEL_FILES = {", 1)[1].split("}", 1)[0])
KINDS = {"M": "missing", "P": "present only", "E": "error", "0": "no returns"}
TOKEN = re.compile(r"N(?:-?\d{1,10}(?:\.\d{1,4})?)?|S\d{1,10}|[TFZUCRX]|A(?:/\d{1,4})*")
CONTEXT = ["outside", "dungeon", "raid", "battleground"]
METHOD = ["auto", "recorded", "guildmate", "eyes"]
STATE = ["worked", "problem", "skipped"]


def require(valid):
    if not valid:
        raise ValueError("Invalid Test Helper format, version or facts.")


def numbers(s, count=None, sep=","):
    parts = s.split(sep)
    require(count is None or len(parts) == count)
    require(all(re.fullmatch(r"-?\d{1,10}", p) for p in parts))
    return [int(x) for x in parts]


def lookup(seq, n):
    require(1 <= n <= len(seq))
    return seq[n - 1]


def shape(text):
    if text in KINDS:
        return KINDS[text]
    tokens = text.split(",")
    require(all(TOKEN.fullmatch(t) for t in tokens))
    return [{"fields": [lookup(FIELDS, int(i)) for i in t.split("/")[1:]]}
            if t.startswith("A") else t for t in tokens]


def sample(line):
    tag = line[0]
    raw, _, more = line[1:].partition(":")
    if tag == "T":
        return ["trackers", [numbers(r, 6, ".") for r in raw.split(",") if r]]
    args = numbers(raw)
    if tag == "A":
        name = lookup(APIS, args[0])
        if name in ("GetMoney","GetPlayerFacing","C_Map.GetUserWaypoint") or "Position" in name or "WorldPos" in name:
            more = re.sub(r"N-?\d+\.?\d*", "N", more)
        return ["function", name, shape(more)]
    if tag == "L":
        require(len(args) == 4 and args[1] in (12, 15, 22))
        return ["screen", lookup(SCREENS, args[0]), *args[1:],
                [numbers(r, 3, ".") for r in more.split(",") if r]]
    if tag == "E":
        return ["event", lookup(EVENTS, args[0]), args[1], shape(more)]
    if tag == "B":
        return ["blocked", lookup(EVENTS, args[0]), lookup(APIS, args[1]) if args[1] else "unknown", args[2]]
    if tag == "X":
        return ["error", lookup(SOURCES, args[0]) if args[0] else "unknown", *args[1:]]
    require(tag in ("V", "M"))
    return ["version and time" if tag == "V" else "media", args]


def extract(text):
    text = re.sub(r"(?m)^[ \t]*UDLBlackLedgerTestSaveFailed\s*=\s*(?:nil|1)\s*;?[ \t]*$", "", text).strip()
    if text.startswith("BLT "):
        parts = []
        for line in text.splitlines():
            m = re.fullmatch(r"BLT (\d+)/(\d+) (\S+)", line.strip())
            require(m and int(m[1]) == len(parts) + 1 and int(m[2]) == len(text.splitlines()))
            parts.append(m[3])
        return "".join(parts)
    match = re.fullmatch(r'UDLBlackLedgerTestDB\s*=\s*"([^"\\]+)"\s*;?', text)
    if not match:
        raise ValueError("Only UDLBlackLedgerTest.lua or numbered Test Helper text is accepted. Never send the main saved file.")
    return match[1]


def parse(text):
    data = extract(text)
    sep = "~" if data.startswith("BLT1~") else "|"
    payload, _, checksum = data.rpartition(sep)
    require(payload.isascii() and len(payload) <= 1530000)
    if f"{zlib.adler32(payload.encode()):08x}" != checksum:
        raise ValueError("Checksum mismatch. Copy the entire report again.")
    version, code, *items = payload.split(sep)
    require(version == "BLT1" and re.fullmatch("T[1-9]", code))
    results, details, copies = {}, {}, {}
    require(sum(len(x)+1 for x in items if not x.startswith("C")) <= 510000)
    for item in items:
        key, _, body = item.partition(":")
        if key.startswith("D"):
            index, = numbers(key[1:], 1)
            require(index in range(1,11) or 1100 < index <= 1399 or 49001<=index<=49004
                    or index//10000 in (2,3,4,5) and index%10000 in IDS)
            require(index not in details)
            details[index] = numbers(body)
            if index>=50000:
                token, stamp, answer = numbers(body,3)
                require(10000000<=token<=99999999 and stamp>0 and answer in range(4))
        elif key.startswith("C"):
            ctx, = numbers(key[1:], 1)
            location = lookup(CONTEXT, ctx)
            full, _, lines = body.partition(":")
            require(full in ("0","1") and len(lines) <= 254000 and location not in copies)
            copies[location] = {"truncated": full == "1", "rows": [sample(x) for x in lines.split(";") if x]}
        else:
            require(key.startswith("R"))
            ver, num, *counts = numbers(key[1:], 5)
            require(0 < ver <= 999999999 and num in IDS and min(counts) >= 0 and sum(counts)>0)
            facts = body.split(":")
            require(len(facts) == 3 and (ver,num) not in results)
            evidence = []
            for status, count, proof in zip(STATE, counts, facts):
                require(bool(count) == bool(proof))
                if count:
                    method, stamp, *values = numbers(proof, 6)
                    require(stamp>0 and method in range(1,5))
                    evidence.append([status,count,lookup(METHOD,method),stamp,values])
            results[ver,num]=evidence
    require(len(details[1])==11 and all(0 < v <= 999999999 for v in details[1][:2]))
    return code, results, details, copies


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("inputs", type=Path, nargs="+")
    p.add_argument("--game", type=Path, help="Write anonymous simulation tables to a new JSON file")
    args = p.parse_args()
    joined = collections.defaultdict(list)
    game=[]
    actions=collections.defaultdict(dict)
    latest=0
    for source in args.inputs:
        files = sorted(source.rglob("UDLBlackLedgerTest.lua")) if source.is_dir() else [source]
        if not files:
            raise ValueError("No Test Helper file in the folder.")
        for path in files:
            if path.name.lower() == "udlblackledger.lua" or path.suffix.lower()==".bak":
                raise ValueError("Refused a main addon file or backup. Use UDLBlackLedgerTest.lua.")
            require(path.stat().st_size<=1600000)
            code, results, details, copies = parse(path.read_text(encoding="utf-8-sig"))
            report = {"tester":code,"diagnostics":details,"copies":copies}
            if 10 in details:
                data = details[10]
                require(len(data) % 4 == 0 and len(data) <= len(SCANS)*4)
                faults = {}
                for i in range(0, len(data), 4):
                    job, count, source, line = data[i:i+4]
                    name = lookup(SCANS, job)
                    require(name not in faults and count > 0 and 0 <= line <= 99999)
                    faults[name] = {"count":count,"file":lookup(PANEL_FILES, source) if source else None,"line":line}
                report["scanFaults"] = faults
            game.append(report)
            version=details[1][0]
            latest=max(latest,version)
            for key,values in details.items():
                if key>=50000:
                    token, stamp, answer=values
                    actions[key-50000,version,token][code]=(stamp,answer)
            for (ver,num), records in results.items():
                extra=[]
                if ver==version:
                    for base,label in ((20000,"line"),(30000,"show"),(40000,"event")):
                        if base+num in details:
                            extra.append(f"{label} {details[base+num]}")
                joined[num].append((code,ver,records,extra))
            for num in IDS:
                if (version,num) not in results:
                    extra=[f"{label} {details[base+num]}" for base,label in ((20000,"line"),(30000,"show"),(40000,"event")) if base+num in details]
                    if extra:
                        joined[num].append((code,version,[],extra))
    if args.game:
        with args.game.open("x",encoding="utf8") as f:
            json.dump({"format":1,"media":labels("media"),"bindings":labels("bindings"),"reports":game},f,indent=1)
    for n in sorted(IDS):
        by_tester = {}
        facts = []
        for code,ver,records,extra in joined[n]:
            if extra:
                facts.append(f"{code} v{ver} "+" ".join(extra))
            for status,count,how,stamp,values in records:
                if status!="skipped" and ver==latest:
                    by_tester[code]=max(by_tester.get(code,0),2 if status=="problem" else 1)
                facts.append(f"{code} v{ver} {status} x{count} {how} {stamp} {values}")
        for (num,ver,token), peers in actions.items():
            if n!=num or len(peers)<2:
                continue
            stamps=[v[0] for v in peers.values()]
            if max(stamps)-min(stamps)>15:
                continue
            answers={v[1] for v in peers.values()}
            label="same action, partial"
            if answers=={1} or answers=={2}:
                label="both sides agree on "+("worked" if answers=={1} else "problem")
            elif 1 in answers and 2 in answers:
                label="both sides disagree"
            facts.append(f"v{ver} action {token} {','.join(sorted(peers))} {label}")
        verdicts=set(by_tester.values())
        answer="disagree" if len(verdicts)>1 else "problem" if 2 in verdicts else "worked" if verdicts else "not seen"
        print(n,answer,*facts,sep=" | ")


if __name__=="__main__":
    try:
        main()
    except (ValueError, IndexError, KeyError, OSError, UnicodeError) as exc:
        print(str(exc) if type(exc)==ValueError and str(exc).startswith(("Invalid Test","Checksum","Only UDL","Refused","No Test")) else "Cannot read report or create output. Check format and destination.",file=sys.stderr)
        sys.exit(1)
