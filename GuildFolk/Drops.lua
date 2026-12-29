-- GuildFolk: o loot de cada boss nas abas Raid e Masmorras, com filtros por tipo de armadura e de arma.
-- Os filtros se somam (Placas e Duas mãos mostra os dois) e valem para todos os bosses. As bases são Loot.lua e Dungeons.lua.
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
    { row = 1, key = "cloth", name = L["Tecido"], width = 74, test = armor(1) },
    { row = 1, key = "leather", name = L["Couro"], width = 74, test = armor(2) },
    { row = 1, key = "mail", name = L["Malha"], width = 74, test = armor(3) },
    { row = 1, key = "plate", name = L["Placas"], width = 74, test = armor(4) },
    { row = 1, key = "accessory", name = L["Acessórios"], width = 104, test = function(item) return ACCESSORY[item.slot] end },
    { row = 1, key = "relic", name = L["Relíquia"], width = 76, test = function(item) return item.slot == RELIC end },
    { row = 1, key = "thrown", name = L["Arremesso"], width = 92, test = weapon(16) },
    { row = 2, key = "onehand", name = L["Uma mão"], width = 94,
        test = function(item) return item.class == CLASS_WEAPON and ONE_HAND[item.slot] end },
    { row = 2, key = "twohand", name = L["Duas mãos"], width = 96,
        test = function(item) return item.class == CLASS_WEAPON and item.slot == TWO_HAND end },
    { row = 2, key = "staff", name = L["Cajado"], width = 76, test = weapon(10) },
    { row = 2, key = "offhand", name = L["Mão esquerda"], width = 112,
        test = function(item) return item.slot == OFF_HAND or item.slot == SHIELD or item.slot == HOLDABLE end },
    { row = 2, key = "bow", name = L["Arco"], width = 60, test = weapon(2) },
    { row = 2, key = "gun", name = L["Arma de fogo"], width = 96, test = weapon(3) },
    { row = 2, key = "crossbow", name = L["Besta"], width = 92, test = weapon(18) },
    { row = 2, key = "wand", name = L["Varinha"], width = 78, test = weapon(19) },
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
local function addLoot(boss, rows)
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
for boss, rows in pairs(ns.bossLoot) do addLoot(boss, rows) end
for _, dungeon in ipairs(ns.DUNGEONS) do
    for _, boss in ipairs(dungeon.bosses) do addLoot(boss.key, boss.loot) end
end

local CARD_WIDTH, GAP = 357, 8
local ICON, PADDING = 38, 9
local TEXT_WIDTH = CARD_WIDTH - ICON - 4 - 2 * PADDING

local drops, list
local details = {} -- item -> linhas do tooltip já lidas
local waiting = {} -- número do tooltip no jogo -> item, para reler quando o jogo completar os dados
local asked = {} -- itens que o jogo ainda não carregou e já foram pedidos
local focus -- item que veio da busca: a lista rola até ele e o cartão fica marcado

local function chosen()
    local options = ns.guideOptions()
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

