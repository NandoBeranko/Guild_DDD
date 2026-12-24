#!/usr/bin/env python3
"""Gera Guild_DDD/Sources.lua: de onde vem cada receita, a partir dos dados do AllTheThings para o WoW Forever.

Uso:
  git clone --depth 1 https://github.com/ATTWoWAddon/AllTheThings att
  git clone --depth 1 https://github.com/9larsons/forever-tradeskilling fts
  python3 -I tools/gerar_origens.py att fts/tools/gen_sources.py Guild_DDD/Catalog.lua > Guild_DDD/Sources.lua

O AllTheThings (MIT) tem os dados; o leitor dos arquivos dele é o do forever-tradeskilling (MIT), importado daqui.
"""
import importlib.util
import os
import re
import subprocess
import sys

att, reader_path, catalog_path = sys.argv[1:4]
spec = importlib.util.spec_from_file_location("reader", reader_path)
reader = importlib.util.module_from_spec(spec)
spec.loader.exec_module(reader)

# ---- as receitas que o addon conhece
catalog = open(catalog_path, encoding="utf-8").read()
season = set(map(int, re.search(r'seasonRecipes = "([\d,]+)"', catalog)[1].split(",")))
wanted = set()
for ids in re.findall(r'\[\d+\] = "([\d:,]+)"', catalog.split("ns.catalogText")[1].split("\n}")[0]):
    wanted |= {int(pair.split(":")[0]) for pair in ids.split(",")}
wanted -= season

# ---- nomes, que no AllTheThings ficam nos comentários do código
# chefes que lá aparecem sem comentário
EXTRA = {2748: "Archaedas", 3670: "Lord Pythas", 3673: "Lord Serpentis", 3674: "Skum", 4854: "Grimlok"}
names = {"n": dict(EXTRA), "q": {}, "o": {}}
KINDS = {"n": "n", "qg": "n", "cr": "n", "q": "q", "sourceQuest": "q", "o": "o"}
line_re = re.compile(r'\b(n|q|o|qg|cr|sourceQuest)(?:\(|\s*=\s*)(\d+)[^\n"]*?--\s*([^\n]+)')
list_re = re.compile(r'^\s*(\d+),\s*--\s*([^\n]+)', re.M)
provider_re = re.compile(r'\{\s*"([no])",\s*(\d+)\s*\}[^\n]*?--\s*([^\n]+)')


def clean(text):
    text = re.sub(r"\s*<.*", "", text)            # <Blacksmithing Supplies>
    text = re.sub(r"\s*[\(\[].*", "", text)       # (1/4), [Horde]
    text = text.strip().strip('"')
    return text if text and len(text) < 60 and "TODO" not in text else None


for base in (".contrib/.db/standard", ".contrib/.db/shared/objects", ".contrib/.db/forever"):  # o último vale mais
    for folder, _, files in os.walk(os.path.join(att, base)):
        for file in sorted(files):
            if not file.endswith(".lua"):
                continue
            text = open(os.path.join(folder, file), encoding="utf-8", errors="replace").read()
            for kind, number, comment in line_re.findall(text):
                if clean(comment):
                    names[KINDS[kind]][int(number)] = clean(comment)
            for kind, number, comment in provider_re.findall(text):
                if clean(comment):
                    names[kind].setdefault(int(number), clean(comment))
            for block in re.findall(r"\b(?:crs|qgs)\s*=\s*\{(.*?)\}", text, re.S):
                for number, comment in list_re.findall(block):
                    if clean(comment):
                        names["n"].setdefault(int(number), clean(comment))

# ---- a árvore: origem das receitas, posição dos NPCs, quem dá cada missão e o que cada treinador ensina
extract = reader.Extract()
places, quests, faction, teaches, selected = {}, {}, {}, {}, {}


def points(node):
    """coords=14540824002380 é o mapa 1454, em 82.4, 23.8."""
    found = node.get("coords")
    out = []
    for value in found if isinstance(found, list) else [found]:
        if isinstance(value, int) and value > 10 ** 12:
            text = str(value)
            out.append((int(text[:-10]), int(text[-10:-5]) / 100, int(text[-5:]) / 100))
    return out


def walk(node, selector):
    if not isinstance(node, dict) or reader.gone(node):
        return
    kind, number = node.get("_k"), node.get("_id")
    selector = node.get("symselector", selector)
    if kind == "NPC" and isinstance(number, int) and number > 0:
        if points(node):
            places.setdefault(number, points(node))
        if node.get("r") in (1, 2):
            faction.setdefault(number, node["r"])
        for step in node.get("sym") or []:
            if isinstance(step, list) and step[:2] == ["select", "symselector"]:
                selected.setdefault(number, set()).update(x for x in step[2:] if isinstance(x, int))
    elif kind == "Quest" and isinstance(number, int):
        giver = reader.ints(node.get("qg")) or reader.ints(node.get("qgs")) or reader.ints(node.get("crs"))
        quests.setdefault(number, (giver[0] if giver else None, points(node)))
    elif kind == "Recipe" and selector:
        teaches.setdefault(number, set()).add(selector)
    for child in node.get("g") or []:
        walk(child, selector)


