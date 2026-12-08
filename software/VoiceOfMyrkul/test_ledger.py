import tempfile, unittest
from pathlib import Path
from ledger import Ledger
class TestLedger(unittest.TestCase):
    def test_workflow(self):
        with tempfile.TemporaryDirectory() as d:
            l=Ledger(str(Path(d)/"test.sqlite3"))
            a=l.assign("g","k","m","Q","Objective",10)
            with self.assertRaises(ValueError): l.submit("other","m",a,"proof")
            with self.assertRaises(ValueError): l.submit("g","x",a,"proof")
            l.submit("g","m",a,"proof")
            with self.assertRaises(ValueError): l.review("g","m",a,"rejected","reason")
            with self.assertRaises(ValueError): l.review("g","k",a,"approved","reason")
            l.review("g","k",a,"more_proof","Need witness")
            l.submit("g","m",a,"new proof")
            l.review("g","k",a,"rejected","Not sufficient")
            self.assertEqual(l.balance("g","m"),0)
if __name__=="__main__": unittest.main()
