"""Resolve player-visible catalog source names from official client name tables.

Usage: python tools/prepare-item-library-names.py <names-bundle.json> <supplement.json>
The bundle is produced by tools/dump-item-library-names.py and the supplement by
tools/dump-item-library-supplement.py. This converter reads the committed source facts plus
those two explicit files only. Every name it writes is copied from, in this order: an
official client DB2 row, an official client cache entry (creature / quest title by id), or a
name fact of the authorized source addon (an English -> Chinese pair with exactly one
Chinese value). Each origin is counted separately in the inventory. English names with
several different Chinese values are listed as conflicts and never picked. Names with no
reliable row stay unresolved: the addon then shows a neutral phrase, never a guess.
Outputs Core/BGNext/ItemLibraryNamesData.lua and docs/maintenance/item-library-names.json.
"""
import collections
import hashlib
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CJK = re.compile(r"[\u4e00-\u9fff]")
GARBAGE = re.compile(r"\"\]\.\.\s*[\"']\s*(-|&)\s*[\"']\s*\.\.\s*(?:ALIL|AL)\[\"")
ID_SUFFIX = re.compile(r"^(.*?)\s*\((npc|map|instance):(\d+)\)$")
BARE_ID = re.compile(r"^(npc|map|instance|quest|faction|standing|rank|skill|spell|token|currency):(\d+)$")

# AtlasLoot-style group keys written by the source facts -> the official English
# name they stand for. Only keys whose meaning is unambiguous are listed.
KEY_NAMES = {
    "DireMaulEast": "Dire Maul - East", "DireMaulNorth": "Dire Maul - North",
    "DireMaulWest": "Dire Maul - West", "Naxxramas": "Naxxramas",
    "AlteracValley": "Alterac Valley", "ArathiBasin": "Arathi Basin",
    "WarsongGulch": "Warsong Gulch",
    "Brewfest": "Brewfest", "BrewfestWrath": "Brewfest",
    "ChildrensWeek": "Children's Week", "ChildrensWeekBC": "Children's Week",
    "ChildrensWeekWrath": "Children's Week", "DayoftheDead": "Day of the Dead",
    "HarvestFestival": "Harvest Festival", "Halloween": "Hallow's End",
    "HalloweenBC": "Hallow's End", "HalloweenWrath": "Hallow's End",
    "LunarFestival": "Lunar Festival", "MidsummerFestival": "Midsummer Fire Festival",
    "MidsummerFestivalBC": "Midsummer Fire Festival",
    "MidsummerFestivalWrath": "Midsummer Fire Festival",
    "Noblegarden": "Noblegarden", "PilgrimsBounty": "Pilgrim's Bounty",
    "Valentineday": "Love is in the Air", "ValentinedayWrath": "Love is in the Air",
    "WinterVeil": "Feast of Winter Veil", "Darkmoon": "Darkmoon Faire",
    "FishingExtravaganza": "Stranglethorn Fishing Extravaganza",
}
STANDINGS = {"Hated": 1, "Hostile": 2, "Unfriendly": 3, "Neutral": 4, "Friendly": 5,
             "Honored": 6, "Revered": 7, "Exalted": 8}
TERMS = {"Trash": "小怪", "Plans": "计划"}  # terms already used by the repository's own data

SOURCES = json.loads((ROOT / "docs/maintenance/item-library-sources.json").read_text("utf-8"))
# Chinese names read from Wowhead's Simplified Chinese pages (name facts only, with the page that shows each).
WOWHEAD_PATH = ROOT / "docs/maintenance/item-library-wowhead-names.json"
WOWHEAD = json.loads(WOWHEAD_PATH.read_text("utf-8")) if WOWHEAD_PATH.exists() else {}
# Chinese names that already exist in the maintainer's own local term library and Chinese-article project
# (name facts only, with the table / file each one was read from). Used after every other origin.
LOCALTERMS_PATH = ROOT / "docs/maintenance/item-library-localterm-names.json"
LOCALTERMS = json.loads(LOCALTERMS_PATH.read_text("utf-8")) if LOCALTERMS_PATH.exists() else {}


def norm(text):
    return re.sub(r"[^a-z0-9]", "", text.lower())


