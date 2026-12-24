"""Offline fact reader for the explicitly authorized local loot installations.

Reads only the allowlisted data/TOC files below. Never executes addon Lua.
Unknown expressions, implicit relationships and presentation-only lists are skipped.
Usage: python tools/prepare-item-library-sources.py <forever AddOns> <titan AddOns>
"""
import collections
import hashlib
import json
from pathlib import Path
import re
import sys


class Expression(str):
    """Unexecuted Lua expression: never interpreted as an item identifier."""


TOKEN = re.compile(r'''\s+|--\[(=*)\[.*?\]\1\]|--[^\n]*|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|\d+(?:\.\d+)?|[A-Za-z_]\w*|.''', re.S)


def unescape(text):
    escapes = {'a': '\a', 'b': '\b', 'f': '\f', 'n': '\n', 'r': '\r', 't': '\t', 'v': '\v'}
    def replace(match):
        value = match[1]
        return chr(int(value)) if value.isdigit() else escapes.get(value, value)
    return re.sub(r'\\([0-9]{1,3}|.)', replace, text, flags=re.S)


class LiteralReader:
    def __init__(self, text):
        self.tokens = [m.group() for m in TOKEN.finditer(text)
                       if not m.group().isspace() and not m.group().startswith('--')]
        self.i = 0

    def take(self, expected=None):
        value = self.tokens[self.i]
        self.i += 1
        if expected is not None and value != expected:
            raise ValueError(f'Expected {expected}, got {value} at token {self.i}')
        return value

    def value(self):
        if self.tokens[self.i] == '{':
            return self.table()
        start = self.i
        stack = []
        while self.i < len(self.tokens):
            token = self.tokens[self.i]
            if not stack and token in (',', ';', '}', ']', ')'):
                break
            if token in ('(', '[', '{'):
                stack.append(token)
            elif token in (')', ']', '}'):
                stack.pop()
            self.i += 1
        parts = self.tokens[start:self.i]
        if len(parts) == 1:
            token = parts[0]
            if token.isdigit():
                return int(token)
            if token in ('true', 'false', 'nil'):
                return {'true': True, 'false': False, 'nil': None}[token]
            if token.startswith(('"', "'")):
                return unescape(token[1:-1])
        if not parts:
            raise ValueError(f'Empty value at token {start}')
        return Expression(''.join(parts))

    def table(self):
        self.take('{')
        result, index = {}, 1
        while self.tokens[self.i] != '}':
            if self.tokens[self.i] == '[':
                self.take('['); key = self.value(); self.take(']'); self.take('=')
            elif self.i + 1 < len(self.tokens) and self.tokens[self.i + 1] == '=':
                key = self.take(); self.take('=')
            else:
                key = index; index += 1
            result[key] = self.value()
            if self.tokens[self.i] in (',', ';'):
                self.take()
            elif self.tokens[self.i] != '}':
                raise ValueError(f'Unexpected token {self.tokens[self.i]}')
        self.take('}')
        return result


def array(value):
    if not isinstance(value, dict):
        return []
    return [value[k] for k in sorted(k for k in value if type(k) is int)]


def named(value):
    if isinstance(value, Expression):
        match = re.fullmatch(r'(?:AL|ALIL|ML)\[([\'"])(.*?)\1\]', value)
        return unescape(match[2]) if match else None
    return value if type(value) is str else None


def assignments(text, owner):
    # Comment removal happens before discovery as well as inside the literal reader.
    clean = ' '.join(LiteralReader(text).tokens)
    pattern = rf'{owner}\s*\[\s*([\'"])(.*?)\1\s*\]\s*=\s*(?=\{{)'
    for match in re.finditer(pattern, clean):
        yield match[2], LiteralReader(clean[match.end():]).table()


def local_table(text, name):
    reader = LiteralReader(text)
    ts = reader.tokens
    for i in range(len(ts) - 3):
        if ts[i:i+3] == ['local', name, '='] and ts[i+3] == '{':
            reader.i = i+3
            return reader.table()
    return {}


def valid_id(value):
    # The inspected Atlas data reserves 900000+ for synthetic page/token markers.
    return type(value) is int and 0 < value < 900000


