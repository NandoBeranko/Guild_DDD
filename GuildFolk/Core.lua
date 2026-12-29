-- GuildFolk: dados. Junta o que o jogo informa com o que os addons dos colegas mandam.
local ADDON, ns = ...
local L = ns.L

ns.VERSION = "0.17.0"
ns.roster = {}      -- guid -> membro
ns.order = {}       -- lista de guids
ns.nameToGuid = {}

local trade = C_TradeSkillUI
local MAX_RECIPES = 1500

-- id da skill line -> ícone de reserva, nome em português e se fabrica coisas
ns.PROFESSIONS = {
    { id = 171, icon = "Trade_Alchemy", name = L["Alquimia"],        crafts = true },
    { id = 164, icon = "Trade_BlackSmithing", name = L["Ferraria"],        crafts = true },
    { id = 333, icon = "Trade_Engraving", name = L["Encantamento"],    crafts = true },
    { id = 202, icon = "Trade_Engineering", name = L["Engenharia"],      crafts = true },
    { id = 165, icon = "INV_Misc_ArmorKit_17", name = L["Couraria"],        crafts = true },
    { id = 197, icon = "Trade_Tailoring", name = L["Alfaiataria"],     crafts = true },
    { id = 755, icon = "INV_Misc_Gem_01", name = L["Joalheria"],       crafts = true },
    { id = 182, icon = "Trade_Herbalism", name = L["Herborismo"] },
    { id = 186, icon = "Trade_Mining", name = L["Mineração"],       crafts = true },
    { id = 393, icon = "INV_Misc_Pelt_Wolf_01", name = L["Esfolamento"] },
    { id = 185, icon = "INV_Misc_Food_15", name = L["Culinária"],       crafts = true, secondary = true },
    { id = 129, icon = "Spell_Holy_SealOfSacrifice", name = L["Primeiros Socorros"], crafts = true, secondary = true },
    { id = 356, icon = "Trade_Fishing", name = L["Pesca"],           secondary = true },
}
ns.profById = {}
for index, prof in ipairs(ns.PROFESSIONS) do
    prof.order = index
    ns.profById[prof.id] = prof
end

local NOTE_WORDS = {
    [171] = "alquimia alquimista alq alch alchemy alchemist",
    [164] = "ferraria ferreiro ferreira ferr bs blacksmith blacksmithing",
    [333] = "encantamento encantador encantadora ench enchant enchanting enchanter",
    [202] = "engenharia engenheiro engenheira engi engineering engineer",
    [165] = "couraria coureiro coureira couro lw leatherworking leatherworker",
    [197] = "alfaiataria alfaiate alfa tailoring tailor",
    [755] = "joalheria joalheiro jc jewelcrafting",
    [182] = "herborismo herborista herbalismo herb herbalism herbalist",
    [186] = "mineracao minerador mineradora mining miner",
    [393] = "esfolamento esfolador esfoladora esfola skinning skinner",
    [185] = "culinaria cozinheiro cozinheira cooking",
    [356] = "pesca pescador pescadora fishing",
}
local wordToProf = {}
for id, words in pairs(NOTE_WORDS) do
    for word in words:gmatch("%S+") do wordToProf[word] = id end
end

---------------------------------------------------------------- utilidades