-- Itens do boss com esse texto no nome, em inglês ou no idioma do jogo.
function ns.lootMatching(boss, text)
    local found = {}
    for _, item in ipairs(loot[boss]) do
        if mine(item) then
            local name = plain(call(C_Item.GetItemNameByID, item.id))
            if ns.fold(item.english):find(text, 1, true) or name and ns.fold(name):find(text, 1, true) then
                found[#found + 1] = item
            end
        end
    end
    return found
end

-- Fora do inglês, a busca só acha o nome no idioma do jogo depois que ele carrega o item: pede aos poucos, uma vez só.
local pending
function ns.loadDropNames()
    if pending or (GetLocale() or ""):find("^en") then return end
    pending = {}
    for _, items in pairs(loot) do
        for _, item in ipairs(items) do pending[#pending + 1] = item end
    end
    local function step()
        for _ = 1, 50 do
            local item = table.remove(pending)
            if not item then return end
            nameOf(item)
        end
        C_Timer.After(0.2, step)
    end
    step()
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

local function iconOf(item) return plain(call(C_Item.GetItemIconByID, item.id)) or "Interface\\Icons\\INV_Misc_QuestionMark" end

local function showItem(owner, item)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetItemByID(item.id)
    GameTooltip:Show()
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

local function tinted(color)
    if not color then return 1, 1, 1 end
    return plain(color.r) or 1, plain(color.g) or 1, plain(color.b) or 1
end

local function money(price)
    local text = C_CurrencyInfo and plain(call(C_CurrencyInfo.GetCoinTextureString, price))
    return text and (plain(SELL_PRICE) or L["Preço de venda"]) .. ": " .. text
end

-- As linhas do tooltip do próprio jogo, na mesma ordem e com as mesmas cores, sem o que outros addons acrescentam:
-- { left, right, cor da esquerda, cor da direita }. O nome fica de fora porque já é o título.
local function linesOf(item)
    if details[item.id] then return details[item.id] end
    local types = Enum.TooltipDataLineType or {}
    local data = C_TooltipInfo and call(C_TooltipInfo.GetItemByID, item.id)
    local lines = {}
    for index, line in ipairs(data and data.lines or {}) do
        local kind, left, right = plain(line.type), plain(line.leftText), plain(line.rightText)
        local price = kind and kind == types.SellPrice and plain(line.price)
        if price then left, right = money(price), nil end
        local title = index == 1 or kind and kind == types.ItemName
        if not title and left ~= RETRIEVING_ITEM_INFO and (left and left:find("%S") or right and right:find("%S")) then
            local new = { left = left or "", right = right and right:find("%S") and right or nil }
            new.r, new.g, new.b = tinted(not price and line.leftColor)
            new.r2, new.g2, new.b2 = tinted(line.rightColor)
            lines[#lines + 1] = new
        end
    end
    if #lines == 0 then return { { left = kindOf(item), r = 0.6, g = 0.6, b = 0.6 } } end
    local instance = plain(data.dataInstanceID)
    if instance then waiting[instance] = item.id end
    if plain(call(C_Item.GetItemNameByID, item.id)) then details[item.id] = lines end
    return lines
end

-- O jogo completou um tooltip que está num cartão?
function ns.dropsUpdated(instance)
    local id = instance and waiting[instance]
    if not id then return false end
    waiting[instance], details[id] = nil, nil
    return true
end

-- Ícone e, ao lado, uma caixa como a do tooltip. As fontes são as do tooltip, então seguem o tamanho e o estilo
-- que a pessoa usa no jogo.
local function newCard()
    local card = CreateFrame("Button", nil, list.body)
    card.icon = card:CreateTexture(nil, "ARTWORK")
    card.icon:SetSize(ICON, ICON)
    card.icon:SetPoint("TOPLEFT", card, "TOPLEFT", 0, 0)
    card.tip = CreateFrame("Frame", nil, card)
    card.tip:SetPoint("TOPLEFT", card, "TOPLEFT", ICON + 4, 0)
    card.tip:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", 0, 0)
    card.bg = ui.box(card.tip, 0.02, 0.02, 0.05, 1)
    ui.outline(card.tip, 0.36, 0.36, 0.42, 1)
    card.name = ui.label(card.tip, GameTooltipHeaderText and "GameTooltipHeaderText" or "GameFontNormal", TEXT_WIDTH)
    card.name:SetWordWrap(true)
    card.name:SetPoint("TOPLEFT", card.tip, "TOPLEFT", PADDING, -PADDING)
    card.lines, card.rights = {}, {}
    card:SetScript("OnEnter", function(self) showItem(self, self.item) end)
    card:SetScript("OnLeave", ui.hideTooltip)
    card:SetScript("OnClick", function(self) clickItem(self.item) end)
    return card
end

local function lineText(card, texts, index, justify)
    local text = texts[index]
    if not text then
        text = ui.label(card.tip, GameTooltipText and "GameTooltipText" or "GameFontHighlight", nil, justify)
        texts[index] = text
    end
    text:ClearAllPoints()
    text:Show()
    return text
end

-- Preenche o cartão e devolve a altura que ele precisa.
local function fillCard(card, item)
    card.item = item
    card.icon:SetTexture(iconOf(item))
    if item.id == focus then card.bg:SetColorTexture(0.20, 0.16, 0.02, 1) else card.bg:SetColorTexture(0.02, 0.02, 0.05, 1) end
    card.name:SetText(nameOf(item))
    card.name:SetTextColor(color(item.quality))
    for _, text in pairs(card.lines) do text:Hide() end
    for _, text in pairs(card.rights) do text:Hide() end
    local y = PADDING + math.ceil(card.name:GetStringHeight()) + 2
    for index, line in ipairs(linesOf(item)) do
        local width = TEXT_WIDTH
        if line.right then
            local right = lineText(card, card.rights, index, "RIGHT")
            right:SetText(line.right)
            right:SetTextColor(line.r2, line.g2, line.b2)
            right:SetPoint("TOPRIGHT", card.tip, "TOPRIGHT", -PADDING, -y)
            width = math.max(60, TEXT_WIDTH - math.ceil(right:GetStringWidth()) - 8)
        end
        local left = lineText(card, card.lines, index)
        left:SetWordWrap(true)
        left:SetWidth(width)
        left:SetText(line.left)
        left:SetTextColor(line.r, line.g, line.b)
        left:SetPoint("TOPLEFT", card.tip, "TOPLEFT", PADDING, -y)
        y = y + math.ceil(left:GetStringHeight()) + 2
    end
    return math.max(ICON, y + PADDING - 2)
end

-- Duas colunas. Cada caixa tem a altura do próprio texto e entra na coluna que estiver mais curta.
local function drawCards(items)
    list.items = items
    local bottom, target = { 0, 0 }, nil
    for index = 1, math.max(#items, #list.cards) do
        local item, card = items[index], list.cards[index]
        if not card then
            card = newCard()
            list.cards[index] = card
        end
        card:SetShown(item ~= nil)
        if item then
            local column = bottom[2] < bottom[1] and 2 or 1
            local y, height = bottom[column], fillCard(card, item)
            card:SetSize(CARD_WIDTH, height)
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", list.body, "TOPLEFT", (column - 1) * (CARD_WIDTH + GAP), -y)
            bottom[column] = y + height + GAP
            if item.id == focus then target = y end
        end
    end
    list:SetContentHeight(math.max(bottom[1], bottom[2]) - GAP)
    if target and not list.found then
        list.found = true
        list.bar:SetValue(math.min(target, list.last))
    end
end

-- Vindo da busca: marca o item e, se os filtros o esconderiam, tira os filtros.
function ns.focusDrop(item)
    focus, list.found = item and item.id, nil
    list:SetVerticalScroll(0)
    if item and not matches(item) then ns.guideOptions().loot = {} end
end

-- As duas abas usam o mesmo quadro.
function ns.placeDrops(parent)
    if drops:GetParent() == parent then return end
    drops:SetParent(parent)
    drops:ClearAllPoints()
    drops:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, -94)
end

-- Os filtros e os cartões dos itens, dentro do quadro da luta.
function ns.buildDrops(parent)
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
        list:SetVerticalScroll(0)
        ns.refreshUI()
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

    list = ui.scrollArea(drops, CARD_WIDTH * 2 + GAP, 304)
    list:SetPoint("TOPLEFT", drops, "TOPLEFT", 0, -62)
    list.bar:SetPoint("TOPRIGHT", drops, "TOPRIGHT", 0, -62)
    list.cards = {}
    drops.list = list
    drops.empty = ui.label(drops, "GameFontDisable", 500, "CENTER")
    drops.empty:SetPoint("TOP", drops, "TOP", 0, -180)
    drops.empty:SetText(L["Nada desse boss passa nesses filtros."])
    -- a cor de "Requer nível" muda com o personagem: relê tudo na próxima vez que abrir
    drops:SetScript("OnHide", function() details, waiting = {}, {} end)
    return drops
end

function ns.drawDrops(boss)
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
    drawCards(shown)
    drops.empty:SetShown(#shown == 0)
    return #shown
end

ns.dropName, ns.dropColor, ns.dropIcon, ns.dropTooltip, ns.dropClick = nameOf, color, iconOf, showItem, clickItem
ns.DROPS_HINT = L["Os filtros se somam.   Shift+clique num item: linkar no chat.   Ctrl+clique: provar."]
