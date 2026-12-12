from pathlib import Path
from html.parser import HTMLParser
import unittest
import re

ROOT = Path(__file__).resolve().parents[1]
PAGES = ["index.html", "mortals/index.html", "knights/index.html", "leadership/index.html"]

class Page(HTMLParser):
    def __init__(self, source):
        super().__init__()
        self.links = []
        self.styles = []
        self.scripts = []
        self.current = []
        self.ids = set()
        self.feed(source)
    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if "id" in a:
            self.ids.add(a["id"])
        if tag == "a" and "href" in a:
            self.links.append(a["href"])
            if a.get("aria-current") == "page":
                self.current.append(a["href"])
        if tag == "link" and a.get("rel") == "stylesheet":
            self.styles.append(a.get("href", ""))
        if tag == "script" and "src" in a:
            self.scripts.append(a["src"])

class FoundationTests(unittest.TestCase):
    def test_shared_interface(self):
        for name in PAGES:
            with self.subTest(page=name):
                path = ROOT / name
                source = path.read_text(encoding="utf-8")
                page = Page(source)
                self.assertIn('class="udl-editions"', source)
                self.assertEqual(len(page.current), 1)
                self.assertEqual((path.parent / page.current[0]).resolve(), path.parent.resolve())
                for target in PAGES:
                    self.assertTrue(any((path.parent / href).resolve() == (ROOT / target).parent.resolve() for href in page.links if href.startswith(("./", "../"))))
                self.assertTrue(any("editions/unified.css" in href for href in page.styles))
                self.assertEqual(sum("editions/footer-brand.js" in href for href in page.scripts), 1, "Exactly one shared footer renderer required")
                for href in page.styles + page.scripts:
                    if not re.match(r"^(https?:|//)", href):
                        self.assertTrue((path.parent / href.split("?")[0]).is_file(), href)
    def test_group_chat_is_an_invite_only(self):
        brand = "Dis" + "cord"
        invite = re.compile(r'<a href="https://' + brand.lower() + r'\.gg/udl">(?:Open guild|Guild) ' + brand + r'</a>')
        allowed_pages = {"mortals/index.html", "knights/index.html"}
        found_pages = set()
        for path in ROOT.rglob("*"):
            if path.suffix not in {".html", ".js", ".json", ".md", ".cjs", ".css", ".yml", ".yaml"}:
                continue
            if any(part in {".git", "node_modules", "test-results"} for part in path.relative_to(ROOT).parts):
                continue
            source = path.read_text(encoding="utf-8")
            relative = path.relative_to(ROOT).as_posix()
            if relative in allowed_pages:
                source, matches = invite.subn("", source)
                self.assertEqual(matches, 1, relative)
                found_pages.add(relative)
            if relative == "addon/INSTALL.md":
                # The addon's Progress Report export button, named as members see it. Formatting text to paste is not an integration.
                source = source.replace("**Copy for " + brand + "**", "")
            self.assertNotRegex(source, re.compile(brand, re.I), relative)
        self.assertEqual(found_pages, allowed_pages)

    def test_core_controls(self):
        for name, required in {
            "mortals/index.html": {"report", "assignment-code", "import-code", "rank"},
            "knights/index.html": {"dashboard", "directory", "assign", "active-update", "active-review", "readiness-list"},
            "leadership/index.html": {"menu"},
            "index.html": {"section-2", "section-3"},
        }.items():
            with self.subTest(page=name):
                page = Page((ROOT / name).read_text(encoding="utf-8"))
                self.assertTrue(required <= page.ids, required - page.ids)

if __name__ == "__main__":
    unittest.main()