-- O WoW Forever entrega alguns valores "secretos", que dão erro se forem comparados.
local function plain(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return value
end
ns.plain = plain

local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(fn, ...)
    if ok then return a, b, c, d end
end
ns.call = call

local ACCENTS = {
    ["\128-\133"] = "a", ["\135"] = "c", ["\136-\139"] = "e", ["\140-\143"] = "i",
    ["\145"] = "n", ["\146-\150"] = "o", ["\153-\156"] = "u",
    ["\160-\165"] = "a", ["\167"] = "c", ["\168-\171"] = "e", ["\172-\175"] = "i",
    ["\177"] = "n", ["\178-\182"] = "o", ["\185-\188"] = "u",
}
-- minúsculas e sem acento, para a busca aceitar "pocao" e "Poção"
function ns.fold(text)
    text = text or ""
    if text:find("\195", 1, true) then
        for range, letter in pairs(ACCENTS) do text = text:gsub("\195[" .. range .. "]", letter) end
    end
    return text:lower()
end

-- Primeiro link do texto, sem aspas nem pontuação grudada no fim.
function ns.findURL(text)
    local url = text:match("https?://[^%s\"'|<>]+") or text:match("discord%.gg/[%w%-]+") or text:match("www%.[^%s\"'|<>]+")
    return url and (url:gsub("[%.,;:!%)%]]+$", ""))
end

function ns.now()
    return (GetServerTime and GetServerTime()) or time()
end

-- No Forever o nome vem como "Nome Sobrenome-", "Nome-Sobrenome" ou "Nome Sobrenome".
function ns.nameKey(name)
    if type(name) ~= "string" then return nil end
    return (name:gsub("%-", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")):lower()
end

function ns.displayName(name)
    return (name:gsub("%-$", ""))
end

function ns.guidByName(name)
    local key = ns.nameKey(name)
    if not key then return nil end
    if ns.nameToGuid[key] then return ns.nameToGuid[key] end
    -- só o primeiro nome: aceita apenas se existir um único membro assim
    if key:find(" ", 1, true) then return nil end
    local found
    for full, guid in pairs(ns.nameToGuid) do
        if full:match("^%S+") == key then
            if found then return nil end
            found = guid
        end
    end
    return found
end

function ns.recipeHash(ids)
    local hash = 7
    for _, id in ipairs(ids) do hash = (hash * 31 + id) % 16777213 end
    return ("%x"):format(hash)
end

local listeners = {}
function ns.onChange(fn) listeners[#listeners + 1] = fn end
local changePending
function ns.changed()
    if changePending then return end
    changePending = true
    C_Timer.After(0.15, function()
        changePending = false
        for _, fn in ipairs(listeners) do fn() end
    end)
end

function ns.print(text)
    print("|cffffd100GuildFolk:|r " .. text)
end

---------------------------------------------------------------- banco de dados

function ns.guildDB()
    if not ns.db or not IsInGuild() then return nil end
    local guild, _, _, realm = GetGuildInfo("player")
    guild = plain(guild)
    if not guild then return nil end
    local key = guild .. "@" .. (plain(realm) or (GetNormalizedRealmName and plain(GetNormalizedRealmName())) or "")
    local data = ns.db.guilds[key]
    if not data then
        data = { members = {} }
        ns.db.guilds[key] = data
    end
    ns.guildName = guild
    return data
end

function ns.record(guid, create)
    local data = guid and ns.guildDB()
    if not data then return nil end
    local record = data.members[guid]
    if not record and create then
        record = { profs = {} }
        data.members[guid] = record
    end
    return record
end

local function pruneOld()
    local limit = ns.now() - 90 * 86400
    for _, data in pairs(ns.db.guilds) do
        for guid, record in pairs(data.members) do
            if (record.t or 0) < limit then data.members[guid] = nil end
        end
    end
end

---------------------------------------------------------------- lista da guild

local function parseNote(note)
    local found
    note = ns.fold(note)
    for word, tail in note:gmatch("(%a+)([^%a]*)") do
        local id = wordToProf[word]
        if id then
            found = found or {}
            local skill = tonumber(tail:match("^%D?%D?(%d%d?%d?)"))
            found[id] = (skill and skill <= 450) and skill or 0
        end
    end
    return found
end
ns.parseNote = parseNote

local function lastSeen(index)
    local y, m, d, h = call(GetGuildRosterLastOnline, index)
    y, m, d, h = plain(y), plain(m), plain(d), plain(h)
    if not y then return nil end
    return ((y * 365 + (m or 0) * 30 + (d or 0)) * 24) + (h or 0)
end

-- No Forever o servidor diz quem tem cada profissão, mas costuma mandar nível 1 para todo mundo.
-- Nível 0 aqui significa "não sei".
function ns.realSkill(value)
    value = tonumber(plain(value)) or 0
    return value > 1 and value or 0
end

-- Lista de profissões da guild que o próprio jogo mantém. Vale até para quem não tem addon.
local expanded = {}
function ns.readGuildTradeSkills(roster, names)
    if not GetNumGuildTradeSkill or not GetGuildTradeSkillInfo then return end
    local id
    for index = 1, (plain(call(GetNumGuildTradeSkill)) or 0) do
        local skillID, collapsed, _, header, _, _, _, player, fullName, _, _, _, skill = GetGuildTradeSkillInfo(index)
        skillID, header, player, fullName = plain(skillID), plain(header), plain(player), plain(fullName)
        if header then
            id = skillID
            if plain(collapsed) and id and not expanded[id] then
                expanded[id] = true
                call(ExpandGuildTradeSkillHeader, id) -- chega outro evento com a lista aberta
            end
        elseif id and ns.profById[id] and (fullName or player) then
            local guid = names[ns.nameKey(fullName) or ""] or names[ns.nameKey(player) or ""]
            if guid then
                local member = roster[guid]
                member.native = member.native or {}
                member.native[id] = math.max(member.native[id] or 0, ns.realSkill(skill))
            end
        end
    end
end

function ns.rebuildRoster()
    if not IsInGuild() then
        ns.roster, ns.order, ns.nameToGuid = {}, {}, {}
        ns.online = 0
        ns.changed()
        return
    end
    local roster, order, names, online = {}, {}, {}, 0
    local seesOfficerNote = plain(call(C_GuildInfo.CanViewOfficerNote))
    for index = 1, (GetNumGuildMembers() or 0) do
        local name, rank, rankIndex, level, className, zone, note, officerNote, isOnline, _, classFile, _, _, _, _, _, guid = GetGuildRosterInfo(index)
        name, guid = plain(name), plain(guid)
        if name and guid and not roster[guid] then
            isOnline = plain(isOnline) and true or false
            roster[guid] = {
                guid = guid, name = ns.displayName(name), target = ns.displayName(name),
                rank = plain(rank) or "", rankIndex = plain(rankIndex) or 99,
                level = plain(level) or 0, class = plain(classFile), className = plain(className),
                zone = plain(zone) or "", note = plain(note) or "",
                officerNote = seesOfficerNote and plain(officerNote) or "",
                online = isOnline, away = not isOnline and lastSeen(index) or 0,
            }
            roster[guid].noteProfs = parseNote(roster[guid].note)
            order[#order + 1] = guid
            names[ns.nameKey(name)] = guid
            if isOnline then online = online + 1 end
        end
    end
    -- O próprio jogo tem campos de profissão para a guild. Usa quando vierem preenchidos.
    local clubId = C_Club and plain(call(C_Club.GetGuildClubId))
    local ids = clubId and call(C_Club.GetClubMembers, clubId)
    if type(ids) == "table" then
        for _, memberId in ipairs(ids) do
            local info = call(C_Club.GetMemberInfo, clubId, memberId)
            local member = info and plain(info.guid) and roster[info.guid]
            if member then
                member.clubId, member.memberId = clubId, memberId
                member.role = plain(info.role)
                member.race = plain(info.race)
                for slot = 1, 2 do
                    local id = plain(info["profession" .. slot .. "ID"])
                    if id and id > 0 and ns.profById[id] then
                        member.native = member.native or {}
                        member.native[id] = ns.realSkill(info["profession" .. slot .. "Rank"])
                    end
                end
            end
        end
    end
    ns.readGuildTradeSkills(roster, names)
    ns.roster, ns.order, ns.nameToGuid, ns.online = roster, order, names, online
    ns.me = plain(UnitGUID("player"))
    ns.changed()
end

-- Ordem das listas de membros: online primeiro, depois o nível maior, o cargo mais alto e o nome.
function ns.memberOrder(a, b)
    if a.online ~= b.online then return a.online end
    if a.level ~= b.level then return a.level > b.level end
    if a.rankIndex ~= b.rankIndex then return a.rankIndex < b.rankIndex end
    local nameA, nameB = ns.fold(a.name), ns.fold(b.name)
    if nameA ~= nameB then return nameA < nameB end
    return a.guid < b.guid
end

-- Profissões de um membro, da fonte mais completa para a menos completa.
function ns.professionsOf(guid)
    local list, seen = {}, {}
    local member, record = ns.roster[guid], ns.record(guid)
    local function add(id, skill, max, recipes, source)
        if seen[id] or not ns.profById[id] then return end
        local entry = { id = id, skill = skill or 0, max = max or 0, recipes = recipes, source = source }
        seen[id] = entry
        list[#list + 1] = entry
    end
    if record then
        for id, data in pairs(record.profs) do
            add(id, data.s, data.m, data.r, data.src or "addon")
        end
    end
    if member then
        for id, skill in pairs(member.native or {}) do
            if seen[id] then seen[id].skill = math.max(seen[id].skill, skill)
            else add(id, skill, nil, nil, "jogo") end
        end
        for id, skill in pairs(member.noteProfs or {}) do
            if seen[id] then
                if seen[id].skill == 0 then seen[id].skill = skill end
            else
                add(id, skill, nil, nil, "nota")
            end
        end
    end
    table.sort(list, function(a, b) return ns.profById[a.id].order < ns.profById[b.id].order end)
    return list
end

---------------------------------------------------------------- receitas

local recipeCache = {}
local outputs = {} -- receita -> item criado
local requested = {}
function ns.recipeInfo(id)
    local cached = recipeCache[id]
    if cached then return cached end
    local info = trade and call(trade.GetRecipeInfo, id)
    local name = info and plain(info.name)
    local icon = info and plain(info.icon)
    if not name or name == "" then name = C_Spell and plain(call(C_Spell.GetSpellName, id)) end
    if (not icon or icon == 0) and outputs[id] and C_Item then icon = plain(call(C_Item.GetItemIconByID, outputs[id])) end
    if not icon or icon == 0 then icon = C_Spell and plain(call(C_Spell.GetSpellTexture, id)) end
    local result = { id = id, name = name, icon = icon }
    if name and name ~= "" then
        result.search = ns.fold(name)
        recipeCache[id] = result
    else
        result.name, result.search = (L["Receita %d"]):format(id), tostring(id)
        if not requested[id] and C_Spell and C_Spell.RequestLoadSpellData then
            requested[id] = true
            call(C_Spell.RequestLoadSpellData, id)
        end
    end
    return result
end

-- O link da receita para o chat. O hyperlink de GetRecipeInfo vem com o nome vazio quando a janela da
-- profissão está fechada, então só vale um link que tenha nome.
function ns.recipeLink(id)
    local function named(link)
        link = plain(link)
        return type(link) == "string" and link:find("|h%[[^%]]*[^%s%]][^%]]*%]|h") and link or nil
    end
    local link = trade and named(call(trade.GetRecipeLink, id))
    if link then return link end
    if outputs[id] and C_Item and C_Item.GetItemInfo then
        local _, itemLink = call(C_Item.GetItemInfo, outputs[id])
        if named(itemLink) then return itemLink end
    end
    return C_Spell and named(call(C_Spell.GetSpellLink, id)) or "[" .. ns.recipeInfo(id).name .. "]"
end

-- Os títulos que separam as receitas na janela do jogo ("Runed Enchanting Rods", "Wizard Oils"...).
-- A lista vem com o addon, porque o jogo só responde pela profissão que está com a janela aberta,
-- e ninguém consegue abrir a de um colega. O que o jogo mostrar nas suas janelas vale mais e fica guardado.
local titleOfRecipe = {}
for category, ids in pairs(ns.titleRecipes) do
    for id in ids:gmatch("%d+") do titleOfRecipe[tonumber(id)] = category end
end
local seasonal = {}
for id in ns.seasonRecipes:gmatch("%d+") do seasonal[tonumber(id)] = true end

local function savedTitles()
    local saved = ns.db.titles
    if not saved or saved.locale ~= GetLocale() then
        saved = { locale = GetLocale(), names = {}, order = {}, of = {} }
        ns.db.titles = saved
    end
    return saved
end

local function filled(text)
    text = plain(text)
    return type(text) == "string" and text:find("%S") and text or nil
end

local function learnTitle(id, info)
    local category = info and plain(info.categoryID)
    if not category or category == 0 then return end
    local saved = savedTitles()
    if not saved.names[category] then
        local data = call(trade.GetCategoryInfo, category)
        local name = data and filled(data.name)
        if not name then return end
        saved.names[category], saved.order[category] = name, plain(data.uiOrder) or 0
    end
    saved.of[id] = category
end

-- Para receita que não está na lista: separa pelo tipo do item criado, com os nomes que o próprio jogo usa.
local function titleByItem(id)
    local item = outputs[id]
    if item and C_Item and C_Item.GetItemInfoInstant then
        local ok, _, _, _, slot, _, class, subclass = pcall(C_Item.GetItemInfoInstant, item)
        if ok then
            slot = filled(slot)
            -- barras, poções e outros itens que não se veste vêm como INVTYPE_NON_EQUIP_IGNORE, que não tem nome
            local name = slot and not slot:find("NON_EQUIP", 1, true) and filled(_G[slot])
                or class and filled(call(C_Item.GetItemSubClassInfo, class, subclass))
            if name then return name end
        end
    end
    -- "Enchant Chest - Stats" fica em "Enchant Chest"
    return filled(ns.recipeInfo(id).name:match("^(.-)%s+%-%s"))
end

-- Devolve o título, a posição dele na janela e se é um título do jogo.
function ns.titleOf(id)
    local saved = savedTitles()
    local category = saved.of[id] or titleOfRecipe[id]
    if category then
        local fixed = ns.gameTitles[category]
        local name = filled(saved.names[category]) or fixed and fixed[ns.portuguese and 2 or 1]
        if name then return name, saved.order[category] or fixed[3], true end
    end
    local title = titleByItem(id)
    if title then return title, 1e6, false end
    return L["Outras receitas"], 1e7, false
end

-- Agrupa receitas já ordenadas: { { title, order, recipes }, ... } na ordem do jogo.
function ns.groupByTitle(recipes)
    local groups, byTitle = {}, {}
    for _, info in ipairs(recipes) do
        local title, order = ns.titleOf(info.id)
        local group = byTitle[title]
        if not group then
            group = { title = title, order = order, recipes = {} }
            byTitle[title] = group
            groups[#groups + 1] = group
        end
        group.order = math.min(group.order, order)
        group.recipes[#group.recipes + 1] = info
    end
    table.sort(groups, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.title < b.title
    end)
    return groups
end

function ns.reagentsOf(id)
    local schematic = trade and call(trade.GetRecipeSchematic, id, false)
    local list = {}
    for _, slot in ipairs(schematic and schematic.reagentSlotSchematics or {}) do
        local reagent = slot.reagents and slot.reagents[1]
        if reagent and reagent.itemID and slot.required ~= false then
            local itemID = reagent.itemID
            local name = C_Item and call(C_Item.GetItemNameByID, itemID)
            if not name and C_Item then call(C_Item.RequestLoadItemDataByID, itemID) end
            list[#list + 1] = {
                itemID = itemID, count = slot.quantityRequired or 1,
                name = name or ("Item " .. itemID),
                icon = C_Item and call(C_Item.GetItemIconByID, itemID),
            }
        end
    end
    return list, schematic and schematic.outputItemID
end

-- Todas as receitas que existem na profissão: a lista que vem com o addon mais as que o jogo mostrar.
local catalogs = {}
function ns.catalogOf(profId)
    local catalog = catalogs[profId]
    if catalog then return catalog end
    catalog = { list = {}, has = {} }
    catalogs[profId] = catalog
    local function add(id)
        if catalog.has[id] or (C_Spell and C_Spell.DoesSpellExist and call(C_Spell.DoesSpellExist, id) == false) then return end
        catalog.has[id] = true
        catalog.list[#catalog.list + 1] = id
    end
    for id, output in (ns.catalogText[profId] or ""):gmatch("(%d+):?(%d*)") do
        id = tonumber(id)
        outputs[id] = tonumber(output)
        if not seasonal[id] then add(id) end
    end
    for id in pairs(ns.db.extraRecipes[profId] or {}) do add(id) end
    return catalog
end

function ns.addToCatalog(profId, id)
    local catalog = ns.catalogOf(profId)
    if catalog.has[id] then return end
    catalog.has[id] = true
    catalog.list[#catalog.list + 1] = id
    ns.db.extraRecipes[profId] = ns.db.extraRecipes[profId] or {}
    ns.db.extraRecipes[profId][id] = true
end

-- Separa o que a pessoa sabe do que falta.
function ns.splitRecipes(profId, learned)
    local known, missing, has, names = {}, {}, {}, {}
    for _, id in ipairs(learned) do
        local info = ns.recipeInfo(id)
        has[id], names[info.search] = true, true
        known[#known + 1] = info
    end
    for _, id in ipairs(ns.catalogOf(profId).list) do
        if not has[id] then
            local info = ns.recipeInfo(id)
            -- a mesma receita pode existir com dois números; se a pessoa sabe uma, a outra não falta
            if not names[info.search] then
                names[info.search] = true
                missing[#missing + 1] = info
            end
        end
    end
    local function byName(a, b)
        if a.search ~= b.search then return a.search < b.search end
        return a.id < b.id
    end
    table.sort(known, byName)
    table.sort(missing, byName)
    return known, missing
end

-- id da receita -> { prof, makers = { guids } }
function ns.recipeIndex()
    local index = {}
    for _, guid in ipairs(ns.order) do
        local record = ns.record(guid)
        for profId, data in pairs(record and record.profs or {}) do
            for _, id in ipairs(data.r or {}) do
                local entry = index[id]
                if not entry then
                    entry = { id = id, prof = profId, makers = {}, online = 0 }
                    index[id] = entry
                end
                entry.makers[#entry.makers + 1] = guid
                if ns.roster[guid].online then entry.online = entry.online + 1 end
            end
        end
    end
    return index
end

---------------------------------------------------------------- leitura das profissões

local function readOwnSkills()
    if not GetProfessions or not GetProfessionInfo or not ns.char then return end
    local known, any = {}, false
    -- GetProfessions devolve nil no meio da lista, então não dá para usar ipairs
    local slots = { n = select("#", GetProfessions()), GetProfessions() }
    for slot = 1, slots.n do
        if slots[slot] then
            local _, _, skill, max, _, _, id = GetProfessionInfo(slots[slot])
            skill, max, id = plain(skill), plain(max), plain(id)
            if id and skill and ns.profById[id] then
                local old = ns.char.profs[id]
                known[id] = { s = skill, m = max or 0, r = old and old.r, h = old and old.h }
                any = true
            end
        end
    end
    if any then ns.char.profs = known end
end

local function sameSet(a, b)
    if not a or #a ~= #b then return false end
    for i = 1, #a do if a[i] ~= b[i] then return false end end
    return true
end

-- Junta às receitas já lidas as que o jogo diz que você sabe. Funciona com a janela fechada,
-- ao contrário de C_TradeSkillUI.GetAllRecipeIDs, que só responde com ela aberta.
local function withKnownSpells(profId, recipes)
    local has, list = {}, {}
    for _, id in ipairs(recipes or {}) do
        has[id] = true
        list[#list + 1] = id
    end
    if C_SpellBook and C_SpellBook.IsSpellKnown then
        for _, id in ipairs(ns.catalogOf(profId).list) do
            if #list >= MAX_RECIPES then break end
            if not has[id] and plain(call(C_SpellBook.IsSpellKnown, id)) then
                has[id] = true
                list[#list + 1] = id
            end
        end
    end
    table.sort(list)
    return list
end

-- Atualiza as suas receitas sem abrir janela nenhuma. Devolve true se mudou alguma coisa.
local function readKnownRecipes()
    readOwnSkills()
    local changed = false
    for id, mine in pairs(ns.char.profs) do
        local recipes = withKnownSpells(id, mine.r)
        if #recipes > 0 and not sameSet(mine.r, recipes) then
            mine.r, mine.h = recipes, ns.recipeHash(recipes)
            changed = true
        end
    end
    return changed
end

-- Lê a janela de profissão aberta: a sua, a de um link ou a de um colega da guild.
local function scanOpenWindow()
    if not trade or not trade.GetAllRecipeIDs or not trade.GetBaseProfessionInfo then return end
    if trade.IsTradeSkillReady and not call(trade.IsTradeSkillReady) then return end
    if call(trade.IsNPCCrafting) or call(trade.IsTradeSkillGuild) then return end

    local guid
    local linked, linkedName = call(trade.IsTradeSkillLinked)
    if linked then
        guid = ns.guidByName(plain(linkedName))
        if not guid then return end
    elseif call(trade.IsTradeSkillGuildMember) then
        return
    end

    local info = call(trade.GetBaseProfessionInfo)
    local id = info and plain(info.professionID)
    if not id or not ns.profById[id] then return end

    local learned, isMine = {}, not guid or guid == ns.me
    for _, recipeID in ipairs(call(trade.GetAllRecipeIDs) or {}) do
        local recipe = call(trade.GetRecipeInfo, recipeID)
        learnTitle(recipeID, recipe)
        if isMine and recipe and not recipe.isDummyRecipe then ns.addToCatalog(id, recipeID) end
        if recipe and plain(recipe.learned) and not recipe.isDummyRecipe and #learned < MAX_RECIPES then
            learned[#learned + 1] = recipeID
        end
    end
    if #learned == 0 then return end
    table.sort(learned)

    local skill, max = plain(info.skillLevel) or 0, plain(info.maxSkillLevel) or 0
    if guid and guid ~= ns.me then
        local record = ns.record(guid, true)
        if not record then return end
        local old = record.profs[id]
        record.t = ns.now()
        record.profs[id] = {
            s = skill > 0 and skill or (old and old.s) or 0, m = max > 0 and max or (old and old.m) or 0,
            r = learned, h = ns.recipeHash(learned), src = old and old.src or "link",
        }
        ns.changed()
        return
    end

    readOwnSkills()
    learned = withKnownSpells(id, learned)
    local mine = ns.char.profs[id] or {}
    if sameSet(mine.r, learned) then return end
    mine.s = mine.s or skill
    mine.m = mine.m or max
    mine.r, mine.h = learned, ns.recipeHash(learned)
    ns.char.profs[id] = mine
    return true
end

function ns.publishMine()
    readKnownRecipes()
    local record = ns.me and ns.record(ns.me, true)
    if record then
        record.t, record.profs, record.addon = ns.now(), {}, ns.VERSION
        for id, data in pairs(ns.char.profs) do
            record.profs[id] = { s = data.s, m = data.m, r = data.r, h = data.h, src = "addon" }
        end
    end
    ns.changed()
end

function ns.gameSharesRecipes()
    return trade and plain(call(trade.IsGuildTradeSkillsEnabled)) and true or false
end

---------------------------------------------------------------- eventos

local timers = {}
function ns.debounce(key, delay, fn)
    if timers[key] then return end
    timers[key] = true
    C_Timer.After(delay, function() timers[key] = nil; fn() end)
end

function ns.refreshFromServer()
    if not IsInGuild() then return end
    if C_GuildInfo and C_GuildInfo.GuildRoster then call(C_GuildInfo.GuildRoster) end
    call(QueryGuildRecipes)
end

local frame = CreateFrame("Frame")
local handlers = {}

-- O addon se chamava Guild_DDD, e o jogo guarda os dados pelo nome da pasta. A pasta Guild_DDD que vai no zip só
-- carrega os dados antigos. Na primeira vez eles passam para cá; quando os novos já vieram do disco, a cópia antiga sai.
local function adopt(saved, oldName)
    if type(saved) == "table" then
        _G[oldName] = nil
        return saved
    end
    return type(_G[oldName]) == "table" and _G[oldName] or {}
end

function handlers.ADDON_LOADED(name)
    if name ~= ADDON then return end
    GuildFolkDB = adopt(GuildFolkDB, "Guild_DDDDB")
    GuildFolkChar = adopt(GuildFolkChar, "Guild_DDDChar")
    ns.db, ns.char = GuildFolkDB, GuildFolkChar
    ns.db.guilds = ns.db.guilds or {}
    ns.db.options = ns.db.options or { shortcut = true, onlineOnly = false }
    ns.db.extraRecipes = ns.db.extraRecipes or {}
    ns.db.prices = ns.db.prices or {}
    ns.char.profs = ns.char.profs or {}
    pruneOld()
    ns.setupMinimapButton() -- já aqui, para as barras de botões acharem o nosso quando montarem a delas
end

function handlers.PLAYER_LOGIN()
    ns.me = plain(UnitGUID("player"))
    ns.setupShortcut()
    ns.refreshFromServer()
    C_Timer.After(4, function()
        ns.rebuildRoster()
        ns.publishMine()
    end)
    C_Timer.After(8 + math.random() * 7, ns.startSync)
end

function handlers.GUILD_ROSTER_UPDATE()
    ns.debounce("roster", 1, ns.rebuildRoster)
end
handlers.PLAYER_GUILD_UPDATE = handlers.GUILD_ROSTER_UPDATE
handlers.GUILD_TRADESKILL_UPDATE = handlers.GUILD_ROSTER_UPDATE

local function scanSoon()
    ns.debounce("scan", 0.6, function()
        if ns.char and scanOpenWindow() then
            ns.publishMine()
            ns.announceSoon()
        end
    end)
end
handlers.TRADE_SKILL_SHOW = scanSoon
handlers.TRADE_SKILL_LIST_UPDATE = scanSoon
handlers.TRADE_SKILL_DATA_SOURCE_CHANGED = scanSoon

-- SPELLS_CHANGED dispara muito, então só avisa os colegas quando aparece receita nova.
local function readKnownSoon()
    ns.debounce("known", 3, function()
        if ns.me and readKnownRecipes() then
            ns.publishMine()
            ns.announceSoon()
        end
    end)
end
handlers.SPELLS_CHANGED = readKnownSoon

function handlers.NEW_RECIPE_LEARNED()
    scanSoon()
    readKnownSoon()
end

function handlers.SKILL_LINES_CHANGED()
    ns.debounce("skills", 5, function()
        ns.publishMine()
        ns.announceSoon()
    end)
end

function handlers.SPELL_DATA_LOAD_RESULT(spellID)
    if requested[plain(spellID) or 0] then ns.debounce("names", 0.5, ns.changed) end
end
function handlers.ITEM_DATA_LOAD_RESULT()
    if (ns.window and ns.window:IsShown()) or (ns.shop and ns.shop:IsShown()) then ns.debounce("items", 0.5, ns.changed) end
end
function handlers.TOOLTIP_DATA_UPDATE(instance)
    if ns.dropsUpdated(plain(instance)) then ns.debounce("items", 0.5, ns.changed) end
end
function handlers.CHAT_MSG_SYSTEM(text, ...)
    ns.onSystemMessage(text, ...)
    text = plain(text)
    if type(text) == "string" then ns.rankMessage(text) end
end
function handlers.GUILD_MOTD() ns.debounce("motd", 0.3, ns.changed) end
function handlers.CHAT_MSG_GUILD(...) ns.onGuildChat(...) end
function handlers.CLUB_MESSAGE_HISTORY_RECEIVED(clubId, streamId) ns.onChatHistory(clubId, streamId) end
function handlers.CHAT_MSG_ADDON(...) ns.onMessage(...) end
function handlers.UI_SCALE_CHANGED() ns.fitLines() end
handlers.DISPLAY_SIZE_CHANGED = handlers.UI_SCALE_CHANGED

function handlers.PLAYER_REGEN_DISABLED()
    ns.closeSecureMenu()
    ns.hideInviteClick()
end
function handlers.PLAYER_REGEN_ENABLED() if ns.shortcutPending then ns.setupShortcut() end end
function handlers.UPDATE_BINDINGS() ns.debounce("bindings", 0.5, ns.setupShortcut) end

frame:SetScript("OnEvent", function(_, event, ...) handlers[event](...) end)
for event in pairs(handlers) do pcall(frame.RegisterEvent, frame, event) end
