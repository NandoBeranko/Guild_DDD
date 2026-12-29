#!/usr/bin/env python3
"""Gera GuildFolk/Loot.lua (raids) e GuildFolk/Dungeons.lua (masmorras): o que cada boss dropa no WoW Forever,
a partir dos dados do AllTheThings. Precisa do lua5.1 para ler as masmorras.

Uso:
  git clone --depth 1 https://github.com/ATTWoWAddon/AllTheThings att
  python3 -I tools/gerar_loot.py att GuildFolk
"""
import csv
import glob
import os
import re
import subprocess
import sys

att, target = sys.argv[1:]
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

# chave, nome, nível (Warcraft Tavern em 2026-12-29, igual ao que os outros guias mostram), arte, arquivo e ala no AllTheThings.
# A arte é o número da imagem dentro do próprio jogo (github.com/wowdev/wow-listfile): o botão do Encounter Journal ou,
# nas masmorras novas, que não têm botão, a tela de carregamento.
DUNGEONS = [
    ("ragefire", "Ragefire Chasm", 13, 18, 608211, "ragefire chasm", ""),
    ("thanes", "The Hall of Thanes", 13, 20, 7963781, "hall of thanes", ""),
    ("lordaeron", "Ruins of Lordaeron", 15, 22, 7963782, "ruins of lordaeron", ""),
    ("wailing", "Wailing Caverns", 15, 24, 608229, "wailing caverns", ""),
    ("deadmines", "The Deadmines", 17, 26, 522352, "the deadmines", ""),
    ("shadowfang", "Shadowfang Keep", 20, 30, 522358, "shadowfang keep", ""),
    ("blackfathom", "Blackfathom Deeps", 24, 32, 608195, "blackfathom deeps", ""),
    ("stockade", "The Stockade", 24, 32, 608223, "the stockade", ""),
    ("excavation", "Excavation Site: Wetlands", 26, 33, 7963777, "excavation site - wetlands", ""),
    ("dalaran", "City of Dalaran", 28, 35, 7963775, "city of dalaran", ""),
    ("kraul", "Razorfen Kraul", 29, 38, 608213, "razorfen kraul", ""),
    ("gnomeregan", "Gnomeregan", 29, 38, 608202, "gnomeregan", ""),
    ("graveyard", "Scarlet Monastery: Graveyard", 30, 38, 608214, "scarlet monastery", "Graveyard"),
    ("library", "Scarlet Monastery: Library", 33, 41, 643262, "scarlet monastery", "Library"),
    ("drowned", "The Drowned City", 35, 42, 7963741, "the drowned city", ""),
    ("armory", "Scarlet Monastery: Armory", 36, 44, 643262, "scarlet monastery", "Armory"),
    ("downs", "Razorfen Downs", 37, 46, 608212, "razorfen downs", ""),
    ("cathedral", "Scarlet Monastery: Cathedral", 38, 46, 608214, "scarlet monastery", "Cathedral"),
    ("kroldok", "Krol'dok Stronghold", 40, 47, 7963780, "krol'dok stronghold", ""),
    ("uldaman", "Uldaman", 41, 51, 608225, "uldaman", ""),
    ("zulfarrak", "Zul'Farrak", 44, 54, 608230, "zul'farrak", ""),
    ("maraudon", "Maraudon", 46, 55, 608209, "maraudon", ""),
    ("alcaz", "Alcaz Prison", 48, 55, 7963734, "alcaz prison", ""),
    ("sunken", "Sunken Temple", 50, 60, 608217, "the temple of atal'hakkar", ""),
    ("depths", "Blackrock Depths", 52, 60, 608196, "blackrock depths", ""),
    ("direeast", "Dire Maul: East", 54, 60, 608200, "dire maul", "Warpwood Quarter"),
    ("lowerspire", "Lower Blackrock Spire", 55, 60, 608197, "blackrock spire", "Hordemar City (Lower)"),
    ("blackmaw", "Blackmaw Hold", 55, 60, 7963784, "blackmaw hold", ""),
    ("direwest", "Dire Maul: West", 56, 60, 608200, "dire maul", "Capital Gardens"),
    ("direnorth", "Dire Maul: North", 56, 60, 608200, "dire maul", "Gordok Commons"),
    ("shaper", "The Shaper's Terrace", 58, 60, 7963783, "the shaper's terrace", ""),
    ("stratlive", "Stratholme: Main Gate", 58, 60, 608216, "stratholme", "Main Gate"),
    ("stratdead", "Stratholme: Service Entrance", 58, 60, 608216, "stratholme", "Service Entrance"),
    ("scholomance", "Scholomance", 58, 60, 608215, "scholomance", ""),
    ("upperspire", "Upper Blackrock Spire", 59, 60, 608197, "blackrock spire", "Dragonspire Hall (Upper)"),
]
# títulos de grupos que não são boss
SKIP = {"VENDORS", "PROFESSIONS"}
# máquinas de cartão perfurado de Gnomeregan e a missão da Atiesh, que depende de uma raid que ainda não existe
SKIP_OWNERS = {"o142345", "o142475", "o142476", "o142696", "n16387"}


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
HEAD = """-- %s
-- Arquivo gerado por tools/gerar_loot.py com os dados do AllTheThings (%s).
-- AllTheThings: licença MIT, em AllTheThings-LICENSE.txt.
local _, ns = ...
"""


