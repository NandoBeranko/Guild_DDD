-- GuildFolk: a janela e o atalho da guild.
local _, ns = ...
local L = ns.L

local WIDTH, HEIGHT = 1040, 620
local GOLD = { 1, 0.82, 0 }
local SOURCE_TEXT = {
    jogo = L["Profissão informada pelo jogo."],
    nota = L["Profissão tirada da nota da guild."],
    link = L["Receitas lidas na janela de profissão."],
}

local window
local POPUP_WIDTH, POPUP_GAP = 300, 6
local movedFrom -- lugar da janela antes de abrir espaço para o popup

local state = { tab = "chat", recipeFilter = "known", sourceFilter = nil, closed = {}, prof = nil, sort = "default", reverse = false, member = nil, memberProf = nil, recipe = nil }

---------------------------------------------------------------- peças básicas

local function fill(parent, layer, r, g, b, a)
    local texture = parent:CreateTexture(nil, layer)
    texture:SetColorTexture(r, g, b, a or 1)
    return texture
end

local function box(parent, r, g, b, a)
    local texture = fill(parent, "BACKGROUND", r, g, b, a)
    texture:SetAllPoints(parent)
    return texture
end

-- Uma linha de 1 unidade pode ter menos de 1 pixel na tela, conforme a escala da interface, e aí some
-- dependendo de onde cai. A espessura é sempre um número inteiro de pixels, no mínimo 1; o 1% a mais
-- garante que o arredondamento da posição nunca chegue a zero.
local lines = {}

local function fitLine(line)
    local _, screen = GetPhysicalScreenSize()
    local scale = line.frame:GetEffectiveScale()
    if not screen or screen <= 0 or not scale or scale <= 0 then return end
    local pixel = 768 / screen / scale
    local size = math.max(1, math.floor(1 / pixel + 0.5)) * pixel * 1.01
    if line.flat then line.texture:SetHeight(size) else line.texture:SetWidth(size) end
end

function ns.fitLines()
    for _, line in ipairs(lines) do fitLine(line) end
end

