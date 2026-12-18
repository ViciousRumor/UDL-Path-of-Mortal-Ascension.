"""Build the Sworn Oath pool into the project.

Run from the repository root: python3 tools/build-oath-pool.py

handbook/proposals/sworn-oaths-pool.json holds proposed Sworn Oaths, each with a status:
- Proposed: waiting for the owner. Appears only in the proposals page.
- Approved: the owner approved it. Added to editions/data.json, the one quest catalog,
  so it reaches the websites, the Black Ledger addon (Catalog.lua) and the mockup data.
- Rejected or cut: listed by id under removed, so the id is never reused. Never added.
- Retired: was Approved, now replaced. Stays in the catalog marked retired, so approved Paths keep it,
  but it is no longer offered (the old PvE and PvP Oaths, December 17, 2026).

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
MARCHIVE = ROOT / 'preview/definitive/data/quests-mandatory.json'
# Campaign and Epic quests whose steps were rewritten (battleground scouting, December 15, 2026).
OTHER_ARCHIVES = [ROOT / 'preview/definitive/data/quests-campaign.json']
EARCHIVE = ROOT / 'preview/definitive/data/quests-epic.json'
EPOOL = ROOT / 'handbook/proposals/epic-pool.json'
CAMPAIGN_TEXT = ROOT / 'handbook/Grand_Campaigns_of_Myrkul.md'
MPOOL = ROOT / 'handbook/proposals/mandatory-pool.json'
MPAGE = ROOT / 'handbook/proposals/Mandatory_Pool.md'
REWRITES = ROOT / 'handbook/proposals/oath-rewrites.json'
# The handbook's working text: the Sovereign Archive's sections and its content files. handbook/original is never touched.
HANDBOOK_TEXT = [ROOT / 'leadership/index.html', *sorted((ROOT / 'preview/definitive/content').rglob('*.md')),
                 ROOT / 'handbook/Grand_Campaigns_of_Myrkul.md']
KINDS = ['Legacy', 'Roleplay', 'PvP', 'PvE', 'Reconnaissance', 'Guild service', 'Logistics', 'Terror']
# Owner decision, December 17, 2026: each branch means one thing. Dread is the guild's presence (roleplay,
# Legacy, guild service), War its blade (PvP, Reconnaissance), Skulls its hunt (dungeons and raids, Logistics).
BRANCH = {'Legacy': 'The Branch of Dread', 'Roleplay': 'The Branch of Dread', 'Guild service': 'The Branch of Dread',
          'Terror': 'The Branch of Dread',
          'PvP': 'The Branch of War', 'Reconnaissance': 'The Branch of War',
          'PvE': 'The Branch of Skulls', 'Logistics': 'The Branch of Skulls'}
# Kept in the catalog for Paths already approved, but no longer offered.
LIVE = ('Approved', 'Retired')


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
        **({'after': o['after']} if o.get('after') else {}),
        **({'retired': True} if o['status'] == 'Retired' else {}),
    }


def page(pool):
    oaths = pool['oaths']
    count = lambda s: sum(1 for o in oaths if o['status'] == s)
    out = ['# Sworn Oath Pool', '',
           'Proposed Sworn Oaths for The Path. Not guild policy until the owner approves each one.', '',
           '- The original handbook is unchanged.',
           '- Approved Oaths join the quest catalog: the websites, the Black Ledger addon and the mockup.',
           '- On a Path that picks 15 Mandatory quests, Initiates need 200 Favor of Oaths and Squires 275.',
           '- Every dungeon and battleground goal is done with at least 2 other UDL members.',
           '- A dungeon goal ends with the final boss sacrificed to Myrkul with the Black Ledger.',
           '- Each Oath sits in its branch of The Bone Tree of Myrkul, in the row of its Favor.',
           '- At least 100 Sworn Oaths in all, the handbook\'s own included. Proposed ones wait for review.',
           '- Reconnaissance Oaths are battleground scouting only.', '',
           '## How evidence works', '',
           '- Game log: what the Black Ledger records by itself. Select Attach game log on Deed evidence.',
           '- Screenshots always show the deed\'s evidence code. Select Say code before taking them.',
           '- Guildmates named in evidence: a Knight or Inner Council member confirms before verification.',
           '- Attendance: taken in the Black Ledger by a Knight or Inner Council member at the event.',
           '- Inner Council judges every deed. Nothing here awards Favor by itself.', '',
           f'Proposed: {count("Proposed")} - Approved: {count("Approved")} - Retired: {count("Retired")}', '']
    out += left_out(pool)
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


def left_out(pool):
    """The quests the owner rejected or the cut left out. Their ids are never given to another quest."""
    rejected = pool.get('handbookRejected', [])
    removed = pool.get('removed', [])
    out = []
    if rejected:
        out += ['## Handbook quests the owner rejected', '',
                '- These leave the quest catalog when the pool goes live. Until then they stay, so no approved Path breaks.', '',
                *[f'- `{i}`' for i in rejected], '']
    if removed:
        out += ['## Left out', '',
                f'- Rejected by the owner: {sum(1 for r in removed if r["why"].startswith("Rejected"))}',
                f'- Left out when the pool was cut: {sum(1 for r in removed if not r["why"].startswith("Rejected"))}',
                '- The review sheet keeps every one of them.', '']
    return out


def mandatory_page(pool):
    """The Mandatory pool is proposals only until the planner, review and Favor rules for picking 15 ship."""
    quests = pool['quests']
    out = ['# Mandatory Pool', '',
           'Proposed Mandatory quests (owner decision, December 14, 2026). Not live yet.', '',
           '- At least 50 Mandatory quests in all, the handbook\'s own included. Proposed ones wait for review.',
           '- Reconnaissance quests are battleground scouting only.',
           '- Every Initiate and Squire picks 15 when planning the Path.',
           '- Initiate Mandatory quests are 10 Favor each (150 for 15). Squire ones are 20 each (300 for 15).',
           '- At least 4 picks from each branch of The Bone Tree, so every branch has a Marrow.',
           '- At least 3 Legacy picks for Initiates and 5 for Squires.',
           '- Evidence works as on the Sworn Oath Pool page.', '',
           f'Proposed: {sum(1 for q in quests if q["status"] == "Proposed")}', '']
    f = pool.get('finalStep')
    if f:
        out += ['## The last Initiate step', '',
                '- Required for every Initiate and done last. Not one of the 15 picks. No Favor.',
                '- It takes the place of The Judgment of the Mortal.', '',
                f'**{f["name"]}** - {f["status"]} - `{f["id"]}`', '', f'> {f["lore"]}', '',
                *['- ' + x for x in f['objectives']], '', f'Evidence: {f["evidenceGuidance"]}', '']
    out += left_out(pool)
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


def new_steps(r):
    """A Campaign quest's one line, or an Epic quest's list, in place of the old text it replaces."""
    if len(r['objectives']) == 1:
        return r['objectives'][0]
    return '\n'.join('- ' + x for x in r['objectives'])


def rewrite_body(r, body=''):
    if r.get('replaces'):
        return body.replace(r['replaces'], new_steps(r))
    return '> \u201c' + r['lore'] + '\u201d\n\nObjectives:\n\n' + '\n'.join('- ' + x for x in r['objectives'])


def rewritten_catalog(rewrites, data):
    """The handbook's Sworn Oaths in their plain wording. Name, rank, kind and Favor are untouched."""
    quests = []
    for q in data['quests']:
        r = rewrites.get(q['id'])
        if r:
            q = {**q, 'body': rewrite_body(r, q['body']), 'objectives': list(r['objectives']),
                 'verification': 'Inner Council exclusively verifies completion and authorizes Favor. Supporting evidence: ' + r['evidenceGuidance'],
                 'completionSteps': ['Check with Inner Council before you start.', *r['objectives'],
                                     'Send the evidence listed for this quest through the Black Ledger.',
                                     'Wait for Inner Council to review your submission. Make any corrections they request.'],
                 'evidenceGuidance': r['evidenceGuidance']}
            q.pop('instructionStatus', None)
        quests.append(q)
    return {**data, 'quests': quests}


