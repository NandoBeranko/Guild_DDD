#!/usr/bin/env python3
"""Gera GuildFolk/Loot.lua: o que cada boss de raid dropa, a partir dos dados do AllTheThings para o WoW Forever.

Uso:
  git clone --depth 1 https://github.com/ATTWoWAddon/AllTheThings att
  python3 -I tools/gerar_loot.py att > GuildFolk/Loot.lua
"""
import csv
import glob
import os
import re
import subprocess
import sys

att = sys.argv[1]
base = os.path.join(att, ".contrib/.db/forever")

# grupo no AllTheThings (encontro, NPC ou baú) -> boss em Bosses.lua
RAIDS = {
    "1.0 - hyjal summit.lua": {
        3337: "bandalar", 3338: "gloomlurker", 3339: "battalion", 3340: "sylvestris", 3341: "anara", 3342: "minderel",
        3343: "stillwind", 3344: "decay", 3345: "gharalis", 3346: "kathris", 3347: "council", 3348: "nythus", 3349: "wildking"},
    "1.0 - barrow deeps.lua": {
        259867: "chillhowl", 259904: "tangleclaw", 259907: "amethrax", 259902: "khalith", 259866: "well",
        259911: "dellynar", 665113: "dellynar", 259905: "ravus", 259906: "ravus", 651023: "sonya", 259913: "umbrinoth"},
    "1.0 - onyxia's lair.lua": {1084: "onyxia"},
}

# O AllTheThings ainda não tem tudo dos dois últimos bosses da Barrow Deeps. Estes foram conferidos um a um, em
# 2026-12-29, nas listas públicas de Method, ConquestCapped, MaxDPS, BiSPlanner e wowfdb. Tirar daqui quando chegarem lá.
EXTRA = {
    "sonya": {278944: "Waistguard of the Inexorable", 278978: "Bracers of Unending Watch", 278987: "Doomwarden Spaulders",
              279503: "Talons of the Iron Raven"},
    "umbrinoth": {278608: "Demonhide Harness", 278613: "Pit Lord Pauldrons", 278655: "Felclaw Gauntlets",
                  278678: "Drazhuul, Harvester of Empires", 278685: "Armplates of Dominion", 278913: "Umbrinoth's Heart",
                  278915: "Pauldrons of Shattered Summits", 278917: "Drape of the Black March", 278922: "Legion Commander Mantle",
                  278923: "Grips of Tortured Worlds", 278924: "Mooncrusher Handguards", 278925: "Skullforged Pauldrons",
                  278946: "Deepburn Mantle", 278956: "Doomseer Breastplate", 278985: "Felbrand", 278989: "Worldbreaker Belt",
                  278990: "Left Tusk of Umbrinoth", 280573: "Right Tusk of Umbrinoth"},
}


def table(name):
    path = sorted(glob.glob(os.path.join(base, ".config/.wago", name + ".[0-9]*.csv")))[-1]
    with open(path, encoding="utf-8") as file:
        return {int(row["ID"]): row for row in csv.DictReader(file)}


kinds, search = table("Item"), table("ItemSearchName")
quality = {}
with open(os.path.join(base, ".config/exports/ItemDB.lua"), encoding="utf-8") as file:
    for number, fields in re.findall(r"^\[(\d+)\]=\{(.*)\}", file.read(), re.M):
        found = re.search(r"\bq=(\d+)", fields)
        quality[int(number)] = int(found[1]) if found else 1

loot = {}
for name, groups in RAIDS.items():
    text = open(os.path.join(base, "dungeons & raids", name), encoding="utf-8").read()
    text = re.sub(r"--\[\[.*?\]\]", "", text, flags=re.S)
    boss = None
    for line in text.split("\n"):
        head = re.match(r"\t\t[a-z]+\((\w+), \{", line)
        if head:
            boss = groups.get(int(head[1])) if head[1].isdigit() else None
        item = re.match(r"\t+i\((\d+).*?--\s*(.+)", line)
        if item and boss:
            loot.setdefault(boss, {})[int(item[1])] = re.sub(r"\s*\([^)]*\)$", "", item[2].strip())
    missing = set(groups.values()) - set(loot)
    assert not missing, missing
for boss, items in EXTRA.items():
    for number, name in items.items():
        if number in loot[boss]:
            print("já veio no AllTheThings:", number, name, file=sys.stderr)
        listed = search.get(number)
        assert not listed or listed["Display_lang"] == name, (number, name, listed)
        loot[boss][number] = name

commit = subprocess.run(["git", "-C", att, "log", "-1", "--format=%h, %cs"], capture_output=True, text=True).stdout.strip()
print("""-- O que cada boss de raid dropa no WoW Forever.
-- Arquivo gerado por tools/gerar_loot.py com os dados do AllTheThings (%s).
-- AllTheThings: licença MIT, em AllTheThings-LICENSE.txt.
local _, ns = ...

-- boss -> { item, nome em inglês, classe, subclasse, lugar onde equipa, qualidade }, com os números do próprio jogo
ns.bossLoot = {""" % commit)
for boss, items in loot.items():
    print("    %s = {" % boss)
    for number, name in sorted(items.items()):
        kind = kinds[number]
        rarity = int(search[number]["OverallQualityID"]) if number in search else quality.get(number, 4)
        print('        { %d, "%s", %s, %s, %s, %d },' % (
            number, name.replace('"', '\\"'), kind["ClassID"], kind["SubclassID"], kind["InventoryType"], rarity))
    print("    },")
print("}")
print({boss: len(items) for boss, items in loot.items()}, sum(map(len, loot.values())), file=sys.stderr)