local function outline(frame, r, g, b, a)
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local line = fill(frame, "BORDER", r, g, b, a)
        if side == "TOP" or side == "BOTTOM" then
            line:SetPoint(side .. "LEFT", frame, side .. "LEFT", 0, 0)
            line:SetPoint(side .. "RIGHT", frame, side .. "RIGHT", 0, 0)
        else
            line:SetPoint("TOP" .. side, frame, "TOP" .. side, 0, 0)
            line:SetPoint("BOTTOM" .. side, frame, "BOTTOM" .. side, 0, 0)
        end
        lines[#lines + 1] = { texture = line, frame = frame, flat = side == "TOP" or side == "BOTTOM" }
        fitLine(lines[#lines])
    end
end

local function label(parent, font, width, justify)
    local text = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    text:SetJustifyH(justify or "LEFT")
    text:SetWordWrap(false)
    if width then text:SetWidth(width) end
    return text
end

local function button(parent, text, width, height, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, height or 24)
    b.bg = box(b, 0.17, 0.17, 0.21, 1)
    outline(b, 0.32, 0.32, 0.38, 1)
    local glow = fill(b, "HIGHLIGHT", 1, 1, 1, 0.08)
    glow:SetAllPoints(b)
    b.text = label(b, "GameFontHighlightSmall", nil, "CENTER")
    b.text:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.text:SetText(text)
    b:SetScript("OnClick", onClick)
    return b
end

local function classColor(class)
    local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if color then return color.r, color.g, color.b end
    return 0.9, 0.9, 0.9
end

local function profIcon(id)
    local texture = C_TradeSkillUI and ns.plain(ns.call(C_TradeSkillUI.GetTradeSkillTexture, id))
    if texture and texture ~= 0 and texture ~= "" then return texture end
    return "Interface\\Icons\\" .. ns.profById[id].icon
end

local function ago(hours)
    if not hours then return "Offline" end
    if hours < 1 then return L["Há menos de 1 h"] end
    if hours < 24 then return (L["Há %d h"]):format(hours) end
    local days = math.floor(hours / 24)
    if days < 60 then return days == 1 and L["Há 1 dia"] or (L["Há %d dias"]):format(days) end
    return (L["Há %d meses"]):format(math.floor(days / 30))
end

-- Lista com rolagem: só cria as linhas que cabem na tela.
local function scrollList(parent, rowHeight, visible, createRow, updateRow)
    local list = CreateFrame("Frame", nil, parent)
    list.visible = visible
    list.items, list.rows, list.offset = {}, {}, 0
    local bar = CreateFrame("Slider", nil, list)
    bar:SetOrientation("VERTICAL")
    bar:SetPoint("TOPRIGHT", list, "TOPRIGHT", 0, 0)
    bar:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", 0, 0)
    bar:SetWidth(8)
    box(bar, 0, 0, 0, 0.35)
    local thumb = bar:CreateTexture(nil, "ARTWORK")
    thumb:SetColorTexture(0.45, 0.45, 0.52, 1)
    thumb:SetSize(8, 44)
    bar:SetThumbTexture(thumb)
    bar:SetMinMaxValues(0, 0)
    bar:SetValueStep(1)
    bar:SetValue(0)

    function list:Draw()
        for i = 1, math.max(self.visible, #self.rows) do
            local item, row = i <= self.visible and self.items[i + self.offset] or nil, self.rows[i]
            if item and not row then
                row = CreateFrame("Button", nil, self)
                row:SetHeight(rowHeight - 1)
                row:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -(i - 1) * rowHeight)
                row:SetPoint("TOPRIGHT", self, "TOPRIGHT", -12, -(i - 1) * rowHeight)
                row.bg = box(row, 1, 1, 1, i % 2 == 0 and 0.025 or 0.05)
                local glow = fill(row, "HIGHLIGHT", 1, 1, 1, 0.07)
                glow:SetAllPoints(row)
                row.mark = fill(row, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 1)
                row.mark:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
                row.mark:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
                row.mark:SetWidth(2)
                row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
                createRow(row)
                self.rows[i] = row
            end
            if row then
                row.item = item
                row:SetShown(item ~= nil)
                if item then updateRow(row, item) end
            end
        end
    end
    function list:SetItems(items, keepPosition)
        self.items = items
        local last = math.max(0, #items - self.visible)
        self.offset = keepPosition and math.min(self.offset, last) or 0
        bar:SetMinMaxValues(0, last)
        bar:SetValue(self.offset)
        bar:SetShown(last > 0)
        self:Draw()
    end
    bar:SetScript("OnValueChanged", function(_, value)
        value = math.floor(value + 0.5)
        if value ~= list.offset then
            list.offset = value
            list:Draw()
        end
    end)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta)
        local _, last = bar:GetMinMaxValues()
        bar:SetValue(math.max(0, math.min(last, list.offset - delta * 3)))
    end)
    return list
end

-- Área com rolagem para conteúdo de altura livre. Quem usa posiciona a área e a barra (bar), desenha em body
-- e no fim chama SetContentHeight.
local function scrollArea(parent, width, height)
    local area = CreateFrame("ScrollFrame", nil, parent)
    area:SetSize(width, height)
    area.body = CreateFrame("Frame", nil, area)
    area.body:SetSize(width, 1)
    area:SetScrollChild(area.body)
    area.last = 0

    local bar = CreateFrame("Slider", nil, parent)
    bar:SetOrientation("VERTICAL")
    bar:SetSize(8, height)
    box(bar, 0, 0, 0, 0.35)
    local thumb = bar:CreateTexture(nil, "ARTWORK")
    thumb:SetColorTexture(0.45, 0.45, 0.52, 1)
    thumb:SetSize(8, 44)
    bar:SetThumbTexture(thumb)
    bar:SetMinMaxValues(0, 0)
    bar:SetValueStep(1)
    bar:SetValue(0)
    bar:SetScript("OnValueChanged", function(_, value) area:SetVerticalScroll(value) end)
    area.bar = bar
    area:EnableMouseWheel(true)
    area:SetScript("OnMouseWheel", function(_, delta)
        bar:SetValue(math.max(0, math.min(area.last, area:GetVerticalScroll() - delta * 40)))
    end)
    function area:SetContentHeight(content)
        self.body:SetHeight(math.max(1, content))
        self.last = math.max(0, math.ceil(content - height))
        local position = math.min(self:GetVerticalScroll(), self.last)
        bar:SetMinMaxValues(0, self.last)
        bar:SetShown(self.last > 0)
        bar:SetValue(position)
        self:SetVerticalScroll(position)
    end
    return area
end

ns.ui = { scrollArea = scrollArea, fill = fill, box = box, outline = outline, label = label, button = button, scrollList = scrollList, classColor = classColor, ago = ago }

---------------------------------------------------------------- ações

local function whisper(member)
    if not member or member.guid == ns.me then return end
    local send = ChatFrameUtil and ChatFrameUtil.SendTell or ChatFrame_SendTell
    if send then send(member.target) end
end

local function invite(member)
    if member and C_PartyInfo and C_PartyInfo.InviteUnit then C_PartyInfo.InviteUnit(member.target) end
end

local function insertLink(link)
    if ChatFrameUtil and ChatFrameUtil.InsertLink and ChatFrameUtil.InsertLink(link) then return end
    -- nenhum chat aberto para receber o link: usa o da nossa janela
    ns.showTab("chat")
    ns.chatInput:Insert(ns.chatInput:GetText():find("%S$") and " " .. link or link)
    ns.chatInput:SetFocus()
end
ns.ui.insertLink = insertLink

local function linkRecipe(id) insertLink(ns.recipeLink(id)) end

local function recipeTooltip(owner, id)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local ok = GameTooltip.SetRecipeResultItem and pcall(GameTooltip.SetRecipeResultItem, GameTooltip, id)
    if not ok or GameTooltip:NumLines() == 0 then
        if GameTooltip.SetSpellByID then pcall(GameTooltip.SetSpellByID, GameTooltip, id) end
    end
    GameTooltip:Show()
end

local function hideTooltip() GameTooltip:Hide() end

local function levelText(member)
    local race = member.race and C_CreatureInfo and ns.call(C_CreatureInfo.GetRaceInfo, member.race)
    race = race and ns.plain(race.raceName)
    if race and COMMUNITY_MEMBER_CHARACTER_INFO_FORMAT then
        return COMMUNITY_MEMBER_CHARACTER_INFO_FORMAT:format(member.level, race, member.className or "")
    end
    return (L["Nível %d %s"]):format(member.level, member.className or "")
end

-- Nome, cargo, nível, raça, classe e zona, como na janela original.
local function memberTooltip(owner, member, anchor)
    GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
    GameTooltip:SetText(member.name, classColor(member.class))
    if member.rank ~= "" then GameTooltip:AddLine(member.rank, GOLD[1], GOLD[2], GOLD[3]) end
    GameTooltip:AddLine(levelText(member), 1, 1, 1)
    local where = member.online and member.zone or ago(member.away)
    if where ~= "" then GameTooltip:AddLine(where, 1, 1, 1) end
    if member.note ~= "" then GameTooltip:AddLine(L["Nota: "] .. member.note, 0.7, 0.7, 0.7, true) end
    if member.officerNote ~= "" then GameTooltip:AddLine(L["Nota de oficial: "] .. member.officerNote, 0.7, 0.7, 0.7, true) end
    GameTooltip:Show()
end
ns.ui.memberTooltip, ns.ui.hideTooltip = memberTooltip, hideTooltip

local function selectMember(guid, prof)
    if state.tab == "chat" then ns.showTab("members") end
    if guid ~= state.member then window.detail.search:SetText("") end
    state.member, state.memberProf = guid, prof
    window.detailRecipes.offset = 0
    ns.refreshUI()
end

---------------------------------------------------------------- dados das listas

ns.selectMember = selectMember

-- A ficha aberta: no chat é a que fica ao lado da janela, nas outras abas é a coluna da direita.
local function openEntry()
    if state.tab == "chat" then return state.card and ns.roster[state.card], window.card end
    return state.member and ns.roster[state.member], window.detail
end

-- Clique num nome do chat: abre a ficha ao lado, sem sair do chat. Clicar de novo fecha.
function ns.openCard(guid, keep)
    state.card = (keep or state.card ~= guid) and guid or nil
    ns.refreshUI()
end

-- O popup da receita abre à direita da janela. Clicar de novo na mesma receita fecha.
-- "missing" diz que quem está na ficha não sabe a receita: aí o popup mostra onde conseguir.
local function openRecipe(id, prof, missing)
    if state.recipe == id then id = nil end
    state.recipe, state.recipeProf, state.recipeMissing = id, prof, missing
    window.popup.setTimes(1)
    ns.refreshUI()
end

local function matches(member, profs, search)
    if search == "" then return true end
    if ns.fold(member.name):find(search, 1, true) or ns.fold(member.note):find(search, 1, true)
        or ns.fold(member.zone):find(search, 1, true) then return true end
    for _, prof in ipairs(profs) do
        if ns.fold(ns.profById[prof.id].name):find(search, 1, true) then return true end
    end
    return false
end

local function skillIn(row, id)
    local best = -1
    for _, prof in ipairs(row.profs) do
        if (id and prof.id == id) or (not id and not ns.profById[prof.id].secondary) then best = math.max(best, prof.skill) end
    end
    return best
end

local SORTERS = {
    default = function() return 0 end, -- empata tudo: sobra a ordem de ns.memberOrder
    name = function(row) return ns.fold(row.member.name) end,
    level = function(row) return -row.member.level end,
    skill = function(row) return -skillIn(row, state.prof) end,
    status = function(row) return row.member.online and -1 or (row.member.away or 1e9) end,
}

local function memberRows(search, onlineOnly)
    local rows, counts, total = {}, {}, 0
    for _, guid in ipairs(ns.order) do
        local member = ns.roster[guid]
        if member.online or not onlineOnly then
            local profs = ns.professionsOf(guid)
            total = total + 1
            local has = state.prof == nil
            for _, prof in ipairs(profs) do
                counts[prof.id] = (counts[prof.id] or 0) + 1
                if prof.id == state.prof then has = true end
            end
            if has and matches(member, profs, search) then rows[#rows + 1] = { member = member, profs = profs } end
        end
    end
    local value = SORTERS[state.sort]
    for _, row in ipairs(rows) do row.key = value(row) end
    table.sort(rows, function(a, b)
        if a.key ~= b.key then
            if state.reverse then return a.key > b.key end
            return a.key < b.key
        end
        return ns.memberOrder(a.member, b.member)
    end)
    return rows, counts, total
end

local function recipeRows(index, search, onlineOnly)
    local rows, counts, total = {}, {}, 0
    for id, entry in pairs(index) do
        if entry.online > 0 or not onlineOnly then
            total = total + 1
            counts[entry.prof] = (counts[entry.prof] or 0) + 1
            if state.prof == nil or state.prof == entry.prof then
                local info = ns.recipeInfo(id)
                if search == "" or info.search:find(search, 1, true) then
                    rows[#rows + 1] = { id = id, info = info, entry = entry }
                end
            end
        end
    end
    table.sort(rows, function(a, b)
        if a.info.search ~= b.info.search then return a.info.search < b.info.search end
        return a.id < b.id
    end)
    return rows, counts, total
end

---------------------------------------------------------------- construção da janela

local function buildHeader()
    local header = CreateFrame("Frame", nil, window)
    header:SetPoint("TOPLEFT", window, "TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", window, "TOPRIGHT", -1, -1)
    header:SetHeight(56)
    box(header, 0.10, 0.10, 0.13, 1)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function()
        movedFrom = nil
        window.dragging = true
        ns.closeSecureMenu()
        window:StartMoving()
    end)
    header:SetScript("OnDragStop", function()
        window:StopMovingOrSizing()
        local point, _, relative, x, y = window:GetPoint(1)
        ns.db.options.position = { point, relative, x, y }
        window.dragging = nil
        ns.shopMoved()
    end)

    window.title = label(header, "GameFontNormalLarge", 420)
    window.title:SetPoint("TOPLEFT", header, "TOPLEFT", 16, -11)
    window.subtitle = label(header, "GameFontDisableSmall", 420)
    window.subtitle:SetPoint("TOPLEFT", header, "TOPLEFT", 16, -34)
    window.version = label(header, "GameFontDisableSmall", 70, "CENTER")
    window.version:SetPoint("TOP", header, "TOP", 0, -21)
    window.version:SetText("V." .. ns.VERSION)

    local close = button(header, "X", 26, 26, function() window:Hide() end)
    close:SetPoint("TOPRIGHT", header, "TOPRIGHT", -14, -15)
end

local SEARCH_WIDTH = 160

local function buildToolbar()
    window.tabs = {}
    local left = 12
    for index, tab in ipairs({ { "chat", "Chat", 78 }, { "members", L["Profissões"], 98 }, { "recipes", L["Quem faz?"], 94 },
        { "bosses", "Raid", 62 }, { "dungeons", L["Masmorras"], 98 } }) do
        local b = button(window, tab[2], tab[3], 28, function()
            ns.showTab(tab[1])
        end)
        b:SetPoint("TOPLEFT", window, "TOPLEFT", left, -68)
        left = left + tab[3] + 5
        b.key = tab[1]
        window.tabs[index] = b
    end

    local search = CreateFrame("EditBox", nil, window)
    search:SetSize(SEARCH_WIDTH, 28)
    search:SetPoint("TOPLEFT", window, "TOPLEFT", left + 3, -68)
    search:SetFontObject("GameFontHighlightSmall")
    search:SetTextInsets(10, 10, 0, 0)
    search:SetAutoFocus(false)
    search:SetMaxLetters(40)
    box(search, 0.03, 0.03, 0.04, 1)
    outline(search, 0.32, 0.32, 0.38, 1)
    search.hint = label(search, "GameFontDisableSmall")
    search.hint:SetPoint("LEFT", search, "LEFT", 10, 0)
    search.hint:SetPoint("RIGHT", search, "RIGHT", -6, 0)
    search:SetScript("OnTextChanged", function(self)
        self.hint:SetShown(self:GetText() == "")
        ns.refreshUI(true)
    end)
    search:SetScript("OnEscapePressed", function(self)
        self:SetText("")
        self:ClearFocus()
    end)
    search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    window.search = search

    window.onlineButton = button(window, L["Só online"], 84, 28, function()
        ns.db.options.onlineOnly = not ns.db.options.onlineOnly
        ns.refreshUI(true)
    end)
    window.onlineButton:SetPoint("TOPLEFT", window, "TOPLEFT", 634, -68)
end

local function buildSidebar()
    local side = CreateFrame("Frame", nil, window)
    side:SetPoint("TOPLEFT", window, "TOPLEFT", 12, -106)
    side:SetSize(160, 470)
    window.side = side
    window.filters = {}
    local entries = { { name = L["Todas"] } }
    for _, prof in ipairs(ns.PROFESSIONS) do entries[#entries + 1] = prof end
    for index, prof in ipairs(entries) do
        local b = CreateFrame("Button", nil, side)
        b:SetSize(160, 30)
        b.bg = box(b, 1, 1, 1, 0.04)
        local glow = fill(b, "HIGHLIGHT", 1, 1, 1, 0.07)
        glow:SetAllPoints(b)
        b.name = label(b, "GameFontHighlightSmall", 94)
        b.name:SetText(prof.name)
        if prof.id then
            b.icon = b:CreateTexture(nil, "ARTWORK")
            b.icon:SetSize(20, 20)
            b.icon:SetPoint("LEFT", b, "LEFT", 7, 0)
            b.icon:SetTexture(profIcon(prof.id))
            b.name:SetPoint("LEFT", b, "LEFT", 34, 0)
        else
            b.name:SetPoint("LEFT", b, "LEFT", 10, 0)
        end
        b.count = label(b, "GameFontDisableSmall", 30, "RIGHT")
        b.count:SetPoint("RIGHT", b, "RIGHT", -8, 0)
        b.prof = prof.id
        b:SetScript("OnClick", function()
            state.prof = prof.id
            state.sort, state.reverse = prof.id and "skill" or "default", false
            ns.refreshUI(true)
        end)
        window.filters[index] = b
    end
end

local COLUMNS = {
    { key = "name", text = L["Nome"], x = 12, width = 160 },
    { key = "level", text = L["Nv"], x = 176, width = 26 },
    { key = "skill", text = L["Profissões"], x = 210, width = 180 },
    { key = "status", text = L["Onde está / visto"], x = 398, width = 130 },
}

local function buildMemberList()
    window.columns = {}
    for index, column in ipairs(COLUMNS) do
        local b = CreateFrame("Button", nil, window)
        b:SetSize(column.width, 18)
        b:SetPoint("TOPLEFT", window, "TOPLEFT", 184 + column.x, -104)
        b.text = label(b, "GameFontNormalSmall", column.width)
        b.text:SetPoint("LEFT", b, "LEFT", 0, 0)
        b.text:SetText(column.text)
        b:SetScript("OnClick", function()
            if state.sort == column.key then state.reverse = not state.reverse
            else state.sort, state.reverse = column.key, false end
            ns.refreshUI(true)
        end)
        window.columns[index] = b
    end

    window.list = scrollList(window, 30, 15, function(row)
        row.dot = fill(row, "ARTWORK", 0.3, 0.9, 0.4, 1)
        row.dot:SetSize(4, 14)
        row.dot:SetPoint("LEFT", row, "LEFT", 5, 0)
        row.name = label(row, "GameFontHighlight", 160)
        row.name:SetPoint("LEFT", row, "LEFT", 14, 0)
        row.level = label(row, "GameFontHighlightSmall", 28)
        row.level:SetPoint("LEFT", row, "LEFT", 178, 0)
        row.where = label(row, "GameFontDisableSmall", 128)
        row.where:SetPoint("LEFT", row, "LEFT", 400, 0)
        row.none = label(row, "GameFontDisableSmall", 180)
        row.none:SetPoint("LEFT", row, "LEFT", 212, 0)
        row.none:SetText(L["ainda sem informação"])
        row.profs = {}
        for slot = 1, 3 do
            local icon = row:CreateTexture(nil, "ARTWORK")
            icon:SetSize(18, 18)
            icon:SetPoint("LEFT", row, "LEFT", 212 + (slot - 1) * 60, 0)
            local skill = label(row, "GameFontHighlightSmall", 34)
            skill:SetPoint("LEFT", row, "LEFT", 234 + (slot - 1) * 60, 0)
            row.profs[slot] = { icon = icon, skill = skill }
        end
        row:SetScript("OnClick", function(self, mouse)
            if mouse == "RightButton" then ns.openMemberMenu(self.item.member)
            else selectMember(self.item.member.guid, state.prof) end
        end)
    end, function(row, item)
        local member = item.member
        local r, g, b = classColor(member.class)
        local dim = member.online and 1 or 0.55
        row.name:SetText(member.name)
        row.name:SetTextColor(r * dim, g * dim, b * dim)
        row.level:SetText(member.level > 0 and member.level or "")
        row.where:SetText(member.online and member.zone or ago(member.away))
        row.dot:SetShown(member.online)
        row.mark:SetShown(state.member == member.guid)
        -- a profissão filtrada aparece primeiro
        local shown = {}
        for _, prof in ipairs(item.profs) do
            if prof.id == state.prof then table.insert(shown, 1, prof) else shown[#shown + 1] = prof end
        end
        row.none:SetShown(#shown == 0)
        for slot, cell in ipairs(row.profs) do
            local prof = shown[slot]
            cell.icon:SetShown(prof ~= nil)
            cell.skill:SetShown(prof ~= nil)
            if prof then
                cell.icon:SetTexture(profIcon(prof.id))
                cell.icon:SetAlpha(dim)
                cell.skill:SetText(prof.skill > 0 and prof.skill or "")
            end
        end
    end)
    window.list:SetPoint("TOPLEFT", window, "TOPLEFT", 184, -124)
    window.list:SetSize(542, 450)
end

local function buildRecipeList()
    window.recipes = scrollList(window, 30, 15, function(row)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(22, 22)
        row.icon:SetPoint("LEFT", row, "LEFT", 8, 0)
        row.name = label(row, "GameFontHighlight", 250)
        row.name:SetPoint("LEFT", row, "LEFT", 38, 0)
        row.prof = label(row, "GameFontDisableSmall", 110)
        row.prof:SetPoint("LEFT", row, "LEFT", 296, 0)
        row.count = label(row, "GameFontHighlightSmall", 112, "RIGHT")
        row.count:SetPoint("RIGHT", row, "RIGHT", -8, 0)
        row:SetScript("OnClick", function(self)
            if IsShiftKeyDown() then linkRecipe(self.item.id) return end
            openRecipe(self.item.id, self.item.entry.prof)
        end)
        row:SetScript("OnEnter", function(self) recipeTooltip(self, self.item.id) end)
        row:SetScript("OnLeave", hideTooltip)
    end, function(row, item)
        row.icon:SetTexture(item.info.icon or profIcon(item.entry.prof))
        row.name:SetText(item.info.name)
        row.prof:SetText(ns.profById[item.entry.prof].name)
        row.count:SetText((L["%d online de %d"]):format(item.entry.online, #item.entry.makers))
        row.mark:SetShown(state.recipe == item.id)
    end)
    window.recipes:SetPoint("TOPLEFT", window, "TOPLEFT", 184, -106)
    window.recipes:SetSize(542, 450)
    window.recipes:Hide()

    window.empty = label(window, "GameFontDisable", 440, "CENTER")
    window.empty:SetWordWrap(true)
    window.empty:SetPoint("TOPLEFT", window, "TOPLEFT", 235, -270)
end

local ENTRY_WIDTH, BUTTON_GAP, RANK_BOX = 262, 6, 196

-- Caixa de seleção do cargo, como na janela original: mostra o atual e abre a lista ao clicar.
local function rankSelect(entry)
    local b = button(entry, "", RANK_BOX, 24, function(self) ns.openSecureMenu("rank", self) end)
    b.bg:SetColorTexture(0.03, 0.03, 0.04, 1)
    b.text:ClearAllPoints()
    b.text:SetPoint("LEFT", b, "LEFT", 10, 0)
    b.text:SetWidth(RANK_BOX - 36)
    b.text:SetJustifyH("LEFT")
    -- seta para baixo
    for line = 0, 4 do
        local part = fill(b, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 1)
        part:SetSize(9 - line * 2, 1)
        part:SetPoint("TOP", b, "TOPRIGHT", -14, -10 - line)
    end
    b.title = label(b, "GameFontNormalSmall")
    b.title:SetPoint("LEFT", b, "LEFT", RANK_BOX - ENTRY_WIDTH, 0)
    b.title:SetText(L["Cargo"] .. ":")
    return b
end

-- Notas que estão indo para o servidor: a caixa já mostra o texto novo enquanto ele não responde.
local sentNotes = {}

local function noteText(member, field) return sentNotes[member.guid .. field] or member[field] end

local function saveNote(input)
    local guid, field, text = input.guid, input.field, strtrim(input:GetText())
    local member = ns.roster[guid]
    if member and text ~= noteText(member, field) then
        local key = guid .. field
        sentNotes[key] = text
        ns.call(C_GuildInfo.SetNote, guid, text, field == "note")
        ns.confirmLater(guid, function(now)
            if sentNotes[key] ~= text then return true end -- já mandou outra por cima
            sentNotes[key] = nil
            ns.refreshUI()
            return not now or now[field] == text
        end, (L["A nota de %s não mudou. O jogo não aceitou."]):format(member.name))
    end
    input:ClearFocus()
end

-- Nota da pessoa: quem pode mexer vê uma caixa e digita direto nela, os outros veem só o texto.
local function noteField(entry, field)
    local public = field == "note"
    local input = CreateFrame("EditBox", nil, entry)
    input.field = field
    input:SetSize(ENTRY_WIDTH, 26)
    input:SetFontObject("GameFontHighlightSmall")
    input:SetTextInsets(8, 8, 0, 0)
    input:SetAutoFocus(false)
    input:SetMaxLetters(31)
    box(input, 0.03, 0.03, 0.04, 1)
    outline(input, 0.32, 0.32, 0.38, 1)
    input.title = label(input, "GameFontNormalSmall")
    input.title:SetPoint("BOTTOMLEFT", input, "TOPLEFT", 0, 4)
    input.title:SetText((public and L["Nota"] or L["Nota de oficial"]) .. ":")
    input.help = label(input, "GameFontDisableSmall", 160, "RIGHT")
    input.help:SetPoint("BOTTOMRIGHT", input, "TOPRIGHT", 0, 4)
    input.help:SetText(L["Enter salva, Esc cancela"])
    input.help:Hide()
    input.hint = label(input, "GameFontDisableSmall", ENTRY_WIDTH - 16)
    input.hint:SetPoint("LEFT", input, "LEFT", 8, 0)
    input.hint:SetText(public and GUILD_NOTE_EDITLABEL or GUILD_OFFICERNOTE_EDITLABEL)
    input.readOnly = label(entry, "GameFontHighlightSmall", ENTRY_WIDTH)
    function input.update()
        input.hint:SetShown(not input.editing and input:GetText() == "")
        input.help:SetShown(input.editing and true or false)
    end
    input:SetScript("OnTextChanged", input.update)
    input:SetScript("OnEnterPressed", saveNote)
    input:SetScript("OnEscapePressed", function() input:ClearFocus() end)
    input:SetScript("OnEditFocusGained", function()
        input.editing = true
        input.update()
    end)
    -- saiu sem apertar Enter: volta a nota que vale
    input:SetScript("OnEditFocusLost", function()
        input.editing = nil
        local member = ns.roster[input.guid]
        input:SetText(member and noteText(member, field) or "")
        input.update()
    end)
    return input
end

-- O que as duas fichas têm em comum.
local function buildActions(entry)
    entry.whisper = button(entry, L["Sussurrar"], 128, 24, function() whisper((openEntry())) end)
    entry.invite = button(entry, L["Convidar pro grupo"], 128, 24, function() invite((openEntry())) end)
    entry.rankBox = rankSelect(entry)
    entry.notes = { noteField(entry, "note"), noteField(entry, "officerNote") }
    entry.remove = button(entry, L["Remover"], 128, 24, function(self) ns.openSecureMenu("remove", self) end)
end

local function buildDetail()
    local detail = CreateFrame("Frame", nil, window)
    detail:SetPoint("TOPLEFT", window, "TOPLEFT", 738, -68)
    detail:SetSize(290, 508)
    box(detail, 0.10, 0.10, 0.13, 1)
    window.detail = detail

    detail.hint = label(detail, "GameFontDisable", 230, "CENTER")
    detail.hint:SetWordWrap(true)
    detail.hint:SetPoint("CENTER", detail, "CENTER", 0, 0)

    detail.name = label(detail, "GameFontNormalLarge")
    detail.line1 = label(detail, "GameFontHighlightSmall", 262)
    detail.line1:SetPoint("TOPLEFT", detail, "TOPLEFT", 14, -40)
    buildActions(detail)

    detail.profs = {}
    for slot = 1, 5 do
        local b = CreateFrame("Button", nil, detail)
        b:SetSize(262, 34)
        b.bg = box(b, 1, 1, 1, 0.05)
        local glow = fill(b, "HIGHLIGHT", 1, 1, 1, 0.07)
        glow:SetAllPoints(b)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(20, 20)
        b.icon:SetPoint("LEFT", b, "LEFT", 6, 0)
        b.name = label(b, "GameFontHighlightSmall", 128)
        b.name:SetPoint("LEFT", b, "LEFT", 33, 1)
        b.skill = label(b, "GameFontHighlightSmall", 90, "RIGHT")
        b.skill:SetPoint("RIGHT", b, "RIGHT", -8, 1)
        b.bar = fill(b, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 0.9)
        b.bar:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
        b.bar:SetHeight(2)
        b:SetScript("OnClick", function(self)
            if state.memberProf ~= self.prof.id then detail.search:SetText("") end
            state.memberProf = self.prof.id
            window.detailRecipes.offset = 0
            ns.refreshUI()
        end)
        detail.profs[slot] = b
    end

    detail.section = label(detail, "GameFontNormalSmall", 262)
    detail.note = label(detail, "GameFontDisableSmall", 258)
    detail.note:SetWordWrap(true)
    detail.note:SetJustifyV("TOP")
end

local CARD_WIDTH = 290

-- Ficha que abre ao lado do chat, como a da janela original.
local function buildCard()
    local card = CreateFrame("Frame", nil, window)
    card:Hide()
    card:SetWidth(CARD_WIDTH)
    card:SetPoint("TOPLEFT", window, "TOPRIGHT", POPUP_GAP, 0)
    card:EnableMouse(true)
    box(card, 0.06, 0.06, 0.08, 0.97)
    outline(card, 0.35, 0.30, 0.12, 1)
    card.name = label(card, "GameFontNormalLarge", 230)
    card.name:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -14)
    card.line1 = label(card, "GameFontHighlightSmall", 262)
    card.line1:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -40)
    card.close = button(card, "X", 22, 22, function() ns.openCard(nil) end)
    card.close:SetPoint("TOPRIGHT", card, "TOPRIGHT", -8, -8)
    card.rows = {}
    for index = 1, 3 do card.rows[index] = label(card, "GameFontHighlightSmall", 262) end
    buildActions(card)
    card.professions = button(card, L["Ver profissões"], 128, 24, function() selectMember(state.card) end)
    card.professions.bg:SetColorTexture(0.36, 0.29, 0.08, 1)
    window.card = card
end

-- A etiqueta colorida que diz de onde a receita vem.
local function sourceTag(parent)
    local tag = CreateFrame("Frame", nil, parent)
    tag:SetSize(60, 17)
    tag.bg = box(tag, 1, 1, 1, 0.12)
    tag.text = label(tag, "GameFontHighlightSmall", nil, "CENTER")
    tag.text:SetPoint("CENTER", tag, "CENTER", 0, 0)
    function tag:Set(kind)
        local info = ns.SOURCE_KINDS[kind]
        local r, g, b = info.color[1], info.color[2], info.color[3]
        self.text:SetText(info.name)
        self.text:SetTextColor(r, g, b)
        self.bg:SetColorTexture(r, g, b, 0.14)
        self:SetWidth(math.ceil(self.text:GetStringWidth()) + 12)
    end
    return tag
end

-- Painel das receitas da pessoa. Abre à direita da janela, na altura dela.
local PANEL_WIDTH, PANEL_ROW = 316, 26

local function buildRecipePanel()
    local detail = window.detail
    local panel = CreateFrame("Frame", nil, window)
    panel:SetPoint("TOPLEFT", window, "TOPRIGHT", POPUP_GAP, 0)
    panel:SetSize(PANEL_WIDTH, HEIGHT)
    panel:Hide()
    panel:EnableMouse(true)
    box(panel, 0.08, 0.08, 0.11, 0.98)
    outline(panel, 0.35, 0.30, 0.12, 1)
    window.recipePanel = panel

    panel.title = label(panel, "GameFontNormal", 256)
    panel.title:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -11)
    panel.close = button(panel, "X", 22, 22, function()
        state.member, state.memberProf = nil, nil
        ns.refreshUI()
    end)
    panel.close:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -10, -7)
    panel.note = label(panel, "GameFontDisable", 280)
    panel.note:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, -108)
    panel.note:SetText(L["Nenhuma receita encontrada."])
    detail.filters = {}
    for index, key in ipairs({ "known", "missing" }) do
        local b = button(panel, "", 144, 24, function()
            state.recipeFilter = key
            window.detailRecipes.offset = 0
            ns.refreshUI()
        end)
        b.key = key
        b:SetPoint("TOPLEFT", panel, "TOPLEFT", 12 + (index - 1) * 148, -36)
        detail.filters[index] = b
    end

    -- só em "Não sabe": mostra as receitas de uma origem de cada vez
    detail.sources = {}
    local left = 12
    for index, filter in ipairs({ { nil, 46 }, { "vendor", 65 }, { "trainer", 65 }, { "quest", 54 }, { "drop", 46 } }) do
        local key, width = filter[1], filter[2]
        local b = button(panel, key and ns.SOURCE_KINDS[key].name or L["Todas"], width, 22, function()
            state.sourceFilter = key
            window.detailRecipes.offset = 0
            ns.refreshUI()
        end)
        b.key = key
        b:SetPoint("TOPLEFT", panel, "TOPLEFT", left, -64)
        left = left + width + 4
        detail.sources[index] = b
    end

    local search = CreateFrame("EditBox", nil, panel)
    search:SetSize(292, 26)
    search:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -66)
    search:SetFontObject("GameFontHighlightSmall")
    search:SetTextInsets(8, 8, 0, 0)
    search:SetAutoFocus(false)
    search:SetMaxLetters(40)
    box(search, 0.03, 0.03, 0.04, 1)
    outline(search, 0.32, 0.32, 0.38, 1)
    search.hint = label(search, "GameFontDisableSmall")
    search.hint:SetPoint("LEFT", search, "LEFT", 8, 0)
    search.hint:SetText(L["Buscar receita pelo nome"])
    search:SetScript("OnTextChanged", function(self)
        self.hint:SetShown(self:GetText() == "")
        window.detailRecipes.offset = 0
        ns.refreshUI()
    end)
    search:SetScript("OnEscapePressed", function(self)
        self:SetText("")
        self:ClearFocus()
    end)
    search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    detail.search = search

    -- receitas do membro selecionado
    local recipes = scrollList(panel, PANEL_ROW, math.floor((HEIGHT - 110) / PANEL_ROW), function(row)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(21, 21)
        row.icon:SetPoint("LEFT", row, "LEFT", 14, 0)
        row.name = label(row, "GameFontHighlight", 232)
        row.name:SetPoint("LEFT", row, "LEFT", 42, 0)
        row.title = label(row, "GameFontNormal", 262)
        row.title:SetPoint("LEFT", row, "LEFT", 6, 0)
        row.tag = sourceTag(row)
        row.tag:SetPoint("RIGHT", row, "RIGHT", -5, 0)
        row:SetScript("OnClick", function(self)
            if self.item.title then
                state.closed[self.item.title] = not self.item.closed or nil
                ns.refreshUI()
                return
            end
            local id = self.item.info.id
            if IsShiftKeyDown() then linkRecipe(id) return end
            openRecipe(id, state.memberProf, not self.item.known)
        end)
        row:SetScript("OnEnter", function(self)
            if self.item.info then recipeTooltip(self, self.item.info.id) end
        end)
        row:SetScript("OnLeave", hideTooltip)
    end, function(row, item)
        local info, known = item.info, item.known
        row.title:SetShown(info == nil)
        row.icon:SetShown(info ~= nil)
        row.name:SetShown(info ~= nil)
        row.tag:SetShown(item.source ~= nil)
        if not info then
            row.bg:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.10)
            row.title:SetText(("%s  %s (%d)"):format(item.closed and "+" or "-", item.title, item.count))
            row.mark:Hide()
            return
        end
        row.bg:SetColorTexture(1, 1, 1, 0.03)
        row.icon:SetTexture(info.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        row.icon:SetAlpha(known and 1 or 0.45)
        row.name:SetText(info.name)
        if known then row.name:SetTextColor(1, 1, 1) else row.name:SetTextColor(0.6, 0.6, 0.6) end
        row.mark:SetShown(state.recipe == info.id)
        if item.source then row.tag:Set(item.source) end
        row.name:SetWidth(item.source and 228 - row.tag:GetWidth() or 232)
    end)
    recipes:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -100)
    recipes:SetSize(292, recipes.visible * PANEL_ROW)
    window.detailRecipes = recipes
end

-- Popup da receita: o que é preciso para fazer e quem faz.
local function closeRecipe()
    state.recipe = nil
    ns.refreshUI()
end

-- A parte "Onde conseguir": peças soltas, que drawWhere enche e empilha conforme as origens da receita.
local WHERE_BLOCKS, WHERE_PLACES = 3, 5

local function buildWhere(popup)
    local where = CreateFrame("Frame", nil, popup)
    where:SetSize(272, 40)
    where:SetPoint("TOPLEFT", popup, "TOPLEFT", 14, -64)
    where.title = label(where, "GameFontNormalSmall", 272)
    where.title:SetPoint("TOPLEFT", where, "TOPLEFT", 0, 0)
    where.title:SetText(L["Onde conseguir"])
    where.box = CreateFrame("Frame", nil, where)
    where.box:SetPoint("TOPLEFT", where, "TOPLEFT", 0, -18)
    where.box:SetSize(272, 40)
    box(where.box, 1, 1, 1, 0.04)
    outline(where.box, 0.22, 0.22, 0.27, 1)
    where.blocks, where.places = {}, {}
    for index = 1, WHERE_BLOCKS do
        local block = { tag = sourceTag(where.box), text = label(where.box, "GameFontHighlightSmall", 180), note = label(where.box, "GameFontHighlightSmall", 252) }
        block.text:SetWordWrap(true)
        block.note:SetWordWrap(true)
        block.note:SetTextColor(0.75, 0.75, 0.78)
        where.blocks[index] = block
    end
    for index = 1, WHERE_PLACES do
        local row = CreateFrame("Frame", nil, where.box)
        row:SetSize(252, 32)
        row.line = fill(row, "ARTWORK", 1, 1, 1, 0.07)
        row.line:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
        row.line:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, 0)
        row.line:SetHeight(1)
        row.name = label(row, "GameFontHighlightSmall", 150)
        row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -4)
        row.spot = label(row, "GameFontDisableSmall", 150)
        row.spot:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -18)
        row.mark = button(row, L["Marcar no mapa"], 98, 22, function() ns.markOnMap(row.place) end)
        row.mark:SetPoint("RIGHT", row, "RIGHT", 0, -1)
        where.places[index] = row
    end
    where.auction = button(where, L["Procurar a receita na casa de leilões"], 272, 24, function() ns.shopRecipe(where.item, where.itemName) end)
    popup.where = where
