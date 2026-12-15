"""Build the Sworn Oath pool into the project.

Run from the repository root: python3 tools/build-oath-pool.py

handbook/proposals/sworn-oaths-pool.json holds proposed Sworn Oaths, each with a status:
- Proposed: waiting for the owner. Appears only in the proposals page.
- Approved: the owner approved it. Added to editions/data.json, the one quest catalog,
  so it reaches the websites, the Black Ledger addon (Catalog.lua) and the mockup data.
- Rejected: kept for the record. Never added.

This tool:
1. Writes handbook/proposals/Sworn_Oaths_Pool.md, the readable page, from the JSON.
2. Puts every Approved Oath in editions/data.json and in the Sovereign Archive's
   preview/definitive/data/quests-elective.json, and takes out any pool Oath that is no longer Approved.
3. Rebuilds the addon catalog with tools/build-addon-catalog.py.

The original handbook is never touched. tests/oath-pool.test.cjs fails if any of this is out of date.
"""
import importlib.util
import json
import pathlib
import re
import sys

sys.dont_write_bytecode = True

ROOT = pathlib.Path(__file__).resolve().parent.parent
POOL = ROOT / 'handbook/proposals/sworn-oaths-pool.json'
PAGE = ROOT / 'handbook/proposals/Sworn_Oaths_Pool.md'
CATALOG = ROOT / 'editions/data.json'
ARCHIVE = ROOT / 'preview/definitive/data/quests-elective.json'
MPOOL = ROOT / 'handbook/proposals/mandatory-pool.json'
MPAGE = ROOT / 'handbook/proposals/Mandatory_Pool.md'
REWRITES = ROOT / 'handbook/proposals/oath-rewrites.json'
# The handbook's working text: the Sovereign Archive's sections and its content files. handbook/original is never touched.
HANDBOOK_TEXT = [ROOT / 'leadership/index.html', *sorted((ROOT / 'preview/definitive/content').rglob('*.md'))]
KINDS = ['Legacy', 'Roleplay', 'PvP', 'PvE', 'Reconnaissance', 'Guild service', 'Logistics']
BRANCH = {'Legacy': 'The Branch of Dread', 'Roleplay': 'The Branch of Dread', 'PvP': 'The Branch of War',
          'PvE': 'The Branch of War', 'Reconnaissance': 'The Branch of War',
          'Guild service': 'The Branch of Skulls', 'Logistics': 'The Branch of Skulls'}


def catalog_record(o):
    """The quest record an Approved Oath becomes, in the same shape as the handbook's Sworn Oaths."""
    objectives = list(o['objectives'])
    body = '> “' + o['lore'] + '”\n\nObjectives:\n\n' + '\n'.join('- ' + x for x in objectives)
    return {
        'id': o['id'], 'name': o['name'], 'rank': o['rank'], 'type': 'Elective', 'favor': o['favor'],
        'activity': o['activity'], 'body': body,
        'verification': 'Inner Council exclusively verifies completion and authorizes Favor. Supporting evidence: ' + o['evidenceGuidance'],
        'status': 'Sworn Oath from the Oath pool, approved by the owner. Verification procedure proposed',
        'objectives': objectives, 'verificationAuthority': 'Inner Council',
        'completionSteps': ['Check with Inner Council before you start.', *objectives,
                            'Send the evidence listed for this quest through the Black Ledger.',
                            'Wait for Inner Council to review your submission. Make any corrections they request.'],
        'evidenceGuidance': o['evidenceGuidance'],
        'pool': True,
    }


