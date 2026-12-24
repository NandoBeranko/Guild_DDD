-- Guild_DDD: a aba dos bosses. Tudo abre e fecha com um clique, e o que você fechou continua fechado.
local _, ns = ...
local L = ns.L
local ui = ns.ui

local GOLD = { 1, 0.82, 0 }
local WIDTH = 700 -- largura do texto
local PARTS = {
    { key = "sum", pt = "Resumo", en = "Summary", color = GOLD },
    { key = "tank", pt = "Tank", en = "Tank", color = { 0.44, 0.66, 1 } },
    { key = "heal", pt = "Cura", en = "Healing", color = { 0.44, 0.86, 0.48 } },
    { key = "dps", pt = "Dano", en = "Damage", color = { 1, 0.54, 0.44 } },
    { key = "alt", pt = "Onde os guias discordam", en = "Where guides disagree", color = { 0.80, 0.70, 0.95 } },
}

local guide, list, page
local draw

local bossByKey = {}
for _, raid in ipairs(ns.RAIDS) do
    for _, boss in ipairs(raid.bosses) do
        boss.raid = raid
        bossByKey[boss.key] = boss
    end
end

-- O que a pessoa escolheu, guardado entre uma sessão e outra.
local function saved()
    local options = ns.db.options
    options.guide = type(options.guide) == "table" and options.guide or { boss = ns.RAIDS[1].bosses[1].key }
    options.guide.closed = options.guide.closed or {}
    return options.guide
end

local function language()
    return saved().lang or (ns.portuguese and "pt" or "en")
end

local function toggleClosed(key)
    local closed = saved().closed
    closed[key] = not closed[key] or nil
    draw()
end

local function arrow(closed) return closed and "+" or "-" end

