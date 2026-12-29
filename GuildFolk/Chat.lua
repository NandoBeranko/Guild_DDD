-- GuildFolk: a aba de chat da guild.
-- O histórico de antes de você entrar vem do próprio jogo. Se ele não mandar, usa o que o addon guardou.
local _, ns = ...
local L = ns.L
local ui = ns.ui

local MAX_LINES, MAX_SAVED = 400, 200
local GREEN = { 0.25, 1, 0.25 }

local sessionStart = ns.now()
local live = {}      -- mensagens desta sessão
local unread = 0
local messages, online, input, bottom, motd
local finder, drawMembers
local askedHistory

local function savedLog()
    local data = ns.guildDB()
    if not data then return nil end
    data.chat = data.chat or {}
    return data.chat
end

---------------------------------------------------------------- mostrar

local function lineOf(entry)
    local member = ns.roster[entry.guid or ""]
    local name = member and member.name or entry.name or "?"
    local r, g, b = ui.classColor(member and member.class)
    local time = date(entry.t > sessionStart - 43200 and "%H:%M" or L["%d/%m %H:%M"], entry.t)
    return ("|cff808080%s|r |Hguildfolk:%s|h|cff%02x%02x%02x%s|r|h: %s"):format(
        time, entry.guid or "", r * 255, g * 255, b * 255, name, entry.text)
end

local function show(entry)
    messages:AddMessage(lineOf(entry), GREEN[1], GREEN[2], GREEN[3])
end

local function guildStream()
    if not C_Club then return nil end
    local clubId = ns.plain(ns.call(C_Club.GetGuildClubId))
    local streams = clubId and ns.call(C_Club.GetStreams, clubId)
    if ns.plain(streams) == nil then return nil end
    for _, stream in ipairs(streams) do
        if stream.streamType == Enum.ClubStreamType.Guild then return clubId, ns.plain(stream.streamId) end
    end
end