class Family:
    def __init__(self, name, tables, supplement):
        self.name = name
        self.pairs = supplement["pairs"][name]
        self.creature_cache = supplement["creatureCache"] if name == "forever" else {}
        self.quest_cache = supplement["questCache"] if name == "forever" else {}
        self.quest_comments = supplement["questComments"] if name == "forever" else {}
        wowhead = WOWHEAD.get(name, {})
        self.wh_quests = {k: v["zh"] for k, v in wowhead.get("quests", {}).items()}
        self.wh_npcs = {k: v["zh"] for k, v in wowhead.get("npcs", {}).items()}
        self.wh_names = {k: v["zh"] for k, v in wowhead.get("names", {}).items()}
        local = LOCALTERMS.get(name, {})
        self.lt_quests = {k: v["zh"] for k, v in local.get("quests", {}).items()}
        self.lt_npcs = {k: v["zh"] for k, v in local.get("npcs", {}).items()}
        self.lt_names = {k: v["zh"] for k, v in local.get("names", {}).items()}
        t = lambda locale, table: {r["ID"]: r for r in tables[f"{name}.{locale}.{table}"]}
        self.zh = {k: t("zhCN", k) for k in ("Map", "Encounter", "Dungeon", "Area", "Faction",
                                             "Currency", "Creature", "Holiday", "Skill", "Class", "Global", "Subclass",
                                             "Item", "Spell")}
        self.en = {k: t("enUS", k) for k in self.zh}
        self.index = {}
        self.conflicts = {}
        for kind in ("Map", "Dungeon", "Holiday", "Class", "Global", "Area", "Currency", "Subclass"):
            self.index[kind] = self.build_index(kind)
        enc = collections.defaultdict(set)
        for i, row in self.en["Encounter"].items():
            enc[(row["MapID"], norm(row["n"]))].add(self.zh["Encounter"][i]["n"])
        self.enc_by_map = enc
        bare = collections.defaultdict(set)
        for (_, name), zhs in enc.items():
            bare[name] |= zhs
        self.enc_bare = bare
        zh_names = collections.defaultdict(set)
        for i, row in self.zh["Encounter"].items():
            zh_names[row["n"]].add(self.en["Encounter"][i]["n"])
        for kind in ("Map", "Dungeon", "Holiday", "Class", "Global", "Creature"):
            for i, row in self.zh[kind].items():
                zh_names[row["n"]].add(self.en[kind][i]["n"])
        self.zh_names = zh_names

    def build_index(self, kind):
        found = collections.defaultdict(set)
        for i, row in self.en[kind].items():
            zh = self.zh[kind][i]["n"]
            if row["n"] and zh and CJK.search(zh) and not row["n"].startswith(("<", "[")):
                found[norm(row["n"])].add((zh.rstrip(":： "), row["n"].rstrip(":： "), str(i)))
        return found

    def lookup(self, kinds, english):
        """First kind (in priority order) with exactly one official Chinese name."""
        for variant in dict.fromkeys((english, re.sub(r"s$", "", english))):
            key = norm(variant)
            for kind in kinds:
                hits = self.index[kind].get(key, set())
                if len({h[0] for h in hits}) > 1:
                    preferred = {h for h in hits if h[2].startswith("INVTYPE_")}
                    hits = preferred or hits
                zhs = {h[0] for h in hits}
                if len(zhs) == 1:
                    return next(iter(zhs)), sorted(h[1] for h in hits)[0]
        return None


def dedupe(parts):
    result = []
    for part in parts:
        if part and (not result or result[-1] != part):
            result.append(part)
    return result


def tidy(text):
    text = re.sub(r"^(?:\s*[-&]\s+)+|(?:\s+[-&]\s*)+$", "", text.strip())
    return re.sub(r"(?: [-&] ){2,}", " - ", text)


def clean(raw):
    text = GARBAGE.sub(lambda m: f" {m.group(1)} ", raw)
    text = text.replace("\'", "'").replace('\\"', '"')
    return re.sub(r"\s+", " ", text).strip()


def resolve_part(fam, text, kind, map_id, stats):
    """Return (zh, en, status) for one name fragment."""
    text = text.strip()
    if text in TERMS:
        return TERMS[text], text, "term"
    if CJK.search(text):
        english = sorted(fam.zh_names.get(text, []))
        return text, (english[0] if len(english) == 1 else text), \
            ("official-match" if english else "carried-chinese")
    if kind == "boss":
        zhs = fam.enc_by_map.get((map_id, norm(text))) if map_id is not None else None
        if not zhs:
            zhs = fam.enc_bare.get(norm(text))
        if zhs and len(zhs) == 1:
            return next(iter(zhs)), text, "official"
    found = fam.lookup(("Map", "Dungeon", "Holiday", "Class", "Global", "Area") if kind != "boss"
                       else ("Map", "Dungeon"), text)
    if found:
        return found[0], found[1], "official"
    return None, text, "unresolved"



