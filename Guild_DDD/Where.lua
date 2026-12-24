-- Guild_DDD: onde conseguir cada receita. Lê a base de Sources.lua, escolhe o que serve para a facção da
-- pessoa, marca o lugar no mapa e anota o preço quando alguém abre o vendedor ou o treinador.
local _, ns = ...
local L = ns.L
local plain, call = ns.plain, ns.call

local MAX_PRICE = 1e8
local NEARBY = 3 -- quantos NPCs aparecem em cada origem

-- letra da origem em Sources.lua -> tipo que aparece na tela
local KIND_OF = { v = "vendor", t = "trainer", T = "trainer", q = "quest", d = "drop", i = "drop", o = "drop", w = "drop", x = "other" }
ns.SOURCE_KINDS = {
    vendor = { name = L["Vendedor"], color = { 0.37, 0.82, 0.54 } },
    trainer = { name = L["Treinador"], color = { 0.43, 0.72, 1 } },
    quest = { name = L["Missão"], color = { 1, 0.82, 0 } },
    drop = { name = L["Drop"], color = { 0.82, 0.55, 1 } },
    other = { name = L["Outra"], color = { 0.75, 0.75, 0.75 } },
    unknown = { name = L["Sem origem"], color = { 0.5, 0.5, 0.5 } },
}

local function mySide()
    return plain(call(UnitFactionGroup, "player")) == "Horde" and "H" or "A"
end

---------------------------------------------------------------- leitura da base

local parsed = {}
-- { skill, item, sources = { { letter, id, side, limited, map }, ... } }
local function dataOf(id)
    if parsed[id] ~= nil then return parsed[id] or nil end
    local skill, item, text = (ns.recipeSources[id] or ""):match("^(%d*):(%d*):(.*)$")
    if not skill then
        parsed[id] = false
        return nil
    end
    local data = { skill = tonumber(skill), item = tonumber(item), sources = {} }
    for piece in text:gmatch("%S+") do
        local letter, number, side, limited, map = piece:match("^(%a)(%d*)([HA]?)(l?)@?(%d*)$")
        if letter and KIND_OF[letter] then
            data.sources[#data.sources + 1] = {
                letter = letter, id = tonumber(number), side = side ~= "" and side or nil,
                limited = limited == "l", map = tonumber(map),
            }
        end
    end
    parsed[id] = data
    return data
end

-- As origens que servem para a minha facção. Se só a outra tiver, devolve as dela e true.
local function usable(data)
    local mine, others, side = {}, {}, mySide()
    for _, source in ipairs(data.sources) do
        local list = (not source.side or source.side == side) and mine or others
        list[#list + 1] = source
    end
    if #mine > 0 or #others == 0 then return mine, false end
    return others, true
end

-- O tipo principal, para a etiqueta, e todos os tipos, para o filtro.
function ns.sourceKinds(id)
    local data = dataOf(id)
    local kinds, main = {}, nil
    for _, source in ipairs(data and usable(data) or {}) do
        local kind = KIND_OF[source.letter]
        kinds[kind] = true
        main = main or kind
    end
    return main or "unknown", kinds
end

function ns.sourceSkill(id)
    local data = dataOf(id)
    return data and data.skill
end

---------------------------------------------------------------- lugares

local function zoneName(map)
    local info = map and C_Map and call(C_Map.GetMapInfo, map)
    return info and plain(info.name) or nil
end

local function worldPosition(map, x, y)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local continent, position = call(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x / 100, y / 100))
    if not continent or not position then return nil end
    return plain(continent), plain(position.x), plain(position.y)
end