end

-- Devolve a altura que ocupou.
local function drawWhere(where, id)
    local found = ns.whereToGet(id)
    local y, rows = 8, 0
    for index, block in ipairs(where.blocks) do
        local data = found and found.blocks[index] or index == 1 and not found and { kind = "unknown", text = L["Origem ainda desconhecida."], places = {}, extra = 0 }
        for _, part in pairs(block) do part:SetShown(data and true or false) end
        if data then
            if index > 1 then y = y + 6 end
            block.tag:Set(data.kind)
            block.tag:ClearAllPoints()
            block.tag:SetPoint("TOPLEFT", where.box, "TOPLEFT", 10, -y)
            local space = 244 - block.tag:GetWidth()
            block.text:SetWidth(space)
            block.text:SetText(data.text)
            block.text:ClearAllPoints()
            block.text:SetPoint("TOPLEFT", where.box, "TOPLEFT", 262 - space, -y - 2)
            y = y + math.max(20, block.text:GetStringHeight() + 6)
            local note = data.note
            if index == 1 and found and found.otherSide then
                note = L["Só a outra facção consegue. Tente a casa de leilões."] .. (note and " " .. note or "")
            end
            block.note:SetShown(note ~= nil)
            if note then
                block.note:SetText(note)
                block.note:ClearAllPoints()
                block.note:SetPoint("TOPLEFT", where.box, "TOPLEFT", 10, -y - 1)
                y = y + block.note:GetStringHeight() + 6
            end
            local hidden = data.extra
            for _, place in ipairs(data.places) do
                local row = where.places[rows + 1]
                if row then
                    rows = rows + 1
                    row.place = place
                    row:ClearAllPoints()
                    row:SetPoint("TOPLEFT", where.box, "TOPLEFT", 10, -y)
                    row.name:SetText(place.name .. (place.closest and "  |cff66e673" .. L["mais perto"] .. "|r" or ""))
                    row.spot:SetText((place.zone or "") .. (place.x and ("  |cffcccccc%.1f, %.1f|r"):format(place.x, place.y) or ""))
                    row.mark:SetShown(place.map ~= nil)
                    row:Show()
                    y = y + 34
                else
                    hidden = hidden + 1
                end
            end
            if hidden > 0 and rows > 0 then
                local last = where.places[rows]
                last.spot:SetText(last.spot:GetText() .. "  " .. (L["e mais %d"]):format(hidden))
            end
        end
    end
    for index = rows + 1, #where.places do where.places[index]:Hide() end
    where.box:SetHeight(y + 4)
    local height = 18 + y + 4
    where.item, where.itemName = found and found.item, found and found.itemName
    where.auction:SetShown(where.item ~= nil)
    if where.item then
        where.auction:ClearAllPoints()
        where.auction:SetPoint("TOPLEFT", where, "TOPLEFT", 0, -height - 6)
        height = height + 30
    end
    where:SetHeight(height)
    return height
