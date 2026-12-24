"""Collect name facts for the equipment catalog from the authorized sources that are not DB2 tables.

Usage:
  python tools/dump-item-library-supplement.py <forever AddOns dir> <titan AddOns dir> <forever WDB zhCN dir> <out.json>

Reads, read-only:
  * the Chinese locale files of the authorized acquisition-fact source addons (MYLoots* for
    Forever, AtlasLootMY* for Titan) and keeps only English -> Chinese name pairs;
  * the quest-title comments of the Forever source addon's QuestMap data (name facts only);
  * the client's own server-name caches creaturecache.wdb and questcache.wdb (zhCN), which
    hold official creature names and quest titles the client has received.
No code, interface structure, introduction text, icon or other asset of those addons is
copied; no WTF, SavedVariables, credential or player file is opened. The output is a
maintenance input and is not shipped in the addon.
"""
import collections
import glob
import hashlib
import json
import os
import re
import struct
import sys
from pathlib import Path

CJK = re.compile(r"[一-鿿]")
DQ = r'"((?:[^"\\]|\\.)*)"'
SQ = r"'((?:[^'\\]|\\.)*)'"
PAIR = re.compile(r"(?:AL|ML|L|BB)\[\s*(?:" + DQ + "|" + SQ + r")\s*\]\s*=\s*(?:" + DQ + "|" + SQ + ")")
QUEST_COMMENT = re.compile(r"questId\s*=\s*(\d+)\s*,\s*--\s*(.+?)\s*/\s*(.+)$")


def unescape(text):
    return text.replace("\\'", "'").replace('\\"', '"')


def collect_pairs(files):
    pairs = collections.defaultdict(lambda: collections.defaultdict(list))
    for path in sorted(files):
        text = Path(path).read_text(encoding="utf-8-sig", errors="replace")
        origin = os.path.basename(os.path.dirname(os.path.dirname(path)))
        for match in PAIR.finditer(text):
            key = unescape(match.group(1) or match.group(2) or "")
            value = unescape(match.group(3) or match.group(4) or "")
            if key and value and CJK.search(value) and not CJK.search(key) and key != value:
                if origin not in pairs[key][value]:
                    pairs[key][value].append(origin)
    return {k: dict(v) for k, v in sorted(pairs.items())}


def collect_quest_comments(path):
    result = {}
    for line in Path(path).read_text(encoding="utf-8-sig", errors="replace").splitlines():
        match = QUEST_COMMENT.search(line)
        if match and CJK.search(match.group(2)) and not CJK.search(match.group(3)):
            result[int(match.group(1))] = [match.group(2).strip(), match.group(3).strip()]
    return result


def wdb_records(path):
    data = Path(path).read_bytes()
    position, records = 0x18, {}
    while position + 8 <= len(data):
        entry, size = struct.unpack_from("<II", data, position)
        if size > 8:
            records[entry] = data[position + 8:position + 8 + size]
        position += 8 + size
    return records


def creature_name(record):
    """First name of a creature cache record: its byte length sits right after the first dword."""
    length = struct.unpack_from("<I", record, 4)[0]
    for offset in range(8, min(len(record) - length, 80)):
        if length > 1 and record[offset + length - 1] == 0 and record[offset] != 0:
            try:
                text = record[offset:offset + length - 1].decode("utf-8")
            except UnicodeDecodeError:
                continue
            if all(ch >= " " for ch in text):
                return text
    return None


def quest_title(record):
    """Title of a quest cache record: 9-bit byte length 12 bytes before the text, text after 0x20."""
    for index in range(300, min(len(record) - 3, 800)):
        if record[index - 1] != 0x20 or not 0xE3 <= record[index] <= 0xEF:
            continue
        if any(b not in (0, 0x80, 0xC0, 3, 6) for b in record[index - 8:index - 1]):
            continue
        length = record[index - 12] * 2 + (record[index - 11] >> 7)
        if not 2 <= length <= 90 or index + length > len(record):
            continue
        try:
            text = record[index:index + length].decode("utf-8")
        except UnicodeDecodeError:
            continue
        if all(ch >= " " for ch in text) and CJK.search(text):
            return text
    return None


def main():
    if len(sys.argv) != 5:
        raise SystemExit(__doc__)
    forever, titan, wdb, target = sys.argv[1], sys.argv[2], sys.argv[3], Path(sys.argv[4])
    bundle = {
        "pairs": {
            "forever": collect_pairs(glob.glob(forever + "/MYLoots*/Locale/zhCN.lua")),
            "titan": collect_pairs(glob.glob(titan + "/AtlasLootMY*/Locales/*cn*.lua")),
        },
        "questComments": collect_quest_comments(forever + "/MYLoots/Data/QuestMap.lua"),
        "creatureCache": {str(e): n for e, r in sorted(wdb_records(wdb + "/creaturecache.wdb").items())
                          if (n := creature_name(r))},
        "questCache": {str(e): n for e, r in sorted(wdb_records(wdb + "/questcache.wdb").items())
                       if (n := quest_title(r))},
    }
    raw = json.dumps(bundle, ensure_ascii=False, sort_keys=True).encode("utf-8")
    target.write_bytes(raw)
    print(hashlib.sha256(raw).hexdigest())


if __name__ == "__main__":
    main()