-- Uma função que mede a distância de mim até um lugar. Fora do meu continente, é infinita.
local function ruler()
    local map = C_Map and plain(call(C_Map.GetBestMapForUnit, "player"))
    local here = map and call(C_Map.GetPlayerMapPosition, map, "player")
    local x, y = here and plain(here.x), here and plain(here.y)
    local continent, myX, myY
    if x and y then continent, myX, myY = worldPosition(map, x * 100, y * 100) end
    return function(place)
        if not continent or not place.map then return math.huge end
        local other, otherX, otherY = worldPosition(place.map, place.x, place.y)
        if other ~= continent or not otherX or not myX then return math.huge end
        return math.sqrt((otherX - myX) ^ 2 + (otherY - myY) ^ 2)
    end
end

-- Um NPC da base, no lugar mais perto de mim, para quem aparece em mais de um.
local function placeOf(npc, distance, fallbackMap)
    local data = ns.sourceNpcs[npc]
    local best
    for index = 3, #(data or {}) do
        local spot = data[index]
        local place = { map = spot[1], x = spot[2], y = spot[3] }
        place.distance = distance(place)
        if not best or place.distance < best.distance then best = place end
    end
    best = best or { distance = math.huge }
    best.name = data and data[1] or (L["NPC %d"]):format(npc)
    best.zone = zoneName(best.map or fallbackMap)
    return best
end

