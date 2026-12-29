local ADDON, ns = ...
local L, plain = ns.L, ns.plain

-- Troca de cargo direta. Só a caixa de cargo da própria Blizzard consegue ir de um cargo a outro sem
-- passar pelos do meio, e ela só funciona se a ficha tiver sido aberta por código do jogo. Então:
--   1. um botão protegido, invisível, fica em cima da nossa caixa de cargo;
--   2. ao apertar, ele abre a janela original (deixada invisível e fora da tela);
--   3. ao soltar, ele clica na pessoa dentro dela, e a ficha original aparece no lugar da nossa caixa.
-- Nada aqui escreve em tabelas da Blizzard: só muda posição e transparência, e devolve tudo no fim.
local OPEN_ORIGINAL = "/click GuildMicroButton RightButton"
local LOADING_LIMIT, READY_LIMIT = 4, 20
local ROW_HEIGHT = 20

local session, hotspot, disabled
ns.directLog = "-"

local function original() return CommunitiesFrame end
local function originalShown() local f = original() return f and f:IsShown() and true or false end
local function detailFrame() local f = original() return f and f.GuildMemberDetailFrame end
local function scrollBox() local f = original() return f and f.MemberList and f.MemberList.ScrollBox end

local function savePoints(frame)
    local points = {}
    for index = 1, frame:GetNumPoints() do points[index] = { frame:GetPoint(index) } end
    return { frame = frame, points = points }
end

local function restorePoints(saved)
    if not saved or #saved.points == 0 then return end
    saved.frame:ClearAllPoints()
    for _, point in ipairs(saved.points) do saved.frame:SetPoint(unpack(point, 1, 5)) end
end

-- A linha da pessoa na lista original e se os dados dela continuam limpos (sem mão de addon).
local function findEntry(guid)
    local box = scrollBox()
    local target = box and box.ScrollTarget
    if not target or not originalShown() then return nil end
    local others = false
    for _, child in ipairs({ target:GetChildren() }) do
        local info = child.memberInfo
        if type(info) == "table" and child:IsShown() and not child.isInvitation then
            others = true
            if plain(info.guid) == guid then return child, issecurevariable(child, "memberInfo") and true or false end
        end
    end
    return nil, others
end

local function conceal()
    local frame = original()
    if not (session and session.own and frame) then return end
    if not session.framePoints then session.framePoints = savePoints(frame) end
    frame:SetAlpha(0)
    -- o jogo pode devolver a janela para o canto dela; a nossa posição é a única presa por TOPRIGHT
    if frame:GetPoint(1) ~= "TOPRIGHT" then
        frame:ClearAllPoints()
        frame:SetPoint("TOPRIGHT", UIParent, "TOPLEFT", -300, 0)
    end
end

-- A lista só cria as linhas que cabem nela; mais alta, fora da tela, cria a de todo mundo.
local function stretch()
    local box = scrollBox()
    if session.boxPoints or not session.own or not box then return end
    session.boxPoints = savePoints(box)
    local count = 0
    for _ in pairs(ns.roster) do count = count + 1 end
    box:SetPoint("BOTTOMRIGHT", original().MemberList, "BOTTOMRIGHT", 0, -ROW_HEIGHT * (count + 5))
end

local function finish()
    local old = session
    if not old then return end
    session = nil
    if old.own and originalShown() then HideUIPanel(original()) end
    local detail = detailFrame()
    if old.detailPoints and detail then
        detail:SetIgnoreParentAlpha(false)
        detail:SetFrameStrata("MEDIUM")
        restorePoints(old.detailPoints)
    end
    restorePoints(old.boxPoints)
    if old.own and original() then
        restorePoints(old.framePoints)
        original():SetAlpha(1)
    end
    ns.refreshFromServer()
    ns.refreshUI()
end
ns.closeDirect = finish

-- Não deu: volta para a lista do addon, que vai um cargo por vez, e diz o motivo.
local function fail(reason, forGood)
    ns.directLog = reason
    if forGood then disabled = true end
    finish()
    ns.print((L["Não consegui abrir a caixa de cargo da Blizzard (%s). Use a lista do addon."]):format(reason))
    local member, _, box = ns.rankTarget()
    if member and not InCombatLockdown() and not (ns.secureMenu and ns.secureMenu:IsShown()) then ns.openSecureMenu("rank", box) end
end

-- Põe a ficha original de um jeito que a caixa de cargo dela caia em cima da nossa.
local function reveal()
    local detail, _, _, box = detailFrame(), ns.rankTarget()
    if not box then return finish() end
    session.revealed = true
    ns.directLog = "ok"
    if not session.own then return end
    session.detailPoints = savePoints(detail)
    detail:SetIgnoreParentAlpha(true)
    detail:SetFrameStrata("DIALOG")
    detail:ClearAllPoints()
    detail:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
    local drop = detail.RankDropdown
    local dx, dy = drop:GetLeft() - detail:GetLeft(), detail:GetTop() - drop:GetTop()
    local ratio = box:GetEffectiveScale() / detail:GetEffectiveScale()
    detail:ClearAllPoints()
    detail:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", box:GetLeft() * ratio - dx, box:GetTop() * ratio + dy)
