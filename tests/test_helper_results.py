"""Synthetic accounts only. Run from the repository root."""
import importlib.util
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
import zlib

READER = Path('tools/read-test-results.py')
spec = importlib.util.spec_from_file_location("reader", READER)
reader = importlib.util.module_from_spec(spec)
spec.loader.exec_module(reader)


def sample(code="T1", worked=1, problem=0, old=False):
    ver = 2750 if old else 2760
    fact = "2,1700000000,1,0,1,0"
    raw = (f"BLT1|{code}|D1:2760,2760,70000,16001,1,1920,1080,1000,3,50,60"
           f"|R{ver},215,{worked},{problem},0:{fact if worked else ''}:{fact if problem else ''}:"
           "|C1:0:A1:N2,S12,Z;L1,15,0,0:20.14.30;E1,80:S14")
    return f'{raw}|{zlib.adler32(raw.encode()):08x}'


def saved(raw):
    return 'UDLBlackLedgerTestDB = "' + raw + '"'


class TestHelper(unittest.TestCase):
    def test_numbers(self):
        self.assertEqual(len(reader.IDS), 253)
        self.assertEqual(len(set(reader.IDS)), 253)

    def test_parts_and_damage(self):
        raw = sample()
        self.assertEqual(reader.parse(saved(raw)), reader.parse("BLT 1/2 "+raw[:40]+"\nBLT 2/2 "+raw[40:]))
        for bad in (raw[:-1]+"x", raw.replace("T1","T2"), "BLT 2/2 "+raw):
            with self.assertRaises(ValueError):
                reader.parse(saved(bad))
        for bad in ("UDLBlackLedgerCharDB = {}", saved(raw)+"\nprint('unexpected')", "os.execute('bad')"):
            with self.assertRaises(ValueError):
                reader.parse(bad)

    def test_future_and_pairs(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder=Path(tmp)
            def write(code,token,answer):
                raw=sample(code).rsplit("|",1)[0].replace("|","~").replace("2760,2760","2770,2810").replace("R2760","R2770")
                raw+=f"~D50215:{token},1700000000,{answer}"
                packed=raw+"~"+format(zlib.adler32(raw.encode()),"08x")
                p=folder/(code+".txt")
                p.write_text("UDLBlackLedgerTestSaveFailed = 1\n"+saved(packed))
                return p
            a=write("T1",12345678,1)
            def read(token,answer):
                return subprocess.check_output([sys.executable,"-B",READER,a,write("T2",token,answer)],text=True)
            self.assertIn("215 | worked", read(12345678,1))
            self.assertIn("both sides agree",read(12345678,1))
            self.assertNotIn("both sides agree",read(12345679,1))
            self.assertIn("both sides disagree",read(12345678,2))
            self.assertNotIn("both sides agree",read(12345678,0))

    def test_join(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            def run(*args):
                return subprocess.run([sys.executable, "-B", READER, *args], capture_output=True, text=True)
            x = folder/"UDLBlackLedgerTest.lua"
            x.write_text(saved(sample(problem=1)))
            self.assertIn("215 | problem",run(folder).stdout)
            y=folder/"second.txt"
            y.write_text(saved(sample("T2")))
            report=run(x,y,"--game",folder/"game.json")
            self.assertEqual(report.returncode,0)
            self.assertIn("215 | disagree",report.stdout)
            self.assertEqual(len(report.stdout.splitlines()),253)
            self.assertEqual(len(json.loads((folder/"game.json").read_text())["reports"]),2)
            y.write_text(saved(sample(old=True)))
            self.assertIn("215 | not seen | T1 v2750",run(y).stdout)
            for name in ("UDLBlackLedger.lua","UDLBlackLedgerTest.lua.bak","other.lua"):
                bad=folder/name
                bad.write_text('OtherDB = "PrivateGuild PrivatePerson PrivateWhisper"')
                reply=run(x,bad)
                self.assertNotEqual(reply.returncode,0)
                self.assertNotIn("Private",reply.stdout+reply.stderr)
                self.assertFalse(reply.stdout)


if __name__=="__main__":
    unittest.main()