-- Os mais perto primeiro. Devolve só os primeiros e quantos ficaram de fora.
local function nearest(npcs, distance, maps)
    local side, places, seen = mySide(), {}, {}
    local function collect(everyone)
        for _, npc in ipairs(npcs) do
            local data = ns.sourceNpcs[npc]
            local other = data and data[2] ~= "" and data[2] ~= side
            if not seen[npc] and (everyone or not other) then
                seen[npc] = true
                places[#places + 1] = placeOf(npc, distance, maps and maps[npc])
            end
        end
    end
    collect(false)
    if #places == 0 then collect(true) end
    table.sort(places, function(a, b)
        if a.distance ~= b.distance then return a.distance < b.distance end
        return a.name < b.name
    end)
    if places[2] and places[1].distance < math.huge then places[1].closest = true end
    local extra = math.max(0, #places - NEARBY)
    for index = #places, NEARBY + 1, -1 do places[index] = nil end
    return places, extra
end

---------------------------------------------------------------- texto de cada origem

local function itemName(item)
    if not item or not C_Item then return nil end
    local name = plain(call(C_Item.GetItemNameByID, item))
    if not name then call(C_Item.RequestLoadItemDataByID, item) end
    return name
end

local function questName(quest)
    local title = C_QuestLog and plain(call(C_QuestLog.GetTitleForQuestID, quest))
    if title and title ~= "" then return title end
    if C_QuestLog then call(C_QuestLog.RequestLoadQuestByID, quest) end
    local data = ns.sourceQuests[quest]
    return data and data[1] or (L["missão %d"]):format(quest)
end

-- Uma receita que gruda na pessoa não aparece na casa de leilões.
local function sellable(item)
    if not item or not C_Item or not C_Item.GetItemInfo then return item ~= nil end
    local info = { pcall(C_Item.GetItemInfo, item) }
    return not (info[1] and plain(info[15]) == 1)
end

-- { skill, item, price, otherSide, blocks = { { kind, text, note, places, extra } } } ou nil se não há nada na base.
function ns.whereToGet(id)
    local data = dataOf(id)
    if not data then return nil end
    local list, otherSide = usable(data)
    if #list == 0 then return nil end
    local result = { skill = data.skill, item = sellable(data.item) and data.item or nil, itemName = itemName(data.item), otherSide = otherSide, blocks = {} }
    local distance = ruler()
    local plans = result.itemName or L["A receita"]
    local price = ns.db.prices[id]
    price = price and (L["Custa %s."]):format(ns.money(price))

    local vendors, trainers, mobs, bosses, maps = {}, {}, {}, {}, {}
    local limited, teaches, anywhere, dropped, zones, seen = false, false, false, false, {}, {}
    local function zone(map)
        local name = zoneName(map)
        if name and not seen[name] then
            seen[name] = true
            zones[#zones + 1] = name
        end
    end
    local later = {}
    for _, source in ipairs(list) do
        local letter = source.letter
        if letter == "v" then
            vendors[#vendors + 1] = source.id
            limited = limited or source.limited
        elseif letter == "T" then
            teaches = true
            trainers[#trainers + 1] = source.id
        elseif letter == "t" then
            teaches = true
            for _, npc in ipairs(ns.sourceTrainers[source.id] or {}) do trainers[#trainers + 1] = npc end
        elseif letter == "q" then
            local quest = ns.sourceQuests[source.id]
            local places = quest and quest[2] and nearest({ quest[2] }, distance) or {}
            local spot = quest and quest[3]
            if spot and places[1] then -- o lugar que está na missão é o certo
                places[1].map, places[1].x, places[1].y, places[1].zone = spot[1], spot[2], spot[3], zoneName(spot[1])
            end
            later[#later + 1] = {
                kind = "quest", text = (L["Recompensa de \"%s\""]):format(questName(source.id)),
                places = places, extra = 0,
            }
        elseif letter == "w" then anywhere = true
        elseif (letter == "d" or letter == "i") and source.id then
            local group = letter == "d" and mobs or bosses
            group[#group + 1] = source.id
            maps[source.id] = source.map
        elseif letter == "d" or letter == "i" then
            dropped = true
            zone(source.map)
        elseif letter == "o" then
            local where = zoneName(source.map)
            later[#later + 1] = {
                kind = "drop", text = ns.sourceObjects[source.id] or L["Objeto no mapa"], places = {}, extra = 0,
                note = where and (L["Fica em %s."]):format(where),
            }
        elseif letter == "x" then
            later[#later + 1] = { kind = "other", text = L["Evento ou outra origem especial"], places = {}, extra = 0 }
        end
    end

    local blocks = result.blocks
    local function add(kind, text, npcs, note)
        local places, extra = nearest(npcs, distance, maps)
        blocks[#blocks + 1] = { kind = kind, text = text, note = note ~= "" and note or nil, places = places, extra = extra }
    end
    local function join(...)
        local parts = {}
        for index = 1, select("#", ...) do
            local part = select(index, ...)
            if part then parts[#parts + 1] = part end
        end
        return table.concat(parts, " ")
    end
    if #vendors > 0 then add("vendor", plans, vendors, join(price, limited and L["Estoque limitado, pode estar em falta."])) end
    if teaches then add("trainer", L["Aprende direto com o treinador"], trainers, join(price)) end
    for _, block in ipairs(later) do blocks[#blocks + 1] = block end
    if #mobs > 0 then add("drop", plans, mobs, L["Cai destes monstros:"]) end
    if #bosses > 0 then add("drop", plans, bosses, L["Cai em masmorra ou raid:"]) end
    if #mobs + #bosses == 0 and dropped then
        add("drop", plans, {}, #zones > 0 and (L["Cai de monstros em %s."]):format(table.concat(zones, ", ")) or L["Cai de monstros, mas ainda não se sabe quais."])
    end
    if anywhere then
        add("drop", plans, {}, #blocks == 0 and L["Cai de monstros variados pelo mundo, sem lugar certo. O melhor caminho é a casa de leilões."]
            or L["Também cai de monstros variados pelo mundo."])
    end
    return result
end

---------------------------------------------------------------- marcar no mapa

function ns.markOnMap(place)
    if not place.map then return end
    local where = ("%s, %s %.1f, %.1f"):format(place.name, place.zone or "?", place.x, place.y)
    if TomTom and TomTom.AddWaypoint and pcall(TomTom.AddWaypoint, TomTom, place.map, place.x / 100, place.y / 100, { title = place.name, from = "Guild_DDD" }) then
        ns.print((L["marcado no mapa: %s."]):format(where))
        return
    end
    local marked = false
    if C_Map and C_Map.SetUserWaypoint and UiMapPoint and plain(call(C_Map.CanSetUserWaypointOnMap, place.map)) then
        marked = pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(place.map, place.x / 100, place.y / 100))
        if marked and C_SuperTrack then call(C_SuperTrack.SetSuperTrackedUserWaypoint, true) end
    end
    ns.print((marked and L["marcado no mapa: %s."] or L["o jogo não deixa marcar neste mapa. O lugar é %s."]):format(where))
end

---------------------------------------------------------------- preços

-- Só receitas de vendedor ou de treinador têm preço.
local function priced(id)
    for _, source in ipairs((dataOf(id) or { sources = {} }).sources) do
        local kind = KIND_OF[source.letter]
        if kind == "vendor" or kind == "trainer" then return true end
    end
    return false
end

-- Reputação dá desconto, então cada um vê um valor. Fica o maior, que é o preço cheio e é igual para todos.
function ns.learnPrice(id, price)
    if type(price) ~= "number" or price < 1 or price > MAX_PRICE or price % 1 ~= 0 or not priced(id) then return false end
    if (ns.db.prices[id] or 0) >= price then return false end
    ns.db.prices[id] = price
    return true
end

local function learnAll(found)
    local fresh = {}
    for id, price in pairs(found) do
        if ns.learnPrice(id, price) then fresh[#fresh + 1] = id end
    end
    if #fresh == 0 then return end
    ns.sharePrices(fresh)
    ns.changed()
end

local byItem, byName
local function lookups()
    if byItem then return end
    byItem = {}
    for id in pairs(ns.recipeSources) do
        local data = dataOf(id)
        if data and data.item then byItem[data.item] = id end
    end
end

local function readMerchant()
    if not ns.db or not GetMerchantNumItems or not C_MerchantFrame then return end
    lookups()
    local found = {}
    for index = 1, plain(call(GetMerchantNumItems)) or 0 do
        local id = byItem[plain(call(GetMerchantItemID, index)) or 0]
        local info = id and call(C_MerchantFrame.GetItemInfo, index)
        -- alguns pedem outra moeda além do ouro: aí o preço em ouro não diz tudo
        if info and not plain(info.hasExtendedCost) then found[id] = plain(info.price) end
    end
    learnAll(found)
end

-- O treinador só informa o nome da receita. Nome repetido em duas receitas não serve.
local function trainerNames()
    if byName then return byName end
    local complete = true
    local names = {}
    for id in pairs(ns.recipeSources) do
        for _, source in ipairs(dataOf(id).sources) do
            if KIND_OF[source.letter] == "trainer" then
                local name = C_Spell and plain(call(C_Spell.GetSpellName, id))
                if not name or name == "" then complete = false
                elseif names[name] == nil then names[name] = id
                elseif names[name] ~= id then names[name] = false end
            end
        end
    end
    if complete then byName = names end
    return names
end

local function readTrainer()
    if not ns.db or not GetNumTrainerServices or not plain(call(IsTradeskillTrainer)) then return end
    local names, found = trainerNames(), {}
    for index = 1, plain(call(GetNumTrainerServices)) or 0 do
        local id = names[plain(call(GetTrainerServiceInfo, index)) or 0]
        if id then found[id] = plain(call(GetTrainerServiceCost, index)) end
    end
    learnAll(found)
end

local events = {
    MERCHANT_SHOW = function() ns.debounce("merchant", 0.5, readMerchant) end,
    TRAINER_SHOW = function() ns.debounce("trainer", 0.5, readTrainer) end,
}
events.MERCHANT_UPDATE, events.TRAINER_UPDATE = events.MERCHANT_SHOW, events.TRAINER_SHOW
function events.QUEST_DATA_LOAD_RESULT()
    if ns.window and ns.window:IsShown() then ns.debounce("quests", 0.5, ns.changed) end
end

local frame = CreateFrame("Frame")
frame:SetScript("OnEvent", function(_, event) events[event]() end)
for event in pairs(events) do pcall(frame.RegisterEvent, frame, event) end