def page(pool):
    oaths = pool['oaths']
    count = lambda s: sum(1 for o in oaths if o['status'] == s)
    out = ['# Sworn Oath Pool', '',
           'Proposed Sworn Oaths for The Path. Not guild policy until the owner approves each one.', '',
           '- The original handbook is unchanged.',
           '- Approved Oaths join the quest catalog: the websites, the Black Ledger addon and the mockup.',
           '- Favor rules are unchanged: Initiates add at least 30 Favor of Oaths, Squires 80.',
           '- Each Oath sits in its branch of The Bone Tree of Myrkul, in the row of its Favor.', '',
           '## How evidence works', '',
           '- Game log: what the Black Ledger records by itself. Select Attach game log on Deed evidence.',
           '- Screenshots always show the deed\'s evidence code. Select Say code before taking them.',
           '- Guildmates named in evidence: a Knight or Inner Council member confirms before verification.',
           '- Attendance: taken in the Black Ledger by a Knight or Inner Council member at the event.',
           '- Inner Council judges every deed. Nothing here awards Favor by itself.', '',
           f'Proposed: {count("Proposed")} - Approved: {count("Approved")} - Rejected: {count("Rejected")}', '']
    for rank in ['Initiate', 'Squire']:
        out += [f'## {rank}', '']
        for kind in KINDS:
            rows = sorted((o for o in oaths if o['rank'] == rank and o['activity'] == kind), key=lambda o: (o['favor'], o['name']))
            if not rows:
                continue
            out += [f'### {kind} ({BRANCH[kind]})', '']
            for o in rows:
                out += [f'**{o["name"]}** - {o["favor"]} Favor - {o["status"]} - `{o["id"]}`', '',
                        f'> {o["lore"]}', '']
                out += ['- ' + x for x in o['objectives']]
                out += ['', f'Evidence: {o["evidenceGuidance"]}', '']
                if o.get('note'):
                    out += [f'Note: {o["note"]}', '']
    return '\n'.join(out).rstrip() + '\n'


def mandatory_page(pool):
    """The Mandatory pool is proposals only until the planner, review and Favor rules for picking 15 ship."""
    quests = pool['quests']
    out = ['# Mandatory Pool', '',
           'Proposed Mandatory quests (owner decision, December 14, 2026). Not live yet.', '',
           '- Each rank has 100 Mandatory quests: the handbook\'s own plus these proposals.',
           '- Every Initiate and Squire picks 15 when planning the Path.',
           '- Initiate Mandatory quests are 10 Favor each (150 for 15). Squire ones are 20 each (300 for 15).',
           '- At least 4 picks from each branch of The Bone Tree, so every branch has a Marrow.',
           '- At least 3 Legacy picks for Initiates and 5 for Squires.',
           '- Evidence works as on the Sworn Oath Pool page.', '',
           f'Proposed: {sum(1 for q in quests if q["status"] == "Proposed")}', '']
    for rank in ['Initiate', 'Squire']:
        out += [f'## {rank}', '']
        for kind in KINDS:
            rows = sorted((q for q in quests if q['rank'] == rank and q['activity'] == kind), key=lambda q: q['name'])
            if not rows:
                continue
            out += [f'### {kind} ({BRANCH[kind]})', '']
            for q in rows:
                out += [f'**{q["name"]}** - {q["favor"]} Favor - {q["status"]} - `{q["id"]}`', '', f'> {q["lore"]}', '']
                out += ['- ' + x for x in q['objectives']]
                out += ['', f'Evidence: {q["evidenceGuidance"]}', '']
    return '\n'.join(out).rstrip() + '\n'


def rewrite_body(r):
    return '> \u201c' + r['lore'] + '\u201d\n\nObjectives:\n\n' + '\n'.join('- ' + x for x in r['objectives'])


def rewritten_catalog(rewrites, data):
    """The handbook's Sworn Oaths in their plain wording. Name, rank, kind and Favor are untouched."""
    quests = []
    for q in data['quests']:
        r = rewrites.get(q['id'])
        if r:
            q = {**q, 'body': rewrite_body(r), 'objectives': list(r['objectives']),
                 'verification': 'Inner Council exclusively verifies completion and authorizes Favor. Supporting evidence: ' + r['evidenceGuidance'],
                 'completionSteps': ['Check with Inner Council before you start.', *r['objectives'],
                                     'Send the evidence listed for this quest through the Black Ledger.',
                                     'Wait for Inner Council to review your submission. Make any corrections they request.'],
                 'evidenceGuidance': r['evidenceGuidance']}
            q.pop('instructionStatus', None)
        quests.append(q)
    return {**data, 'quests': quests}