end

local function buildRecipePopup()
    local popup = CreateFrame("Frame", nil, window)
    popup:Hide()
    popup:SetSize(POPUP_WIDTH, 300)
    popup:SetPoint("TOPLEFT", window, "TOPRIGHT", POPUP_GAP, 0)
    popup:SetFrameLevel(window:GetFrameLevel() + 40)
    popup:SetClampedToScreen(true)
    popup:EnableMouse(true)
    box(popup, 0.08, 0.08, 0.11, 0.98)
    outline(popup, 0.35, 0.30, 0.12, 1)
    window.popup = popup

    popup.icon = popup:CreateTexture(nil, "ARTWORK")
    popup.icon:SetSize(36, 36)
    popup.icon:SetPoint("TOPLEFT", popup, "TOPLEFT", 14, -14)
    popup.name = label(popup, "GameFontNormalLarge", 196)
    popup.name:SetPoint("TOPLEFT", popup, "TOPLEFT", 60, -15)
    popup.prof = label(popup, "GameFontDisableSmall", 196)
    popup.prof:SetPoint("TOPLEFT", popup, "TOPLEFT", 60, -36)
    popup.close = button(popup, "X", 24, 24, closeRecipe)
    popup.close:SetPoint("TOPRIGHT", popup, "TOPRIGHT", -10, -10)
    popup.needs = label(popup, "GameFontNormalSmall", 180)
    popup.needs:SetPoint("TOPLEFT", popup, "TOPLEFT", 14, -64)
    popup.bags = label(popup, "GameFontDisableSmall", 100, "RIGHT")
    popup.bags:SetPoint("TOPRIGHT", popup, "TOPRIGHT", -14, -64)
    popup.bags:SetText(L["na bolsa / precisa"])
    buildWhere(popup)
    popup.section = label(popup, "GameFontNormalSmall", 272)
    popup.note = label(popup, "GameFontDisableSmall", 268)
    popup.note:SetWordWrap(true)
    popup.note:SetText(L["Ninguém ainda, entre quem usa o GuildFolk."])

    -- materiais para a lista de compras
    popup.times = 1
    local function setTimes(times)
        popup.times = math.max(1, math.min(99, times))
        popup.timesText:SetText(popup.times .. "x")
    end
    popup.setTimes = setTimes
    popup.minus = button(popup, "-", 24, 24, function() setTimes(popup.times - (IsShiftKeyDown() and 5 or 1)) end)
    popup.timesText = label(popup, "GameFontHighlightSmall", 34, "CENTER")
    popup.timesText:SetPoint("LEFT", popup.minus, "RIGHT", 0, 0)
    popup.plus = button(popup, "+", 24, 24, function() setTimes(popup.times + (IsShiftKeyDown() and 5 or 1)) end)
    popup.plus:SetPoint("LEFT", popup.minus, "RIGHT", 34, 0)
    popup.add = button(popup, L["Adicionar à lista"], 184, 24, function()
        ns.addToShop(ns.reagentsOf(state.recipe), popup.times)
        setTimes(1)
    end)
    popup.add:SetPoint("LEFT", popup.plus, "RIGHT", 6, 0)
    setTimes(1)

    popup.reagents = {}
    for slot = 1, 8 do
        local row = CreateFrame("Button", nil, popup)
        row:SetSize(272, 22)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(18, 18)
        row.icon:SetPoint("LEFT", row, "LEFT", 0, 0)
        row.name = label(row, "GameFontHighlightSmall", 180)
        row.name:SetPoint("LEFT", row, "LEFT", 24, 0)
        row.count = label(row, "GameFontHighlightSmall", 60, "RIGHT")
        row.count:SetPoint("RIGHT", row, "RIGHT", 0, 0)
        row:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetItemByID(self.itemID)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", hideTooltip)
        popup.reagents[slot] = row
    end

    local makers = scrollList(popup, 26, 7, function(row)
        row.name = label(row, "GameFontHighlight", 156)
        row.name:SetPoint("LEFT", row, "LEFT", 8, 0)
        row.where = label(row, "GameFontDisableSmall", 76, "RIGHT")
        row.where:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row:SetScript("OnClick", function(self, mouse)
            if mouse == "RightButton" then ns.openMemberMenu(self.item.member)
            else selectMember(self.item.member.guid, self.item.prof) end
        end)
    end, function(row, item)
        local r, g, b = classColor(item.member.class)
        local dim = item.member.online and 1 or 0.55
        row.name:SetText(item.member.name)
        row.name:SetTextColor(r * dim, g * dim, b * dim)
        row.where:SetText(item.member.online and "Online" or ago(item.member.away))
        row.mark:Hide()
    end)
    makers:SetSize(272, 182)
    window.makers = makers
end

---------------------------------------------------------------- cargo, notas e remover