local function buildList()
    list = ui.scrollList(guide, 27, 17, function(row)
        row.sign = ui.label(row, "GameFontNormal", 14, "CENTER")
        row.sign:SetPoint("LEFT", row, "LEFT", 6, 0)
        row.title = ui.label(row, "GameFontNormal", 170)
        row.title:SetPoint("LEFT", row, "LEFT", 24, 0)
        row.name = ui.label(row, "GameFontHighlight", 190)
        row.name:SetPoint("LEFT", row, "LEFT", 24, 0)
        row.count = ui.label(row, "GameFontDisableSmall", 26, "RIGHT")
        row.count:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row:SetScript("OnClick", function(self)
            local item = self.item
            if item.raid then toggleClosed("raid:" .. item.raid.key) return end
            -- clicar no boss aberto minimiza o texto dele
            local options = saved()
            options.boss = options.boss ~= item.boss.key and item.boss.key or false
            page.copy:Hide()
            page:SetVerticalScroll(0)
            draw()
        end)
    end, function(row, item)
        local raid = item.raid
        row.sign:SetShown(raid ~= nil)
        row.title:SetShown(raid ~= nil)
        row.count:SetShown(raid ~= nil)
        row.name:SetShown(raid == nil)
        row.mark:SetShown(raid == nil and saved().boss == item.boss.key)
        if raid then
            row.sign:SetText(arrow(item.closed))
            row.title:SetText(raid.name)
            row.count:SetText(#raid.bosses)
        else
            row.name:SetText(item.boss.name)
        end
    end)
    list:SetPoint("TOPLEFT", guide, "TOPLEFT", 0, 0)
    list:SetSize(240, 27 * 17)
end

local function buildPage()
    local back = CreateFrame("Frame", nil, guide)
    back:SetPoint("TOPLEFT", guide, "TOPLEFT", 252, 0)
    back:SetSize(764, 468)
    ui.box(back, 0.03, 0.03, 0.04, 1)

    guide.hint = ui.label(back, "GameFontDisable", 400, "CENTER")
    guide.hint:SetPoint("CENTER", back, "CENTER", 0, 0)
    guide.hint:SetText(L["Clique num boss para ver a luta."])

    guide.name = ui.label(back, "GameFontNormalLarge", 420)
    guide.name:SetPoint("TOPLEFT", back, "TOPLEFT", 16, -14)
    guide.info = ui.label(back, "GameFontDisableSmall", 420)
    guide.info:SetPoint("TOPLEFT", back, "TOPLEFT", 16, -38)

    -- o cliente pode estar em inglês e a raid falar português: o idioma do guia é escolhido aqui
    guide.lang = ui.button(back, "", 90, 26, function()
        saved().lang = language() == "pt" and "en" or "pt"
        draw()
    end)
    guide.lang:SetPoint("TOPRIGHT", back, "TOPRIGHT", -176, -14)
    guide.video = ui.button(back, L["Copiar link do vídeo"], 156, 26, function()
        local boss = bossByKey[saved().boss]
        if not boss then return end
        guide.lang:Hide()
        guide.video:Hide()
        page.copy.open(ns.BOSS_SITE .. boss.url)
    end)
    guide.video:SetPoint("TOPRIGHT", back, "TOPRIGHT", -12, -14)

    page = CreateFrame("ScrollFrame", nil, back)
    page:SetPoint("TOPLEFT", back, "TOPLEFT", 16, -62)
    page:SetSize(WIDTH + 14, 396)
    page.body = CreateFrame("Frame", nil, page)
    page.body:SetSize(WIDTH + 14, 1)
    page:SetScrollChild(page.body)
    page.last = 0

    local bar = CreateFrame("Slider", nil, back)
    bar:SetOrientation("VERTICAL")
    bar:SetPoint("TOPRIGHT", back, "TOPRIGHT", -8, -62)
    bar:SetSize(8, 396)
    ui.box(bar, 0, 0, 0, 0.35)
    local thumb = bar:CreateTexture(nil, "ARTWORK")
    thumb:SetColorTexture(0.45, 0.45, 0.52, 1)
    thumb:SetSize(8, 44)
    bar:SetThumbTexture(thumb)
    bar:SetMinMaxValues(0, 0)
    bar:SetValueStep(1)
    bar:SetValue(0)
    bar:SetScript("OnValueChanged", function(_, value) page:SetVerticalScroll(value) end)
    page.bar = bar
    page:EnableMouseWheel(true)
    page:SetScript("OnMouseWheel", function(_, delta)
        bar:SetValue(math.max(0, math.min(page.last, page:GetVerticalScroll() - delta * 40)))
    end)

    -- a caixa de copiar ocupa o lugar dos dois botões enquanto está aberta
    page.copy = ui.copyBox(back, 340)
    page.copy:SetPoint("TOPRIGHT", back, "TOPRIGHT", -12, -13)
    page.copy:SetScript("OnHide", function()
        guide.lang:SetShown(saved().boss and true or false)
        guide.video:SetShown(saved().boss and true or false)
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
    local lang, closed = language(), saved().closed
    local text = boss[lang]
    guide.name:SetText(boss.name)
    guide.info:SetText((L["%s · %d jogadores · texto revisado em %s"]):format(boss.raid.name, boss.raid.size, ns.BOSS_REVIEWED))
    guide.lang.text:SetText(lang == "pt" and "English" or "Português")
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
            head.title:SetText(part[lang])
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
    page.body:SetHeight(math.max(1, y))
    page.last = math.max(0, math.ceil(y - 396))
    local position = math.min(page:GetVerticalScroll(), page.last)
    page.bar:SetMinMaxValues(0, page.last)
    page.bar:SetShown(page.last > 0)
    page.bar:SetValue(position)
    page:SetVerticalScroll(position)
end

function draw()
    local options = saved()
    local items = {}
    for _, raid in ipairs(ns.RAIDS) do
        local closed = options.closed["raid:" .. raid.key]
        items[#items + 1] = { raid = raid, closed = closed }
        if not closed then
            for _, boss in ipairs(raid.bosses) do items[#items + 1] = { boss = boss } end
        end
    end
    list:SetItems(items, true)
    local boss = bossByKey[options.boss]
    guide.hint:SetShown(not boss)
    if not boss then page.copy:Hide() end
    for _, part in ipairs({ guide.name, guide.info, page, page.bar }) do part:SetShown(boss ~= nil) end
    local buttons = boss ~= nil and not page.copy:IsShown()
    guide.lang:SetShown(buttons)
    guide.video:SetShown(buttons)
    if boss then drawPage(boss) end
end
ns.drawGuide = function() draw() end

function ns.buildGuide(window)
    guide = CreateFrame("Frame", nil, window)
    guide:SetPoint("TOPLEFT", window, "TOPLEFT", 12, -106)
    guide:SetSize(1016, 468)
    guide:Hide()
    window.guide = guide
    buildList()
    buildPage()
    guide.list, guide.page = list, page
    guide:SetScript("OnHide", function() page.copy:Hide() end)
end
