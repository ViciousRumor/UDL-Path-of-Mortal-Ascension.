"""The addon's boss cards and walkthroughs are generated from handbook/proposals and must match them."""
import importlib.util
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent


class DungeonDataTest(unittest.TestCase):
    def test_addon_file_matches_the_sources(self):
        spec = importlib.util.spec_from_file_location('build_dungeon_data', ROOT / 'tools/build-addon-dungeon-data.py')
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        current = (ROOT / 'addon/UDLBlackLedger/DungeonData.lua').read_text(encoding='utf-8')
        self.assertEqual(module.build(), current, 'Run python3 tools/build-addon-dungeon-data.py')


if __name__ == '__main__':
    unittest.main()