local function gameHistory()
    local list = {}
    local clubId, streamId = guildStream()
    if not streamId then return list end
    local ranges = ns.plain(ns.call(C_Club.GetMessageRanges, clubId, streamId))
    local range = ranges and ranges[#ranges]
    if not range then return list end
    for _, message in ipairs(ns.plain(ns.call(C_Club.GetMessagesBefore, clubId, streamId, range.newestMessageId, 100)) or {}) do
        local epoch = ns.plain(message.messageId and message.messageId.epoch)
        local text, author = ns.plain(message.content), message.author or {}
        local when = epoch and math.floor(tonumber(epoch) / 1000000)
        if when and text and not message.destroyed and when < sessionStart then
            list[#list + 1] = { t = when, guid = ns.plain(author.guid), name = ns.plain(author.name), text = text }
        end
    end
    return list
end

local function redraw()
    if not messages then return end
    messages:Clear()
    local older = gameHistory()
    if #older == 0 then
        for _, entry in ipairs(savedLog() or {}) do
            if entry.t < sessionStart then older[#older + 1] = entry end
        end
    end
    for _, entry in ipairs(older) do show(entry) end
    for _, entry in ipairs(live) do show(entry) end
end

function ns.requestChatHistory()
    if not askedHistory then
        local clubId, streamId = guildStream()
        if streamId then
            askedHistory = true
            local ranges = ns.plain(ns.call(C_Club.GetMessageRanges, clubId, streamId))
            if not ranges or #ranges == 0 then ns.call(C_Club.RequestMoreMessagesBefore, clubId, streamId, nil) end
        end
    end
    redraw()
end

function ns.onChatHistory(clubId, streamId)
    if not messages then return end
    local club, stream = guildStream()
    if stream and stream == ns.plain(streamId) and club == ns.plain(clubId) then ns.debounce("history", 0.3, redraw) end
end

function ns.onGuildChat(text, sender, ...)
    local guid = select(10, ...)
    text, sender, guid = ns.plain(text), ns.plain(sender), ns.plain(guid)
    if not text or not sender then return end
    if not guid or guid == "" then guid = ns.guidByName(sender) end
    local entry = { t = ns.now(), guid = guid, name = ns.displayName(sender), text = text }
    live[#live + 1] = entry
    if #live > MAX_LINES then table.remove(live, 1) end
    local log = savedLog()
    if log then
        log[#log + 1] = entry
        while #log > MAX_SAVED do table.remove(log, 1) end
    end
    if messages then show(entry) end
    if not ns.chatVisible() and guid ~= ns.me then
        unread = unread + 1
        ns.changed()
    end
end

---------------------------------------------------------------- escrever

local function sendText(self)
    local text = self:GetText():match("^%s*(.-)%s*$")
    if text == "" then
        self:ClearFocus()
        return
    end
    if text:sub(1, 1) == "/" then
        ns.print(L["comandos com / só funcionam no chat normal do jogo. Não enviei nada."])
        return
    end
    if C_GuildInfo and C_GuildInfo.CanSpeakInGuildChat and not ns.call(C_GuildInfo.CanSpeakInGuildChat) then
        ns.print(L["seu cargo não pode falar no chat da guild."])
        return
    end
    if C_ChatInfo.InChatMessagingLockdown and ns.call(C_ChatInfo.InChatMessagingLockdown) then
        ns.print(L["o jogo bloqueia mensagens de addon durante esta luta. O texto ficou na caixa."])
        return
    end
    C_ChatInfo.SendChatMessage(text, "GUILD")
    self:SetText("")
end

---------------------------------------------------------------- mensagem do dia

local MESSAGES_HEIGHT = 410

-- Fica sempre embaixo do chat, como na janela original.
function ns.drawMotd(inGuild)
    local text = inGuild and C_GuildInfo and ns.plain(ns.call(C_GuildInfo.GetMOTD)) or ""
    if text == motd.raw then return end
    motd.raw = text
    motd.url = ns.findURL(text)
    motd:SetShown(text ~= "")
    if text == "" then
        messages:SetHeight(MESSAGES_HEIGHT)
        return
    end
    local shown = text:gsub('^"(.*)"$', "%1")
    if motd.url then
        -- o link aparece em azul, para dar a entender que é clicável
        local first, last = shown:find(motd.url, 1, true)
        shown = shown:sub(1, first - 1) .. "|cff66bbff" .. motd.url .. "|r" .. shown:sub(last + 1)
    end
    motd.text:SetText((L["Mensagem do dia: \"%s\""]):format(shown))
    -- a mensagem pode ocupar mais de uma linha; o chat encolhe para caber
    local height = math.max(18, math.min(58, math.ceil(motd.text:GetStringHeight() or 18)))
    motd:SetHeight(height + 12)
    messages:SetHeight(MESSAGES_HEIGHT - height - 12)
end

-- Addon não pode mexer na área de transferência: abre uma caixa com o texto já selecionado.
local function copyBox(parent, width)
    local copy = CreateFrame("EditBox", nil, parent)
    copy:SetSize(width, 28)
    copy:SetFontObject("GameFontHighlightSmall")
    copy:SetTextInsets(10, 10, 0, 0)
    copy:SetAutoFocus(false)
    ui.box(copy, 0.03, 0.03, 0.04, 1)
    ui.outline(copy, 1, 0.82, 0, 0.7)
    copy.hint = ui.label(copy, "GameFontNormalSmall", 130, "RIGHT")
    copy.hint:SetPoint("RIGHT", copy, "LEFT", -8, 0)
    copy:Hide()
    copy:SetScript("OnTextChanged", function(self, typed)
        -- digitou por cima sem querer: volta o texto
        if typed then
            self:SetText(self.value)
            self:HighlightText()
        end
    end)
    copy:SetScript("OnKeyDown", function(self, key)
        if key == "C" and (IsControlKeyDown() or (IsMetaKeyDown and IsMetaKeyDown())) then
            self.hint:SetText(L["Copiado!"])
            C_Timer.After(0.8, function() self:Hide() end)
        end
    end)
    copy:SetScript("OnEscapePressed", function(self) self:Hide() end)
    copy:SetScript("OnEnterPressed", function(self) self:Hide() end)
    copy:SetScript("OnEditFocusLost", function(self) self:Hide() end)
    function copy.open(value)
        copy.value = value
        copy.hint:SetText(L["Aperte Ctrl+C"])
        copy:SetText(value)
        copy:Show()
        copy:SetFocus()
        copy:HighlightText()
    end
    return copy
end
ui.copyBox = copyBox

local function buildMotd(window, area)
    motd = CreateFrame("Button", nil, area)
    motd:SetPoint("BOTTOMLEFT", area, "BOTTOMLEFT", 1, 1)
    motd:SetSize(712, 30)
    motd:Hide()
    ui.box(motd, 0.10, 0.10, 0.13, 1)
    motd.text = ui.label(motd, "GameFontNormal", 690)
    motd.text:SetWordWrap(true)
    motd.text:SetPoint("LEFT", motd, "LEFT", 11, 0)
    window.motd = motd

    local copy = copyBox(area, 560)
    copy:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", -2, 2)
    copy:SetScript("OnHide", function() motd:SetShown(motd.raw ~= "") end)
    window.copy = copy

    motd:SetScript("OnClick", function(self)
        if not self.url then return end
        self:Hide()
        copy.open(self.url)
    end)
    motd:SetScript("OnEnter", function(self)
        if not self.url then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["Clique para copiar o link"])
        GameTooltip:Show()
    end)
    motd:SetScript("OnLeave", ui.hideTooltip)
end

---------------------------------------------------------------- construção

-- Coroa dourada para o mestre e os líderes, a outra para os oficiais: as mesmas da janela original.
local function crownOf(member)
    local roles = Enum.ClubRoleIdentifier
    if roles and member.role then
        if member.role == roles.Owner or member.role == roles.Leader then return "Interface\\GroupFrame\\UI-Group-LeaderIcon" end
        if member.role == roles.Moderator then return "Interface\\GroupFrame\\UI-Group-AssistantIcon" end
        return nil
    end
    return member.rankIndex == 0 and "Interface\\GroupFrame\\UI-Group-LeaderIcon" or nil
end

-- Quem procura quer achar a pessoa: a busca olha a guild toda, mesmo com "Só online" ligado.
-- Cada palavra digitada precisa estar no nome, em qualquer ordem.
function drawMembers(keepPosition)
    if not online then return end
    local words, members = {}, {}
    for word in ns.fold(finder:GetText()):gmatch("%S+") do words[#words + 1] = word end
    for _, guid in ipairs(ns.order) do
        local member = ns.roster[guid]
        local shown = #words > 0 or member.online or not ns.db.options.onlineOnly
        if shown and #words > 0 then
            local name = ns.fold(member.name)
            for _, word in ipairs(words) do shown = shown and name:find(word, 1, true) ~= nil end
        end
        if shown then members[#members + 1] = member end
    end
    table.sort(members, ns.memberOrder)
    online:SetItems(members, keepPosition)
    online.empty:SetShown(#words > 0 and #members == 0)
end

function ns.buildChat(window)
    local chat = CreateFrame("Frame", nil, window)
    chat:SetPoint("TOPLEFT", window, "TOPLEFT", 12, -106)
    chat:SetSize(1016, 470)
    chat:Hide()
    window.chat = chat

    local area = CreateFrame("Frame", nil, chat)
    area:SetPoint("TOPLEFT", chat, "TOPLEFT", 0, 0)
    area:SetSize(714, 430)
    ui.box(area, 0.03, 0.03, 0.04, 1)

    messages = CreateFrame("ScrollingMessageFrame", nil, area)
    messages:SetPoint("TOPLEFT", area, "TOPLEFT", 12, -10)
    messages:SetSize(690, MESSAGES_HEIGHT)
    messages:SetFontObject(ChatFontNormal)
    messages:SetJustifyH("LEFT")
    messages:SetFading(false)
    messages:SetMaxLines(MAX_LINES)
    messages:SetIndentedWordWrap(true)
    messages:SetHyperlinksEnabled(true)
    messages:EnableMouseWheel(true)
    messages:SetScript("OnMouseWheel", function(self, delta)
        self:ScrollByAmount(IsShiftKeyDown() and delta * 15 or delta * 3)
        bottom:SetShown(not self:AtBottom())
    end)
    messages:SetScript("OnHyperlinkClick", function(self, link, text, mouse)
        local guid = link:match("^guildfolk:(.*)$")
        if not guid then
            SetItemRef(link, text, mouse, DEFAULT_CHAT_FRAME)
        elseif ns.roster[guid] then
            if mouse == "RightButton" then ns.openMemberMenu(ns.roster[guid]) else ns.openCard(guid) end
        end
    end)
    messages:SetScript("OnHyperlinkEnter", function(self, link)
        local member = ns.roster[link:match("^guildfolk:(.*)$") or ""]
        if member then
            ui.memberTooltip(self, member, "ANCHOR_CURSOR")
            return
        end
        local kind = link:match("^(%a+):")
        if kind ~= "item" and kind ~= "spell" and kind ~= "enchant" then return end
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        if pcall(GameTooltip.SetHyperlink, GameTooltip, link) then GameTooltip:Show() end
    end)
    messages:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide() end)

    bottom = ui.button(area, L["Ir para o fim"], 110, 22, function(self)
        messages:ScrollToBottom()
        self:Hide()
    end)
    bottom:SetPoint("BOTTOMRIGHT", messages, "BOTTOMRIGHT", 0, 4)
    bottom:Hide()
    buildMotd(window, area)

    input = CreateFrame("EditBox", nil, chat)
    input:SetPoint("TOPLEFT", chat, "TOPLEFT", 0, -438)
    input:SetSize(714, 32)
    input:SetFontObject("ChatFontNormal")
    input:SetTextInsets(12, 12, 0, 0)
    input:SetAutoFocus(false)
    -- o limite do chat vale para o texto que aparece; a parte escondida dos links ocupa mais, como na janela original
    input:SetMaxBytes(512)
    if input.SetVisibleTextByteLimit then input:SetVisibleTextByteLimit(255) end
    ui.box(input, 0.03, 0.03, 0.04, 1)
    ui.outline(input, 0.32, 0.32, 0.38, 1)
    input.hint = ui.label(input, "GameFontDisable")
    input.hint:SetPoint("LEFT", input, "LEFT", 12, 0)
    input.hint:SetText(L["Escreva para a guild e aperte Enter"])
    input:SetScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == "") end)
    input:SetScript("OnEnterPressed", sendText)
    input:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    ns.chatInput = input
    -- Shift+clique em item da bolsa com o cursor aqui coloca o link nesta caixa
    if hooksecurefunc and ChatFrameUtil and ChatFrameUtil.InsertLink then
        hooksecurefunc(ChatFrameUtil, "InsertLink", function(link)
            if link and input:HasFocus() then input:Insert(link) end
        end)
    end

    local side = CreateFrame("Frame", nil, chat)
    side:SetPoint("TOPLEFT", chat, "TOPLEFT", 726, 0)
    side:SetSize(290, 470)
    ui.box(side, 0.10, 0.10, 0.13, 1)

    finder = CreateFrame("EditBox", nil, side)
    finder:SetPoint("TOPLEFT", side, "TOPLEFT", 0, 38)
    finder:SetSize(290, 28)
    finder:SetFontObject("GameFontHighlightSmall")
    finder:SetTextInsets(10, 10, 0, 0)
    finder:SetAutoFocus(false)
    finder:SetMaxLetters(40)
    ui.box(finder, 0.03, 0.03, 0.04, 1)
    ui.outline(finder, 0.32, 0.32, 0.38, 1)
    finder.hint = ui.label(finder, "GameFontDisableSmall")
    finder.hint:SetPoint("LEFT", finder, "LEFT", 10, 0)
    finder.hint:SetText(L["Buscar jogador"])
    finder:SetScript("OnTextChanged", function(self)
        self.hint:SetShown(self:GetText() == "")
        drawMembers(false)
    end)
    finder:SetScript("OnEscapePressed", function(self)
        self:SetText("")
        self:ClearFocus()
    end)
    finder:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    chat:SetScript("OnHide", function() finder:SetText("") end)
    ns.chatFinder = finder

    online = ui.scrollList(side, 26, 17, function(row)
        row.name = ui.label(row, "GameFontHighlight", 144)
        row.name:SetPoint("LEFT", row, "LEFT", 10, 0)
        row.crown = row:CreateTexture(nil, "ARTWORK")
        row.crown:SetSize(12, 12)
        row:SetScript("OnEnter", function(self) ui.memberTooltip(self, self.item, "ANCHOR_LEFT") end)
        row:SetScript("OnLeave", ui.hideTooltip)
        row.where = ui.label(row, "GameFontDisableSmall", 94, "RIGHT")
        row.where:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row:SetScript("OnClick", function(self, mouse)
            if mouse == "RightButton" then ns.openMemberMenu(self.item) else ns.openCard(self.item.guid) end
        end)
    end, function(row, member)
        local r, g, b = ui.classColor(member.class)
        local dim = member.online and 1 or 0.55
        row.name:SetText(member.name)
        row.name:SetTextColor(r * dim, g * dim, b * dim)
        local crown = crownOf(member)
        row.crown:SetShown(crown ~= nil)
        if crown then
            row.crown:SetTexture(crown)
            row.crown:SetAlpha(member.online and 1 or 0.6)
            row.crown:ClearAllPoints()
            row.crown:SetPoint("LEFT", row, "LEFT", 13 + math.min(row.name:GetStringWidth() or 128, 128), 0)
        end
        row.name:SetWidth(crown and 128 or 144)
        row.where:SetText(member.online and member.zone or ui.ago(member.away))
        row.mark:Hide()
    end)
    online:SetPoint("TOPLEFT", side, "TOPLEFT", 14, -14)
    online:SetSize(262, 442)
    online.empty = ui.label(side, "GameFontDisableSmall", 262, "CENTER")
    online.empty:SetPoint("TOP", online, "TOP", 0, -14)
    online.empty:SetText(L["Ninguém com esse nome na guild."])
    online.empty:Hide()
    ns.chatMembers = online
end

function ns.drawChatTab(tab)
    if ns.chatVisible() then
        unread = 0
        drawMembers(true)
    end
    tab.text:SetText(unread > 0 and ("Chat (%d)"):format(unread) or "Chat")
end
