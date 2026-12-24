"""Dump the pinned official client name tables used by the equipment catalog.

Usage: python tools/dump-item-library-names.py <WoW install dir> <bundle.json> [ids.json]
ids.json comes from tools/list-item-library-ids.lua; it adds ItemSparse and SpellName rows for the
item and spell ids a source line can show (token, extra item, recipe spell).
Runs only the read-only wowdata SQL queries below against the two pinned targets
(local CN wowf, remote CN wow_classic_titan) in zhCN and enUS. It reads the CASC
data of the named install only; it never opens WTF, SavedVariables, caches or
credentials. The bundle is a maintenance input and is not shipped in the addon.
"""
import hashlib
import json
import subprocess
import sys
from pathlib import Path

QUERIES = {
    "Map": "SELECT ID, MapName_lang AS n FROM Map",
    "Encounter": "SELECT ID, MapID, Name_lang AS n FROM DungeonEncounter",
    "Dungeon": "SELECT ID, MapID, Name_lang AS n FROM LFGDungeons",
    "Area": "SELECT ID, AreaName_lang AS n FROM AreaTable",
    "Faction": "SELECT ID, Name_lang AS n FROM Faction",
    "Currency": "SELECT ID, Name_lang AS n FROM CurrencyTypes",
    "Creature": "SELECT ID, Name_lang AS n FROM Creature",
    "Holiday": "SELECT ID, Name_lang AS n FROM HolidayNames",
    "Skill": "SELECT ID, DisplayName_lang AS n FROM SkillLine",
    "Class": "SELECT ID, Name_lang AS n FROM ChrClasses",
    "Global": "SELECT BaseTag AS ID, TagText_lang AS n FROM GlobalStrings",
    "Subclass": "SELECT ID, ClassID, SubClassID, DisplayName_lang AS n FROM ItemSubClass WHERE ClassID IN (2, 4)",
}
TARGETS = {
    "forever": ["--source", "local", "--region", "cn", "--product", "wowf",
                "--build", "2544a6cbf19971cf97258bcc87b3285c"],
    "titan": ["--source", "remote", "--region", "cn", "--product", "wow_classic_titan",
              "--build", "2c426ea46e2da903830027acfbf91cdd"],
}


def run(family, locale, sql, install):
    command = ["wowdata.cmd", "sql", sql] + TARGETS[family] + ["--locale", locale]
    if family == "forever":
        command += ["--path", install]
    result = subprocess.run(command, capture_output=True, text=True, encoding="utf-8", errors="replace")
    text = result.stdout
    start = 0 if text.startswith("{") else text.index("\n{") + 1
    document = json.loads(text[start:])
    if document.get("ok") is not True:
        raise RuntimeError(f"{family} {locale}: {document.get('error')}")
    return document["data"]["rows"]


def id_queries(ids, chunk=200):
    """Item/Spell queries split into short IN lists (the Windows command line is length limited)."""
    result = {}
    for name, table, column, key in (("Item", "ItemSparse", "Display_lang", "items"), ("Spell", "SpellName", "Name_lang", "spells")):
        numbers = ids[key] or [0]
        result[name] = ["SELECT ID, %s AS n FROM %s WHERE ID IN (%s)" % (column, table, ", ".join(str(n) for n in numbers[i:i + chunk]))
                        for i in range(0, len(numbers), chunk)]
    return result


def main():
    if len(sys.argv) not in (3, 4):
        raise SystemExit(__doc__)
    install, target = sys.argv[1], Path(sys.argv[2])
    ids = json.loads(Path(sys.argv[3]).read_text("utf-8")) if len(sys.argv) == 4 else None
    bundle = {"queries": QUERIES, "targets": TARGETS, "ids": ids, "tables": {}}
    for family in TARGETS:
        for locale in ("zhCN", "enUS"):
            queries = {name: [sql] for name, sql in QUERIES.items()}
            if ids:
                queries.update(id_queries(ids[family]))
            for name, statements in queries.items():
                rows = []
                for sql in statements:
                    rows += run(family, locale, sql, install)
                bundle["tables"][f"{family}.{locale}.{name}"] = rows
    raw = json.dumps(bundle, ensure_ascii=False, sort_keys=True).encode("utf-8")
    target.write_bytes(raw)
    print(hashlib.sha256(raw).hexdigest())


if __name__ == "__main__":
    main()