def quoted(text):
    return '"%s"' % text.replace('"', '\\"')


def row(number, name):
    kind = kinds[number]
    rarity = int(search[number]["OverallQualityID"]) if number in search else quality.get(number, 4)
    return "{ %d, %s, %s, %s, %s, %d }" % (number, quoted(name), kind["ClassID"], kind["SubclassID"], kind["InventoryType"], rarity)


with open(os.path.join(target, "Loot.lua"), "w", encoding="utf-8") as file:
    print(HEAD % ("O que cada boss de raid dropa no WoW Forever.", commit), file=file)
    print("-- boss -> { item, nome em inglês, classe, subclasse, lugar onde equipa, qualidade }, com os números do próprio jogo", file=file)
    print("ns.bossLoot = {", file=file)
    for boss, items in loot.items():
        print("    %s = {" % boss, file=file)
        for number, name in sorted(items.items()):
            print("        %s," % row(number, name), file=file)
        print("    },", file=file)
    print("}", file=file)
print("raids:", {boss: len(items) for boss, items in loot.items()}, sum(map(len, loot.values())), file=sys.stderr)

# ---------------------------------------------------------------- masmorras

folder = os.path.join(base, "dungeons & raids")
files = sorted({entry[5] for entry in DUNGEONS})
names = {}  # nomes que o AllTheThings deixa nos comentários: n(639) -- Edwin VanCleef <Defias Kingpin>
for name in files:
    with open(os.path.join(folder, name + ".lua"), encoding="utf-8") as file:
        for kind, number, text in re.findall(r"\b([neoi])\((\d+).*?--\s*(.+)", file.read()):
            names.setdefault(kind + number, text.strip())
reader = os.path.join(os.path.dirname(os.path.abspath(__file__)), "ler_masmorras.lua")
tree = subprocess.run(["lua5.1", reader] + [os.path.join(folder, name + ".lua") for name in files],
                      capture_output=True, text=True, check=True).stdout
groups, current = {}, None  # arquivo -> { dono, caminho, itens, npc }
for line in tree.splitlines():
    kind, *fields = line.split("\t")
    if kind == "file":
        current = groups.setdefault(fields[0].removesuffix(".lua"), [])
    elif kind == "boss":
        # o número do NPC serve para mostrar o modelo do boss; baús não têm
        npc = fields[2] or (fields[0][1:] if fields[0][0] == "n" else "")
        current.append((fields[0], fields[1].strip("/").split("/"), [], npc))
    else:
        next(group for group in reversed(current) if group[0] == fields[0])[2].append(int(fields[1]))


def wanted(number):
    """Fica o que se usa ou aprende: armadura, arma, bolsa, aljava, receita e, de raro para cima, montaria e afins.
    Saem itens de missão, chaves e lixo."""
    kind = kinds.get(number)
    if not kind:
        return False
    rarity = int(search[number]["OverallQualityID"]) if number in search else quality.get(number, 1)
    return kind["ClassID"] in ("2", "4", "9", "1", "11") or kind["ClassID"] == "15" and rarity >= 3


with open(os.path.join(target, "Dungeons.lua"), "w", encoding="utf-8") as file:
    print(HEAD % ("As masmorras do WoW Forever: nível, bosses e o que cada um dropa.", commit), file=file)
    print("""-- art: número da imagem no próprio jogo. rare: nem sempre aparece. shared: pode cair de vários bosses da masmorra.
-- npc: número do boss no jogo, para mostrar o modelo dele.
-- loot: { item, nome em inglês, classe, subclasse, lugar onde equipa, qualidade }, com os números do próprio jogo
ns.DUNGEONS = {""", file=file)
    total = 0
    for key, title, low, high, art, name, wing in DUNGEONS:
        bosses = []
        for owner, path, items, npc in groups[name]:
            if wing and wing not in path or SKIP & set(path) or owner in SKIP_OWNERS:
                continue
            items = sorted({number for number in items if wanted(number)})
            if not items:
                continue
            label = names.get(owner, "")
            rare = "RARES" in path or "(Rare)" in label
            label = re.sub(r"\s*(<.*|\(Rare\).*)$", "", label)
            bosses.append((owner == "c0", rare, owner, label, items, npc))
        assert bosses, key
        bosses.sort(key=lambda boss: boss[:2])  # bosses, raros e, no fim, o que cai de vários
        print("    { key = %s, name = %s, low = %d, high = %d, art = %d, bosses = {" % (quoted(key), quoted(title), low, high, art), file=file)
        for shared, rare, owner, label, items, npc in bosses:
            flag = "shared = true, " if shared else "rare = true, " if rare else ""
            if npc:
                flag += "npc = %s, " % npc
            print("        { key = %s, name = %s, %sloot = {" % (quoted(key + ":" + owner), quoted(label), flag), file=file)
            for number in items:
                english = search[number]["Display_lang"] if number in search else names["i%d" % number]
                print("            %s," % row(number, re.sub(r"\s*\([^)]*\)$", "", english)), file=file)
            print("        } },", file=file)
            total += len(items)
        print("    } },", file=file)
        print("%s: %d bosses" % (key, len(bosses)), file=sys.stderr)
    print("}", file=file)
    print("masmorras:", total, "itens", file=sys.stderr)