for category in reader.CATEGORIES + ["WorldEvents"]:
    path = os.path.join(att, "db/Camelot/Categories", category + ".lua")
    if os.path.exists(path):
        name, tree = reader.load_category(path)
        for top in tree if isinstance(tree, list) else [tree]:
            extract.walk(name, top, [])
            walk(top, None)
extract.finish()

trainers = {}
for npc, selectors in selected.items():
    for selector in selectors:
        trainers.setdefault(selector, set()).add(npc)

# ---- saída
SIDE, ORDER = {1: "H", 2: "A"}, "vtqdiowx"
used, recipes, stats = {"n": set(), "q": set(), "o": set()}, {}, {}
for spell in sorted(wanted):
    data = extract.recipes.get(spell)
    if not data:
        continue
    parts = []
    for source in data["w"]:
        kind, side = source["k"], SIDE.get(source.get("fa"), "")
        at = "@%d" % source["m"][0] if source.get("m") else ""
        if kind == "t" and not source.get("n"):
            entries = ["t%d" % s for s in sorted(teaches.get(spell, ())) if s in trainers] or ["t"]
        elif kind in "vtdi" and source.get("n"):
            used["n"] |= set(source["n"])
            entries = ["%s%d%s%s%s" % ("T" if kind == "t" else kind, npc, side, "l" if source.get("l") else "",
                                       at if kind in "di" else "") for npc in source["n"]]
        elif kind == "q":
            used["q"].add(source["q"])
            entries = ["q%d%s" % (source["q"], side)]
        elif kind == "o":
            used["o"].add(source["o"])
            entries = ["o%d%s" % (source["o"], at)]
        elif kind in "di":
            entries = [kind + at]
        else:
            entries = [kind]
        parts += [entry for entry in entries if entry not in parts]
    parts.sort(key=lambda entry: ORDER.index(entry[0].lower()))
    for kind in {entry[0].lower() for entry in parts} or {"sem origem"}:
        stats[kind] = stats.get(kind, 0) + 1
    recipes[spell] = "%s:%s:%s" % (data["skill"] or "", data["items"][0] if data["items"] else "", " ".join(parts))

groups = {int(entry[1:]) for text in recipes.values() for entry in text.split(":")[2].split() if re.fullmatch(r"t\d+", entry)}
for group in groups:
    used["n"] |= trainers[group]
used["n"] |= {quests[quest][0] for quest in used["q"] if quests.get(quest, (None,))[0]}


def quote(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"' if text else "false"


def spots(found, limit):
    return "".join(", { %d, %g, %g }" % spot for spot in found[:limit])


commit = subprocess.run(["git", "-C", att, "log", "-1", "--format=%h, %cs"], capture_output=True, text=True).stdout.strip()
out = sys.stdout
out.write("""-- De onde vem cada receita do WoW Forever: vendedor, treinador, missão ou monstro.
-- Arquivo gerado por tools/gerar_origens.py com os dados do AllTheThings (%s).
-- AllTheThings: licença MIT, em AllTheThings-LICENSE.txt. Nomes de NPC e de missão em inglês, como no jogo.
local _, ns = ...

-- receita -> "nível:item que ensina:origens". Cada origem começa pelo tipo:
--   v vendedor, T treinador (NPC), t treinador (grupo), q missão, d monstro, i masmorra, o objeto, w pelo mundo, x outra
--   depois vem o número, H ou A se for só da Horda ou da Aliança, l se o estoque for limitado, e @mapa.
ns.recipeSources = {
""" % commit)
for spell, text in recipes.items():
    out.write('    [%d] = "%s",\n' % (spell, text))
out.write("}\n\n-- NPC -> nome, facção (H, A ou nada), lugares { mapa, x, y }\nns.sourceNpcs = {\n")
for npc in sorted(used["n"]):
    out.write('    [%d] = { %s, "%s"%s },\n' % (npc, quote(names["n"].get(npc)), SIDE.get(faction.get(npc), ""), spots(places.get(npc, []), 2)))
out.write("}\n\n-- grupo de receitas -> treinadores que ensinam\nns.sourceTrainers = {\n")
for group in sorted(groups):
    out.write("    [%d] = { %s },\n" % (group, ", ".join(map(str, sorted(trainers[group])))))
out.write("}\n\n-- missão -> nome, quem dá, lugar\nns.sourceQuests = {\n")
for quest in sorted(used["q"]):
    giver, where = quests.get(quest, (None, []))
    out.write("    [%d] = { %s, %s%s },\n" % (quest, quote(names["q"].get(quest)), giver or "false", spots(where, 1)))
out.write("}\n\n-- objeto -> nome\nns.sourceObjects = {\n")
for thing in sorted(used["o"]):
    if names["o"].get(thing):
        out.write("    [%d] = %s,\n" % (thing, quote(names["o"][thing])))
out.write("}\n")

print("receitas", len(wanted), "na base", len(recipes), stats, file=sys.stderr)
print("npcs", len(used["n"]), "sem nome", [n for n in sorted(used["n"]) if n not in names["n"]],
      "sem lugar", len([n for n in used["n"] if n not in places]), file=sys.stderr)
print("missões", len(used["q"]), "sem nome", [q for q in used["q"] if q not in names["q"]], file=sys.stderr)
print("objetos", len(used["o"]), "sem nome", [o for o in used["o"] if o not in names["o"]], file=sys.stderr)