end

local function preClick(self, _, down)
    if InCombatLockdown() then return end
    self:SetAttribute("type", nil)
    self:SetAttribute("useOnKeyDown", down and true or false)
    if down then
        local member = ns.rankTarget()
        if not member or session then return end
        session = { guid = member.guid, name = member.name, from = member.rankIndex, at = GetTime(), own = not originalShown() }
        if session.own then
            self:SetAttribute("macrotext", OPEN_ORIGINAL)
            self:SetAttribute("type", "macro")
        end
    elseif session and not session.revealed then
        local entry, clean = findEntry(session.guid)
        if entry and clean then
            self:SetAttribute("clickbutton", entry)
            self:SetAttribute("type", "click")
            session.clicked = true
        end
    end
end

local function postClick(_, _, down)
    if not session then return end
    conceal()
    if down or not session.clicked then return end
    session.clicked = nil
    local detail = detailFrame()
    if detail and detail:IsShown() then reveal() else fail("detail", true) end
end

local function buildHotspot()
    hotspot = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
    hotspot:Hide()
    hotspot:SetFrameStrata("DIALOG")
    hotspot:RegisterForClicks("LeftButtonDown", "LeftButtonUp")
    hotspot:SetScript("PreClick", preClick)
    hotspot:SetScript("PostClick", postClick)
    ns.rankHotspot = hotspot
end

local function placeHotspot()
    if InCombatLockdown() then return end
    local member, _, box = ns.rankTarget()
    if disabled or not member or (session and session.revealed) or (ns.secureMenu and ns.secureMenu:IsShown()) then
        if hotspot and hotspot:IsShown() then hotspot:Hide() end
        return
    end
    if not hotspot then buildHotspot() end
    local ratio = box:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local left, top, width, height = box:GetLeft() * ratio, box:GetTop() * ratio, box:GetWidth() * ratio, box:GetHeight() * ratio
    local where = ("%.1f %.1f %.1f %.1f"):format(left, top, width, height)
    if hotspot.where ~= where then
        hotspot.where = where
        hotspot:SetSize(width, height)
        hotspot:ClearAllPoints()
        hotspot:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    end
    if not hotspot:IsShown() then hotspot:Show() end
end

local function watch()
    if not session then return end
    local member, now = ns.rankTarget(), GetTime()
    if not member or member.guid ~= session.guid or member.rankIndex ~= session.from then return finish() end
    if session.doneAt then
        if now >= session.doneAt then finish() end
        return
    end
    if not originalShown() then
        if session.seen then return finish() end
        if now - session.at > LOADING_LIMIT then fail("window") end
        return
    end
    session.seen = true
    conceal()
    if session.revealed then
        if not detailFrame():IsShown() then finish() end
        return
    end
    local entry, clean = findEntry(session.guid)
    if entry then
        if not clean then return fail("taint", true) end
        if not session.ready then
            session.ready = now
            ns.refreshUI()
        elseif now - session.ready > READY_LIMIT then
            finish()
        end
    else
        -- a lista chegou e a pessoa não está na parte que aparece
        if clean then stretch() end
        if now - session.at > LOADING_LIMIT then fail("list") end
    end
end

-- O que a nossa caixa mostra enquanto a original não aparece.
function ns.directText(member)
    if not session or session.revealed or session.guid ~= member.guid then return nil end
    return session.ready and L["escolher o cargo"] or "..."
end

function ns.directMessage(text)
    if session and session.revealed and text:find(session.name, 1, true) then session.doneAt = GetTime() + 0.3 end
end

local watcher, elapsed = CreateFrame("Frame"), 0
watcher:SetScript("OnUpdate", function(_, delta)
    watch()
    elapsed = elapsed + delta
    if elapsed < 0.1 and not session then return end
    elapsed = 0
    placeHotspot()
end)
ns.rankWatcher = watcher

watcher:RegisterEvent("PLAYER_REGEN_DISABLED")
watcher:RegisterEvent("ADDON_ACTION_FORBIDDEN")
watcher:RegisterEvent("ADDON_ACTION_BLOCKED")
watcher:SetScript("OnEvent", function(_, event, addon, action)
    if event == "PLAYER_REGEN_DISABLED" then
        finish()
        if hotspot then hotspot:Hide() end
    elseif session and addon == ADDON then
        fail("blocked: " .. tostring(plain(action)), true)
    end
end)
