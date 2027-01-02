"""Checks a prompt before it goes to the owner. Usage: python3 check-prompt.py codex|gemini FILE"""
import re
import sys

who = sys.argv[1].lower()
text = open(sys.argv[2], encoding="utf-8").read()
bad = []


def has(pattern):
    return re.search(pattern, text, re.I)


if who == "codex":
    topics = {
        "damaged saved data": r"damaged|corrupt",
        "permissions": r"permission|who is allowed|someone who is allowed",
        "private information": r"private (thing|info|record|data)|privacy",
        "misuse": r"cheat|exploit|abuse|forge|tamper",
        "late or repeated messages": r"arrive late|out of order|wrong order",
    }
    for name, pattern in topics.items():
        found = has(pattern)
        if found:
            bad.append("Codex may be blocked: %s (%r)" % (name, found.group(0)))
    parts = len(re.findall(r"^PART \d", text, re.M))
    if parts > 3:
        bad.append("Too big for Codex: %d parts, split it" % parts)

for line in text.splitlines():
    if re.search(r"\branks?\b", line, re.I) and re.search("gatekeeper", line, re.I) and not re.search("not a rank", line, re.I):
        bad.append("Gatekeeper written like a rank: " + line.strip()[:80])

needed = {
    "do not merge": r"(not|nothing)[^.]*merge",
    "do not install": r"(not|nothing)[^.]*install",
    "game folder": "game folder",
    "saved settings": "saved settings",
    "backups": "backups",
    "Battle.net": r"battle\.net",
}
for name, pattern in needed.items():
    if not has(pattern):
        bad.append("Missing safety line: " + name)

print("\n".join("STOP: " + b for b in bad) or "OK to send")
sys.exit(1 if bad else 0)
