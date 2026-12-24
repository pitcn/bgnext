"""Offline source-reader tests with synthetic facts; never loads a game installation."""
import importlib.util
import json
from pathlib import Path
import unittest

spec = importlib.util.spec_from_file_location('sources', Path(__file__).resolve().parents[1] /
                                             'tools/prepare-item-library-sources.py')
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)


class SourceFacts(unittest.TestCase):
    def test_checked_inventory_matches_runtime_for_each_client(self):
        root = Path(__file__).resolve().parents[1]
        inventory = json.loads((root/'docs/maintenance/item-library-sources.json').read_text('utf-8'))
        text = (root/'Core/BGNext/ItemLibrarySources.lua').read_text('utf-8')
        for family in ('forever', 'titan'):
            start = text.index('{', text.index('M.'+family+' ='))
            actual = m.array(m.LiteralReader(text[start:]).table())
            expected = [{k: v for k, v in source.items() if k not in ('family', 'evidence')}
                        for source in inventory['sources'] if source['family'] == family]
            for source in actual:
                source['items'] = m.array(source['items'])
            self.assertEqual(actual, expected)

    def test_comments_expressions_and_nonitem_pages_do_not_become_loot(self):
        inv = m.Inventory()
        inv.atlas('''
        -- data["Comment"] = {items={{name=AL["Ghost"],[NORMAL_DIFF]={{1,999}}}}}
        data["Place"] = {InstanceID=1,ContentType=DUNGEON_CONTENT,items={
          {name=AL["Boss"],npcID=2,[NORMAL_DIFF]={{1,101},{2,"ac99"},{3,GetForVersion(1,102)}}},
          {name=AL["Quest rewards"],[NORMAL_DIFF]={{1,103}}},
          {name=AL["Set"],TableType=SET_ITTYPE,[NORMAL_DIFF]={{1,104}}},
        }}''', 'raid', 'fixture', {})
        self.assertEqual(set().union(*inv.facts.values()), {101})
        descriptor = next(iter(inv.facts))[1]
        self.assertIn('dungeon', descriptor)
        self.assertIn('npc:2', descriptor)

    def test_quest_chain_rewards_are_not_attributed_to_start_quest(self):
        inv = m.Inventory()
        inv.quests('''DB['Area']={{questId=7, choices={{itemId=101}},
                     afterRewards={{itemId=999}},questLine={7,8}}}''', 'fixture')
        self.assertEqual(set().union(*inv.facts.values()), {101})
        self.assertIn('quest:7', next(iter(inv.facts))[1])

    def test_level_lists_are_excluded_but_boss_mapping_is_retained(self):
        inv = m.Inventory()
        inv.forever_tree('''DB['Level']={group="FOREVER",children={{items={999}}}}
        DB['Area']={instanceId=3,children={{npcId=4,children={{name="普通",items={101}}}}}}''',
                         'dungeon', 'fixture')
        self.assertEqual(set().union(*inv.facts.values()), {101})
        self.assertIn('instance:3', next(iter(inv.facts))[1])
        self.assertIn('npc:4', next(iter(inv.facts))[1])

    def test_profession_spell_is_resolved_to_equipment_output(self):
        inv = m.Inventory()
        inv.atlas('''data["Craft"]={TableType=PROF_ITTYPE,items={
           {name=AL["Armor"],[NORMAL_DIFF]={{1,700},{2,701}}}}}''',
                  'profession', 'fixture', {700: {101}})
        self.assertEqual(set().union(*inv.facts.values()), {101})

    def test_exchange_direction_and_ambiguous_token_pages(self):
        inv = m.Inventory()
        inv.tokens('''TOKEN_DATA.WRATH={
          [100]={101,type=6}, [102]={103,type=7},
          [200]={201,type=3}, [202]={203}, [900001]={204,type=6}}''', 'fixture')
        self.assertEqual(set().union(*inv.facts.values()), {101,102})
        descriptors = ' '.join(key[1] for key in inv.facts)
        self.assertIn('token:100', descriptors)
        self.assertIn('token:103', descriptors)

    def test_collection_page_does_not_prove_acquisition(self):
        inv = m.Inventory()
        inv.atlas('''data["LevelUpGears"]={ContentType=COLLECTIONS_CONTENT,items={
            {name="Armor",[NORMAL_DIFF]={{1,999}}}}}
        data["WorldEpics"]={ContentType=COLLECTIONS_CONTENT,items={
            {name=AL["World Epics"],[NORMAL_ITTYPE]={{1,101},{2,900001}}}}}''',
                  'related', 'fixture', {})
        self.assertEqual(set().union(*inv.facts.values()), {101})
        self.assertIn('world', next(iter(inv.facts))[1])


if __name__ == '__main__':
    unittest.main()
