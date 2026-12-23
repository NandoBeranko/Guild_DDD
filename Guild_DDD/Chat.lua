-- Guild_DDD: a aba de chat da guild.
-- O histórico de antes de você entrar vem do próprio jogo. Se ele não mandar, usa o que o addon guardou.
local _, ns = ...
local L = ns.L
local ui = ns.ui

local MAX_LINES, MAX_SAVED = 400, 200
local GREEN = { 0.25, 1, 0.25 }

local sessionStart = ns.now()
local live = {}      -- mensagens desta sessão
local unread = 0
local messages, online, input, bottom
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
    return ("|cff808080%s|r |Hguildddd:%s|h|cff%02x%02x%02x%s|r|h: %s"):format(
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

---------------------------------------------------------------- construção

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
    messages:SetSize(690, 410)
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
        local guid = link:match("^guildddd:(.*)$")
        if not guid then
            SetItemRef(link, text, mouse, DEFAULT_CHAT_FRAME)
        elseif ns.roster[guid] then
            if mouse == "RightButton" then ns.whisper(ns.roster[guid]) else ns.selectMember(guid) end
        end
    end)
    messages:SetScript("OnHyperlinkEnter", function(self, link)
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
    bottom:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", -10, 10)
    bottom:Hide()

    input = CreateFrame("EditBox", nil, chat)
    input:SetPoint("TOPLEFT", chat, "TOPLEFT", 0, -438)
    input:SetSize(714, 32)
    input:SetFontObject("ChatFontNormal")
    input:SetTextInsets(12, 12, 0, 0)
    input:SetAutoFocus(false)
    input:SetMaxBytes(256)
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
    online = ui.scrollList(side, 26, 17, function(row)
        row.name = ui.label(row, "GameFontHighlight", 144)
        row.name:SetPoint("LEFT", row, "LEFT", 10, 0)
        row.where = ui.label(row, "GameFontDisableSmall", 94, "RIGHT")
        row.where:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row:SetScript("OnClick", function(self, mouse)
            if mouse == "RightButton" then ns.whisper(self.item) else ns.selectMember(self.item.guid) end
        end)
    end, function(row, member)
        local r, g, b = ui.classColor(member.class)
        local dim = member.online and 1 or 0.55
        row.name:SetText(member.name)
        row.name:SetTextColor(r * dim, g * dim, b * dim)
        row.where:SetText(member.online and member.zone or ui.ago(member.away))
        row.mark:Hide()
    end)
    online:SetPoint("TOPLEFT", side, "TOPLEFT", 14, -14)
    online:SetSize(262, 442)
end

function ns.drawChatTab(tab)
    if ns.chatVisible() then
        unread = 0
        local members = {}
        for _, guid in ipairs(ns.order) do
            local member = ns.roster[guid]
            if member.online or not ns.db.options.onlineOnly then members[#members + 1] = member end
        end
        table.sort(members, function(a, b)
            if a.online ~= b.online then return a.online end
            if not a.online and (a.away or 1e9) ~= (b.away or 1e9) then return (a.away or 1e9) < (b.away or 1e9) end
            if a.name ~= b.name then return a.name < b.name end
            return a.guid < b.guid
        end)
        online:SetItems(members, true)
    end
    tab.text:SetText(unread > 0 and ("Chat (%d)"):format(unread) or "Chat")
end
