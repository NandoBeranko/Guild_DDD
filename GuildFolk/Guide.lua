-- GuildFolk: a aba Raid. As raids em cartões e a busca vêm de Journal.lua; cada boss tem o resumo
-- da luta e o loot (Drops.lua). As partes do resumo abrem e fecham com um clique, e o que você fechou continua fechado.
local _, ns = ...
local L = ns.L
local ui = ns.ui

local GOLD = { 1, 0.82, 0 }
local WIDTH = 700 -- largura do texto
local PAGE_HEIGHT = 364
local PARTS = {
    { key = "sum", pt = "Resumo", en = "Summary", color = GOLD },
    { key = "tank", pt = "Tank", en = "Tank", color = { 0.44, 0.66, 1 } },
    { key = "heal", pt = "Cura", en = "Healing", color = { 0.44, 0.86, 0.48 } },
    { key = "dps", pt = "Dano", en = "Damage", color = { 1, 0.54, 0.44 } },
    { key = "alt", pt = "Onde os guias discordam", en = "Where guides disagree", color = { 0.80, 0.70, 0.95 } },
}

-- arte de cada raid no próprio jogo, como em DUNGEONS
local ART = { hyjal = 7963778, barrow = 7963774, onyxia = 1396589 }
-- número de cada boss no jogo (AllTheThings), para mostrar o modelo dele; nas lutas de grupo, um dos bosses
local NPC = {
    bandalar = 249790, decay = 250076, gloomlurker = 250070, gharalis = 250075, kathris = 250077, battalion = 250081,
    sylvestris = 257638, anara = 249787, minderel = 253861, stillwind = 250074, council = 250082, nythus = 250078,
    wildking = 250079, chillhowl = 259867, tangleclaw = 259904, amethrax = 259907, khalith = 259902, well = 259866,
    dellynar = 259911, ravus = 259905, sonya = 259912, umbrinoth = 259913, onyxia = 10184,
}
for _, raid in ipairs(ns.RAIDS) do
    raid.art = ART[raid.key]
    for _, boss in ipairs(raid.bosses) do boss.npc = NPC[boss.key] end
end

local guide, page, drops

-- O que a pessoa escolheu, guardado entre uma sessão e outra.
local function saved()
    local options = ns.db.options
    options.guide = type(options.guide) == "table" and options.guide or {}
    options.guide.closed = options.guide.closed or {}
    options.guide.lang = nil -- até a 0.15.0 o idioma do guia era escolhido num botão; agora segue o do jogo
    return options.guide
end
ns.guideOptions = saved

local LANG = ns.portuguese and "pt" or "en"

local function lootOpen() return saved().view == "loot" end

local function toggleClosed(key)
    local closed = saved().closed
    closed[key] = not closed[key] or nil
    ns.refreshUI()
end

local function arrow(closed) return closed and "+" or "-" end

local function buildPage()
    local back = guide.panel.box
    guide.video = ui.button(back, L["Copiar link do vídeo"], 156, 26, function()
        guide.video:Hide()
        page.copy.open(ns.BOSS_SITE .. guide.boss.url)
    end)
    guide.video:SetPoint("TOPLEFT", back, "TOPLEFT", 314, -58)

    guide.views = {}
    for index, view in ipairs({ { "sum", L["Resumo da Luta"] }, { "loot", "Loot" } }) do
        local b = ui.button(back, view[2], 140, 26, function()
            saved().view = view[1]
            page.copy:Hide()
            ns.refreshUI()
        end)
        b.key = view[1]
        b:SetPoint("TOPLEFT", back, "TOPLEFT", 16 + (index - 1) * 146, -58)
        guide.views[index] = b
    end
    drops = ns.buildDrops(back)
    guide.drops = drops

    page = ui.scrollArea(back, WIDTH + 14, PAGE_HEIGHT)
    page:SetPoint("TOPLEFT", back, "TOPLEFT", 16, -94)
    page.bar:SetPoint("TOPRIGHT", back, "TOPRIGHT", -8, -94)

    -- a caixa de copiar ocupa o lugar do botão enquanto está aberta
    page.copy = ui.copyBox(back, 230)
    page.copy:SetPoint("TOPLEFT", back, "TOPLEFT", 314, -57)
    page.copy:SetScript("OnHide", function()
        guide.video:SetShown(not lootOpen())
    end)

    page.parts = {}
    for index, part in ipairs(PARTS) do
        local head = CreateFrame("Button", nil, page.body)
        head:SetSize(WIDTH, 24)
        ui.box(head, 1, 1, 1, 0.05)
        local glow = ui.fill(head, "HIGHLIGHT", 1, 1, 1, 0.07)
        glow:SetAllPoints(head)
        head.sign = ui.label(head, "GameFontNormal", 14, "CENTER")
        head.sign:SetPoint("LEFT", head, "LEFT", 6, 0)
        head.title = ui.label(head, "GameFontNormal", 500)
        head.title:SetPoint("LEFT", head, "LEFT", 24, 0)
        head.title:SetTextColor(part.color[1], part.color[2], part.color[3])
        head:SetScript("OnClick", function() toggleClosed("part:" .. part.key) end)
        head.lines = {}
        page.parts[index] = head
    end