PLACE_KINDS = ("Map", "Dungeon", "Area")
GENERIC_KINDS = ("Subclass", "Map", "Dungeon", "Holiday", "Class", "Currency", "Global", "Area")


def recipe_skills():
    text = (ROOT / "Core/BGNext/ItemLibraryData.lua").read_text("utf-8")
    result = {}
    for family in ("titan", "forever"):
        block = text[text.index("M." + family + " = {"):]
        block = block[:block.index("\n}")]
        result[family] = {int(m[2]): int(m[1]) for m in re.findall(r"\{(\d+),(\d+),(\d+)\}", block) and
                          [(a, b, c) for a, b, c in re.findall(r"\{(\d+),(\d+),(\d+)\}", block)]}
    return result


class Resolver:
    def __init__(self, fam, skills):
        self.fam, self.skills, self.log = fam, skills, collections.defaultdict(list)
        self.conflicts = {}
        self.disagreements = []

    def note(self, status, raw, text):
        self.log[status].append((raw, text))

    def parse(self, segment):
        segment = segment.strip()
        match = ID_SUFFIX.match(segment)
        if match:
            return match.group(1).strip(), match.group(2), int(match.group(3))
        match = BARE_ID.match(segment)
        if match:
            return "", match.group(1), int(match.group(2))
        return segment, None, None

    def english_lookup(self, kinds, text):
        found = self.fam.lookup(kinds, text)
        return found

    def part(self, raw, text, role, map_id=None):
        """One name fragment -> (zh, en) with markers for unresolved names."""
        text = text.strip()
        if not text:
            return None
        if text in TERMS:
            self.note("term", raw, text)
            return TERMS[text], text
        if CJK.search(text):
            english = sorted(self.fam.zh_names.get(text, []))
            self.note("official-match" if english else "carried-chinese", raw, text)
            return text, (english[0] if len(english) == 1 else text)
        if role == "boss":
            zhs = self.fam.enc_by_map.get((map_id, norm(text))) if map_id is not None else None
            if not zhs:
                zhs = self.fam.enc_bare.get(norm(text))
            if zhs and len(zhs) == 1:
                self.note("official", raw, text)
                return next(iter(zhs)), text
        key = KEY_NAMES.get(text.replace(" ", ""), KEY_NAMES.get(text))
        found = self.fam.lookup(GENERIC_KINDS if role != "boss" else PLACE_KINDS, key or text)
        if found:
            self.note("official", raw, text)
            return found[0], found[1]
        zh = self.pair(text)
        if zh:
            self.note("miaoying", raw, text)
            return zh, text
        zh = self.fam.wh_names.get(text)
        if zh:
            self.note("wowhead", raw, text)
            return zh, text
        zh = self.fam.lt_names.get(text)
        if zh:
            self.note("localterms", raw, text)
            return zh, text
        self.note("unresolved", raw, text)
        if role in ("boss", "place"):
            return "{" + role + "}", text
        return "", text

    def pair(self, text):
        """The single Chinese value of an authorized-source English name; conflicts are never picked."""
        values = self.fam.pairs.get(text)
        if not values:
            return None
        if len(values) > 1:
            self.conflicts[text] = sorted(values)
            return None
        return next(iter(values))

    def compound(self, raw, text, role, map_id=None):
        pieces = re.split(r"( - | & )", text)
        zh, en, ok = [], [], True
        if len(pieces) > 1:
            whole = self.fam.lookup(GENERIC_KINDS, text)
            if whole:
                self.note("official", raw, text)
                return whole
        for piece in pieces:
            if piece in (" - ", " & "):
                zh.append(piece); en.append(piece)
                continue
            result = self.part(raw, piece, role, map_id)
            if result:
                zh.append(result[0]); en.append(result[1])
        return tidy("".join(zh)), tidy("".join(en))

    def segment(self, raw, segment, role, map_id=None):
        name, kind, number = self.parse(segment)
        if kind == "npc":
            cached = self.fam.creature_cache.get(str(number))
            row = self.fam.zh["Creature"].get(number)
            if row and name and self.fam.en["Creature"][number]["n"].lower() == name.lower():
                self.note("official", raw, name)
                return row["n"], name
            if cached:
                self.note("client-cache", raw, name or segment)
                return cached, name
            wh = self.fam.wh_npcs.get(str(number))
            if wh:
                self.note("wowhead", raw, name or segment)
                return wh, name
            local = self.fam.lt_npcs.get(str(number))
            if local:
                self.note("localterms", raw, name or segment)
                return local, name
            if not name:
                self.note("unresolved", raw, segment)
                return "{npc}", ""
            role = "boss"
        if kind in ("map", "instance") and not name:
            row = self.fam.zh["Map"].get(number)
            if row:
                self.note("official", raw, row["n"])
                return row["n"], self.fam.en["Map"][number]["n"]
            self.note("unresolved", raw, segment)
            return "{place}", ""
        if kind in ("map", "instance") and role == "place":
            result = self.compound(raw, name, "place")
            if "{" not in result[0]:
                return result
            row = self.fam.zh["Map"].get(number)
            if row and kind == "instance" and norm(self.fam.en["Map"][number]["n"]) in norm(name):
                self.note("official", raw, row["n"])
                return row["n"], name
            return result
        return self.compound(raw, name, role, map_id)

    def faction(self, number):
        row = self.fam.zh["Faction"].get(number)
        if row and row["n"]:
            return row["n"], self.fam.en["Faction"][number]["n"]
        return "{other}", ""

    def detail(self, category, raw):
        text = clean(raw)
        pieces = [p for p in re.split(r" / ", text)]
        if category == "profession":
            match = re.match(r"^(skill|spell):(\d+)$", text)
            skill = int(match.group(2)) if match and match.group(1) == "skill" else \
                self.skills.get(int(match.group(2))) if match else None
            if skill:
                self.note("official", raw, text)
                return "{skill:%d}" % skill, "{skill:%d}" % skill
            self.note("unresolved", raw, text)
            return "", ""
        if category == "exchange":
            if pieces[0].startswith("token:"):
                return "", ""
            if pieces[0] == "pvp-upgrade":
                zh, en = ["{upgrade}"], ["{upgrade}"]
                for piece in pieces[1:]:
                    zh_part, en_part = self.pvp_token(raw, piece)
                    zh.append(zh_part); en.append(en_part)
                return " / ".join(zh), " / ".join(en)
        if category == "quest":
            return self.quest(raw, text)
        if category == "reputation":
            match = re.match(r"^faction:(\d+) / (.+)$", text)
            zh, en = self.faction(int(match.group(1)))
            if zh == "{other}":
                self.note("unresolved", raw, text)
            else:
                self.note("official", raw, zh)
            tail = match.group(2)
            standing = re.match(r"^standing:(\d+)$", tail)
            label = None
            if standing:
                row = self.fam.zh["Global"].get("FACTION_STANDING_LABEL" + standing.group(1))
                if row:
                    label = row["n"], self.fam.en["Global"]["FACTION_STANDING_LABEL" + standing.group(1)]["n"]
            else:
                number = STANDINGS.get(tail)
                if number:
                    tag = "FACTION_STANDING_LABEL%d" % number
                    label = self.fam.zh["Global"][tag]["n"], self.fam.en["Global"][tag]["n"]
            if not label:
                self.note("unresolved", raw, tail)
                return zh, en
            self.note("official", raw, tail)
            return zh + " / " + label[0], en + " / " + label[1]
        if category == "currency":
            match = re.match(r"^currency:(\d+) / (.+)$", text)
            row = self.fam.zh["Currency"].get(int(match.group(1)))
            zh = row["n"] if row and CJK.search(row["n"]) else "{other}"
            en = self.fam.en["Currency"][int(match.group(1))]["n"] if row else ""
            self.note("official" if zh != "{other}" else "unresolved", raw, zh)
            vendor = self.segment(raw, match.group(2), "boss")
            return zh + " / " + vendor[0], en + " / " + vendor[1]
        if category == "pvp":
            return self.pvp(raw, pieces)
        role_first = "place" if category in ("dungeon", "raid") else "key"
        zh, en, map_id = [], [], None
        for index, piece in enumerate(pieces):
            if index == 0 and role_first == "key":
                result = self.key(raw, piece)
                if not result[0]:
                    continue
            else:
                result = self.segment(raw, piece, role_first if index == 0 else ("boss" if role_first == "place" else "other"), map_id)
            if index == 0:
                _, kind, number = self.parse(piece)
                map_id = number if kind in ("map", "instance") else None
                if map_id is None:
                    found = self.fam.lookup(PLACE_KINDS, KEY_NAMES.get(piece, piece))
                    if found:
                        row = next((r for i, r in self.fam.en["Map"].items() if r["n"] == found[1]), None)
                        map_id = row["ID"] if row else None
            if result and result[0]:
                zh.append(result[0]); en.append(result[1])
        return " / ".join(dedupe(zh)), " / ".join(dedupe(en))

    def quest(self, raw, text):
        match = re.match(r"^quest:(\d+)$", text)
        number = match.group(1) if match else ""
        cached = self.fam.quest_cache.get(number)
        comment = self.fam.quest_comments.get(number)
        english = comment[1] if comment else "{quest}"
        if cached:
            if comment and comment[0] != cached:
                self.disagreements.append((number, cached, comment[0]))
            self.note("client-cache", raw, text)
            return cached, english
        if comment:
            self.note("miaoying", raw, text)
            return comment[0], english
        if number in self.fam.wh_quests:
            self.note("wowhead", raw, text)
            return self.fam.wh_quests[number], english
        if number in self.fam.lt_quests:
            self.note("localterms", raw, text)
            return self.fam.lt_quests[number], english
        self.note("unresolved", raw, text)
        return "{quest}", "{quest}"

    def key(self, raw, piece):
        name = KEY_NAMES.get(piece)
        if name:
            found = self.fam.lookup(GENERIC_KINDS, name)
            if found:
                self.note("official", raw, piece)
                return found
        return ("", "")

    def pvp_token(self, raw, piece):
        classes = {r["n"].upper().replace(" ", ""): i for i, r in self.fam.en["Class"].items()}
        if piece in ("A", "H", "a", "h"):
            tag = "FACTION_ALLIANCE" if piece.lower() == "a" else "FACTION_HORDE"
            return self.fam.zh["Global"][tag]["n"], self.fam.en["Global"][tag]["n"]
        number = classes.get(piece.upper())
        if number:
            return self.fam.zh["Class"][number]["n"], self.fam.en["Class"][number]["n"]
        return "", ""

    def pvp(self, raw, pieces):
        zh, en = [], []
        for piece in pieces:
            match = re.match(r"^rank:(\d+)$", piece)
            if match:
                zh.append("{rank:%s}" % match.group(1)); en.append("{rank:%s}" % match.group(1))
                continue
            if piece in ("a", "h", "s", "A", "H"):
                if piece.lower() == "s":
                    continue
                a, b = self.pvp_token(raw, piece)
                zh.append(a); en.append(b)
                continue
            token = self.pvp_token(raw, piece)
            if token[0]:
                zh.append(token[0]); en.append(token[1]); continue
            key = self.key(raw, piece)
            if key[0]:
                zh.append(key[0]); en.append(key[1])
                continue
            result = self.compound(raw, piece, "other")
            if result[0]:
                zh.append(result[0]); en.append(result[1])
        return " / ".join(zh), " / ".join(en)