class Inventory:
    def __init__(self):
        self.facts = collections.defaultdict(set)
        self.evidence = collections.defaultdict(set)
        self.inputs = []
        self.excluded = []

    def add(self, family, item, category, detail, evidence, **fields):
        if not valid_id(item):
            return
        descriptor = {'category': category, 'detail': detail, **fields}
        key = (family, json.dumps(descriptor, sort_keys=True, ensure_ascii=False))
        self.facts[key].add(item)
        self.evidence[key].add(evidence)

    def read(self, root, relative, family):
        path = root / relative
        raw = path.read_bytes()
        self.inputs.append({'family': family, 'path': relative.replace('\\', '/'),
                            'sha256': hashlib.sha256(raw).hexdigest(), 'bytes': len(raw)})
        if path.suffix == '.toc':
            version = re.search(r'^## Version:\s*(.*?)\s*$', raw.decode('utf-8-sig'), re.M)
            self.inputs[-1]['version'] = version[1] if version else 'undeclared'
        return raw.decode('utf-8-sig')

    def forever_tree(self, text, category, evidence):
        for key, root in assignments(text, 'DB'):
            group = root.get('group')
            if group in ('FOREVER', 'DATAMINING'):
                continue
            base = f'instance:{root["instanceId"]}' if root.get('instanceId') else key
            if root.get('mapId') and not root.get('instanceId'):
                base = f'map:{root["mapId"]}'
            if category == 'reputation':
                base = f'faction:{root.get("factionId", key)}'
            elif category in ('raid', 'dungeon'):
                location = named(root.get('name')) or re.sub(r'(?<=[a-z])(?=[A-Z])', ' ', key)
                base = f'{location} ({base})'

            def visit(node, path, fields):
                if not isinstance(node, dict):
                    return
                fields = dict(fields)
                npc = node.get('npcId')
                if valid_id(npc):
                    name = named(node.get('name'))
                    path = path + [f'{name} (npc:{npc})' if name else f'npc:{npc}']
                else:
                    name = named(node.get('name'))
                    if name and name not in ('普通', '英雄') and category != 'reputation':
                        path = path + [name]
                if category == 'reputation':
                    match = re.fullmatch(r'GetLocRepStanding\((\d+)\)', str(node.get('name')))
                    if match:
                        path = path + [f'standing:{match[1]}']
                name = named(node.get('name'))
                if name == '普通':
                    fields['difficulty'] = 'N'
                elif name == '英雄':
                    fields['difficulty'] = 'H'
                if type(root.get('side')) is str:
                    fields['side'] = root['side']
                for item in array(node.get('items')):
                    self.add('forever', item, category, ' / '.join(path), evidence, **fields)
                for child in array(node.get('children')):
                    visit(child, path, fields)
            visit(root, [base], {})

    def quests(self, text, evidence):
        for key, quests in assignments(text, 'DB'):
            for quest in array(quests):
                if not isinstance(quest, dict) or not valid_id(quest.get('questId')):
                    continue
                qid = quest['questId']
                # Only that quest's own explicit rewards; no afterRewards or questLine inference.
                container = quest.get('rewards', quest)
                for mode in ('choices', 'items'):
                    for reward in array(container.get(mode)):
                        if isinstance(reward, dict):
                            self.add('forever', reward.get('itemId', reward.get('itemID')), 'quest',
                                     f'quest:{qid}', evidence, questId=qid)

    def atlas(self, text, category, evidence, spell_outputs):
        for key, root in assignments(text, 'data'):
            if root.get('IgnoreAsSource') or root.get('ExtraList'):
                continue
            content = str(root.get('ContentType', ''))
            cat = category
            if category == 'related':
                if 'VENDOR' in content:
                    cat = 'vendor'
                elif key.startswith('WorldEpics'):
                    cat = 'world'
                elif 'WORLD_EVENT' in content:
                    cat = 'holiday'
                else:
                    # Being in a collection, level-up list or set page proves no acquisition.
                    continue
            if category == 'raid':
                cat = 'dungeon' if 'DUNGEON' in content else 'raid'
                if key in ('WorldBosses', 'WorldBoss', 'WorldBossesBC'):
                    cat = 'worldboss'
            base = f'instance:{root["InstanceID"]}' if valid_id(root.get('InstanceID')) else key
            if cat == 'reputation':
                base = f'faction:{root.get("FactionID", key)}'
            for encounter in array(root.get('items')):
                if not isinstance(encounter, dict) or encounter.get('IgnoreAsSource') or encounter.get('ExtraList'):
                    continue
                table_type = encounter.get('TableType', root.get('TableType'))
                if table_type == 'SET_ITTYPE':
                    continue
                if category == 'profession' and table_type != 'PROF_ITTYPE':
                    # Herbalism/fishing pages are not evidence of crafted equipment.
                    continue
                npc = encounter.get('npcID')
                place = named(encounter.get('name'))
                if valid_id(npc):
                    place = f'{place} (npc:{npc})' if place else f'npc:{npc}'
                if not place:
                    # Expressions, formatted page labels, shared references are not source evidence.
                    if cat in ('raid', 'dungeon', 'worldboss'):
                        continue
                    place = ''
                # An explicit quest/reward/set page is not a boss loot list.
                if cat in ('raid', 'dungeon', 'worldboss') and re.search(
                        r'\b(?:quests?|rewards?|sets?|tokens?|keys)\b|钥匙|任务|兑换|套装', place, re.I):
                    continue
                for difficulty, rows in encounter.items():
                    if (not str(difficulty).endswith('_DIFF') and
                        not (cat == 'world' and difficulty == 'NORMAL_ITTYPE')) or not isinstance(rows, dict):
                        continue
                    diff = {'NORMAL_DIFF': 'N', 'HEROIC_DIFF': 'H'}.get(str(difficulty), str(difficulty))
                    for row in array(rows):
                        if not isinstance(row, dict):
                            continue
                        item = row.get(2)
                        if table_type == 'PROF_ITTYPE':
                            for product in spell_outputs.get(item, []):
                                self.add('titan', product, 'profession', f'spell:{item}', evidence, spellId=item)
                        else:
                            fields = {} if difficulty == 'NORMAL_ITTYPE' else {'difficulty': diff}
                            self.add('titan', item, cat, ' / '.join(p for p in (base, place) if p), evidence, **fields)

    def tokens(self, text, evidence):
        reader = LiteralReader(text)
        for i in range(len(reader.tokens)-4):
            if reader.tokens[i:i+2] == ['TOKEN_DATA', '.'] and reader.tokens[i+2] in ('CLASSIC','BC','WRATH'):
                if reader.tokens[i+3:i+5] != ['=', '{']:
                    continue
                reader.i = i+4
                for token, row in reader.table().items():
                    if not valid_id(token) or not isinstance(row, dict):
                        continue
                    typ = row.get('type')
                    # Only explicit immediate exchange semantics, never generic additional items,
                    # possible loot, quest chains, objectives, reagents or container contents.
                    if typ not in (6, 7, 8):
                        continue
                    for member in array(row):
                        item = member.get(1) if isinstance(member, dict) else member
                        reward, cost = (token, item) if typ == 7 else (item, token)
                        if valid_id(cost):
                            self.add('titan', reward, 'exchange', f'token:{cost}', evidence, tokenId=cost)


