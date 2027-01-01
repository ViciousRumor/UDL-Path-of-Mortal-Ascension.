"""Synthetic reports only. No game files, account directories or player data."""
import contextlib
import importlib.util
import io
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
import zlib

spec = importlib.util.spec_from_file_location("helper_reader", Path("tools/read-test-results.py"))
reader = importlib.util.module_from_spec(spec)
spec.loader.exec_module(reader)


def report(*rows, code="T1", old=False, version=2820):
    v = 2760 if old else version
    header = f"D1:{v},{v},71619,16001,1,1920,1080,1000,3,50,0"
    raw = "~".join(["BLT1" if old else "BLT2", code, header, *rows])
    return f'UDLBlackLedgerTestDB = "{raw}~{zlib.adler32(raw.encode()):08x}"'


def step(index, answer=1, attempt=1, total=2, version=2820, judge=1, number=215):
    return f"S{number},{index},{judge},{answer},0,{version},1,1700000000,{attempt},{total}"


def output(*paths):
    stream = io.StringIO()
    with patch.object(sys, "argv", ["reader", *map(str, paths)]), contextlib.redirect_stdout(stream):
        reader.main()
    return stream.getvalue()


class TestStepReader(unittest.TestCase):
    def verdict(self, *rows):
        _, evidence, metadata, _ = reader.parse(report(*rows))
        return reader.verdict(evidence, metadata[1][0], 215)

    def test_proof_is_not_pooled(self):
        self.assertEqual(self.verdict(step(1), step(2)), "Works")
        self.assertEqual(self.verdict(step(1), step(2, 2)), "Problem")
        self.assertEqual(self.verdict(step(1), step(2, 3)), "Not tested")
        self.assertEqual(self.verdict(step(1), step(2, attempt=2)), "Not tested")
        self.assertEqual(self.verdict(step(1), step(2, version=2810)), "Not tested")
        self.assertEqual(self.verdict(step(1, 2), step(1, attempt=2), step(2, attempt=2)), "Works")
        self.assertEqual(self.verdict("R2820,215,1,0,0:2,1700000000,1,0,1,0::"), "Not tested")

    def test_duplicate_contradictory_and_invalid_steps(self):
        for rows in [(step(1), step(1)), (step(1), step(2, total=3)),
                     (step(1, judge=2),), (step(0),), (step(3),), (step(1, answer=4),),
                     (step(1, attempt=0),), (step(1, number=99999),)]:
            with self.subTest(rows=rows), self.assertRaises(ValueError):
                reader.parse(report(*rows))

    def test_renamed_files_and_disagreement(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            a, b, old = folder/"renamed.lua", folder/"another.txt", folder/"old.lua"
            a.write_text(report(step(1, 2), step(1, attempt=2), step(2, attempt=2)))
            b.write_text(report(step(1), step(2, 2), code="T2"))
            old.write_text(report("R2760,215,1,0,0:2,1700000000,1,0,1,0::", old=True))
            text = output(a, b, old)
            self.assertIn("215 | Problem", text)
            self.assertIn("disagree", text)
            self.assertIn("T1 | Works", text)
            self.assertIn("T2 | Problem", text)
            self.assertIn("Step 2 of 2", text)
            self.assertLess(text.index("215 | Problem"), text.index("1 | Not tested"))
            self.assertNotIn("renamed", text)
            self.assertIn("215 | Problem", output(folder))
            broken = report(step(1)).replace("T1", "T9")
            b.write_text(broken)
            with self.assertRaises(ValueError):
                output(a, b)
            self.assertEqual(b.read_text(), broken)

    def test_numbered_copy_fourth_size_and_limit(self):
        text = report(step(1), "D1401:1,13,0,0,0,0,0,0,0,0,0,1", "C1:1:L1,13,0,0:32.11.52")
        raw = reader.extract(text)
        parts = "BLT 1/2 " + raw[:35] + "\nBLT 2/2 " + raw[35:]
        code, results, details, copies = reader.parse(parts)
        self.assertEqual(code, "T1")
        self.assertEqual(details[1401][1], 13)
        self.assertTrue(copies["outside"]["truncated"])
        self.assertEqual(reader.verdict(results, 2820, 215), "Not tested")

    def test_partial_files_do_not_prove_one_another(self):
        with tempfile.TemporaryDirectory() as tmp:
            a, b = Path(tmp)/"a.lua", Path(tmp)/"b.lua"
            a.write_text(report(step(1), "D50215:12345678,1700000000,1"))
            b.write_text(report(step(2), "D50215:12345678,1700000001,1", code="T2"))
            text = output(a, b)
            self.assertIn("215 | Not tested", text)
            self.assertIn("both sides agree", text)
            self.assertNotIn("215 | Works", text)
            b.write_text(report(step(2), "D50215:12345678,1700000020,1", code="T2"))
            self.assertNotIn("both sides agree", output(a, b))

    def test_question_reasons_and_current_scan_size(self):
        with tempfile.TemporaryDirectory() as tmp:
            a = Path(tmp)/"a.lua"
            a.write_text(report("S467,1,2,2,0,2820,4,1700000000,1,1",
                                "D1501:1,13,0,1,0,0,0,0,0,0,0,1,1,3,128,80,14,14"))
            text = output(a)
            for shown in ("467 | Problem", "Loot rule beside roll",
                          "Control 3 | cut text", "128 by 14 in 80 by 14"):
                self.assertIn(shown, text)

    def test_screen_names_and_control_positions(self):
        _, _, info, copies = reader.parse(report(
            "D1113:13,9,0,1,0,0,0,0,0,0,0,1,1,60021,129,115,14,14",
            "D1128:28,15,0,1,0,0,0,0,0,0,0,1,1,60016,26,17,14,14",
            "D1142:42,22,0,1,0,0,0,0,0,0,0,0,1,60019,63,61,14,14", version=2830))
        text = "\n".join(reader.scan_lines(info, copies))
        for words in ("Ranks at 9", "button caption at top left", "Guild Roster at 15",
                      "label at middle right", "Watch at 22", "label at bottom right"):
            self.assertIn(words, text)
        self.assertNotIn("600", text)
        self.assertEqual(reader.screen_counts(info)["warnings"], 3)

    def test_partial_read_is_not_a_clear_screen(self):
        _, _, info, _ = reader.parse(report(
            "D1101:1,12,0,0,0,0,0,0,0,0,1,0",  # unread only
            "D1102:2,12,0,0,0,0,0,0,0,1,0,0",  # drawing fault only
            "D1103:3,12,0,0,0,0,0,0,0,1,1,0",  # count the attempt once
            "D1104:4,12,0,0,0,0,0,0,0,0,0,1",  # motion is not an error
            "D1105:5,12,-1,0,1,0,0,0,0,0,0,0", version=2830))
        counts = reader.screen_counts(info)
        self.assertEqual((counts["clear"], counts["errors"], counts["unavailable"]), (1, 3, 1))

    def test_empty_scroll_bar_is_a_warning(self):
        _, _, info, _ = reader.parse(report(
            "D1172:72,12,0,0,0,0,0,1,0,0,0,1,10,60064,0,0,0,0", version=2830))
        text = "\n".join(reader.scan_lines(info, {}))
        self.assertIn("Settings at 12", text)
        self.assertIn("scroll bar at middle left | unnecessary scroll bar", text)
        self.assertEqual(reader.screen_counts(info)["warnings"], 1)

    def test_layout_warnings_use_the_same_safe_positions(self):
        _, _, info, _ = reader.parse(report(
            "D1113:13,22,3,0,0,0,0,0,0,0,0,1,11,60021,1,1,0,0,12,60018,0,0,1,0,13,60080,1,0,0,0",
            version=2830))
        text = "\n".join(reader.scan_lines(info, {}))
        self.assertIn("button caption at top left | overlap", text)
        self.assertIn("label at bottom center | below edge", text)
        self.assertIn("control at unknown position | beyond right edge", text)

    def test_shortened_on_purpose_is_separate(self):
        _, _, info, _ = reader.parse(report(
            "D1142:42,15,0,0,0,0,0,0,0,0,0,1,9,60015,124,125,12,12",
            "D1128:28,13,0,1,0,0,0,0,0,0,0,1,9,60012,80,70,18,18,1,60013,63,62,14,14",
            "C1:0:L42,15,0,0:;L28,13,0,1:", version=2830))
        counts = reader.screen_counts(info)
        self.assertEqual((counts["clear"], counts["warnings"], counts["shortened"]), (1, 1, 2))
        text = "\n".join(reader.scan_lines(info, {}))
        self.assertIn("Watch at 15", text)
        self.assertIn("shortened on purpose", text)
        self.assertIn("cut text", text)

    def test_retains_all_control_details_up_to_limit(self):
        header = "D1128:28,22,0,32,0,0,0,0,0,0,0,1"
        item = ",1,60015,63,62,14,14"
        _, _, info, _ = reader.parse(report(header + item * 32, version=2830))
        self.assertEqual("\n".join(reader.scan_lines(info, {})).count("label at center"), 32)
        for version, n in [(2820, 9), (2830, 33)]:
            with self.assertRaises(ValueError):
                reader.parse(report(header + item * n, version=version))
        with self.assertRaises(ValueError):
            reader.parse(report(header + ",1,60015,12", version=2830))

    def test_untrusted_names_and_codes_are_never_echoed(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp)/"PrivateTester.lua"
            path.write_text(report(step(1, total=1)))
            self.assertNotIn("PrivateTester", output(path))
            for row in [report(code="T1 PrivateTester"), report("D3:PrivateTester"),
                        report(step(1), "C1:0:X1,42,PrivateTester,99")]:
                path.write_text(row)
                stream = io.StringIO()
                with patch.object(sys, "argv", ["reader", str(path)]), contextlib.redirect_stdout(stream):
                    with self.assertRaises(ValueError) as exc:
                        reader.main()
                self.assertNotIn("PrivateTester", str(exc.exception))
                self.assertFalse(stream.getvalue())

    def test_historical_counts_are_kept_per_attempt(self):
        for version in (2820, 2830):
            with self.subTest(version=version):
                old = step(1, total=1, number=474, version=version)
                changed = step(1, total=1, number=1, version=version)
                _, evidence, _, _ = reader.parse(report(old, changed, version=version))
                for n in (474, 1):
                    self.assertEqual(reader.verdict(evidence, version, n), "Works")
                for extra in (old, step(2, number=474, version=version)):
                    with self.assertRaises(ValueError):
                        reader.parse(report(old, extra, version=version))

    def test_count_uses_step_version_even_under_a_different_header(self):
        current = reader.catalog_version()
        self.assertEqual(reader.catalog()[1][474], 2)
        old = step(1, total=1, number=474)
        first = step(1, number=474, version=current)
        last = step(2, number=474, version=current)
        _, evidence, _, _ = reader.parse(report(old, last, version=current))
        self.assertEqual(reader.verdict(evidence, 2820, 474), "Works")
        self.assertEqual(reader.verdict(evidence, current, 474), "Not tested")
        _, evidence, _, _ = reader.parse(report(old, first, last, version=current))
        self.assertEqual(reader.verdict(evidence, current, 474), "Works")
        for number, wrong in ((474, 1), (474, 3), (1, 1), (215, 2)):
            with self.subTest(number=number, wrong=wrong), self.assertRaises(ValueError):
                reader.parse(report(step(1, total=wrong, number=number, version=current), version=2820))

    def test_required_judges_and_totals(self):
        current = reader.catalog_version()
        groups, required = reader.catalog()
        self.assertEqual(len(groups), 296)
        self.assertEqual(sum(g == "A" for g in groups.values()), 64)
        n = next(k for k, group in groups.items() if group == "A" and required[k] > 1)
        total = required[n]
        rows = [step(i, total=total, number=n, version=current) for i in range(1, total)]
        _, evidence, _, _ = reader.parse(report(*rows, version=current))
        self.assertEqual(reader.verdict(evidence, current, n), "Not tested")
        with self.assertRaises(ValueError):
            reader.parse(report(*rows, step(total, total=total, number=n, version=current), version=current))
        _, evidence, _, _ = reader.parse(report(*rows, step(total, total=total, number=n, version=current, judge=2), version=current))
        self.assertEqual(reader.verdict(evidence, current, n), "Works")
        _, evidence, _, _ = reader.parse(report(step(1, total=1, number=n, version=current, judge=2), version=current))
        self.assertEqual(reader.verdict(evidence, current, n), "Works")
        with self.assertRaises(ValueError):
            reader.parse(report(step(1, total=1, number=1461, version=current, judge=2), version=current))

    @unittest.skipUnless(shutil.which("lua5.1"), "Requires Lua 5.1")
    def test_actual_helper_report(self):
        raw = subprocess.check_output([shutil.which("lua5.1"), "tests/addon/helper-results.lua", "--print"], text=True)
        code, evidence, info, copies = reader.parse(raw)
        self.assertEqual(code, "T1")
        self.assertEqual(reader.catalog_version(), info[1][0])
        self.assertEqual(reader.verdict(evidence, info[1][0], 467), "Works")
        self.assertEqual(reader.verdict(evidence, info[1][0], 215), "Problem")
        self.assertEqual(reader.verdict(evidence, info[1][0], 238), "Works")
        self.assertEqual(evidence.steps[467][info[1][0], 1][2].answer, 2)
        self.assertEqual(copies["dungeon"]["rows"][0][0], "event")

    @unittest.skipUnless(shutil.which("lua5.1"), "Requires Lua 5.1")
    def test_simulated_session_to_renamed_file(self):
        transcript = subprocess.check_output(
            [shutil.which("lua5.1"), "tests/addon/helper-books.lua", "--print"], text=True)
        raw, = [s for s in transcript.splitlines() if s.startswith('UDLBlackLedgerTestDB = "BLT2~T1~')]
        code, evidence, info, _ = reader.parse(raw)
        self.assertEqual(code, "T1")
        self.assertEqual(info[7][9], 0)
        summary = reader.screen_counts(info)
        attempts = sum(summary[k] for k in ("clear", "warnings", "errors", "unavailable"))
        self.assertEqual(attempts, info[7][11])
        self.assertGreater(attempts, 0)
        self.assertEqual(reader.verdict(evidence, info[1][0], 215), "Problem")
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp)/"renamed-session.lua"
            path.write_text(raw)
            text = output(path)
            self.assertIn("215 | Problem", text)
            self.assertIn("T1 | Problem", text)
            self.assertIn("attempt 1", text)
            self.assertIn("attempt 2", text)
            self.assertIn(f"attempts {attempts}", text)
            for private in ("Private", "Rumor", "Vigil", "Morth", "renamed-session"):
                self.assertNotIn(private, text)

    def test_diagnostics_and_interrupted_scan(self):
        _, _, info, copies = reader.parse(report(
            "D7:0,0,1,0,1,0,1,1700000000,18,2,1,2,0,1,2820",
            "D1101:1,12,-1,0,1,0,0,0,0,0,0,1", "D1102:2,12,-2,0,0,0,0,0,0,1,0,1",
            "D60577:3,4", "D15:7,1", "C2:1:X1,123,1,7"))
        lines = "\n".join(reader.scan_lines(info, copies))
        for text in ("Check 577", "empty", "missing hook", "Own order", "zone change",
                     "drawing error", "Unavailable | rank", "limit reached", "123"):
            self.assertIn(text, lines)

    def test_legacy_scan_breakdown_without_diagnostics(self):
        # 73 screens per size. Three failures to measure must stay distinct
        # from layout warnings, and missing diagnostics are never successes.
        rows = []
        for size_index, (size, clear, fit, text) in enumerate(
                [(12, 11, 121, 282), (15, 11, 121, 399), (22, 9, 124, 560)], 1):
            for screen in range(1, 74):
                if screen <= 17:
                    a, b = -1, 0
                elif screen == 18:
                    a, b = -2, 0
                elif screen <= 18 + clear:
                    a, b = 0, 0
                else:
                    a, b = (fit - (54 - clear), text) if screen == 73 else (1, 0)
                rows.append(f"D{1000 + size_index * 100 + screen}:{screen},{size},{a},{b}")
        _, _, info, _ = reader.parse(report(*rows, old=True))
        self.assertTrue({3, 20577, 20580}.isdisjoint(info))
        counts = reader.screen_counts(info)
        self.assertEqual((counts["clear"], counts["warnings"], counts["errors"], counts["unavailable"]),
                         (31, 134, 3, 51))
        self.assertEqual(counts["fit"], 366)
        self.assertEqual(counts["text"], 1241)


if __name__ == "__main__":
    unittest.main()