def rewritten_archive(rewrites, archive):
    return [{**q, 'body': rewrite_body(rewrites[q['id']], q['body']), 'verification': rewrites[q['id']]['evidenceGuidance']} if q['id'] in rewrites else q
            for q in archive]


def rewritten_handbook_text(rewrites, names, text):
    """Each Oath's row in the handbook's tables, '- Name | what to do | Favor', gets its short plain line."""
    for qid, r in rewrites.items():
        if r.get('replaces'):
            # A Grand Campaign quest's row in the handbook's tables takes its short line. An Epic quest takes its steps.
            steps = r['summary'] if qid.startswith('UDL-C-') else new_steps(r)
            text = text.replace(r['replaces'], steps).replace(r['replaces'].replace('\n', '\\n'), steps.replace('\n', '\\n'))
            if '\n' in r['replaces']:
                # The Archive page also runs an Epic quest's steps together as sentences.
                said = lambda lines: ' '.join(x[0].upper() + x[1:].rstrip(';.') + '.' for x in lines)
                text = text.replace(said([x[2:] for x in r['replaces'].split('\n')]), said(r['objectives']))
    for qid, r in rewrites.items():
        if r.get('replaces'):
            continue
        name = re.escape(names[qid])
        text = re.sub(r'(- ' + name + r' \| )[^|\n\\"]*?( \| \d+)', lambda m: m.group(1) + r['summary'] + m.group(2), text)
    # A rewritten Mandatory quest (December 14, 2026: battleground scouting) gets its new steps in its own section.
    # The section's lore and Purpose line stay. The HTML holds the text with escaped line breaks.
    for nl in ('\n', '\\n'):
        for qid, r in rewrites.items():
            if not re.match(r'UDL-[IS]-', qid):
                continue
            head = r'(## \d+\. ' + re.escape(names[qid]) + r': \d+ Favor' + re.escape(nl) + r'(?:(?!## ).)*?Objectives:' + re.escape(nl * 2) + r')'
            steps = r'((?:- (?:(?!' + re.escape(nl) + r').)*' + re.escape(nl) + r')+)'
            text = re.sub(head + steps, lambda m: m.group(1) + ''.join('- ' + x + nl for x in r['objectives']), text, flags=re.S)
    return text


