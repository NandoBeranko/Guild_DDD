-- GuildFolk: a aba Masmorras. Um cartão por masmorra, com a arte que já vem no jogo; clicar abre os bosses e o loot
-- (Drops.lua, o mesmo quadro da aba Raid). A busca acha masmorra, boss ou item. A base é Dungeons.lua.
local _, ns = ...
local L = ns.L
local ui = ns.ui

local COLUMNS, CARD_WIDTH, CARD_HEIGHT, GAP = 4, 244, 84, 8
local ROW_WIDTH, ROW_HEIGHT = 496, 30
local LIMIT = 60 -- resultados de boss e de item na tela
local EMPTY = {}

local frame, home, panel, list, drops
local searched -- texto da busca de onde a pessoa veio, para o botão de voltar

local dungeonByKey = {}
for _, dungeon in ipairs(ns.DUNGEONS) do
    dungeonByKey[dungeon.key] = dungeon
    dungeon.search = ns.fold(dungeon.name)
    for _, boss in ipairs(dungeon.bosses) do
        boss.dungeon = dungeon
        if boss.shared then boss.name = L["Vários bosses"] end
        boss.search = ns.fold(boss.name)
    end
end

-- O que está aberto, guardado entre uma sessão e outra: { open = masmorra, boss = boss }.
local function saved()
    local options = ns.db.options
    options.dungeon = type(options.dungeon) == "table" and options.dungeon or {}
    return options.dungeon
end

local function typed() return ns.fold(ns.window.search:GetText()):match("^%s*(.-)%s*$") end

local function bossTitle(boss)
    return boss.rare and ("%s |cff8fb8de(%s)|r"):format(boss.name, L["raro"]) or boss.name
end

-- Recorta a imagem na proporção pedida. O botão do Encounter Journal só ocupa um pedaço do arquivo dele;
-- a tela de carregamento ocupa o arquivo todo.
local function setArt(texture, dungeon, width, height)
    local button = dungeon.art < 1000000
    local right, bottom, shape = 1, 1, 16 / 9
    if button then right, bottom, shape = 0.6836, 0.7422, 175 / 95 end
    local part = math.min(1, shape * height / width) -- quanto da altura aparece
    texture:SetTexture(dungeon.art)
    texture:SetTexCoord(0, right, bottom * (1 - part) / 2, bottom * (1 + part) / 2)
end

local function open(dungeon, boss, item)
    local options = saved()
    options.open, options.boss = dungeon.key, (boss or dungeon.bosses[1]).key
    ns.focusDrop(item)
    searched = ns.window.search:GetText()
    list.offset = 0
    ns.window.search:ClearFocus()
    if searched ~= "" then ns.window.search:SetText("") else ns.refreshUI(true) end
end

local function close()
    saved().open = nil
    ns.focusDrop(nil)
    local text = searched or ""
    searched = nil
    if text ~= "" then ns.window.search:SetText(text) else ns.refreshUI() end
end

---------------------------------------------------------------- cartões e busca

local function newCard()
    local card = CreateFrame("Button", nil, home.body)
    card:SetSize(CARD_WIDTH, CARD_HEIGHT)
    ui.box(card, 0.10, 0.10, 0.12, 1)
    card.art = card:CreateTexture(nil, "BORDER")
    card.art:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
    card.art:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -1, 1)
    card.shade = ui.fill(card, "ARTWORK", 0, 0, 0, 0.68)
    card.shade:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 1, 1)
    card.shade:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -1, 1)
    card.shade:SetHeight(38)
    local glow = ui.fill(card, "HIGHLIGHT", 1, 0.82, 0, 0.12)
    glow:SetAllPoints(card)
    card.name = ui.label(card, "GameFontNormal", CARD_WIDTH - 20)
    card.name:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 10, 21)
    card.info = ui.label(card, "GameFontHighlightSmall", CARD_WIDTH - 20)
    card.info:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 10, 6)
    card:SetScript("OnClick", function(self) open(self.dungeon) end)
    return card
end