def main():
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    raw = Path(sys.argv[1]).read_bytes()
    bundle = json.loads(raw.decode("utf-8"))
    supplement_raw = Path(sys.argv[2]).read_bytes()
    supplement = json.loads(supplement_raw.decode("utf-8"))
    bundle["supplementSha256"] = hashlib.sha256(supplement_raw).hexdigest()
    skills = recipe_skills()
    results = {}
    for family in ("forever", "titan"):
        fam = Family(family, bundle["tables"], supplement)
        res = Resolver(fam, skills[family])
        seen = {}
        for source in SOURCES["sources"]:
            if source["family"] != family:
                continue
            key = (source["category"], source["detail"])
            if key not in seen:
                seen[key] = res.detail(*key)
        results[family] = (fam, res, seen)
    return results, bundle, raw



def lua_string(value):
    return '"' + value.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\n") + '"'


def emit(results, bundle, raw):
    lines = ["-- Official client name facts, generated by tools/prepare-item-library-names.py.",
             "-- Names only; placeholders in braces are expanded by ItemLibraryNames.lua.",
             "BG = BG or {}", "BG.BGNext = BG.BGNext or {}", "local M = {}"]
    inventory = {"scope": "Name resolution only; no acquisition facts are added or removed",
                 "bundleSha256": hashlib.sha256(raw).hexdigest(),
                 "supplementSha256": bundle["supplementSha256"],
                 "wowheadNamesSha256": hashlib.sha256(WOWHEAD_PATH.read_bytes()).hexdigest() if WOWHEAD_PATH.exists() else "",
                 "localtermNamesSha256": hashlib.sha256(LOCALTERMS_PATH.read_bytes()).hexdigest() if LOCALTERMS_PATH.exists() else "",
                 "queries": bundle["queries"],
                 "targets": bundle["targets"], "families": {}}
    for family, (fam, res, seen) in results.items():
        lines.append("M.%s = {" % family)
        lines.append("    details = {")
        counts = collections.Counter()
        unresolved = collections.defaultdict(set)
        for (category, detail), (zh, en) in sorted(seen.items()):
            lines.append("        [%s] = {%s, %s}," % (lua_string(category + "|" + detail), lua_string(zh), lua_string(en)))
            for marker in re.findall(r"\{([a-z]+)", zh):
                counts[marker] += 1
        lines.append("    },")
        for table, key in (("factions", "Faction"), ("currencies", "Currency")):
            lines.append("    %s = {" % table)
            for number in sorted(fam.zh[key]):
                zh_name, en_name = fam.zh[key][number]["n"], fam.en[key][number]["n"]
                if zh_name and CJK.search(zh_name) and en_name and not zh_name.startswith(("<", "[")):
                    lines.append("        [%d] = {%s, %s}," % (number, lua_string(zh_name), lua_string(en_name)))
            lines.append("    },")
        needed = (bundle.get("ids") or {}).get(family, {"items": [], "spells": []})
        missing = {}
        for table, key, wanted in (("items", "Item", needed["items"]), ("spells", "Spell", needed["spells"])):
            lines.append("    %s = {" % table)
            missing[table] = []
            for number in wanted:
                zh_row, en_row = fam.zh[key].get(number), fam.en[key].get(number)
                zh_name = zh_row["n"] if zh_row else ""
                en_name = en_row["n"] if en_row else ""
                if zh_name and CJK.search(zh_name) and not zh_name.startswith(("<", "[")):
                    lines.append("        [%d] = {%s, %s}," % (number, lua_string(zh_name), lua_string(en_name)))
                else:
                    missing[table].append(number)
            lines.append("    },")
        lines.append("}")
        unresolved_quests = sorted({int(t.split(":")[1]) for _, t in res.log["unresolved"] if t.startswith("quest:")})
        origins = {status: len({t for _, t in res.log[status]})
                   for status in ("official", "official-match", "client-cache", "miaoying", "wowhead", "localterms", "carried-chinese", "term")}
        inventory["families"][family] = {
            "detailCount": len(seen), "placeholderDetails": dict(counts),
            "carriedChinese": sorted({t for _, t in res.log["carried-chinese"]}),
            "officialMatchedChinese": sorted({t for _, t in res.log["official-match"]}),
            "projectTerms": sorted({t for _, t in res.log["term"]}),
            "unresolvedNames": sorted({t for _, t in res.log["unresolved"] if not t.startswith("quest:")}),
            "unresolvedQuestIds": unresolved_quests,
            "nameOrigins": origins,
            "authorizedSourceConflicts": {k: v for k, v in sorted(res.conflicts.items())},
            "questTitleDisagreements": [
                {"questId": int(n), "clientCache": c, "authorizedSource": m} for n, c, m in sorted(set(res.disagreements))],
            "itemSpellNames": {"itemIdsNeeded": len(needed["items"]), "spellIdsNeeded": len(needed["spells"]),
                               "itemIdsWithoutChineseName": missing["items"],
                               "spellIdsWithoutChineseName": missing["spells"]},
        }
    lines += ["BG.BGNext.ItemLibraryNamesData = M", "return M", ""]
    (ROOT / "Core/BGNext/ItemLibraryNamesData.lua").write_bytes("\n".join(lines).encode("utf-8"))
    (ROOT / "docs/maintenance/item-library-names.json").write_bytes(
        (json.dumps(inventory, ensure_ascii=False, indent=2) + "\n").encode("utf-8"))


if __name__ == "__main__":
    import os
    results, bundle, raw = main()
    for family, (fam, res, seen) in results.items():
        marks = collections.Counter()
        for (cat, rawd), (zh, en) in seen.items():
            for m in re.findall(r"\{([a-z]+)", zh): marks[(cat, m)] += 1
        print(family, len(seen), dict(marks))
    if os.environ.get("NAMES_DEBUG"):
        for family, (fam, res, seen) in results.items():
            for (cat, rawd), (zh, en) in list(seen.items())[:: max(1, len(seen) // int(os.environ["NAMES_DEBUG"]))]:
                print(family, cat, "|", rawd[:70], "=>", zh, "||", en)
    else:
        emit(results, bundle, raw)