def mandatory_record(q):
    """An approved Mandatory pool quest, or the last Initiate step, as a catalog quest a member may pick."""
    r = catalog_record({**q, 'activity': q['activity']})
    r.update({'type': 'Mandatory', 'favor': q['favor'],
              'status': 'Mandatory quest from the Mandatory pool, approved by the owner. Verification procedure proposed'})
    if q.get('replaces'):
        r.update({'finalStep': True, 'status': 'The last Initiate step, approved by the owner. Verification procedure proposed'})
        r.pop('pool', None)
    return r


def epic_record(e):
    """An approved Epic Quest from the Epic pool, in the catalog's shape."""
    r = catalog_record(e)
    r.update({'type': 'Epic', 'favor': e['favor'],
              'status': 'Epic Quest from the Epic pool, approved by the owner. Verification procedure proposed'})
    return r


def merged_epic_archive(epool, archive):
    """The Sovereign Archive's Epic Quests, with the approved pool ones."""
    ids = {e['id'] for e in epool['epics']}
    out = [q for q in archive if q['id'] not in ids]
    for e in epool['epics']:
        if e['status'] == 'Approved':
            r = epic_record(e)
            out.append({k: r[k] for k in ('id', 'name', 'rank', 'type', 'favor', 'activity', 'body')} | {
                'verification': e['evidenceGuidance'], 'status': r['status'], 'pool': True})
    return out


def retire(q, rejected):
    """A handbook quest the owner rejected stays for Paths already approved, but is no longer offered."""
    if q['id'] in rejected:
        return {**q, 'retired': True}
    return {k: v for k, v in q.items() if k != 'retired'}


def merged_catalog(pool, data, mpool=None, epool=None):
    mpool = mpool or {'quests': []}
    epool = epool or {'epics': []}
    pool_ids = {o['id'] for o in pool['oaths']} | {q['id'] for q in mpool['quests']} | {e['id'] for e in epool['epics']}
    if mpool.get('finalStep'):
        pool_ids.add(mpool['finalStep']['id'])
    rejected = set(pool.get('handbookRejected', [])) | set(mpool.get('handbookRejected', []))
    quests = [retire(q, rejected) for q in data['quests'] if q['id'] not in pool_ids]
    quests += [catalog_record(o) for o in pool['oaths'] if o['status'] in LIVE]
    quests += [mandatory_record(q) for q in mpool['quests'] if q['status'] == 'Approved']
    if mpool.get('finalStep', {}).get('status') == 'Approved':
        quests.append(mandatory_record(mpool['finalStep']))
    quests += [epic_record(e) for e in epool['epics'] if e['status'] == 'Approved']
    return {**data, 'quests': quests}


