-- GuildFolk: o padrão das abas Raid e Masmorras. Um cartão por lugar, com a arte que já vem no jogo; clicar abre
-- os bosses de um lado e o quadro do boss do outro. A busca acha lugar, boss ou item.
-- A aba Masmorras inteira está no fim deste arquivo; a Raid, que tem também o resumo da luta, está em Guide.lua.
local _, ns = ...
local L = ns.L
local ui = ns.ui

local COLUMNS, CARD_WIDTH, CARD_HEIGHT, GAP = 4, 244, 84, 8
local ROW_WIDTH, ROW_HEIGHT = 496, 30
local LIMIT = 60 -- resultados de boss e de item na tela
local EMPTY = {}
local SPARE_ART = 7963779 -- tela de carregamento de Kalimdor, se o jogo não tiver a arte do lugar

local function typed() return ns.fold(ns.window.search:GetText()):match("^%s*(.-)%s*$") end

local function bossTitle(boss)
    return boss.rare and ("%s |cff8fb8de(%s)|r"):format(boss.name, L["raro"]) or boss.name
end

-- Recorta a imagem na proporção pedida. O botão do Encounter Journal só ocupa um pedaço do arquivo dele;
-- a tela de carregamento ocupa o arquivo todo.
local function setArt(texture, place, width, height)
    local button = place.art < 7000000
    local right, bottom, shape = 1, 1, 16 / 9
    if button then right, bottom, shape = 0.6836, 0.7422, 175 / 95 end
    local part = math.min(1, shape * height / width) -- quanto da altura aparece
    if texture:SetTexture(place.art) == false then texture:SetTexture(SPARE_ART) end
    texture:SetTexCoord(0, right, bottom * (1 - part) / 2, bottom * (1 + part) / 2)
end

-- Miniatura do boss: o retrato parado que o jogo mesmo desenha, redondo, por cima da arte do lugar. O retrato pede
-- o número da aparência, e o jogo só o informa por um modelo carregado: por isso o modelo invisível. Se o jogo ainda
-- não conhece o NPC, o modelo vem vazio na primeira vez: pede os dados ao servidor e tenta de novo algumas vezes.
local TRIES = 8
local displays = {} -- npc -> número da aparência

local function newPortrait(parent)
    local portrait = CreateFrame("Frame", nil, parent)
    portrait.face = portrait:CreateTexture(nil, "OVERLAY")
    portrait.face:SetAllPoints()
    local model = CreateFrame("PlayerModel", nil, portrait)
    model:SetSize(1, 1)
    model:SetPoint("CENTER", portrait, "CENTER", 0, 0)
    model:SetAlpha(0)
    portrait.model = model

    local function draw(npc)
        if not displays[npc] and (ns.plain(model:GetModelFileID()) or 0) ~= 0 then
            local display = ns.plain(model:GetDisplayInfo()) or 0
            if display ~= 0 then displays[npc] = display end
        end
        if not displays[npc] then return false end
        SetPortraitTextureFromCreatureDisplayID(portrait.face, displays[npc])
        portrait.face:Show()
        return true
    end
    local function load(npc, try)
        if portrait.npc ~= npc or not portrait:IsVisible() or draw(npc) then return end
        if C_TooltipInfo then ns.call(C_TooltipInfo.GetHyperlink, ("unit:Creature-0-0-0-0-%d-0000000000"):format(npc)) end
        model:SetCreature(npc)
        if not draw(npc) and try < TRIES then
            C_Timer.After(0.5, function() load(npc, try + 1) end)
        end
    end
    portrait:SetScript("OnShow", function(self) if self.npc then load(self.npc, 1) end end)
    function portrait:SetBoss(npc)
        if self.npc == npc then return end
        self.npc = npc
        self.face:Hide()
        model:ClearModel() -- sem isto, o retrato do boss anterior poderia sair no lugar deste
        if npc and self:IsShown() then load(npc, 1) else self:SetShown(npc ~= nil) end -- ao aparecer, OnShow carrega
    end
    return portrait
end

