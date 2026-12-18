"""Write addon/UDLBlackLedger/Catalog.lua from editions/data.json, the single quest catalog.

Run from the repository root: python3 tools/build-addon-catalog.py
tests/addon.test.cjs fails if the addon catalog and the site catalog differ.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent


def lua(text):
    return '"' + str(text).replace('\\', '\\\\').replace('"', '\\"').replace('\n', '\\n') + '"'


def flags(q):
    """Mandatory pool quests, the last Initiate step, and quests the owner retired (no longer offered)."""
    return ''.join(f', {k}=true' for k in ('pool', 'finalStep', 'retired') if q.get(k))


def main():
    quests = json.loads((ROOT / 'editions/data.json').read_text(encoding='utf-8'))['quests']
    lines = ['local _, ns = ...', 'ns.catalog = {']
    for q in quests:
        if q['type'] not in ('Mandatory', 'Elective', 'Epic', 'Campaign'):
            continue
        # The websites fall back to the quest's description when it lists no objectives.
        objectives = ', '.join(lua(o) for o in (q.get('objectives') or [q['body']]))
        campaign = f', campaign={lua(q["campaign"])}' if q['type'] == 'Campaign' else ''
        after = f', after={lua(q["after"])}' if q.get('after') else ''
        lines.append(
            f'    [{lua(q["id"])}] = {{name={lua(q["name"])}, rank={lua(q["rank"])}, category={lua(q["type"])}, '
            f'objectives={{{objectives}}}, evidence={lua(q.get("evidenceGuidance") or "")}, favor={int(q["favor"])}, '
            f'activity={lua(q.get("activity") or "")}{campaign}{after}{flags(q)}}},'
        )
    lines.append('}')
    (ROOT / 'addon/UDLBlackLedger/Catalog.lua').write_text('\n'.join(lines) + '\n', encoding='utf-8')


if __name__ == '__main__':
    main()
