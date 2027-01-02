"""Read only Test Helper reports. Never import, evaluate or print input as Lua."""
import argparse
import collections
from functools import lru_cache
import json
from pathlib import Path
import re
import sys
import zlib
from typing import NamedTuple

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
PANEL = (ROOT.parent / "UDLBlackLedger" / "Panel.lua").read_text(encoding="utf8")
SCREENS = re.findall(r'"(\w+)"', re.search(r"^order = \{(.*)\}", PANEL, re.M)[1]) + ["settings", "home"]
SCREEN_NAMES = dict(re.findall(r'^card\("(\w+)",\s*"([^"]+)"', PANEL, re.M))
SCREEN_NAMES.update(settings="Settings", home="Home")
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



PLACES = ["Alone", "Open world", "With a guildmate", "Dungeon", "Raid", "Battleground"]
ANSWERS = ["Works", "Problem", "Not tested"]
STAGES = ["diagnostics", "lines", "single reading", "settings", "profile", "probe",
          "tracker", "binding", "media", "screen count", "screen", "automatic checks"]
REASONS = ["missing hook", "blocked", "error", "empty", "could not parse", "could not read"]
STOPPED = ["combat", "zone change", "logout", "cancelled", "blocked", "error", "in progress"]
SCREEN_FLAGS = ["cut text", "too wide", "too tall", "white texture", "page or card overflow",
                "scroll position", "duplicate tooltip", "could not read", "shortened on purpose",
                "unnecessary scroll bar", "overlap", "below edge", "beyond right edge"]
CONTROL_KINDS = ["label", "button caption", "texture", "page", "card", "scroll bar", "tracker line", "control"]
CONTROL_PLACES = ["unknown position", "top left", "top center", "top right", "middle left", "center",
                  "middle right", "bottom left", "bottom center", "bottom right"]
SCREEN_ERROR = {-2: "drawing error", -3: "screen changed", -4: "no measurements", -5: "could not read"}
STEP_REASONS = {51: "fresh sample", 52: "diagnostic seen", 53: "new alert",
                54: "loot line visible", 55: "roll started", 56: "could not read",
                57: "waiting for an opportunity", 58: "playback refused",
                401: "observed", 402: "wrong reading", 403: "prerequisite missing",
                404: "could not read", 405: "incomplete measurement", 406: "waiting for a prior observation"}


@lru_cache(maxsize=1)
def catalog_version():
    toc = (ROOT / "UDLBlackLedgerTest.toc").read_text(encoding="utf8")
    match = re.search(r"^## Version: (\d+)\.(\d+)\.(\d+)$", toc, re.M)
    require(match)
    major, minor, patch = map(int, match.groups())
    return major * 10000 + minor * 10 + patch


@lru_cache(maxsize=1)
def checklist():
    tasks = (ROOT / "Tasks.lua").read_text(encoding="utf8")
    parts = dict(re.findall(r'\{(\d+),\s*"([^"]+)"[^}]*\}', tasks))
    return {int(k): v for k, v in parts.items()}


@lru_cache(maxsize=1)
def catalog():
    # Use the shipped task definitions. No external checklist or report can lower a required count.
    tasks = (ROOT / "Tasks.lua").read_text(encoding="utf8")
    groups = {int(n): group for group, row in re.findall(r"^\s*([ABCDE])\s*=\s*\{([\d, ]+)\}", tasks, re.M)
              for n in re.findall(r"\d+", row)}
    counts = {n: 1 for n, g in groups.items() if g == "A"}
    auto_req = re.search(r"local\s+autoReq\s*=\s*\{([^}]+)\}", tasks)
    if auto_req:
        counts.update({int(n): int(c) for n, c in re.findall(r"\[(\d+)\]\s*=\s*(\d+)", auto_req[1])})
    for source in ("Automatic.lua", "Evidence.lua"):
        body = (ROOT / source).read_text(encoding="utf8")
        match = re.search(r"local\s+required\s*=\s*\{([^}]+)\}", body)
        require(match)
        counts.update({int(n): int(c) for n, c in re.findall(r"\[(\d+)\]\s*=\s*(\d+)", match[1])})
    require(len(groups) == 296 and all(n in counts for n, g in groups.items() if g in ("A", "C")))
    return groups, counts


class Step(NamedTuple):
    number: int
    index: int
    judge: int
    answer: int
    reason: int
    version: int
    place: int
    time: int
    attempt: int
    total: int