-- O que eu posso fazer com esta pessoa, pelas mesmas regras da janela original.
-- A ordem dos cargos começa em 1, o mestre da guild.
local function permissions(member)
    local mine = ns.me and ns.roster[ns.me]
    local can = { publicNote = member.guid == ns.me or ns.plain(ns.call(CanEditPublicNote)) and true or false,
        officerNote = ns.plain(ns.call(C_GuildInfo.CanEditOfficerNote)) and true or false, ranks = {} }
    if not mine or member.guid == ns.me or member.rankIndex <= mine.rankIndex then return can end
    can.remove = ns.plain(ns.call(CanGuildRemove)) and true or false
    local current = member.rankIndex + 1
    local first = ns.plain(ns.call(CanGuildPromote)) and mine.rankIndex + 2 or current
    local last = ns.plain(ns.call(CanGuildDemote)) and ns.plain(ns.call(GuildControlGetNumRanks)) or current
    if first < last then
        for order = first, last do
            local allowed = order == current or ns.plain(ns.call(C_GuildInfo.IsGuildRankAssignmentAllowed, member.guid, order)) ~= false
            can.ranks[#can.ranks + 1] = { order = order, name = ns.plain(ns.call(GuildControlGetRankName, order)) or tostring(order), allowed = allowed }
        end
    end
    return can
end

-- Pede a lista de novo e avisa se o jogo não aceitou a mudança.
-- Tentou de novo antes da resposta: só a última tentativa avisa.
local lastTry = {}
function ns.confirmLater(guid, done, failed, key)
    local try = {}
    if key then lastTry[guid .. key] = try end
    C_Timer.After(1, ns.refreshFromServer)
    C_Timer.After(12, function()
        if key and lastTry[guid .. key] ~= try then return end
        ns.rebuildRoster()
        local now = ns.roster[guid]
        if not done(now) then ns.print(type(failed) == "function" and failed(now) or failed) end
    end)
end

-- O jogo só aceita mudar cargo e remover por um clique em botão protegido, que roda os comandos
-- /gpromote, /gdemote e /gremove. Esses botões ficam num menu separado, preso na tela: dentro da
-- nossa janela, eles impediriam abrir e fechar ela em combate.
local MENU_ROWS = 10
local OPEN_ORIGINAL = "/click GuildMicroButton RightButton"
local secureMenu

-- Cada comando muda um cargo só, contado a partir do que o jogo conhece na hora. Mandar vários no
-- mesmo clique repete a mesma troca e enche o chat da guild de mensagens iguais.
local function rankMacro(name, up)
    return (up and (SLASH_GUILD_PROMOTE1 or "/gpromote") or (SLASH_GUILD_DEMOTE1 or "/gdemote")) .. " " .. name
end

-- Troca pedida que a lista da guild ainda não mostra. O comando conta a partir do cargo que o jogo
-- conhece, então clicar de novo antes disso repetiria a mesma troca: tudo espera a lista mudar.
local RANK_WAIT, RANK_LIMIT = 20, 60
local rankTry = {}

local function waitingRank(member)
    local try = rankTry[member.guid]
    return try and try.from == member.rankIndex and try or nil
end

local function trackRank(member, rank)
    local guid, name = member.guid, member.name
    local try = { from = member.rankIndex, name = rank.name, order = rank.order, member = name, at = GetTime() }
    rankTry[guid] = try
    local function check()
        if rankTry[guid] ~= try then return end
        ns.rebuildRoster()
        local now, waited = ns.roster[guid], GetTime() - try.at
        if not now or now.rankIndex ~= try.from then
            rankTry[guid] = nil
        elseif waited >= (try.seen and RANK_LIMIT or RANK_WAIT) then
            rankTry[guid] = nil
            if not try.seen then ns.print((L["%s ficou como %s, e não %s. O jogo não aplicou a troca."]):format(name, now.rank, rank.name)) end
        else
            if C_GuildInfo and C_GuildInfo.GuildRoster then ns.call(C_GuildInfo.GuildRoster) end
            C_Timer.After(1.5, check)
            return
        end
        ns.refreshUI()
    end
    C_Timer.After(0.5, check)
end

-- A mensagem do jogo diz que a troca valeu, mesmo que a lista demore a chegar.
function ns.rankMessage(text)
    ns.directMessage(text)
    for _, try in pairs(rankTry) do
        if text:find(try.member, 1, true) and text:find(try.name, 1, true) then try.seen = true end
    end
end

function ns.closeSecureMenu()
    if secureMenu and secureMenu:IsShown() and not InCombatLockdown() then secureMenu:Hide() end
end

local function buildSecureMenu()
    local menu = CreateFrame("Frame", nil, UIParent)
    menu:Hide()
    menu:SetFrameStrata("DIALOG")
    menu:EnableMouse(true)
    box(menu, 0.08, 0.08, 0.11, 0.98)
    outline(menu, 0.35, 0.30, 0.12, 1)
    menu.title = label(menu, "GameFontNormalSmall", 206)
    menu.title:SetWordWrap(true)
    menu.title:SetPoint("TOPLEFT", menu, "TOPLEFT", 12, -12)
    menu.rows = {}
    for index = 1, MENU_ROWS do
        local row = CreateFrame("Button", nil, menu, "SecureActionButtonTemplate")
        row:SetSize(206, 24)
        row:RegisterForClicks("LeftButtonUp")
        -- sem isto o jogo só aceita o apertar do botão (opção ligada de fábrica) e ignora o clique
        row:SetAttribute("useOnKeyDown", false)
        row.bg = box(row, 1, 1, 1, 0.05)
        local glow = fill(row, "HIGHLIGHT", 1, 1, 1, 0.10)
        glow:SetAllPoints(row)
        row.text = label(row, "GameFontHighlightSmall", 190)
        row.text:SetPoint("LEFT", row, "LEFT", 8, 0)
        row.side = label(row, "GameFontDisableSmall", 80, "RIGHT")
        row.side:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row:SetScript("PostClick", function(self)
            local after = self.after
            ns.closeSecureMenu()
            if after then after() end
        end)
        menu.rows[index] = row
    end
    menu.cancel = button(menu, L["Cancelar"], 206, 24, ns.closeSecureMenu)
    menu:SetScript("OnEvent", function()
        if menu:IsShown() and not menu:IsMouseOver() and not menu.opener:IsMouseOver() then ns.closeSecureMenu() end
    end)
    menu:RegisterEvent("GLOBAL_MOUSE_DOWN")
    secureMenu, ns.secureMenu = menu, menu
end

-- Ações que pedem um segundo clique: pergunta, texto do botão, comando e o que fazer depois.
local CONFIRM = {
    remove = function(member)
        return (L["Remover %s da guild?"]):format(member.name), L["Sim, remover da guild"],
            (SLASH_GUILD_UNINVITE1 or "/gremove") .. " " .. member.target,
            function()
                ns.confirmLater(member.guid, function(now) return now == nil end, (L["%s continua na guild. O jogo não aceitou a remoção."]):format(member.name), "remove")
            end
    end,
    leader = function(member)
        return CONFIRM_GUILD_PROMOTE:format(member.name), GUILD_PROMOTE, (SLASH_GUILD_LEADER1 or "/gleader") .. " " .. member.target
    end,
    leave = function()
        return CONFIRM_GUILD_LEAVE:format(ns.guildName or "Guild"), GUILD_LEAVE, SLASH_GUILD_LEAVE1 or "/gquit"
    end,
    -- denúncia feita por addon é recusada, então o clique abre a janela original
    report = function(member)
        return (L["O jogo só aceita denúncia pela janela original. Abra ela e clique com o botão direito em %s."]):format(member.name),
            L["Abrir a janela original"], OPEN_ORIGINAL, function() window:Hide() end
    end,
}

-- Sem comando a linha não clica.
local function setSecureRow(index, text, macro, after, side)
    local row = secureMenu.rows[index]
    row:SetAttribute("type", macro and "macro" or nil)
    row:SetAttribute("macrotext", macro)
    row.after = after
    row.text:SetText(text)
    row.text:SetWidth(side and 104 or 176)
    row.side:SetText(side or "")
    row:SetEnabled(macro ~= nil)
    row:Show()
    return row
end

-- `goal` é o cargo escolhido quando ele fica longe: o jogo só anda um cargo por clique, então a lista
-- continua aberta no mesmo lugar e a mesma linha leva o resto do caminho.
local function rankState(member)
    return member.rankIndex .. (waitingRank(member) and "+" or "")
end

function ns.openSecureMenu(kind, opener, goal)
    local member, entry = openEntry()
    if not member then return end
    if InCombatLockdown() then
        ns.print(L["O jogo não deixa fazer isso durante o combate."])
        return
    end
    if not secureMenu then buildSecureMenu() end
    local menu = secureMenu
    if menu:IsShown() and menu.kind == kind then menu:Hide() return end
    local can, guid, name = permissions(member), member.guid, member.name
    menu.kind, menu.guid, menu.opener, menu.goal, menu.state = kind, guid, opener, goal, rankState(member)
    for _, row in ipairs(menu.rows) do
        row:SetAttribute("type", nil)
        row:SetAttribute("macrotext", nil)
        row.after = nil
        row:Hide()
    end

    local count, current = 0, member.rankIndex + 1
    -- o cargo vizinho na direção de `target`, se o caminho inteiro até lá é permitido
    local function nextRank(target)
        local way, byOrder = target > current and 1 or -1, {}
        for _, rank in ipairs(can.ranks) do byOrder[rank.order] = rank end
        for order = current + way, target, way do
            if not (byOrder[order] and byOrder[order].allowed) then return nil end
        end
        return byOrder[current + way]
    end
    local function stepTo(rank, target)
        return rankMacro(member.target, rank.order < current), function()
            trackRank(member, rank)
            ns.refreshUI()
            if target.order ~= rank.order then ns.openSecureMenu("rank", opener, target) end
        end
    end

    if kind == "rank" then
        local waiting = waitingRank(member)
        if goal and goal.order == (waiting and waiting.order or current) then return end
        for _, rank in ipairs(can.ranks) do
            if count == MENU_ROWS then break end
            count = count + 1
            local isCurrent = rank.order == current
            local step = not isCurrent and nextRank(rank.order)
            local macro, after
            if step and not waiting then macro, after = stepTo(step, rank) end
            local isGoal = goal and goal.order == rank.order
            local row = setSecureRow(count, rank.name, macro, after, isGoal and (waiting and "..." or L["continuar"]) or nil)
            row.side:SetTextColor(unpack(GOLD))
            row.bg:SetColorTexture(1, isCurrent and 0.82 or 1, isCurrent and 0 or 1, isCurrent and 0.18 or 0.05)
            local shade = (isCurrent or step) and 1 or 0.5
            row.text:SetTextColor(shade, isCurrent and GOLD[2] or shade, isCurrent and GOLD[3] or shade)
        end
    else
        local title, text, macro, after = CONFIRM[kind](member)
        menu.title:SetText(title)
        count = 1
        local row = setSecureRow(1, text, macro, after)
        row.bg:SetColorTexture(0.75, 0.15, 0.15, 0.55)
        row.text:SetTextColor(1, 1, 1)
    end
    if count == 0 then return end

    -- a lista de cargos fica colada na caixa e com a largura dela; as perguntas têm título e "Cancelar"
    local list = kind == "rank"
    local width, inset = list and RANK_BOX or 230, list and 2 or 12
    local top = list and inset or 20 + menu.title:GetStringHeight()
    for index = 1, count do
        local row = menu.rows[index]
        row:SetWidth(width - inset * 2)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", menu, "TOPLEFT", inset, -top)
        top = top + (list and 24 or 26)
    end
    menu.title:SetShown(not list)
    menu.cancel:SetShown(not list)
    menu.cancel:ClearAllPoints()
    menu.cancel:SetPoint("TOPLEFT", menu, "TOPLEFT", inset, -top)
    menu:SetScale(window:GetScale())
    ns.fitLines()
    menu:SetSize(width, list and top + inset or top + 34)
    menu:ClearAllPoints()
    -- posição fixa na tela, sem prender na janela
    menu:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", entry:GetRight() - 14, opener:GetTop() - (list and 23 or 28))
    menu:Show()
end

-- Menu do botão direito, com as opções da janela original e os textos do próprio jogo.
-- O menu pronto do jogo não serve: aberto por um addon, copiar o nome e denunciar são recusados.
local function addFriendMenu(root, member)
    local tag = BNFeaturesEnabledAndConnected and ns.call(BNFeaturesEnabledAndConnected) and select(2, BNGetInfo()) and member.memberId
    local character = ns.call(C_FriendList.IsLegacyFriendSystemEnabled)
    if not tag and not character then return end
    local menu = root:CreateButton(ADD_FRIEND)
    if tag then
        local account = C_BattleNet and ns.call(C_BattleNet.GetAccountInfoByGUID, member.guid)
        menu:CreateButton(SEND_BATTLETAG_REQUEST, function() C_Club.SendBattleTagFriendRequest(member.clubId, member.memberId) end)
            :SetEnabled(not (account and ns.plain(account.isFriend)))
    end
    if character then
        menu:CreateButton(ADD_CHARACTER_FRIEND, function() C_FriendList.AddFriend(member.target) end)
            :SetEnabled(not ns.call(C_FriendList.GetFriendInfo, member.target))
    end
end

local function addInvite(root, member)
    local kind = GetDisplayedInviteType and ns.plain(ns.call(GetDisplayedInviteType, member.guid))
    if kind == "REQUEST_INVITE" then
        root:CreateButton(REQUEST_INVITE, function() C_PartyInfo.RequestInviteFromUnit(member.target) end)
    else
        root:CreateButton(kind == "SUGGEST_INVITE" and SUGGEST_INVITE or PARTY_INVITE, function() invite(member) end)
    end
end

function ns.openMemberMenu(member)
    if not member then return end
    hideTooltip()
    ns.closeSecureMenu()
    local mine = member.guid == ns.me
    local function confirm(kind)
        return function()
            if state.tab == "chat" then ns.openCard(member.guid, true) else selectMember(member.guid) end
            local _, entry = openEntry()
            ns.openSecureMenu(kind, entry.line1)
        end
    end
    MenuUtil.CreateContextMenu(window, function(_, root)
        root:CreateTitle(member.name)
        if mine then
            root:CreateButton(GUILD_LEAVE, confirm("leave"))
            return
        end
        addFriendMenu(root, member)
        root:CreateDivider()
        root:CreateTitle(UNIT_FRAME_DROPDOWN_SUBSECTION_TITLE_INTERACT)
        if member.online then
            addInvite(root, member)
            root:CreateButton(WHISPER, function() whisper(member) end)
        end
        root:CreateButton(ns.call(C_FriendList.IsOnIgnoredList, member.target) and IGNORE_REMOVE or IGNORE,
            function() C_FriendList.AddOrDelIgnore(member.target) end)
        if ns.call(IsGuildLeader) then root:CreateButton(GUILD_PROMOTE, confirm("leader")) end
        root:CreateDivider()
        root:CreateTitle(UNIT_FRAME_DROPDOWN_SUBSECTION_TITLE_OTHER)
        root:CreateButton(REPORT_CLUB_MEMBER, confirm("report"))
        root:CreateButton(COPY_CHARACTER_NAME, function() window.copyName.input.open(member.name) window.copyName:Show() end)
    end)
end

local function buildCopyName()
    local frame = CreateFrame("Frame", nil, window)
    frame:Hide()
    frame:SetSize(420, 60)
    frame:SetPoint("CENTER", window, "CENTER", 0, 0)
    frame:SetFrameLevel(window:GetFrameLevel() + 60)
    frame:EnableMouse(true)
    box(frame, 0.08, 0.08, 0.11, 0.98)
    outline(frame, 0.35, 0.30, 0.12, 1)
    frame.input = ns.ui.copyBox(frame, 262)
    frame.input:SetPoint("RIGHT", frame, "RIGHT", -12, 0)
    frame.input:SetScript("OnHide", function() frame:Hide() end)
    window.copyName = frame
end

-- Convite para a guild. No Forever o nome pode ter duas palavras, e o jogo recebe ele inteiro, com o espaço.
local function cleanName(text)
    return (text:gsub("[%[%]]", ""):gsub("%s+", " "):gsub("^ ", ""):gsub("[ %-]+$", ""))
end

-- O nome a convidar agora, ou nada, com o motivo escrito na caixa.
local function inviteName()
    local box = window.inviteBox
    local name = cleanName(box.input:GetText())
    if name == "" then return nil end
    if ns.nameToGuid[ns.nameKey(name)] then
        box.note:SetText((L["%s já está na guild."]):format(name))
        return nil
    end
    return name
end

-- O jogo recusa o convite feito direto pelo addon, mas aceita o comando /ginvite vindo de um botão
-- protegido. Ele fica invisível em cima do "Convidar", preso na tela e nunca dentro da nossa janela.
local inviteClick

local function releaseEnter()
    if inviteClick and not InCombatLockdown() then ClearOverrideBindings(inviteClick) end
end

function ns.hideInviteClick()
    if not inviteClick or InCombatLockdown() then return end
    releaseEnter()
    inviteClick:Hide()
end

local function placeInviteClick()
    if InCombatLockdown() then return end
    local send = window.inviteBox.send
    if not inviteClick then
        inviteClick = CreateFrame("Button", "GuildFolkInvite", UIParent, "SecureActionButtonTemplate")
        inviteClick:SetFrameStrata("DIALOG")
        inviteClick:RegisterForClicks("LeftButtonUp")
        inviteClick:SetAttribute("useOnKeyDown", false)
        fill(inviteClick, "HIGHLIGHT", 1, 1, 1, 0.08):SetAllPoints(inviteClick)
        inviteClick:SetScript("PreClick", function(self)
            if InCombatLockdown() then return end
            self.name = inviteName()
            self:SetAttribute("macrotext", self.name and "/ginvite " .. self.name or nil)
            self:SetAttribute("type", self.name and "macro" or nil)
        end)
        inviteClick:SetScript("PostClick", function(self)
            local box, name = window.inviteBox, self.name
            self.name = nil
            releaseEnter()
            if not name then return end
            box.waiting = { name = ns.fold(ns.nameKey(name)), at = GetTime() }
            box.note:SetText((L["Enviando convite para %s..."]):format(name))
            box.input:SetText("")
        end)
        ns.inviteClick = inviteClick
    end
    local ratio = send:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local left, top = send:GetLeft() * ratio, send:GetTop() * ratio
    if inviteClick.left ~= left or inviteClick.top ~= top then
        inviteClick.left, inviteClick.top = left, top
        inviteClick:SetSize(send:GetWidth() * ratio, send:GetHeight() * ratio)
        inviteClick:ClearAllPoints()
        inviteClick:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    end
    if not inviteClick:IsShown() then inviteClick:Show() end
end

-- O campo de texto não consegue acionar o botão protegido: o primeiro Enter sai do campo e o segundo convida.
local function inviteEnter(input)
    if not inviteName() then return end
    if InCombatLockdown() or not inviteClick then
        window.inviteBox.note:SetText(L["O jogo não deixa fazer isso durante o combate."])
        return
    end
    input:ClearFocus()
    SetOverrideBindingClick(inviteClick, true, "ENTER", "GuildFolkInvite")
    window.inviteBox.note:SetText(L["Aperte Enter de novo ou clique em Convidar."])
end

-- O jogo responde ao convite com uma mensagem do sistema: "não encontrado", "já está em uma guilda"...
function ns.onSystemMessage(text)
    local box = window and window.inviteBox
    text = ns.plain(text)
    if not text or not box or not box.waiting then return end
    if GetTime() - box.waiting.at > 10 then
        box.waiting = nil
    elseif text == ERR_GUILD_PERMISSIONS or text == ERR_GUILD_INVITE_SELF or ns.fold(ns.nameKey(text)):find(box.waiting.name, 1, true) then
        box.waiting = nil
        box.note:SetText(text)
    end
end

local function buildInvite()
    window.inviteButton = button(window, L["Convidar para a guild"], 160, 26, function()
        local box = window.inviteBox
        box:SetShown(not box:IsShown())
    end)
    window.inviteButton:SetPoint("RIGHT", window.shopButton, "LEFT", -6, 0)

    local box = CreateFrame("Frame", nil, window)
    box:Hide()
    box:SetSize(316, 112)
    box:SetPoint("BOTTOMRIGHT", window.inviteButton, "TOPRIGHT", 0, 6)
    box:SetFrameLevel(window:GetFrameLevel() + 50)
    box:EnableMouse(true)
    ns.ui.box(box, 0.08, 0.08, 0.11, 0.98)
    outline(box, 0.35, 0.30, 0.12, 1)
    window.inviteBox = box
    box.title = label(box, "GameFontNormal", 250)
    box.title:SetPoint("TOPLEFT", box, "TOPLEFT", 12, -12)
    box.title:SetText(L["Convidar para a guild"])
    box.close = button(box, "X", 22, 22, function() box:Hide() end)
    box.close:SetPoint("TOPRIGHT", box, "TOPRIGHT", -8, -8)

    local input = CreateFrame("EditBox", nil, box)
    input:SetSize(204, 26)
    input:SetPoint("TOPLEFT", box, "TOPLEFT", 12, -38)
    input:SetFontObject("GameFontHighlight")
    input:SetTextInsets(8, 8, 0, 0)
    input:SetAutoFocus(false)
    input:SetMaxLetters(48)
    ns.ui.box(input, 0.03, 0.03, 0.04, 1)
    outline(input, 0.32, 0.32, 0.38, 1)
    input.hint = label(input, "GameFontDisableSmall")
    input.hint:SetPoint("LEFT", input, "LEFT", 8, 0)
    input.hint:SetText(L["Nome da pessoa"])
    input:SetScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == "") end)
    input:SetScript("OnEnterPressed", inviteEnter)
    input:SetScript("OnEditFocusGained", releaseEnter)
    input:SetScript("OnEscapePressed", function() box:Hide() end)
    box.input = input
    box.send = button(box, L["Convidar"], 82, 26, function()
        box.note:SetText(L["O jogo não deixa fazer isso durante o combate."])
    end)
    box.send:SetPoint("LEFT", input, "RIGHT", 6, 0)
    box.note = label(box, "GameFontDisableSmall", 292)
    box.note:SetWordWrap(true)
    box.note:SetJustifyV("TOP")
    box.note:SetPoint("TOPLEFT", box, "TOPLEFT", 12, -74)
    box:SetScript("OnShow", function()
        box.waiting = nil
        box.note:SetText(L["Se o nome tiver duas palavras, escreva as duas, com o espaço."])
        input:SetText("")
        input:SetFocus()
        placeInviteClick()
    end)
    box:SetScript("OnUpdate", placeInviteClick)
    box:SetScript("OnHide", ns.hideInviteClick)