local function newRow()
    local row = CreateFrame("Button", nil, home.body)
    row:SetSize(ROW_WIDTH, ROW_HEIGHT - 2)
    ui.box(row, 1, 1, 1, 0.045)
    local glow = ui.fill(row, "HIGHLIGHT", 1, 1, 1, 0.07)
    glow:SetAllPoints(row)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(22, 22)
    row.icon:SetPoint("LEFT", row, "LEFT", 4, 0)
    row.name = ui.label(row, "GameFontHighlight", 210)
    row.name:SetPoint("LEFT", row, "LEFT", 34, 0)
    row.place = ui.label(row, "GameFontDisableSmall", 236, "RIGHT")
    row.place:SetPoint("RIGHT", row, "RIGHT", -8, 0)
    row:SetScript("OnEnter", function(self) if self.drop then ns.dropTooltip(self, self.drop) end end)
    row:SetScript("OnLeave", ui.hideTooltip)
    row:SetScript("OnClick", function(self)
        if self.drop and (IsShiftKeyDown() or IsControlKeyDown()) then ns.dropClick(self.drop) return end
        open(self.boss.dungeon, self.boss, self.drop)
    end)
    return row
end

-- Bosses e itens com esse texto no nome: { boss, item }. Os bosses vêm antes.
local function search(text)
    local bosses, items = {}, {}
    for _, dungeon in ipairs(ns.DUNGEONS) do
        for _, boss in ipairs(dungeon.bosses) do
            if not boss.shared and boss.search:find(text, 1, true) then bosses[#bosses + 1] = { boss = boss } end
            for _, item in ipairs(ns.lootMatching(boss.key, text)) do items[#items + 1] = { boss = boss, item = item } end
        end
    end
    for _, found in ipairs(items) do bosses[#bosses + 1] = found end
    return bosses
end

local function drawHome(text)
    local shown = {}
    for _, dungeon in ipairs(ns.DUNGEONS) do
        if text == "" or dungeon.search:find(text, 1, true) then shown[#shown + 1] = dungeon end
    end
    for index = 1, math.max(#shown, #home.cards) do
        local dungeon, card = shown[index], home.cards[index]
        if not card then
            card = newCard()
            home.cards[index] = card
            local column, line = (index - 1) % COLUMNS, math.floor((index - 1) / COLUMNS)
            card:SetPoint("TOPLEFT", home.body, "TOPLEFT", column * (CARD_WIDTH + GAP), -line * (CARD_HEIGHT + GAP))
        end
        card.dungeon = dungeon
        card:SetShown(dungeon ~= nil)
        if dungeon then
            setArt(card.art, dungeon, CARD_WIDTH, CARD_HEIGHT)
            card.name:SetText(dungeon.name)
            card.info:SetText((L["Nível %d-%d · %d bosses"]):format(dungeon.low, dungeon.high, dungeon.count))
        end
    end
    local y = math.ceil(#shown / COLUMNS) * (CARD_HEIGHT + GAP)

    local found = #text >= 2 and search(text) or EMPTY
    local total = math.min(#found, LIMIT)
    for index = 1, math.max(total, #home.rows) do
        local result, row = index <= total and found[index] or nil, home.rows[index]
        if not row then
            row = newRow()
            home.rows[index] = row
        end
        row:SetShown(result ~= nil)
        if result then
            local boss, item = result.boss, result.item
            row.boss, row.drop = boss, item
            row.icon:SetShown(item ~= nil)
            row.name:SetText(item and ns.dropName(item) or bossTitle(boss))
            row.place:SetText(item and boss.name .. " · " .. boss.dungeon.name or boss.dungeon.name)
            if item then
                row.icon:SetTexture(ns.dropIcon(item))
                row.name:SetTextColor(ns.dropColor(item.quality))
            else
                row.name:SetTextColor(1, 0.82, 0)
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", home.body, "TOPLEFT", (index - 1) % 2 * (ROW_WIDTH + GAP), -y - math.floor((index - 1) / 2) * ROW_HEIGHT)
        end
    end
    y = y + math.ceil(total / 2) * ROW_HEIGHT
    home.more:SetShown(#found > total)
    if #found > total then
        home.more:SetText((L["Mostrando os primeiros %d. Escreva mais para achar o que falta."]):format(total))
        home.more:ClearAllPoints()
        home.more:SetPoint("TOPLEFT", home.body, "TOPLEFT", 4, -y - 6)
        y = y + 26
    end
    home:SetContentHeight(y)
    frame.empty:SetShown(#shown == 0 and total == 0)
end

---------------------------------------------------------------- masmorra aberta

local function buildPanel()
    panel = CreateFrame("Frame", nil, frame)
    panel:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    panel:SetSize(1016, 468)

    panel.back = ui.button(panel, "", 240, 26, close)
    panel.back:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)

    list = ui.scrollList(panel, 27, 16, function(row)
        row.name = ui.label(row, "GameFontHighlight", 184)
        row.name:SetPoint("LEFT", row, "LEFT", 10, 0)
        row.count = ui.label(row, "GameFontDisableSmall", 26, "RIGHT")
        row.count:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row:SetScript("OnClick", function(self)
            saved().boss = self.item.key
            ns.focusDrop(nil)
            ns.refreshUI()
        end)
    end, function(row, boss)
        local count = ns.lootCount(boss.key)
        row.name:SetText(bossTitle(boss))
        row.count:SetText(count)
        row.mark:SetShown(saved().boss == boss.key)
        row:SetAlpha(count == 0 and 0.45 or 1)
    end)
    list:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -34)
    list:SetSize(240, 27 * 16)

    local back = CreateFrame("Frame", nil, panel)
    back:SetPoint("TOPLEFT", panel, "TOPLEFT", 252, 0)
    back:SetSize(764, 468)
    ui.box(back, 0.03, 0.03, 0.04, 1)
    panel.box = back
    panel.name = ui.label(back, "GameFontNormalLarge", 500)
    panel.name:SetPoint("TOPLEFT", back, "TOPLEFT", 16, -24)
    panel.info = ui.label(back, "GameFontDisableSmall", 500)
    panel.info:SetPoint("TOPLEFT", back, "TOPLEFT", 16, -50)
    panel.art = back:CreateTexture(nil, "ARTWORK")
    panel.art:SetSize(196, 74)
    panel.art:SetPoint("TOPRIGHT", back, "TOPRIGHT", -12, -10)
end

local function drawPanel(dungeon)
    local options, boss = saved(), nil
    for _, candidate in ipairs(dungeon.bosses) do
        if candidate.key == options.boss then boss = candidate end
    end
    boss = boss or dungeon.bosses[1]
    options.boss = boss.key
    panel.back.text:SetText("< " .. (searched and searched ~= "" and L["Voltar para a busca"] or L["Todas as masmorras"]))
    setArt(panel.art, dungeon, 196, 74)
    ns.placeDrops(panel.box)
    drops:Show()
    panel.name:SetText(bossTitle(boss))
    panel.info:SetText((L["%s · nível %d-%d · %d itens"]):format(dungeon.name, dungeon.low, dungeon.high, ns.drawDrops(boss)))
    list:SetItems(dungeon.bosses, true)
end

---------------------------------------------------------------- a aba

function ns.drawDungeons(resetScroll)
    local text, dungeon = typed(), dungeonByKey[saved().open or ""]
    if text ~= "" then
        -- escrever na busca sai da masmorra aberta
        if dungeon then saved().open, dungeon, searched = nil, nil, nil end
        ns.loadDropNames()
    end
    home:SetShown(dungeon == nil)
    panel:SetShown(dungeon ~= nil)
    frame.empty:Hide()
    if dungeon then
        home.bar:Hide()
        drawPanel(dungeon)
    else
        if resetScroll then home:SetVerticalScroll(0) end
        drawHome(text)
    end
end

function ns.dungeonHint()
    if saved().open then return L["Os filtros se somam.   Shift+clique num item: linkar no chat.   Ctrl+clique: provar."] end
    if typed() ~= "" then return L["Clique num resultado para abrir a masmorra nele."] end
    return L["Clique numa masmorra para ver os bosses e o loot."]
end

function ns.buildDungeons(window)
    drops = window.guide.drops
    frame = CreateFrame("Frame", nil, window)
    frame:SetPoint("TOPLEFT", window, "TOPLEFT", 12, -106)
    frame:SetSize(1016, 468)
    frame:Hide()
    window.dungeons = frame
    for _, dungeon in ipairs(ns.DUNGEONS) do
        dungeon.count = 0
        for _, boss in ipairs(dungeon.bosses) do
            if not boss.shared then dungeon.count = dungeon.count + 1 end
        end
    end

    home = ui.scrollArea(frame, COLUMNS * (CARD_WIDTH + GAP) - GAP, 468)
    home:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    home.bar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    home.cards, home.rows = {}, {}
    home.more = ui.label(home.body, "GameFontDisable", 700)
    frame.empty = ui.label(frame, "GameFontDisable", 500, "CENTER")
    frame.empty:SetPoint("TOP", frame, "TOP", 0, -200)
    frame.empty:SetText(L["Nada encontrado com esse texto."])
    buildPanel()
    frame.home, frame.panel, frame.list = home, panel, list
end