class Evidence(dict):
    """Retain the legacy mapping of R lines separately from step proofs."""

    def __init__(self, version):
        super().__init__()
        self.format = version
        self.steps = {}
        self.groups, self.required = catalog() if version == "BLT2" else ({n: "" for n in IDS}, {})

    def add_step(self, step):
        s = step
        require(s.number in self.groups and 1 <= s.index <= s.total <= 512)
        require(0 < s.version <= 999999999 and 0 < s.time <= 4000000000)
        require(0 < s.attempt <= 99999999 and 0 <= s.reason <= 99999999)
        require(s.answer in (1, 2, 3) and 1 <= s.place <= len(PLACES))
        # A single report may retain older attempts after a task gains steps.
        if s.judge == 2:
            if s.number in checklist() and s.index == 1 and s.total == 1:
                pass
            else:
                require(self.groups[s.number] == "A" and s.index == s.total)
                if s.version == catalog_version():
                    require(s.total == self.required.get(s.number, 1))
        else:
            require(s.judge == 1)
            require(not (self.groups[s.number] == "A" and s.index == s.total))
            if s.version == catalog_version():
                require(s.total == self.required.get(s.number, 1))
        attempts = self.steps.setdefault(s.number, {})
        rows = attempts.setdefault((s.version, s.attempt), {})
        require(s.index not in rows and (not rows or next(iter(rows.values())).total == s.total))
        rows[s.index] = s


@lru_cache(maxsize=1)
def choices():
    # Only display the fixed answer choices shipped with the helper.
    tasks = (ROOT / "Tasks.lua").read_text(encoding="utf8")
    rows = re.findall(r'^ask\((\d+),\s*\d+,\s*\d+,\s*"[^"]+",\s*\{[^}]*\},[^{]*\{([^}]+)\}', tasks, re.M)
    return {int(n): re.findall(r'"([^"]+)"', reasons) for n, reasons in rows}


def reason_text(step):
    if step.judge == 1:
        return STEP_REASONS.get(step.reason, "")
    if step.answer == 1:
        return "Yes"
    if step.answer == 3:
        return {7: "Not sure", 8: "Later"}.get(step.reason, "Waiting")
    if step.reason == 0 and step.number in checklist():
        return checklist()[step.number]
    options = choices().get(step.number, [])
    return options[step.reason-1] if 1 <= step.reason <= len(options) else "Problem"


def verdict(evidence, version, number):
    attempts = evidence.steps.get(number, {})
    latest = max((key for key in attempts if key[0] == version), default=None)
    if not latest:
        return "Not tested"
    rows = attempts[latest]
    if any(s.answer == 2 for s in rows.values()):
        return "Problem"
    if len(rows) == next(iter(rows.values())).total and all(s.answer == 1 for s in rows.values()):
        return "Works"
    return "Not tested"


def scan_version(details):
    # A saved scan can predate the helper that exported it.
    scan = details.get(7)
    if scan is not None:
        return scan[14] if len(scan) >= 15 else min(details[1][1], 2820)
    return details[1][1]


def control_name(code, version):
    if version < 2830:
        return f"Control {code}"
    kind, place = divmod(code - 60000, 10)
    return f"{lookup(CONTROL_KINDS, kind)} at {CONTROL_PLACES[place]}"


def screens(details):
    limit = 32 if scan_version(details) >= 2830 else 8
    for key, values in sorted(details.items()):
        if 1100 < key < 1600:
            require(len(values) == 4 or 12 <= len(values) <= 12 + 6 * limit and (len(values)-12) % 6 == 0)
            require(values[0] == key % 100 and 9 <= values[1] <= 22)
            yield values


def screen_counts(details):
    totals = collections.Counter()
    for _, _, fit, clip, *more in screens(details):
        if fit == -1:
            totals["unavailable"] += 1
        elif fit < 0 or any(more[5:7]):  # Drawing fault or unread controls, counted once.
            totals["errors"] += 1
        else:
            totals["fit"] += fit
            totals["text"] += clip
            totals["shortened"] += more[8::6].count(9)
            totals["warnings" if fit or clip or any(more[1:5]) else "clear"] += 1
    return totals