end

local drawRecipe

local function build()
    window = CreateFrame("Frame", "GuildFolkWindow", UIParent)
    ns.window = window
    window:Hide()
    window:SetSize(WIDTH, HEIGHT)
    window:SetFrameStrata("HIGH")
    window:SetToplevel(true)
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    local pos = ns.db.options.position
    if pos then window:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else window:SetPoint("CENTER", UIParent, "CENTER", 0, 20) end
    local scale = math.min(1, (UIParent:GetWidth() - 40) / WIDTH, (UIParent:GetHeight() - 40) / HEIGHT)
    window:SetScale(scale)
    box(window, 0.06, 0.06, 0.08, 0.97)
    outline(window, 0.35, 0.30, 0.12, 1)
    tinsert(UISpecialFrames, "GuildFolkWindow")

    buildHeader()
    buildToolbar()
    buildSidebar()
    buildMemberList()
    buildRecipeList()
    buildDetail()
    buildCard()
    buildRecipePanel()
    buildRecipePopup()
    ns.buildChat(window)
    ns.buildGuide(window)
    ns.buildDungeons(window)
    window.shopButton = button(window, "", 150, 26, function() ns.toggleShop() end)
    window.shopButton:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -12, 9)
    buildInvite()
    buildCopyName()
    window.footer = label(window, "GameFontDisableSmall", 680)
    window.footer:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 16, 14)

    window:SetScript("OnShow", function()
        ns.fitLines()
        ns.refreshFromServer()
        ns.askEveryone()
        ns.rebuildRoster()
        ns.requestChatHistory()
        ns.showTab(state.tab)
    end)
    window:SetScript("OnHide", function()
        state.recipe, state.card, window.dragging = nil, nil, nil
        window.card:Hide()
        window.recipePanel:Hide()
        window.inviteBox:Hide()
        window.copyName:Hide()
        ns.closeSecureMenu()
        ns.guildWindowClosed()
        drawRecipe({})
    end)
end

function ns.showTab(tab)
    if tab ~= state.tab then
        window.search:SetText("")
        state.recipe, state.card = nil, nil
    end
    state.tab = tab
    local chat = tab == "chat"
    local people = tab == "members" or tab == "recipes"
    window.list:SetShown(tab == "members")
    window.recipes:SetShown(tab == "recipes")
    window.side:SetShown(people)
    window.detail:SetShown(people)
    window.search:SetShown(people or tab == "dungeons")
    window.search:SetWidth(tab == "dungeons" and 320 or SEARCH_WIDTH)
    window.chat:SetShown(chat)
    window.guide:SetShown(tab == "bosses")
    window.dungeons:SetShown(tab == "dungeons")
    window.onlineButton:SetShown(tab ~= "bosses" and tab ~= "dungeons")
    ns.refreshUI(true)
end

function ns.chatVisible() return window and window:IsShown() and state.tab == "chat" end

---------------------------------------------------------------- atualização

-- A pessoa escolhida, as profissões dela, a profissão aberta e as receitas que ela sabe.
local function selection()
    local member = state.member and ns.roster[state.member]
    if not member then return nil end
    local profs, selected = ns.professionsOf(member.guid), nil
    for _, prof in ipairs(profs) do if prof.id == state.memberProf then selected = prof end end
    selected = selected or profs[1]
    state.memberProf = selected and selected.id
    local learned = selected and ns.profById[selected.id].crafts and selected.recipes
    return member, profs, selected, learned and #learned > 0 and learned or nil
end