def merged_mandatory_archive(mpool, archive):
    """The Sovereign Archive's Mandatory quests, with the approved pool quests and the last Initiate step."""
    ids = {q['id'] for q in mpool['quests']} | ({mpool['finalStep']['id']} if mpool.get('finalStep') else set())
    rejected = set(mpool.get('handbookRejected', []))
    out = [retire(q, rejected) for q in archive if q['id'] not in ids]
    extra = [q for q in mpool['quests'] if q['status'] == 'Approved'] + ([mpool['finalStep']] if mpool.get('finalStep') else [])
    for q in extra:
        r = mandatory_record(q)
        out.append({k: r[k] for k in ('id', 'name', 'rank', 'type', 'favor', 'activity', 'body')} | {
            'verification': q['evidenceGuidance'], 'status': r['status'], **({'finalStep': True} if r.get('finalStep') else {'pool': True})})
    return out


def archive_record(o):
    """The Sovereign Archive keeps a shorter record of each Sworn Oath."""
    r = catalog_record(o)
    return {k: r[k] for k in ('id', 'name', 'rank', 'type', 'favor', 'activity', 'body')} | {
        'verification': o['evidenceGuidance'], 'status': r['status'], **({'retired': True} if r.get('retired') else {}),
        **({'after': r['after']} if r.get('after') else {})}


def merged_archive(pool, archive):
    pool_ids = {o['id'] for o in pool['oaths']}
    rejected = set(pool.get('handbookRejected', []))
    return [retire(q, rejected) for q in archive if q['id'] not in pool_ids] + [archive_record(o) for o in pool['oaths'] if o['status'] in LIVE]


def main(check=False):
    pool = json.loads(POOL.read_text(encoding='utf-8'))
    rewrites = json.loads(REWRITES.read_text(encoding='utf-8'))['rewrites']
    data = rewritten_catalog(rewrites, json.loads(CATALOG.read_text(encoding='utf-8')))
    names = {q['id']: q['name'] for q in data['quests']}
    mpool = json.loads(MPOOL.read_text(encoding='utf-8'))
    epool = json.loads(EPOOL.read_text(encoding='utf-8'))
    catalog = json.dumps(merged_catalog(pool, data, mpool, epool), indent=2, ensure_ascii=False) + '\n'
    earchive = json.dumps(merged_epic_archive(epool, rewritten_archive(rewrites, json.loads(EARCHIVE.read_text(encoding='utf-8')))), indent=2, ensure_ascii=False)
    archive = json.dumps(merged_archive(pool, rewritten_archive(rewrites, json.loads(ARCHIVE.read_text(encoding='utf-8')))), indent=2, ensure_ascii=False)
    marchive = json.dumps(merged_mandatory_archive(mpool, rewritten_archive(rewrites, json.loads(MARCHIVE.read_text(encoding='utf-8')))), indent=2, ensure_ascii=False)
    others = {p: json.dumps(rewritten_archive(rewrites, json.loads(p.read_text(encoding='utf-8'))), indent=2, ensure_ascii=False) for p in OTHER_ARCHIVES}
    texts = {p: rewritten_handbook_text(rewrites, names, p.read_text(encoding='utf-8')) for p in HANDBOOK_TEXT}
    if check:
        # --check: say what is out of date, change nothing.
        mpage = mandatory_page(json.loads(MPOOL.read_text(encoding='utf-8')))
        stale = [str(p.relative_to(ROOT)) for p, text in ((PAGE, page(pool)), (CATALOG, catalog), (ARCHIVE, archive), (MARCHIVE, marchive), (EARCHIVE, earchive), (MPAGE, mpage), *texts.items())
                 if not p.exists() or p.read_text(encoding='utf-8') != text]
        if stale:
            raise SystemExit('Out of date, run python3 tools/build-oath-pool.py: ' + ', '.join(stale))
        print('Oath pool is built.')
        return
    PAGE.write_text(page(pool), encoding='utf-8')
    MPAGE.write_text(mandatory_page(json.loads(MPOOL.read_text(encoding='utf-8'))), encoding='utf-8')
    CATALOG.write_text(catalog, encoding='utf-8')
    ARCHIVE.write_text(archive, encoding='utf-8')
    MARCHIVE.write_text(marchive, encoding='utf-8')
    EARCHIVE.write_text(earchive, encoding='utf-8')
    for p, text in others.items():
        p.write_text(text, encoding='utf-8')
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