def scan_lines(info, copies):
    version, helper, *_, duration = info[1]
    recording = "Recording" if info.get(9) == [1] else "Not recording"
    yield f"Ledger v{version} | Helper v{helper} | {recording} | {duration}s recorded"
    settings = info.get(2)
    if settings and len(settings) == 4:
        size, scale, simple, sharing = settings
        scale_text = f"{scale}%" if scale > 10 else str(scale)
        yield (f"Settings | text {size} | scale {scale_text} | "
               f"simple {'on' if simple else 'off'} | sharing {'on' if sharing else 'off'}")
    totals = screen_counts(info)
    if totals:
        yield "Screens | " + " | ".join(f"{key} {totals[key]}" for key in
                                        ("clear", "warnings", "errors", "unavailable", "fit", "text", "shortened"))
    previous = info.get(16)
    if previous and previous != info.get(7):
        require(len(previous) in (14, 15))
        yield (f"Previous scan problem | {previous[7]} | warnings {previous[5]} | "
               f"media failures {previous[3]} | measurement errors {previous[4]} | helper errors {previous[6]}")
    scan = info.get(7, [])
    if len(scan) in (14, 15):
        if len(scan) == 15:
            yield f"Screen scan v{scan[14]}"
        order = {0: "A to Z", 1: "Own order"}.get(scan[10], "Could not read")
        yield (f"Scan {scan[7]} | {scan[8]}s | attempts {scan[11]} | warnings {scan[5]} | "
               f"helper errors {scan[6]} | media failures {scan[3]} | media unread {scan[12]} | {order}")
        if scan[9]:
            yield "Scan incomplete | " + lookup(STOPPED, scan[9])
        if scan[13]:
            yield "Scan detail limit reached"
    media_names = labels("media")
    for index, state in enumerate(info.get(5, []), 1):
        if state != 1:
            media = lookup(media_names, index)
            yield f"Media | {media} | " + ("failed" if state == 0 else "could not read")
    if info.get(14) == [1]:
        yield "Step history limit reached"
    if 10 in info:
        data = info[10]
        require(len(data) % 4 == 0)
        for i in range(0, len(data), 4):
            job, count, source, line = data[i:i+4]
            file = lookup(PANEL_FILES, source) if source else "unknown"
            yield f"Scan error | {lookup(SCANS, job)} | {count} times | {file} | line {line}"
    for key, data in sorted(info.items()):
        if key == 15 or key >= 60000:
            require(len(data) % 2 == 0)
            for stage, why in zip(data[::2], data[1::2]):
                label = f"Check {key-60000}" if key > 60000 else "Scan"
                yield f"{label} | {lookup(STAGES, stage)} | {lookup(REASONS, why)} | Retry the scan out of combat"
    for i, size, fit, clip, *rest in screens(info):
        if not rest:
            continue
        reason, white, wide, scroll, tip, fault, unread, motion, *controls = rest
        if not controls and not any((fit, clip, white, wide, scroll, tip, fault, unread)):
            continue
        status = SCREEN_ERROR.get(fit, "Measured")
        if fit == -1:
            status = "Unavailable | " + {1: "rank", 2: "progress", 3: "setting", 4: "switch"}.get(reason, "unknown")
        name = SCREEN_NAMES[lookup(SCREENS, i)]
        yield (f"{name} at {size} | {status} | fit {max(0, fit)} | text {clip} | "
               f"white {white} | overflow {wide} | scroll {scroll} | tooltip {tip} | fault {fault} | "
               f"unread {unread} | motion {motion}")
        for pos in range(0, len(controls), 6):
            why, control, w, room, h, tall = controls[pos:pos+6]
            label = control_name(control, scan_version(info))
            flag = lookup(SCREEN_FLAGS, why)
            if why == 9:
                yield f"  Note | {label} | {flag} | full text on hover"
            else:
                dims = f" | {w} by {h} in {room} by {tall}" if any((w, room, h, tall)) else ""
                yield f"  {label} | {flag}{dims}"
    for place, data in copies.items():
        yield f"{place} | captures {len(data['rows'])} | limit reached {bool(data['truncated'])}"
        for row in data["rows"]:
            if row[0] == "error":
                _, source, line, kind, elapsed = row
                message = {1: "nil value", 2: "number", 3: "other"}.get(kind, "unknown")
                yield f"Error | {source} | line {line} | {message} | {elapsed}s"
            elif row[0] == "blocked":
                yield " | ".join(map(str, row))


