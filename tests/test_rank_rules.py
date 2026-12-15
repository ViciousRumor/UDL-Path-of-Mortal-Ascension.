import json
import re
import unittest
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
class RankRulesTests(unittest.TestCase):
    def test_catalog(self):
        data = json.loads((ROOT / "editions/data.json").read_text(encoding="utf-8"))
        quests = data["quests"]
        self.assertEqual(len({q["id"] for q in quests}), len(quests))
        for rank, count, favor in [("Initiate",13,150),("Squire",15,320)]:
            mandatory = [q for q in quests if q["rank"] == rank and q["type"] == "Mandatory" and not q.get("pool") and not q.get("finalStep")]
            self.assertEqual(len(mandatory), count)
            self.assertEqual(sum(q["favor"] for q in mandatory), favor)
    def test_rules(self):
        rules = (ROOT / "editions/rank-rules.js").read_text(encoding="utf-8")
        for rank, values in [("Initiate",(30,0,13,150,30,0,180)),("Squire",(0,3,15,320,80,100,500))]:
            line = next(l for l in rules.splitlines() if l.strip().startswith(rank+":"))
            fields = ["days","months","mandatoryCount","mandatoryFavor","electiveFavor","epicFavor","totalFavor"]
            self.assertEqual(tuple(int(re.search(r"\b"+f+r":(\d+)",line).group(1)) for f in fields),values)
        for path in ["leadership/index.html","mortals/index.html","knights/index.html"]:
            self.assertIn("editions/rank-rules.js", (ROOT/path).read_text(encoding="utf-8"))
if __name__ == "__main__":
    unittest.main()