end

local function textLine(head, index)
    local line = head.lines[index]
    if not line then
        line = ui.label(page.body, "GameFontHighlight", WIDTH - 34)
        line:SetWordWrap(true)
        head.lines[index] = line
    end
    return line
end

local function drawPage(boss)
    local closed = saved().closed
    local text = boss[LANG]
    local y = 0
    for index, part in ipairs(PARTS) do
        local head, content = page.parts[index], text[part.key]
        if type(content) == "string" then content = { content } end
        local shut = closed["part:" .. part.key]
        head:SetShown(content ~= nil)
        for _, line in ipairs(head.lines) do line:Hide() end
        if content then
            head:ClearAllPoints()
            head:SetPoint("TOPLEFT", page.body, "TOPLEFT", 0, -y)
            head.sign:SetText(arrow(shut))
            head.title:SetText(part[LANG])
            y = y + 30
            if not shut then
                for slot, sentence in ipairs(content) do
                    local line = textLine(head, slot)
                    line:SetText((part.key == "sum" and "" or "• ") .. sentence)
                    line:ClearAllPoints()
                    line:SetPoint("TOPLEFT", page.body, "TOPLEFT", 24, -y)
                    line:Show()
                    y = y + math.ceil(line:GetStringHeight()) + 5
                end
                y = y + 5
            end
        end
    end
    page:SetContentHeight(y)
end

local function draw(raid, boss)
    if guide.boss ~= boss then
        guide.boss = boss
        page.copy:Hide()
        page:SetVerticalScroll(0)
    end
    local loot = lootOpen()
    for _, b in ipairs(guide.views) do
        local active = (b.key == "loot") == loot
        b.bg:SetColorTexture(active and 0.36 or 0.17, active and 0.29 or 0.17, active and 0.08 or 0.21, 1)
    end
    page:SetShown(not loot)
    page.bar:SetShown(not loot)
    ns.placeDrops(guide.panel.box)
    drops:SetShown(loot)
    guide.video:SetShown(not loot and not page.copy:IsShown())
    if loot then
        guide.panel.info:SetText((L["%s · %d jogadores · %d itens"]):format(raid.name, raid.size, ns.drawDrops(boss)))
    else
        guide.panel.info:SetText((L["%s · %d jogadores"]):format(raid.name, raid.size))
        drawPage(boss)
    end
end

function ns.buildGuide(window)
    guide = ns.newJournal(window, {
        places = ns.RAIDS, state = saved, nameTop = -14, draw = draw, counts = lootOpen,
        cardInfo = function(raid) return (L["%d jogadores · %d bosses"]):format(raid.size, raid.count) end,
        back = L["Todas as raids"],
        hints = {
            home = L["Clique numa raid para ver os bosses."],
            search = L["Clique num resultado para abrir a raid nele."],
            open = function() return lootOpen() and ns.DROPS_HINT or L["Clique num título para minimizar."] end,
        },
        onItem = function() saved().view = "loot" end,
    })
    window.guide = guide
    buildPage()
    guide.page = page
    guide:SetScript("OnHide", function() page.copy:Hide() end)
end