def pair_notes(number, actions):
    # A shared token can explain a result but is never a step proof.
    for (num, ver, token), peers in actions.items():
        if number != num or len(peers) < 2:
            continue
        stamps = [v[0] for v in peers.values()]
        if max(stamps) - min(stamps) > 15:
            continue
        answers = {v[1] for v in peers.values()}
        label = "same action, partial"
        if answers == {1} or answers == {2}:
            label = "both sides agree on " + ("worked" if answers == {1} else "problem")
        elif 1 in answers and 2 in answers:
            label = "both sides disagree"
        yield f"v{ver} action {token} {', '.join(sorted(peers))} {label}"


def report_version(evidence, info):
    ledger, helper = info[1][0], info[1][1]
    if ledger == helper:
        return ledger
    versions = {ver for attempts in evidence.steps.values() for ver, _ in attempts}
    primary, fallback = (helper, ledger) if helper >= 2900 else (ledger, helper)
    if primary in versions:
        return primary
    if fallback in versions:
        return fallback
    return primary


def print_steps(reports, actions):
    # Never splice proofs from different attempts, versions, files or testers.
    groups = next(e.groups for _, e, _, _ in reports if e.format == "BLT2")
    latest = max(report_version(e, info) for _, e, info, _ in reports)
    reviews = []
    for number, group in groups.items():
        lines, decisions = [], {}
        for code, evidence, info, _ in reports:
            version = report_version(evidence, info)
            answer = verdict(evidence, version, number)
            if version == latest and answer != "Not tested":
                decisions.setdefault(code, set()).add(answer)
            attempts = evidence.steps.get(number, {})
            if not attempts:
                if group == "D":
                    reason = "simulated test"
                elif group == "E":
                    reason = "old helper"
                else:
                    reason = "no step proof"
                lines.append(f"  {code} | Not tested | v{version} | {reason}")
                if evidence.format == "BLT2" and version == catalog_version() and group not in ("D", "E"):
                    total = evidence.required.get(number, 1)
                    for i in range(1, total+1):
                        lines.append(f"    Step {i} of {total} | Not tested | no proof")
            else:
                lines.append(f"  {code} | {answer} | v{version}")
            for (ver, attempt), rows in sorted(attempts.items(), reverse=True):
                total = next(iter(rows.values())).total
                for i in range(1, total+1):
                    s = rows.get(i)
                    prefix = f"    v{ver} | attempt {attempt} | Step {i} of {total}"
                    if s is None:
                        lines.append(prefix + " | Not tested | no proof")
                    else:
                        judge = "person" if s.judge == 2 else "helper"
                        why = reason_text(s)
                        lines.append(f"{prefix} | {judge} | {lookup(ANSWERS, s.answer)} | "
                                     f"reason {s.reason} {why} | {lookup(PLACES, s.place)} | {s.time}")
            detailed_versions = {key[0] for key in attempts}
            for (ver, n), records in evidence.items():
                if n == number and ver not in detailed_versions:
                    for state, count, how, stamp, _ in records:
                        lines.append(f"    v{ver} | earlier summary | {state} x{count} | {how} | {stamp}")
        lines.extend("  " + note for note in pair_notes(number, actions))
        answers = set().union(*decisions.values())
        answer = "Problem" if "Problem" in answers else "Works" if answers else "Not tested"
        disagreement = ""
        if len(answers) > 1:
            disagreement = " | testers disagree" if len(decisions) > 1 else " | reports disagree"
        reviews.append((answer != "Problem", number, answer + disagreement, lines))
    for _, number, label, lines in sorted(reviews):
        print(f"{number} | {label}")
        for line in lines:
            print(line)
    for code, evidence, info, copies in reports:
        print(code, evidence.format, sep=" | ")
        for line in scan_lines(info, copies):
            print(line)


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
        require(len(args) == 4 and 9 <= args[1] <= 22)
        return ["screen", lookup(SCREENS, args[0]), *args[1:],
                [numbers(r, 3, ".") for r in more.split(",") if r]]
    if tag == "E":
        return ["event", lookup(EVENTS, args[0]), args[1], shape(more)]
    if tag == "B":
        return ["blocked", lookup(EVENTS, args[0]), lookup(APIS, args[1]) if args[1] else "unknown", args[2]]
    if tag == "X":
        require(len(args) == 4)
        return ["error", lookup(SOURCES, args[0]) if args[0] else "unknown", *args[1:]]
    require(tag in ("V", "M"))
    return ["version and time" if tag == "V" else "media", args]


