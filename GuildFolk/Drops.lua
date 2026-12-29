-- GuildFolk: o loot de cada boss na aba Raid, com filtros por tipo de armadura e de arma.
-- Os filtros se somam (Placas e Duas mãos mostra os dois) e valem para todos os bosses. A base é Loot.lua.
local _, ns = ...
local L = ns.L
local ui = ns.ui
local call, plain = ns.call, ns.plain

local CLASS_WEAPON, CLASS_ARMOR = 2, 4
local TWO_HAND, OFF_HAND, SHIELD, HOLDABLE, RELIC = 17, 22, 14, 23, 28
local SLOTS = {
    [1] = "INVTYPE_HEAD", [2] = "INVTYPE_NECK", [3] = "INVTYPE_SHOULDER", [5] = "INVTYPE_CHEST", [6] = "INVTYPE_WAIST",
    [7] = "INVTYPE_LEGS", [8] = "INVTYPE_FEET", [9] = "INVTYPE_WRIST", [10] = "INVTYPE_HAND", [11] = "INVTYPE_FINGER",
    [12] = "INVTYPE_TRINKET", [13] = "INVTYPE_WEAPON", [14] = "INVTYPE_SHIELD", [15] = "INVTYPE_RANGED", [16] = "INVTYPE_CLOAK",
    [17] = "INVTYPE_2HWEAPON", [20] = "INVTYPE_CHEST", [21] = "INVTYPE_WEAPONMAINHAND", [22] = "INVTYPE_WEAPONOFFHAND",
    [23] = "INVTYPE_HOLDABLE", [25] = "INVTYPE_THROWN", [26] = "INVTYPE_RANGED", [28] = "INVTYPE_RELIC",
}
local ACCESSORY = { [2] = true, [11] = true, [12] = true, [16] = true }
local ONE_HAND = { [13] = true, [21] = true, [22] = true }
-- a cabeça da Onyxia é um item para cada facção
local ONLY = { [18422] = "Horde", [18423] = "Alliance" }

local function armor(subclass)
    return function(item) return item.class == CLASS_ARMOR and item.subclass == subclass and not ACCESSORY[item.slot] end
end
local function weapon(subclass)
    return function(item) return item.class == CLASS_WEAPON and item.subclass == subclass end
end

-- Todo item cai em pelo menos um filtro; alguns caem em dois, como cajado, que também é de duas mãos.
local FILTERS = {
    { row = 1, key = "cloth", name = L["Tecido"], width = 82, test = armor(1) },
    { row = 1, key = "leather", name = L["Couro"], width = 82, test = armor(2) },
    { row = 1, key = "mail", name = L["Malha"], width = 82, test = armor(3) },
    { row = 1, key = "plate", name = L["Placas"], width = 82, test = armor(4) },
    { row = 1, key = "accessory", name = L["Acessórios"], width = 104, test = function(item) return ACCESSORY[item.slot] end },
    { row = 1, key = "relic", name = L["Relíquia"], width = 80, test = function(item) return item.slot == RELIC end },
    { row = 2, key = "onehand", name = L["Uma mão"], width = 78,
        test = function(item) return item.class == CLASS_WEAPON and ONE_HAND[item.slot] end },
    { row = 2, key = "twohand", name = L["Duas mãos"], width = 86,
        test = function(item) return item.class == CLASS_WEAPON and item.slot == TWO_HAND end },
    { row = 2, key = "staff", name = L["Cajado"], width = 72, test = weapon(10) },
    { row = 2, key = "offhand", name = L["Mão esquerda"], width = 104,
        test = function(item) return item.slot == OFF_HAND or item.slot == SHIELD or item.slot == HOLDABLE end },
    { row = 2, key = "bow", name = L["Arco"], width = 52, test = weapon(2) },
    { row = 2, key = "gun", name = L["Arma de fogo"], width = 90, test = weapon(3) },
    { row = 2, key = "crossbow", name = L["Besta"], width = 76, test = weapon(18) },
    { row = 2, key = "wand", name = L["Varinha"], width = 66, test = weapon(19) },
    { row = 2, key = "thrown", name = L["Arremesso"], width = 80, test = weapon(16) },
}
FILTERS[#FILTERS + 1] = { row = 1, key = "other", name = L["Outros"], width = 72, test = function(item)
    for _, filter in ipairs(FILTERS) do
        if filter.key ~= "other" and filter.test(item) then return false end
    end
    return true
end }

-- armaduras primeiro, depois armas, acessórios e o resto; dentro de cada grupo, da cabeça aos pés
local function group(item)
    if ACCESSORY[item.slot] then return 40 end
    if item.class == CLASS_ARMOR and item.subclass >= 1 and item.subclass <= 4 then return item.subclass end
    if item.class == CLASS_WEAPON then return 20 end
    return item.slot > 0 and item.class == CLASS_ARMOR and 30 or 50
end