def rewritten_archive(rewrites, archive):
    return [{**q, 'body': rewrite_body(rewrites[q['id']]), 'verification': rewrites[q['id']]['evidenceGuidance']} if q['id'] in rewrites else q
            for q in archive]


def rewritten_handbook_text(rewrites, names, text):
    """Each Oath's row in the handbook's tables, '- Name | what to do | Favor', gets its short plain line."""
    for qid, r in rewrites.items():
        name = re.escape(names[qid])
        text = re.sub(r'(- ' + name + r' \| )[^|\n\\"]*?( \| \d+)', lambda m: m.group(1) + r['summary'] + m.group(2), text)
    return text


def merged_catalog(pool, data):
    pool_ids = {o['id'] for o in pool['oaths']}
    quests = [q for q in data['quests'] if q['id'] not in pool_ids]
    quests += [catalog_record(o) for o in pool['oaths'] if o['status'] == 'Approved']
    return {**data, 'quests': quests}


def archive_record(o):
    """The Sovereign Archive keeps a shorter record of each Sworn Oath."""
    r = catalog_record(o)
    return {k: r[k] for k in ('id', 'name', 'rank', 'type', 'favor', 'activity', 'body')} | {
        'verification': o['evidenceGuidance'], 'status': r['status']}


def merged_archive(pool, archive):
    pool_ids = {o['id'] for o in pool['oaths']}
    return [q for q in archive if q['id'] not in pool_ids] + [archive_record(o) for o in pool['oaths'] if o['status'] == 'Approved']


def main(check=False):
    pool = json.loads(POOL.read_text(encoding='utf-8'))
    rewrites = json.loads(REWRITES.read_text(encoding='utf-8'))['rewrites']
    data = rewritten_catalog(rewrites, json.loads(CATALOG.read_text(encoding='utf-8')))
    names = {q['id']: q['name'] for q in data['quests']}
    catalog = json.dumps(merged_catalog(pool, data), indent=2, ensure_ascii=False) + '\n'
    archive = json.dumps(merged_archive(pool, rewritten_archive(rewrites, json.loads(ARCHIVE.read_text(encoding='utf-8')))), indent=2, ensure_ascii=False)
    texts = {p: rewritten_handbook_text(rewrites, names, p.read_text(encoding='utf-8')) for p in HANDBOOK_TEXT}
    if check:
        # --check: say what is out of date, change nothing.
        mpage = mandatory_page(json.loads(MPOOL.read_text(encoding='utf-8')))
        stale = [str(p.relative_to(ROOT)) for p, text in ((PAGE, page(pool)), (CATALOG, catalog), (ARCHIVE, archive), (MPAGE, mpage), *texts.items())
                 if not p.exists() or p.read_text(encoding='utf-8') != text]
        if stale:
            raise SystemExit('Out of date, run python3 tools/build-oath-pool.py: ' + ', '.join(stale))
        print('Oath pool is built.')
        return
    PAGE.write_text(page(pool), encoding='utf-8')
    MPAGE.write_text(mandatory_page(json.loads(MPOOL.read_text(encoding='utf-8'))), encoding='utf-8')
    CATALOG.write_text(catalog, encoding='utf-8')
    ARCHIVE.write_text(archive, encoding='utf-8')
    for p, text in texts.items():
        if p.read_text(encoding='utf-8') != text:
            p.write_text(text, encoding='utf-8')
    spec = importlib.util.spec_from_file_location('build_addon_catalog', ROOT / 'tools/build-addon-catalog.py')
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    module.main()
    spec = importlib.util.spec_from_file_location('build_addon_handbook', ROOT / 'tools/build-addon-handbook.py')
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    module.main()
    approved = sum(1 for o in pool['oaths'] if o['status'] == 'Approved')
    print(f'Oath pool: {len(pool["oaths"])} Oaths, {approved} approved and in the catalog.')


if __name__ == '__main__':
    main(check='--check' in sys.argv)