def extract(text):
    text = re.sub(r"(?m)^[ \t]*UDLBlackLedgerTestSaveFailed\s*=\s*(?:nil|1)\s*;?[ \t]*$", "", text).strip()
    if text.startswith("BLT "):
        parts = []
        lines = text.splitlines()
        for line in lines:
            m = re.fullmatch(r"BLT (\d+)/(\d+) (\S+)", line.strip())
            require(m and int(m[1]) == len(parts) + 1 and int(m[2]) == len(lines))
            parts.append(m[3])
        return "".join(parts)
    match = re.fullmatch(r'UDLBlackLedgerTestDB\s*=\s*"([^"\\]+)"\s*;?', text)
    if not match:
        raise ValueError("Only UDLBlackLedgerTest.lua or numbered Test Helper text is accepted. Never send the main saved file.")
    return match[1]


def parse(text):
    data = extract(text)
    sep = "~" if data.startswith(("BLT1~", "BLT2~")) else "|"
    payload, _, checksum = data.rpartition(sep)
    require(payload.isascii() and len(payload) <= 1530000)
    if f"{zlib.adler32(payload.encode()):08x}" != checksum:
        raise ValueError("Checksum mismatch. Copy the entire report again.")
    require(payload.count(sep) >= 2)
    version, code, *items = payload.split(sep)
    require(version in ("BLT1", "BLT2") and re.fullmatch("T[1-9]", code))
    results, details, copies = Evidence(version), {}, {}
    require(sum(len(x)+1 for x in items if not x.startswith("C")) <= 510000)
    for item in items:
        key, _, body = item.partition(":")
        if key.startswith("S"):
            require(version == "BLT2" and ":" not in item)
            results.add_step(Step(*numbers(key[1:], 10)))
        elif key.startswith("D"):
            index, = numbers(key[1:], 1)
            require(index in range(1, 17) or 1100 < index <= 1599 or index in (80, 81) or 49001 <= index <= 49004
                    or index == 60000 or index//10000 in (2, 3, 4, 5, 6) and index%10000 in results.groups)
            require(index not in details)
            details[index] = numbers(body)
            if 50000 <= index < 60000:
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
            require(0 < ver <= 999999999 and num in results.groups and min(counts) >= 0 and sum(counts)>0)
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
    require(1 in details and len(details[1])==11 and all(0 < v <= 999999999 for v in details[1][:2]))
    if version == "BLT2":
        # Validate scan data before printing any file in the batch.
        list(scan_lines(details, copies))
    return code, results, details, copies


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("inputs", type=Path, nargs="+")
    p.add_argument("--game", type=Path, help="Write anonymous simulation tables to a new JSON file")
    args = p.parse_args()
    reports = []
    joined = collections.defaultdict(list)
    game=[]
    actions=collections.defaultdict(dict)
    latest=0
    for source in args.inputs:
        files = sorted(path for path in source.rglob("*") if path.is_file()
                       and path.suffix.lower() in (".lua", ".txt")) if source.is_dir() else [source]
        if not files:
            raise ValueError("No Test Helper file in the folder.")
        for path in files:
            if path.name.lower() == "udlblackledger.lua" or path.suffix.lower()==".bak":
                raise ValueError("Refused a main addon file or backup. Use UDLBlackLedgerTest.lua.")
            require(path.stat().st_size<=1600000)
            code, results, details, copies = parse(path.read_text(encoding="utf-8-sig"))
            reports.append((code, results, details, copies))
            report = {"tester":code,"diagnostics":{k:v for k,v in details.items() if k != 11},"copies":copies}
            if results.format == "BLT2":
                report["steps"] = [s._asdict() for attempts in results.steps.values()
                                   for rows in attempts.values() for s in rows.values()]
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
                if 50000 <= key < 60000:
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
    if any(e.format == "BLT2" for _, e, _, _ in reports):
        print_steps(reports, actions)
        return
    lines = []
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
        facts.extend(pair_notes(n, actions))
        verdicts=set(by_tester.values())
        answer="disagree" if len(verdicts)>1 else "problem" if 2 in verdicts else "worked" if verdicts else "not seen"
        lines.append((answer not in ("problem", "disagree"), n, answer, facts))
    for _, n, answer, facts in sorted(lines):
        print(n, answer, *facts, sep=" | ")


if __name__=="__main__":
    try:
        main()
    except (ValueError, IndexError, KeyError, OSError, UnicodeError) as exc:
        print(str(exc) if type(exc)==ValueError and str(exc).startswith(("Invalid Test","Checksum","Only UDL","Refused","No Test")) else "Cannot read report or create output. Check format and destination.",file=sys.stderr)
        sys.exit(1)