def build(forever_root, titan_root, output_root):
    inv = Inventory()
    recipes = json.loads((output_root / 'docs/maintenance/item-library-client-recipes.json').read_text('utf-8'))
    # Inspect the inventory's normalized facts, not any third-party crafting implementation.
    outputs = {}
    for item, skill, spell in recipes['sources']['titan']['rows']:
        outputs.setdefault(spell, set()).add(item)
    gear = {row[0] for row in recipes['sources']['forever']['rows']}
    for relative, cat in [('MYLoots_DungeonLoot/Data/Vanilla.lua', 'dungeon'),
                          ('MYLoots_DungeonLoot/Data/Raid.lua', 'raid'),
                          ('MYLoots_Reputation/Data/Forever.lua', 'reputation')]:
        inv.forever_tree(inv.read(forever_root, relative, 'forever'), cat, relative)
    relative = 'MYLoots/Data/QuestMap.lua'
    inv.quests(inv.read(forever_root, relative, 'forever'), relative)
    relative = 'MYLoots_Token/Data/Forever.lua'
    text = inv.read(forever_root, relative, 'forever')
    for row in array(local_table(text, 'SELL')):
        if isinstance(row, dict) and valid_id(row.get(2)):
            inv.add('forever', row.get(1), 'currency', 'currency:3469 / npc:227853', relative,
                    currencyId=3469, count=row[2])
    relative = 'MYLoots_Craft/Data/Recipe.lua'
    text = inv.read(forever_root, relative, 'forever')
    skills = {1: 164, 2: 165, 3: 197, 4: 171, 5: 202, 6: 333}
    for spell, row in local_table(text, 'Recipe').items():
        if isinstance(row, dict) and row.get(6) in gear and row.get(1) in skills:
            inv.add('forever', row[6], 'profession', f'skill:{skills[row[1]]}', relative,
                    spellId=spell, skillLine=skills[row[1]])
    relative = 'MYLoots_PVP/Data/Forever.lua'
    text = inv.read(forever_root, relative, 'forever')
    ranks = local_table(text, 'RANKS')
    for rank, row in ranks.items():
        for side in ('a', 'h', 's'):
            for item in array(row.get(side)):
                inv.add('forever', item, 'pvp', f'rank:{rank} / {side}', relative)
    for cls, sets in local_table(text, 'SETS_BY_CLASS').items():
        for group in array(sets):
            for side in ('A', 'H'):
                for item in array(group.get('blue', {}).get(side)):
                    inv.add('forever', item, 'pvp', f'{cls} / {side}', relative)
                for item in array(group.get('epic', {}).get(side)):
                    # Explicitly described as upgrades, not ordinary honor purchases or boss drops.
                    inv.add('forever', item, 'exchange', f'pvp-upgrade / {cls} / {side}', relative)
    for relative in ('MYLoots_DungeonLoot/Data/Forever.lua', 'MYLoots_DungeonLoot/Data/abc.lua',
                     'MYLoots_DungeonLoot/Data/DataMining.lua', 'MYLoots_Misc/Data/Forever.lua'):
        inv.read(forever_root, relative, 'forever')
    for module, category in [('DungeonsAndRaids', 'raid'), ('Factions', 'reputation'),
                             ('PvP', 'pvp'), ('Crafting', 'profession'), ('Collections', 'related')]:
        for suffix in ('', '-tbc', '-wrath'):
            relative = f'AtlasLootMY_{module}/data{suffix}.lua'
            inv.atlas(inv.read(titan_root, relative, 'titan'), category, relative, outputs)
    relative = 'AtlasLootMY/Data/Token.lua'
    inv.tokens(inv.read(titan_root, relative, 'titan'), relative)
    # The installed Data module is a derived tooltip index, not independent loot evidence.
    # Hash it for the audit; do not reinterpret its aliases as direct boss drops.
    for suffix in ('', '-tbc', '-wrath'):
        inv.read(titan_root, f'AtlasLootMY_Data/source{suffix}.lua', 'titan')
    for family, root, modules in [('forever', forever_root, ['MYLoots', 'MYLoots_Craft',
            'MYLoots_DungeonLoot', 'MYLoots_Misc', 'MYLoots_PVP', 'MYLoots_Reputation', 'MYLoots_Token']),
            ('titan', titan_root, ['AtlasLootMY', 'AtlasLootMY_Collections', 'AtlasLootMY_Crafting',
             'AtlasLootMY_Data', 'AtlasLootMY_DungeonsAndRaids', 'AtlasLootMY_Factions', 'AtlasLootMY_PvP'])]:
        for module in modules:
            inv.read(root, f'{module}/{module}.toc', family)
    inv.excluded = [
        'Forever DungeonLoot Forever.lua, abc.lua and DataMining.lua: item-level lists without acquisition facts',
        'Forever TBC.lua, WLK.lua and example Relations.lua: wrong expansion or explicitly example relationships',
        'Misc grouped lists, mining and writs: not equipment acquisition mappings',
        'Atlas shared-table references, expressions, set IDs, achievements, 900000+ synthetic markers, page headers and ignored source pages',
        'Atlas Data tooltip indexes and collection/set lists without explicit acquisition categories',
        'Quest afterRewards/questLine: no inferred reward attribution',
        'Craft outputs absent from the pinned official equipment recipe inventory',
        'Herbalism and fishing pages are not crafting-output evidence',
        'No world-drop attribution inferred from item-level lists or recipe acquisition sources',
    ]
    records = []
    runtime = {family: [] for family in ('forever', 'titan')}
    for (family, descriptor), items in sorted(inv.facts.items()):
        source = json.loads(descriptor)
        normalized = {**source, 'items': sorted(items)}
        runtime[family].append(normalized)
        records.append({'family': family, **normalized, 'evidence': sorted(inv.evidence[family, descriptor])})
    def lua(value):
        if isinstance(value, dict):
            return '{' + ','.join(f'{k}={lua(v)}' for k, v in sorted(value.items())) + '}'
        if isinstance(value, list):
            return '{' + ','.join(map(lua, value)) + '}'
        return json.dumps(value, ensure_ascii=False)
    out = ['-- Authorized static acquisition facts; see ADR-0008. Not live-server completeness.',
           '-- Independently normalized by tools/prepare-item-library-sources.py; no addon implementation.',
           'BG = BG or {}', 'BG.BGNext = BG.BGNext or {}', 'local M = {}']
    for family, sources in runtime.items():
        out += [f'M.{family} = {{'] + ['    ' + lua(s) + ',' for s in sources] + ['}']
    out += ['BG.BGNext.ItemLibrarySources = M', 'return M', '']
    (output_root / 'Core/BGNext/ItemLibrarySources.lua').write_text('\n'.join(out), encoding='utf-8', newline='\n')
    inventory = {'scope': 'Local test only; source-version facts, not live acquisition verification',
                 'inputs': inv.inputs, 'excluded': inv.excluded, 'sources': records}
    (output_root / 'docs/maintenance/item-library-sources.json').write_text(
        json.dumps(inventory, ensure_ascii=False, indent=2) + '\n', encoding='utf-8', newline='\n')
    for family, sources in runtime.items():
        counts = collections.defaultdict(set)
        for source in sources:
            counts[source['category']].update(source['items'])
        print(family, 'unique', len(set().union(*counts.values())),
              'sources', len(sources), {k: len(v) for k, v in counts.items()})


if __name__ == '__main__':
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    build(Path(sys.argv[1]), Path(sys.argv[2]), Path(__file__).resolve().parent.parent)