local loot = {}
for boss, rows in pairs(ns.bossLoot) do
    local items = {}
    for _, row in ipairs(rows) do
        local item = { id = row[1], english = row[2], class = row[3], subclass = row[4], slot = row[5], quality = row[6], kinds = {} }
        item.group = group(item)
        for _, filter in ipairs(FILTERS) do
            if filter.test(item) then item.kinds[filter.key] = true end
        end
        items[#items + 1] = item
    end
    table.sort(items, function(a, b)
        if a.group ~= b.group then return a.group < b.group end
        if a.slot ~= b.slot then return a.slot < b.slot end
        return a.id < b.id
    end)
    loot[boss] = items
end

local drops, list
local asked = {} -- itens que o jogo ainda não carregou e já foram pedidos

local function chosen()
    local options = ns.db.options.guide
    options.loot = type(options.loot) == "table" and options.loot or {}
    return options.loot
end

local function mine(item) return not ONLY[item.id] or ONLY[item.id] == UnitFactionGroup("player") end

local function matches(item)
    if not mine(item) then return false end
    local filters = chosen()
    if not next(filters) then return true end
    for key in pairs(filters) do
        if item.kinds[key] then return true end
    end
    return false
end

-- Quantos itens do boss passam nos filtros escolhidos.
function ns.lootCount(boss)
    local count = 0
    for _, item in ipairs(loot[boss]) do
        if matches(item) then count = count + 1 end
    end
    return count
end

local function nameOf(item)
    local name = plain(call(C_Item.GetItemNameByID, item.id))
    if name and name ~= "" then return name end
    if not asked[item.id] then
        asked[item.id] = true
        call(C_Item.RequestLoadItemDataByID, item.id)
    end
    return item.english
end

local function kindOf(item)
    if item.slot == 0 or item.class ~= CLASS_ARMOR and item.class ~= CLASS_WEAPON then return "" end
    local slot = plain(_G[SLOTS[item.slot] or ""]) or ""
    if ACCESSORY[item.slot] or item.slot == HOLDABLE then return slot end
    local kind = plain(call(C_Item.GetItemSubClassInfo, item.class, item.subclass)) or ""
    if slot == "" or kind == "" or slot == kind then return slot ~= "" and slot or kind end
    return slot .. " · " .. kind
end

local function color(quality)
    local found = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    if found then return found.r, found.g, found.b end
    if quality == 3 then return 0, 0.44, 0.87 end
    if quality == 2 then return 0.12, 1, 0 end
    return 0.64, 0.21, 0.93
end

local function clickItem(item)
    local _, link = call(C_Item.GetItemInfo, item.id)
    link = plain(link)
    if not link then return end
    if IsShiftKeyDown() then
        ui.insertLink(link)
    elseif IsControlKeyDown() and DressUpItemLink then
        DressUpItemLink(link)
    end
end

-- Os filtros e a lista de itens, dentro do quadro da luta.
function ns.buildDrops(parent, redraw)
    drops = CreateFrame("Frame", nil, parent)
    drops:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, -94)
    drops:SetSize(736, 366)

    drops.buttons = {}
    local left = { 0, 0 }
    local function add(filter, onClick)
        local b = ui.button(drops, filter.name, filter.width, 22, onClick)
        b.filter = filter
        b:SetPoint("TOPLEFT", drops, "TOPLEFT", left[filter.row], -(filter.row - 1) * 26)
        left[filter.row] = left[filter.row] + filter.width + 4
        return b
    end
    local function changed()
        list.offset = 0
        redraw()
    end
    drops.clear = add({ row = 1, name = L["Tudo"], width = 56 }, function()
        for key in pairs(chosen()) do chosen()[key] = nil end
        changed()
    end)
    for index, filter in ipairs(FILTERS) do
        drops.buttons[index] = add(filter, function()
            local filters = chosen()
            filters[filter.key] = not filters[filter.key] or nil
            changed()
        end)
    end

    list = ui.scrollList(drops, 25, 12, function(row)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(20, 20)
        row.icon:SetPoint("LEFT", row, "LEFT", 6, 0)
        row.name = ui.label(row, "GameFontHighlight", 370)
        row.name:SetPoint("LEFT", row, "LEFT", 34, 0)
        row.kind = ui.label(row, "GameFontDisableSmall", 290, "RIGHT")
        row.kind:SetPoint("RIGHT", row, "RIGHT", -10, 0)
        row:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetItemByID(self.item.id)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", ui.hideTooltip)
        row:SetScript("OnClick", function(self) clickItem(self.item) end)
    end, function(row, item)
        row.mark:Hide()
        row.icon:SetTexture(plain(call(C_Item.GetItemIconByID, item.id)) or "Interface\\Icons\\INV_Misc_QuestionMark")
        row.name:SetText(nameOf(item))
        row.name:SetTextColor(color(item.quality))
        row.kind:SetText(kindOf(item))
    end)
    list:SetPoint("TOPLEFT", drops, "TOPLEFT", 0, -62)
    list:SetSize(736, 25 * 12)
    drops.list = list
    drops.empty = ui.label(drops, "GameFontDisable", 500, "CENTER")
    drops.empty:SetPoint("TOP", drops, "TOP", 0, -180)
    drops.empty:SetText(L["Nada desse boss passa nesses filtros."])
    return drops
end

function ns.drawDrops(boss, keepPosition)
    local filters = chosen()
    local shown = {}
    for _, item in ipairs(loot[boss.key]) do
        if matches(item) then shown[#shown + 1] = item end
    end
    for _, b in ipairs(drops.buttons) do
        local key, count = b.filter.key, 0
        for _, item in ipairs(loot[boss.key]) do
            if item.kinds[key] and mine(item) then count = count + 1 end
        end
        local active = filters[key]
        b.bg:SetColorTexture(active and 0.36 or 0.17, active and 0.29 or 0.17, active and 0.08 or 0.21, 1)
        b.text:SetText(count > 0 and ("%s (%d)"):format(b.filter.name, count) or b.filter.name)
        -- apagado: esse boss não dropa nada do tipo, mas dá para deixar escolhido para os outros
        b:SetAlpha((count > 0 or active) and 1 or 0.45)
    end
    local all = not next(filters)
    drops.clear.bg:SetColorTexture(all and 0.36 or 0.17, all and 0.29 or 0.17, all and 0.08 or 0.21, 1)
    list:SetItems(shown, keepPosition)
    drops.empty:SetShown(#shown == 0)
    return #shown
end