-- options:
--   places     lugares, cada um com key, name, art e bosses
--   state()    onde ficam guardados o lugar aberto (open) e o boss (boss)
--   cardInfo(place), back (texto do botão de voltar), hints = { home, search, open }
--   counts()   a lista de bosses mostra quantos itens passam nos filtros?
--   draw(place, boss)   desenha o quadro do boss
--   onItem()   chamado antes de abrir um item achado na busca
function ns.newJournal(window, options)
    local frame = CreateFrame("Frame", nil, window)
    frame:SetPoint("TOPLEFT", window, "TOPLEFT", 12, -106)
    frame:SetSize(1016, 468)
    frame:Hide()

    local state, places = options.state, options.places
    local home, panel, list
    local searched -- texto da busca de onde a pessoa veio, para o botão de voltar

    local placeByKey = {}
    for _, place in ipairs(places) do
        placeByKey[place.key] = place
        place.search, place.count = ns.fold(place.name), 0
        for _, boss in ipairs(place.bosses) do
            boss.place = place
            if boss.shared then boss.name = L["Vários bosses"] else place.count = place.count + 1 end
            boss.search = ns.fold(boss.name)
        end
    end

    local function open(place, boss, item)
        local saved = state()
        saved.open, saved.boss = place.key, (boss or place.bosses[1]).key
        if item and options.onItem then options.onItem() end
        ns.focusDrop(item)
        searched = window.search:GetText()
        list.offset = 0
        window.search:ClearFocus()
        if searched ~= "" then window.search:SetText("") else ns.refreshUI(true) end
    end

    local function close()
        state().open = nil
        ns.focusDrop(nil)
        local text = searched or ""
        searched = nil
        if text ~= "" then window.search:SetText(text) else ns.refreshUI() end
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
        card:SetScript("OnClick", function(self) open(self.place) end)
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
            open(self.boss.place, self.boss, self.drop)
        end)
        return row
    end

    -- Bosses e itens com esse texto no nome: { boss, item }. Os bosses vêm antes.
    local function search(text)
        local found, items = {}, {}
        for _, place in ipairs(places) do
            for _, boss in ipairs(place.bosses) do
                if not boss.shared and boss.search:find(text, 1, true) then found[#found + 1] = { boss = boss } end
                for _, item in ipairs(ns.lootMatching(boss.key, text)) do items[#items + 1] = { boss = boss, item = item } end
            end
        end
        for _, item in ipairs(items) do found[#found + 1] = item end
        return found
    end

    local function drawHome(text)
        local shown = {}
        for _, place in ipairs(places) do
            if text == "" or place.search:find(text, 1, true) then shown[#shown + 1] = place end
        end
        for index = 1, math.max(#shown, #home.cards) do
            local place, card = shown[index], home.cards[index]
            if not card then
                card = newCard()
                home.cards[index] = card
                local column, line = (index - 1) % COLUMNS, math.floor((index - 1) / COLUMNS)
                card:SetPoint("TOPLEFT", home.body, "TOPLEFT", column * (CARD_WIDTH + GAP), -line * (CARD_HEIGHT + GAP))
            end
            card.place = place
            card:SetShown(place ~= nil)
            if place then
                setArt(card.art, place, CARD_WIDTH, CARD_HEIGHT)
                card.name:SetText(place.name)
                card.info:SetText(options.cardInfo(place))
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
                row.place:SetText(item and boss.name .. " · " .. boss.place.name or boss.place.name)
                if item then
                    row.icon:SetTexture(ns.dropIcon(item))
                    row.name:SetTextColor(ns.dropColor(item.quality))
                else
                    row.name:SetTextColor(1, 0.82, 0)
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", home.body, "TOPLEFT", (index - 1) % 2 * (ROW_WIDTH + GAP),
                    -y - math.floor((index - 1) / 2) * ROW_HEIGHT)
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

    ---------------------------------------------------------------- lugar aberto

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
                state().boss = self.item.key
                ns.focusDrop(nil)
                ns.refreshUI(true)
            end)
        end, function(row, boss)
            local counts = options.counts()
            local count = counts and ns.lootCount(boss.key)
            row.name:SetText(bossTitle(boss))
            row.count:SetShown(counts)
            row.count:SetText(count or "")
            row.mark:SetShown(state().boss == boss.key)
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
        panel.name:SetPoint("TOPLEFT", back, "TOPLEFT", 16, options.nameTop)
        panel.info = ui.label(back, "GameFontDisableSmall", 500)
        panel.info:SetPoint("TOPLEFT", back, "TOPLEFT", 16, options.nameTop - 24)
        panel.art = back:CreateTexture(nil, "ARTWORK")
        panel.art:SetSize(196, 74)
        panel.art:SetPoint("TOPRIGHT", back, "TOPRIGHT", -12, -10)
        panel.portrait = newPortrait(back)
        panel.portrait:SetSize(70, 70)
        panel.portrait:SetPoint("CENTER", panel.art, "CENTER", 0, 0)
    end

    local function drawPanel(place)
        local saved, boss = state(), nil
        for _, candidate in ipairs(place.bosses) do
            if candidate.key == saved.boss then boss = candidate end
        end
        boss = boss or place.bosses[1]
        saved.boss = boss.key
        panel.back.text:SetText("< " .. (searched and searched ~= "" and L["Voltar para a busca"] or options.back))
        setArt(panel.art, place, 196, 74)
        panel.name:SetText(bossTitle(boss))
        panel.portrait:SetBoss(boss.npc)
        options.draw(place, boss)
        list:SetItems(place.bosses, true)
    end

    ---------------------------------------------------------------- a aba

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

    function frame.draw(resetScroll)
        local text, place = typed(), placeByKey[state().open or ""]
        if text ~= "" then
            -- escrever na busca sai do lugar aberto
            if place then state().open, place, searched = nil, nil, nil end
            ns.loadDropNames()
        end
        home:SetShown(place == nil)
        panel:SetShown(place ~= nil)
        frame.empty:Hide()
        if place then
            home.bar:Hide()
            drawPanel(place)
        else
            if resetScroll then home:SetVerticalScroll(0) end
            drawHome(text)
        end
    end

    function frame.hint()
        if placeByKey[state().open or ""] then return options.hints.open() end
        return typed() ~= "" and options.hints.search or options.hints.home
    end
    return frame
end

---------------------------------------------------------------- a aba Masmorras, com os dados de Dungeons.lua

local function saved()
    local options = ns.db.options
    options.dungeon = type(options.dungeon) == "table" and options.dungeon or {}
    return options.dungeon
end

function ns.buildDungeons(window)
    local frame
    local drops = window.guide.drops
    frame = ns.newJournal(window, {
        places = ns.DUNGEONS, state = saved, nameTop = -24,
        cardInfo = function(dungeon) return (L["Nível %d-%d · %d bosses"]):format(dungeon.low, dungeon.high, dungeon.count) end,
        back = L["Todas as masmorras"],
        hints = {
            home = L["Clique numa masmorra para ver os bosses e o loot."],
            search = L["Clique num resultado para abrir a masmorra nele."],
            open = function() return ns.DROPS_HINT end,
        },
        counts = function() return true end,
        draw = function(dungeon, boss)
            ns.placeDrops(frame.panel.box)
            drops:Show()
            frame.panel.info:SetText((L["%s · nível %d-%d · %d itens"]):format(dungeon.name, dungeon.low, dungeon.high, ns.drawDrops(boss)))
        end,
    })
    window.dungeons = frame
end