-- Grade de duas colunas com os botões que valem para esta pessoa. Se sobrar um sozinho na última
-- linha, ele ocupa a largura toda. Devolve onde a grade termina.
local function placeActions(entry, member, can, y)
    local other = member.guid ~= ns.me
    local shown = {}
    local function add(b, visible)
        if not b then return end
        b:SetShown(visible and true or false)
        if visible then shown[#shown + 1] = b end
    end
    add(entry.whisper, other)
    add(entry.invite, other)
    add(entry.remove, can.remove)
    add(entry.professions, true)

    local half = (ENTRY_WIDTH - BUTTON_GAP) / 2
    for index, b in ipairs(shown) do
        local right = index % 2 == 0
        b:SetSize(index == #shown and not right and ENTRY_WIDTH or half, 24)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", entry, "TOPLEFT", 14 + (right and half + BUTTON_GAP or 0), -y)
        if right or index == #shown then y = y + 24 + BUTTON_GAP end
    end
    return y + 6
end

-- Quem pode mudar o cargo vê a caixa de seleção. Devolve onde ela termina, ou nil se não aparece.
-- Quem preenche é Rank.lua. Arquivo novo só entra ao reabrir o jogo; num /reload isto evita erro.
ns.directLog = L["feche e abra o jogo"]
function ns.directText() end
function ns.directMessage() end

-- Pessoa, ficha e caixa de cargo que estão na tela e aceitam clique agora.
function ns.rankTarget()
    if not (window and window:IsShown()) then return nil end
    local member, entry = openEntry()
    local box = entry and entry:IsShown() and entry.rankBox
    if not member or not box or not box:IsShown() or not box:IsEnabled() then return nil end
    return member, entry, box
end

local function placeRank(entry, member, can, y)
    local shown = #can.ranks > 0
    entry.rankBox:SetShown(shown)
    if not shown then return nil end
    local waiting = waitingRank(member)
    entry.rankBox.text:SetText(waiting and waiting.name .. "..." or ns.directText(member) or member.rank)
    entry.rankBox:SetEnabled(not waiting)
    entry.rankBox:ClearAllPoints()
    entry.rankBox:SetPoint("TOPLEFT", entry, "TOPLEFT", 14 + ENTRY_WIDTH - RANK_BOX, -y)
    return y + 24
end

local function placeNotes(entry, member, can, y)
    for _, input in ipairs(entry.notes) do
        local text = noteText(member, input.field)
        local editable = input.field == "note" and can.publicNote or input.field == "officerNote" and can.officerNote
        -- a lista da guild chega o tempo todo: não mexe na caixa em que a pessoa está digitando
        if input.guid ~= member.guid or not editable then input:ClearFocus() end
        input.guid = member.guid
        input:SetShown(editable and true or false)
        input.readOnly:SetShown(not editable and text ~= "")
        if editable then
            if not input.editing then input:SetText(text) end
            input.update()
            input:ClearAllPoints()
            input:SetPoint("TOPLEFT", entry, "TOPLEFT", 14, -y - 16)
            y = y + 48
        elseif text ~= "" then
            input.readOnly:SetText("|cffffd100" .. input.title:GetText() .. "|r " .. text)
            input.readOnly:ClearAllPoints()
            input.readOnly:SetPoint("TOPLEFT", entry, "TOPLEFT", 14, -y)
            y = y + 18
        end
    end
    return y
end

local function drawCard(member)
    local card = window.card
    card.name:SetText(member.name)
    card.name:SetTextColor(classColor(member.class))
    card.line1:SetText(levelText(member))
    local lines = {
        { L["Zona"], member.zone },
        { L["Cargo"], member.rank },
        { L["Visto"], member.online and "Online" or ago(member.away) },
    }
    local can, y = permissions(member), 66
    for index, row in ipairs(card.rows) do
        local text = lines[index][2]
        if index == 2 then
            local after = placeRank(card, member, can, y - 2)
            if after then text, y = "", after + 6 end
        end
        row:SetShown(text ~= "")
        if text ~= "" then
            row:SetText("|cffffd100" .. lines[index][1] .. ":|r " .. text)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -y)
            y = y + 18
        end
    end
    y = placeNotes(card, member, can, y + 2)
    card:SetHeight(placeActions(card, member, can, y + 6) + 2)
end

local function drawMember(detail, member, profs, selected, learned)
    detail.name:ClearAllPoints()
    detail.name:SetPoint("TOPLEFT", detail, "TOPLEFT", 14, -14)
    detail.name:SetWidth(262)
    detail.name:SetText(member.name)
    detail.name:SetTextColor(classColor(member.class))
    local can, where = permissions(member), member.online and member.zone or ago(member.away)
    detail.line1:SetText(#can.ranks > 0 and (L["Nível %d · %s"]):format(member.level, where)
        or (L["Nível %d · %s · %s"]):format(member.level, member.rank, where))

    local afterRank = placeRank(detail, member, can, 60)
    local y = placeNotes(detail, member, can, afterRank and afterRank + 6 or 62)
    y = placeActions(detail, member, can, y + 6)

    for slot, b in ipairs(detail.profs) do
        local prof = profs[slot]
        b:SetShown(prof ~= nil)
        if prof then
            b.prof = prof
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", detail, "TOPLEFT", 14, -y - (slot - 1) * 38)
            b.icon:SetTexture(profIcon(prof.id))
            b.name:SetText(ns.profById[prof.id].name)
            b.skill:SetText(prof.skill > 0 and (prof.max > 0 and (prof.skill .. " / " .. prof.max) or prof.skill) or L["sem nível"])
            b.bar:SetWidth(math.max(1, 262 * math.min(1, prof.skill / (prof.max > 0 and prof.max or 300))))
            b.bg:SetColorTexture(1, 1, 1, prof == selected and 0.14 or 0.05)
        end
    end

    local top = -y - math.min(#profs, 5) * 38 - 8
    detail.section:ClearAllPoints()
    detail.section:SetPoint("TOPLEFT", detail, "TOPLEFT", 14, top)
    detail.note:ClearAllPoints()
    detail.note:SetPoint("TOPLEFT", detail, "TOPLEFT", 16, top - 20)
    if learned then return end
    detail.section:Show()
    if not selected then
        detail.section:SetText(L["Profissões"])
        detail.note:SetText(L["O jogo não informou nenhuma. Também aparece se a pessoa usar o GuildFolk, ou se a nota dela na guild disser, por exemplo, \"Ferraria 150\"."])
        detail.note:Show()
        return
    end

    local prof = ns.profById[selected.id]
    if not prof.crafts then
        detail.section:SetText(prof.name)
        detail.note:SetText(L["Profissão de coleta, não tem receitas."])
        detail.note:Show()
        return
    end

    detail.section:SetText(prof.name)
    local text
    if member.guid == ns.me then
        text = (L["Nenhuma receita sua de %s apareceu ainda. Se você já sabe alguma, abra a janela dessa profissão uma vez."]):format(prof.name)
    elseif selected.source == "addon" then
        text = L["As receitas chegam sozinhas quando vocês dois estiverem online com o GuildFolk atualizado."]
    else
        text = (SOURCE_TEXT[selected.source] or "") .. " " .. L["Para ver nível e receitas, a pessoa precisa ter o GuildFolk."]
    end
    detail.note:SetText(text)
    detail.note:Show()
end

local function drawRecipePanel(selected, learned)
    local detail, panel = window.detail, window.recipePanel
    local known, missing = ns.splitRecipes(selected.id, learned)
    local search = ns.fold(detail.search:GetText())
    if search ~= "" then
        local function filtered(list)
            local found = {}
            for _, info in ipairs(list) do if info.search:find(search, 1, true) then found[#found + 1] = info end end
            return found
        end
        known, missing = filtered(known), filtered(missing)
    end
    local items = {}
    panel.title:SetText((L["Receitas de %s"]):format(ns.profById[selected.id].name))
    local totals = { known = #known, missing = #missing }
    local names = { known = L["Sabe"], missing = L["Não sabe"] }
    for _, b in ipairs(detail.filters) do
        local active = state.recipeFilter == b.key
        b.text:SetText(("%s %d"):format(names[b.key], totals[b.key]))
        b.bg:SetColorTexture(active and 0.36 or 0.17, active and 0.29 or 0.17, active and 0.08 or 0.21, 1)
    end
    local knows = state.recipeFilter == "known"
    local sourceOf = {}
    if not knows then
        local kept = {}
        for _, info in ipairs(missing) do
            local main, kinds = ns.sourceKinds(info.id)
            if not state.sourceFilter or kinds[state.sourceFilter] then
                kept[#kept + 1] = info
                -- com um filtro ligado, a etiqueta mostra a origem que a pessoa escolheu
                sourceOf[info.id] = state.sourceFilter or main
            end
        end
        missing = kept
    end
    for _, group in ipairs(ns.groupByTitle(knows and known or missing)) do
        -- quem está buscando quer ver o resultado, mesmo num grupo fechado
        local closed = search == "" and state.closed[group.title] or false
        items[#items + 1] = { title = group.title, count = #group.recipes, closed = closed }
        if not closed then
            for _, info in ipairs(group.recipes) do items[#items + 1] = { info = info, known = knows, source = sourceOf[info.id] } end
        end
    end
    -- os filtros de origem empurram a busca e a lista uma linha para baixo
    local down = knows and 0 or 28
    for _, b in ipairs(detail.sources) do
        local active = state.sourceFilter == b.key
        b:SetShown(not knows)
        b.bg:SetColorTexture(active and 0.36 or 0.17, active and 0.29 or 0.17, active and 0.08 or 0.21, 1)
    end
    detail.search:ClearAllPoints()
    detail.search:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -66 - down)
    panel.note:ClearAllPoints()
    panel.note:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, -108 - down)
    local recipes = window.detailRecipes
    recipes:ClearAllPoints()
    recipes:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -100 - down)
    recipes.visible = math.floor((HEIGHT - 110 - down) / PANEL_ROW)
    recipes:SetHeight(recipes.visible * PANEL_ROW)
    panel.note:SetShown(#items == 0)
    recipes:SetItems(items, true)
end

-- Arruma o que abre à direita da janela: o painel de receitas, depois o popup dos materiais e a lista de compras.
-- Se faltar tela, a janela chega para a esquerda e volta ao lugar quando tudo fecha. Se nem assim couber,
-- o popup e a lista de compras ficam por cima da ficha, para não cobrir as receitas.
local function arrangeSide()
    if window.dragging then return end
    if movedFrom then
        window:ClearAllPoints()
        window:SetPoint(unpack(movedFrom, 1, 5))
        movedFrom = nil
    end
    local panel, popup, scale = window.recipePanel, window.popup, window:GetScale()
    local shop = ns.shop and ns.shop:IsShown() and ns.shop.docked and ns.shop
    local side, width = panel, PANEL_WIDTH
    if window.card:IsShown() then side, width = window.card, CARD_WIDTH end
    local first = side:IsShown() and width + POPUP_GAP or 0
    local second = math.max(popup:IsShown() and POPUP_WIDTH + POPUP_GAP or 0, shop and shop:GetWidth() / scale + POPUP_GAP or 0)
    local screen = UIParent:GetWidth() / scale
    local covers = first > 0 and second > 0 and WIDTH + first + second > screen
    local beside = first > 0 and side or window

    popup:ClearAllPoints()
    if covers then popup:SetPoint("TOPRIGHT", window, "TOPRIGHT", -4, -62)
    else popup:SetPoint("TOPLEFT", beside, "TOPRIGHT", POPUP_GAP, 0) end
    if shop then
        shop:ClearAllPoints()
        if covers then shop:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -4, 4)
        else shop:SetPoint("BOTTOMLEFT", window, "BOTTOMRIGHT", first + POPUP_GAP, 0) end
    end

    local left, right, top = window:GetLeft(), window:GetRight(), window:GetTop()
    if not left then return end
    local shift = math.min(right + first + (covers and 0 or second) - screen, left)
    if shift <= 0 then return end
    movedFrom = { window:GetPoint(1) }
    window:ClearAllPoints()
    window:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left - shift, top)
end

-- a lista de compras encostou na janela ou saiu do lado dela
function ns.shopMoved() if window then arrangeSide() end end

function drawRecipe(index)
    local popup = window.popup
    if not state.recipe then
        popup:Hide()
        arrangeSide()
        return
    end
    local entry = index[state.recipe] or { id = state.recipe, prof = state.recipeProf, makers = {} }
    local info = ns.recipeInfo(entry.id)
    local reagents = ns.reagentsOf(entry.id)
    popup.icon:SetTexture(info.icon or profIcon(entry.prof))
    popup.name:SetText(info.name)
    local skill, prof = ns.sourceSkill(entry.id), ns.profById[entry.prof].name
    popup.prof:SetText(skill and (L["%s, precisa de %d"]):format(prof, skill) or prof)
    local top = -64
    popup.where:SetShown(state.recipeMissing and true or false)
    if state.recipeMissing then top = top - drawWhere(popup.where, entry.id) - 14 end
    popup.needs:ClearAllPoints()
    popup.needs:SetPoint("TOPLEFT", popup, "TOPLEFT", 14, top)
    popup.bags:ClearAllPoints()
    popup.bags:SetPoint("TOPRIGHT", popup, "TOPRIGHT", -14, top)
    popup.needs:SetText(#reagents > 0 and L["O que é preciso"] or L["O jogo não informou os materiais"])
    popup.bags:SetShown(#reagents > 0)
    for slot, row in ipairs(popup.reagents) do
        local reagent = reagents[slot]
        row:SetShown(reagent ~= nil)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", popup, "TOPLEFT", 14, top - 18 - (slot - 1) * 23)
        if reagent then
            local have = C_Item and ns.plain(ns.call(C_Item.GetItemCount, reagent.itemID)) or 0
            row.itemID = reagent.itemID
            row.icon:SetTexture(reagent.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            row.name:SetText(reagent.name)
            row.count:SetText(have .. " / " .. reagent.count)
            if have >= reagent.count then row.count:SetTextColor(0.4, 0.9, 0.45) else row.count:SetTextColor(0.8, 0.8, 0.8) end
        end
    end
    local makers = {}
    for _, guid in ipairs(entry.makers) do makers[#makers + 1] = { member = ns.roster[guid], prof = entry.prof } end
    table.sort(makers, function(a, b) return ns.memberOrder(a.member, b.member) end)
    top = top - 28 - math.min(#reagents, #popup.reagents) * 23
    for _, part in ipairs({ popup.minus, popup.timesText, popup.plus, popup.add }) do part:SetShown(#reagents > 0) end
    if #reagents > 0 then
        popup.minus:ClearAllPoints()
        popup.minus:SetPoint("TOPLEFT", popup, "TOPLEFT", 14, top + 2)
        top = top - 36
    end
    popup.section:ClearAllPoints()
    popup.section:SetPoint("TOPLEFT", popup, "TOPLEFT", 14, top)
    popup.section:SetText((L["Quem faz (%d)"]):format(#makers))
    popup.note:ClearAllPoints()
    popup.note:SetPoint("TOPLEFT", popup, "TOPLEFT", 14, top - 20)
    popup.note:SetShown(#makers == 0)
    local list = window.makers
    list.visible = math.max(1, math.min(#makers, state.recipeMissing and 4 or 7))
    list:SetHeight(list.visible * 26)
    list:ClearAllPoints()
    list:SetPoint("TOPLEFT", popup, "TOPLEFT", 14, top - 18)
    list:SetItems(makers, true)
    list:SetShown(#makers > 0)
    popup:SetHeight(-top + 18 + list.visible * 26 + 14)
    popup:Show()
    arrangeSide()
end

local function drawDetail(member, profs, selected, learned)
    local detail = window.detail
    for _, part in ipairs({ detail.whisper, detail.invite, detail.rankBox, detail.remove, detail.notes[1], detail.notes[2], detail.notes[1].readOnly, detail.notes[2].readOnly, detail.section, detail.note, detail.hint }) do part:Hide() end
    for _, row in ipairs(detail.profs) do row:Hide() end
    detail.name:SetText("")
    detail.line1:SetText("")
    if member then drawMember(detail, member, profs, selected, learned)
    else
        detail.hint:SetText(state.tab == "recipes" and L["Clique numa receita para ver o que é preciso e quem faz."]
            or L["Clique em alguém para ver as profissões e o que a pessoa sabe fazer."])
        detail.hint:Show()
    end
    if learned then drawRecipePanel(selected, learned) end
    window.recipePanel:SetShown(learned ~= nil)
end

function ns.refreshUI(resetScroll)
    if not window or not window:IsShown() then return end
    local onlineOnly = ns.db.options.onlineOnly
    local search = ns.fold(window.search:GetText())
    local inGuild = IsInGuild()

    ns.guildDB()
    window.title:SetText(inGuild and (ns.guildName or "Guild") or L["Você não está em uma guild"])
    local withAddon = 0
    for _, guid in ipairs(ns.order) do
        local record = ns.record(guid)
        if record and record.addon then withAddon = withAddon + 1 end
    end
    window.subtitle:SetText(inGuild and (L["%d online de %d · %d com o GuildFolk"]):format(ns.online or 0, #ns.order, withAddon) or "")
    local newVersion = ns.newVersion()
    if newVersion then
        window.subtitle:SetText((window.subtitle:GetText() or "") .. "  |cffffd100" .. (L["Versão %s disponível"]):format(newVersion) .. "|r")
    end
    ns.drawMotd(inGuild)
    local canInvite = inGuild and ns.plain(ns.call(CanGuildInvite)) and true or false
    window.inviteButton:SetShown(canInvite)
    if not canInvite then window.inviteBox:Hide() end

    for _, tab in ipairs(window.tabs) do
        local active = tab.key == state.tab
        tab.bg:SetColorTexture(active and 0.36 or 0.17, active and 0.29 or 0.17, active and 0.08 or 0.21, 1)
    end
    window.onlineButton.bg:SetColorTexture(onlineOnly and 0.14 or 0.17, onlineOnly and 0.36 or 0.17, onlineOnly and 0.18 or 0.21, 1)
    window.search.hint:SetText(state.tab == "members" and L["Nome, nota, zona ou profissão"]
        or state.tab == "dungeons" and L["Masmorra, boss ou item"] or L["Nome da receita"])

    local member, profs, selected, learned
    if state.tab == "members" or state.tab == "recipes" then member, profs, selected, learned = selection() end
    -- o menu aberto é de uma pessoa só: trocou de pessoa ou de aba, fecha
    local open = openEntry()
    local guid = open and open.guid
    if secureMenu and secureMenu.guid ~= guid then ns.closeSecureMenu() end
    -- só refaz quando algo mudou, para não atrapalhar um clique no meio
    if secureMenu and secureMenu:IsShown() and secureMenu.kind == "rank" and not InCombatLockdown()
        and secureMenu.state ~= rankState(open) then
        secureMenu:Hide()
        ns.openSecureMenu("rank", secureMenu.opener, secureMenu.goal)
    end
    for _, column in ipairs(window.columns) do column:SetShown(state.tab == "members") end
    window.footer:SetText((state.tab == "bosses" and ns.guideHint()
        or state.tab == "dungeons" and ns.dungeonHint()
        or state.tab == "chat" and L["Clique num nome: ver a ficha.   Clique direito: mais opções."]
        or L["Clique direito num nome: mais opções.   Shift+clique numa receita: linkar no chat."])
        .. (ns.originalKey and (L["   Janela original da guild: %s."]):format(ns.originalKey) or ""))
    window.shopButton.text:SetText((L["Lista de compras (%d)"]):format(ns.shopCount()))
    ns.drawChatTab(window.tabs[1])
    if state.tab == "chat" then
        window.empty:SetText("")
        window.recipePanel:Hide()
        if open then drawCard(open) end
        window.card:SetShown(open ~= nil)
        drawRecipe({})
        return
    end

    window.card:Hide()
    if state.tab == "bosses" then
        window.empty:SetText("")
        window.recipePanel:Hide()
        drawRecipe({})
        ns.drawGuide()
        return
    end
    if state.tab == "dungeons" then
        window.empty:SetText("")
        window.recipePanel:Hide()
        drawRecipe({})
        ns.drawDungeons(resetScroll)
        return
    end
    local index = ns.recipeIndex()
    local counts, total
    if state.tab == "members" then
        local rows
        rows, counts, total = memberRows(search, onlineOnly)
        window.list:SetItems(rows, not resetScroll)
        window.empty:SetText(#rows == 0 and (inGuild and L["Ninguém encontrado com esse filtro."] or L["Entre em uma guild para ver os membros aqui."]) or "")
    else
        local rows
        rows, counts, total = recipeRows(index, search, onlineOnly)
        window.recipes:SetItems(rows, not resetScroll)
        window.empty:SetText(#rows > 0 and "" or total > 0 and L["Nenhuma receita encontrada com esse filtro."]
            or L["Nenhuma receita ainda. As suas aparecem sozinhas, e as dos colegas chegam conforme eles usam o GuildFolk."])
    end
    -- profissões que ninguém tem ficam fora do menu
    local y = 0
    for _, filter in ipairs(window.filters) do
        local count = filter.prof and (counts[filter.prof] or 0) or total
        local visible = not filter.prof or count > 0 or state.prof == filter.prof
        filter:SetShown(visible)
        if visible then
            filter:ClearAllPoints()
            filter:SetPoint("TOPLEFT", filter:GetParent(), "TOPLEFT", 0, -y)
            y = y + 33
            filter.count:SetText(count)
            local active = state.prof == filter.prof
            filter.bg:SetColorTexture(active and 1 or 1, active and 0.82 or 1, active and 0 or 1, active and 0.18 or 0.04)
        end
    end
    drawDetail(member, profs, selected, learned)
    drawRecipe(index)
end
ns.onChange(function() ns.refreshUI() end)

function ns.toggle()
    if not ns.db then return end
    if not window then build() end
    window:SetShown(not window:IsShown())
end

function ns.openMember(guid, prof)
    if not window then build() end
    window:Show()
    ns.showTab("members")
    selectMember(guid, prof)
end

function GuildFolk_OnCompartmentClick() ns.toggle() end

---------------------------------------------------------------- atalho da guild

-- A tecla passa a clicar neste botão. A função original do jogo não é substituída,
-- assim a janela da Blizzard continua funcionando normal quando você abrir por ela.
local clicker = CreateFrame("Button", "GuildFolkToggle", UIParent)
clicker:SetScript("OnClick", function() ns.toggle() end)
local overlay, bindSignature

function ns.setupShortcut()
    if not ns.db then return end
    if InCombatLockdown() then ns.shortcutPending = true return end
    ns.shortcutPending = false
    local enabled = ns.db.options.shortcut
    local keys = { GetBindingKey("TOGGLEGUILDTAB") }
    local signature = tostring(enabled) .. table.concat(keys, ",")
    if signature ~= bindSignature then
        bindSignature = signature
        ClearOverrideBindings(clicker)
        ns.originalKey = nil
        if enabled then
            for _, key in ipairs(keys) do SetOverrideBindingClick(clicker, false, key, "GuildFolkToggle") end
            local base = keys[1]
            if base and not base:find("-", 1, true) then
                for _, modifier in ipairs({ "SHIFT-", "CTRL-", "ALT-" }) do
                    local action = GetBindingAction(modifier .. base)
                    if not action or action == "" then
                        SetOverrideBinding(clicker, false, modifier .. base, "TOGGLEGUILDTAB")
                        ns.originalKey = modifier .. base
                        break
                    end
                end
            end
        end
    end

    local micro = GuildMicroButton
    if micro and not overlay then
        overlay = CreateFrame("Button", nil, micro)
        overlay:SetAllPoints(micro)
        overlay:SetFrameLevel(micro:GetFrameLevel() + 5)
        overlay:RegisterForClicks("LeftButtonUp")
        overlay:SetScript("OnClick", function() ns.toggle() end)
        overlay:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText("GuildFolk")
            GameTooltip:AddLine(L["Clique direito: janela original da guild"], 1, 1, 1)
            GameTooltip:Show()
        end)
        overlay:SetScript("OnLeave", hideTooltip)
        -- Barras como a da NaowhUI e a do EllesmereUI clicam no botão do jogo por código, sem passar
        -- pelo nosso. Se isso abriu a janela original, troca pela nossa.
        micro:HookScript("OnClick", function(_, mouse)
            if mouse == "RightButton" or not ns.db.options.shortcut or InCombatLockdown() then return end
            if CommunitiesFrame and CommunitiesFrame:IsShown() then
                HideUIPanel(CommunitiesFrame)
                ns.toggle()
            end
        end)
        -- o clique direito atravessa e chega no botão do jogo
        if overlay.SetPassThroughButtons then pcall(overlay.SetPassThroughButtons, overlay, "RightButton") end
    end
    if overlay then overlay:SetShown(enabled) end
end

---------------------------------------------------------------- link de profissão no chat

-- Clicou em [Ferraria] no chat e o jogo não abriu nada: mostra o que o addon sabe da pessoa.
if hooksecurefunc and SetItemRef then
    hooksecurefunc("SetItemRef", function(link)
        link = ns.plain(link)
        local guid, prof = type(link) == "string" and link:match("^trade:(Player%-[^:]+):%d+:(%d+)")
        prof = tonumber(prof)
        if not guid or not ns.roster[guid] or not ns.profById[prof or 0] or IsModifiedClick() then return end
        C_Timer.After(0.8, function()
            if ProfessionsFrame and ProfessionsFrame:IsShown() then return end
            ns.openMember(guid, prof)
        end)
    end)
end

---------------------------------------------------------------- comandos

SLASH_GUILDFOLK1 = "/gfolk"
SLASH_GUILDFOLK2 = "/guildfolk"
SLASH_GUILDFOLK3 = "/ddd" -- os dois do nome antigo continuam valendo
SLASH_GUILDFOLK4 = "/guildddd"
SlashCmdList.GUILDFOLK = function(message)
    message = ns.fold(message):match("^%s*(.-)%s*$")
    if message == "atalho" or message == "shortcut" then
        ns.db.options.shortcut = not ns.db.options.shortcut
        ns.setupShortcut()
        ns.print(ns.db.options.shortcut and L["o atalho da guild agora abre o GuildFolk."]
            or L["o atalho da guild voltou a abrir a janela do jogo."])
    elseif message == "status" then
        local native, noted, synced = 0, 0, 0
        for _, guid in ipairs(ns.order) do
            local member, record = ns.roster[guid], ns.record(guid)
            if member.native then native = native + 1 end
            if member.noteProfs then noted = noted + 1 end
            if record and record.addon then synced = synced + 1 end
        end
        ns.print((L["versão %s, interface %s."]):format(ns.VERSION, tostring((select(4, GetBuildInfo())))))
        ns.print((L["membros: %d. Profissão pelo jogo: %d, pela nota: %d, pelo addon: %d."]):format(#ns.order, native, noted, synced))
        local titled, total = 0, 0
        for id, data in pairs(ns.char.profs) do
            if ns.profById[id].crafts then
                for _, recipe in ipairs(data.r or {}) do
                    total = total + 1
                    if select(3, ns.titleOf(recipe)) then titled = titled + 1 end
                end
            end
        end
        if total > 0 then ns.print((L["receitas com o título do jogo: %d de %d."]):format(titled, total)) end
        ns.print((L["caixa de cargo da Blizzard: %s."]):format(ns.directLog))
        ns.print(ns.gameSharesRecipes() and L["O jogo compartilha receitas da guild: sim."] or L["O jogo compartilha receitas da guild: não."])
        local mine = {}
        for id, data in pairs(ns.char.profs) do
            mine[#mine + 1] = ns.profById[id].name .. " " .. (data.r and #data.r or 0)
        end
        table.sort(mine)
        if #mine > 0 then ns.print((L["suas receitas: %s."]):format(table.concat(mine, ", "))) end
    elseif message == "lista" or message == "list" then
        ns.toggleShop()
    elseif message == "reset" then
        ns.db.options.position, ns.db.options.shopPosition, ns.db.options.shopAtAuction = nil, nil, nil
        movedFrom = nil
        if window then
            window:ClearAllPoints()
            window:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
        end
    elseif message == "" then
        ns.toggle()
    else
        ns.print(L["/gfolk abre a janela. Também tem: /gfolk lista, /gfolk atalho, /gfolk status, /gfolk reset."])
    end
end
