-- Guild_DDD: a lista de compras, e a compra dela na casa de leilões.
-- O jogo exige um clique para cada compra, então o botão compra um item por vez, na ordem da lista.
local _, ns = ...
local L = ns.L
local ui = ns.ui
local plain, call = ns.plain, ns.call

local WIDTH, HEIGHT, ROWS = 318, 372, 7
local SEARCH_TIMEOUT, BUY_TIMEOUT, CLICK_DELAY = 8, 15, 0.6
local EXPENSIVE = 2 -- avisa se for preciso pagar mais que isto vezes o menor preço

-- Materiais que os vendedores de NPC têm sempre. São pesquisados como os outros, com um aviso.
local VENDOR = {}
for _, id in ipairs({
    2880, 3466, 18567, 3857,                                   -- fundentes e carvão
    2320, 2321, 4291, 8343, 14341,                             -- linhas
    3371, 3372, 8925, 18256,                                   -- frascos
    4289, 2678, 2692, 3713, 2665, 159, 1179,                   -- sal, temperos, água e leite
    4470, 4399, 4400, 6217,                                    -- madeira, coronhas e vara de cobre
    2324, 2325, 2604, 2605, 6260, 6261, 4340, 4341, 4342, 10290, -- tinturas
}) do VENDOR[id] = true end

local panel
local atAuction = false
local checked = false    -- a pessoa já pediu os preços nesta visita ao leilão
local offers = {}        -- item -> { state, commodity, lots, skipped }
local queue = {}
local asking             -- item com pesquisa em andamento
local buying             -- compra em andamento
local searchToken, buyToken = 0, 0
local changedAt, lastKey = 0, nil
local acceptedPrice      -- compra cara que a pessoa já confirmou
local message

local function list()
    ns.char.shop = ns.char.shop or {}
    return ns.char.shop
end

-- "base" é o que a pessoa já tinha na bolsa quando o item entrou na lista. O que ela compra vai para o correio,
-- por isso as compras são contadas à parte e a bolsa não é lida de novo.
local function left(entry) return math.max(0, entry.need - entry.base - entry.bought) end

local function find(id)
    for index, entry in ipairs(list()) do if entry.id == id then return entry, index end end
end

local function nameOf(entry)
    local name = plain(call(C_Item.GetItemNameByID, entry.id))
    if name then entry.name = name else call(C_Item.RequestLoadItemDataByID, entry.id) end
    return entry.name or ("Item " .. entry.id)
end

local function money(amount)
    amount = math.floor(amount + 0.5)
    local gold, silver, copper = math.floor(amount / 10000), math.floor(amount / 100) % 100, amount % 100
    local parts = {}
    if gold > 0 then parts[#parts + 1] = "|cffffd700" .. gold .. "g|r" end
    if silver > 0 then parts[#parts + 1] = "|cffc7c7cf" .. silver .. "s|r" end
    if (copper > 0 and gold < 10) or #parts == 0 then parts[#parts + 1] = "|cffeda55f" .. copper .. "c|r" end
    return table.concat(parts, " ")
end

ns.money = money

---------------------------------------------------------------- pesquisa de preços

local refresh, pump

local function ask(id)
    offers[id] = { state = "queued", tries = 0 }
    queue[#queue + 1] = id
end

-- A quantidade mudou: o preço que estava ali não vale mais. No leilão, pesquisa de novo sozinho.
local function forget(id, keepAsking)
    offers[id] = nil
    if asking == id then
        asking = nil
        searchToken = searchToken + 1
    end
    if keepAsking and checked then ask(id) end
end

local function clearSearches()
    offers, queue, asking = {}, {}, nil
    searchToken = searchToken + 1
end

local function finishSearch(state)
    offers[asking].state = state
    asking = nil
    searchToken = searchToken + 1
    pump()
end

local function send(id)
    local key = C_AuctionHouse.MakeItemKey(id)
    local info = C_AuctionHouse.GetItemKeyInfo(key)
    if not info then return false end -- o jogo avisa com ITEM_KEY_ITEM_INFO_RECEIVED quando chegar
    local offer = offers[id]
    offer.commodity, offer.sent = info.isCommodity, true
    local order = info.isCommodity and Enum.AuctionHouseSortOrder.Price or Enum.AuctionHouseSortOrder.Buyout
    C_AuctionHouse.SendSearchQuery(key, { { sortOrder = order, reverseSort = false } }, true)
    return true
end

function pump()
    if atAuction and not asking and queue[1] and C_AuctionHouse.IsThrottledMessageSystemReady() then
        local id = table.remove(queue, 1)
        local offer = offers[id]
        if offer and offer.state == "queued" then
            asking = id
            offer.state, offer.sent = "searching", false
            searchToken = searchToken + 1
            local token = searchToken
            C_Timer.After(SEARCH_TIMEOUT, function()
                if token ~= searchToken or asking ~= id then return end
                offer.tries = offer.tries + 1
                if offer.tries < 2 then queue[#queue + 1] = id end
                finishSearch(offer.tries < 2 and "queued" or "noanswer")
            end)
            send(id)
        else
            return pump()
        end
    end
    refresh()
end

local function readCommodity(id)
    local lots, total = {}, 0
    for index = 1, C_AuctionHouse.GetNumCommoditySearchResults(id) or 0 do
        local result = C_AuctionHouse.GetCommoditySearchResultInfo(id, index)
        local count = result and result.quantity - (result.numOwnerItems or 0) or 0
        if count > 0 then
            lots[#lots + 1] = { price = result.unitPrice, count = count }
            total = total + count
        end
    end
    return lots, total
end

local function readItem(key)
    local lots = {}
    for index = 1, C_AuctionHouse.GetNumItemSearchResults(key) or 0 do
        local result = C_AuctionHouse.GetItemSearchResultInfo(key, index)
        if result and result.buyoutAmount and result.buyoutAmount > 0 and not result.containsOwnerItem then
            local count = math.max(1, result.quantity or 1)
            lots[#lots + 1] = { price = result.buyoutAmount / count, count = count, cost = result.buyoutAmount, auctionID = result.auctionID }
        end
    end
    table.sort(lots, function(a, b) return a.price < b.price end)
    return lots
end

local function onCommodity(id)
    if asking ~= id or not offers[id].commodity then return end
    local entry = find(id)
    local lots, total = readCommodity(id)
    if entry and total < left(entry) and not C_AuctionHouse.HasFullCommoditySearchResults(id) then
        C_AuctionHouse.RequestMoreCommoditySearchResults(id)
        return
    end
    offers[id].lots = lots
    finishSearch("ready")
end

local function onItem(key)
    local id = key and key.itemID
    if asking ~= id or offers[id].commodity or not offers[id].sent then return end
    offers[id].lots = readItem(key)
    finishSearch("ready")
end

-- A próxima compra de um item: { count, cost, top (o mais caro que entra), cheapest, auctionID }.
local function nextLot(entry)
    local offer, need = offers[entry.id], left(entry)
    if not offer or offer.state ~= "ready" or need == 0 or not offer.lots[1] then return nil end
    local cheapest = offer.lots[1].price
    if offer.commodity then
        local count, cost, top = 0, 0, cheapest
        for _, lot in ipairs(offer.lots) do
            local take = math.min(lot.count, need - count)
            if take <= 0 then break end
            count, cost, top = count + take, cost + take * lot.price, lot.price
        end
        return { count = count, cost = cost, top = top, cheapest = cheapest, commodity = true }
    end
    -- anúncios fechados: o mais barato que não passe do que falta; se só houver maiores, o de menor custo
    local pick
    for _, lot in ipairs(offer.lots) do if lot.count <= need then pick = lot break end end
    if not pick then
        for _, lot in ipairs(offer.lots) do if not pick or lot.cost < pick.cost then pick = lot end end
    end
    -- o custo de tudo o que falta, somando os anúncios que cabem
    local covered, whole = 0, 0
    for _, lot in ipairs(offer.lots) do
        if lot.count <= need - covered then covered, whole = covered + lot.count, whole + lot.cost end
    end
    return { count = pick.count, cost = pick.cost, whole = math.max(whole, pick.cost), top = pick.price, cheapest = cheapest, auctionID = pick.auctionID }
end

---------------------------------------------------------------- o próximo passo

-- Um passo por vez: "check", "checking", "buy", "confirm", "wait", "poor", "unsure" ou "end".
local function step()
    if buying then
        if buying.state == "quoted" then return "confirm", buying.entry, buying end
        if buying.state == "unsure" then return "unsure", buying.entry end
        return "wait", buying.entry
    end
    local unchecked, checking, poor = false, false, nil
    for _, entry in ipairs(list()) do
        if left(entry) > 0 then
            local offer = offers[entry.id]
            if not offer then unchecked = true
            elseif offer.state == "queued" or offer.state == "searching" then checking = true end
        end
    end
    if unchecked then return "check" end
    if checking then return "checking" end
    for _, entry in ipairs(list()) do
        local lot = nextLot(entry)
        if lot and not offers[entry.id].skipped then
            if lot.cost <= GetMoney() then return "buy", entry, lot end
            poor = poor or entry
        end
    end
    if poor then return "poor", poor end
    return "end"
end

local function checkAll(again)
    if again then clearSearches() end
    message, checked = nil, true
    for _, entry in ipairs(list()) do
        if left(entry) > 0 and not offers[entry.id] then ask(entry.id) end
    end
    pump()
end

---------------------------------------------------------------- compra

local function watchPurchase()
    buyToken = buyToken + 1
    local token = buyToken
    C_Timer.After(BUY_TIMEOUT, function()
        if token ~= buyToken or not buying then return end
        if buying.state == "quoting" then
            C_AuctionHouse.CancelCommoditiesPurchase()
            local id = buying.entry.id
            buying = nil
            message = L["O jogo não respondeu com o preço final. Nada foi comprado."]
            ask(id)
            pump()
        elseif buying.state == "buying" then
            -- pode ter dado certo: não compra de novo sem a pessoa conferir
            buying.state = "unsure"
            refresh()
        end
    end)
end

local function confirm()
    buying.state = "buying"
    watchPurchase()
    C_AuctionHouse.ConfirmCommoditiesPurchase(buying.entry.id, buying.count)
end

local function purchased()
    local entry = buying.entry
    entry.bought = entry.bought + buying.count
    message = (L["Comprado: %dx %s por %s. Está no correio."]):format(buying.count, nameOf(entry), money(buying.cost))
    buying, acceptedPrice = nil, nil
    buyToken = buyToken + 1
    offers[entry.id] = nil
    if left(entry) > 0 and find(entry.id) then ask(entry.id) end
    pump()
end

local function failed()
    local id = buying.entry.id
    buying, acceptedPrice = nil, nil
    buyToken = buyToken + 1
    message = L["Não deu para comprar, o anúncio pode ter mudado. Checando o preço de novo."]
    ask(id)
    pump()
end

local function onQuote(_, total)
    if not buying or buying.state ~= "quoting" then return end
    if total <= buying.cost then
        buying.cost = total
        confirm()
    else
        buying.state, buying.cost = "quoted", total
        buyToken = buyToken + 1
    end
    refresh()
end

local function dropPurchase()
    if buying and (buying.state == "quoting" or buying.state == "quoted") then C_AuctionHouse.CancelCommoditiesPurchase() end
    buying, acceptedPrice = nil, nil
    buyToken = buyToken + 1
end

local function primary()
    if GetTime() - changedAt < CLICK_DELAY then return end -- um clique duplo não compra o item seguinte
    local kind, entry, lot = step()
    if kind == "check" then checkAll()
    elseif kind == "end" then checkAll(true)
    elseif kind == "unsure" then
        dropPurchase()
        checkAll(true)
    elseif kind == "confirm" then
        if lot.cost > GetMoney() then return end
        confirm()
        refresh()
    elseif kind == "buy" then
        if lot.top > lot.cheapest * EXPENSIVE and acceptedPrice ~= entry.id then
            acceptedPrice = entry.id
            refresh()
            return
        end
        message = nil
        buying = { entry = entry, count = lot.count, cost = lot.cost, auctionID = lot.auctionID }
        if lot.commodity then
            buying.state = "quoting"
            watchPurchase()
            C_AuctionHouse.StartCommoditiesPurchase(entry.id, lot.count, math.ceil(lot.cost / lot.count))
        else
            buying.state = "buying"
            watchPurchase()
            C_AuctionHouse.PlaceBid(lot.auctionID, lot.cost)
        end
        refresh()
    end
end

local function skip()
    local kind, entry = step()
    if kind == "confirm" then dropPurchase()
    elseif kind ~= "buy" and kind ~= "poor" then return end
    acceptedPrice = nil
    offers[entry.id].skipped = true
    refresh()
end

---------------------------------------------------------------- mexer na lista

function ns.addToShop(reagents, times)
    local added = 0
    for _, reagent in ipairs(reagents) do
        local entry = find(reagent.itemID)
        if not entry then
            entry = { id = reagent.itemID, name = reagent.name, need = 0, bought = 0,
                base = plain(call(C_Item.GetItemCount, reagent.itemID)) or 0 }
            table.insert(list(), entry)
        end
        entry.need = entry.need + reagent.count * times
        forget(entry.id, true)
        added = added + 1
    end
    if added > 0 then
        ns.showShop()
        pump()
    end
end

-- O item que ensina uma receita: entra uma vez só, por mais que a pessoa clique.
function ns.shopRecipe(id, name)
    local entry = find(id)
    if entry and left(entry) > 0 then ns.showShop()
    else ns.addToShop({ { itemID = id, name = name, count = 1 } }, 1) end
end

local function busyWith(entry) return buying and buying.entry == entry end

local function change(entry, amount)
    if busyWith(entry) then return end
    -- abaixo de zero não existe: o que falta nunca fica negativo
    entry.need = math.max(entry.base + entry.bought, entry.need) + amount
    entry.need = math.max(entry.base + entry.bought, entry.need)
    acceptedPrice = nil
    forget(entry.id, left(entry) > 0)
    ns.changed()
    pump()
end

local function remove(entry)
    if busyWith(entry) then return end
    local _, index = find(entry.id)
    if index then table.remove(list(), index) end
    forget(entry.id)
    ns.changed()
    pump()
end

function ns.shopCount()
    local count = 0
    for _, entry in ipairs(list()) do if left(entry) > 0 then count = count + 1 end end
    return count
end

---------------------------------------------------------------- janela

local function statusOf(entry)
    if left(entry) == 0 then return entry.bought > 0 and "|cff66e673" .. L["Comprado"] .. "|r" or "|cff66e673" .. L["Já tem"] .. "|r" end
    local offer = offers[entry.id]
    local npc = VENDOR[entry.id] and "|cffffd100NPC|r"
    if not offer then return npc or "" end
    if offer.state == "queued" or offer.state == "searching" then return "|cff999999" .. L["Checando"] .. "|r" end
    if offer.state == "noanswer" then return "|cffd97366" .. L["Sem resposta"] .. "|r" end
    local lot = nextLot(entry)
    if not lot and npc then return npc end
    if not lot then return "|cffd97366" .. L["Não tem"] .. "|r" end
    if offer.skipped then return "|cff999999" .. L["Pulado"] .. "|r" end
    return money(lot.whole or lot.cost)
end

local function enable(b, on)
    b:SetEnabled(on)
    b.text:SetTextColor(on and 1 or 0.5, on and 1 or 0.5, on and 1 or 0.5)
end

local function describe()
    if not atAuction then return L["Checar preços"], false, L["Abra a casa de leilões para checar os preços e comprar."] end
    if #list() == 0 then return L["Checar preços"], false, L["Lista vazia. Abra uma receita e adicione os materiais."] end
    local kind, entry, lot = step()
    if kind == "check" then return L["Checar preços"], true, message end
    if kind == "checking" then return L["Checando preços..."], false, message end
    if kind == "wait" then return L["Comprando..."], false, nameOf(entry) end
    if kind == "unsure" then return L["Checar de novo"], true, L["O jogo não confirmou a compra. Veja o correio antes de comprar de novo."] end
    if kind == "poor" then return L["Ouro insuficiente"], false, (L["Falta ouro para %s. Diminua a quantidade ou pule."]):format(nameOf(entry)) end
    if kind == "confirm" then
        return (L["Confirmar por %s"]):format(money(lot.cost)), lot.cost <= GetMoney(), (L["O preço de %dx %s subiu."]):format(lot.count, nameOf(entry))
    end
    if kind == "buy" then
        local note
        if lot.count > left(entry) then note = (L["Só tem pacote de %d. Você precisa de %d."]):format(lot.count, left(entry))
        elseif lot.commodity and lot.count < left(entry) then note = (L["Só tem %d à venda. Você precisa de %d."]):format(lot.count, left(entry)) end
        if acceptedPrice == entry.id then
            return L["Comprar mesmo assim"], true, (L["Caro: parte sai a %s cada, e o mais barato era %s."]):format(money(lot.top), money(lot.cheapest))
        end
        if lot.whole and lot.whole > lot.cost then note = (L["Este anúncio: %dx por %s."]):format(lot.count, money(lot.cost)) end
        return (L["Comprar %dx %s"]):format(lot.count, nameOf(entry)), true, message and note and (message .. "\n" .. note) or message or note
    end
    return L["Checar de novo"], ns.shopCount() > 0, message or (ns.shopCount() == 0 and L["Lista completa."] or L["Nada mais para comprar no leilão agora."])
end

function refresh()
    if not panel or not panel:IsShown() then return end
    local text, enabled, note = describe()
    local kind, current = nil, nil
    if atAuction then kind, current = step() end
    local key = (kind or "") .. (current and current.id or "") .. tostring(acceptedPrice)
    if key ~= lastKey then lastKey, changedAt = key, GetTime() end
    panel.current = current
    panel.primary.text:SetText(text)
    enable(panel.primary, enabled)
    enable(panel.skip, kind == "buy" or kind == "poor" or kind == "confirm")
    if current and VENDOR[current.id] and (kind == "buy" or kind == "confirm" or kind == "poor") then
        note = "|cffffd100" .. L["Dá para comprar esse item em um NPC."] .. "|r" .. (note and ("\n" .. note) or "")
    end
    panel.note:SetText(note or "")
    local total, priced = 0, false
    for _, entry in ipairs(list()) do
        local lot = nextLot(entry)
        if lot and not offers[entry.id].skipped then total, priced = total + (lot.whole or lot.cost), true end
    end
    panel.total:SetText(priced and ((L["Total: %s"]):format(money(total))) or "")
    panel.title:SetText((L["Lista de compras (%d)"]):format(ns.shopCount()))
    panel.empty:SetShown(#list() == 0)
    panel.rows:SetItems(list(), true)
end

local function smallButton(row, text, offset, onClick)
    local b = ui.button(row, text, 18, 18, function(self) onClick(self:GetParent().item) end)
    b:SetPoint("LEFT", row, "LEFT", offset, 0)
    return b
end

local function build()
    panel = CreateFrame("Frame", "Guild_DDDShop", UIParent)
    ns.shop = panel
    panel:Hide()
    panel:SetSize(WIDTH, HEIGHT)
    panel:SetFrameStrata("DIALOG")
    panel:SetToplevel(true)
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", function(self) self:StartMoving() end)
    panel:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relative, x, y = self:GetPoint(1)
        ns.db.options[atAuction and "shopAtAuction" or "shopPosition"] = { point, relative, x, y }
        self.docked = false
        ns.shopMoved()
    end)
    ui.box(panel, 0.08, 0.08, 0.11, 0.98)
    ui.outline(panel, 0.35, 0.30, 0.12, 1)

    panel.title = ui.label(panel, "GameFontNormal", 220)
    panel.title:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, -14)
    panel.close = ui.button(panel, "X", 24, 24, function() panel:Hide() end)
    panel.close:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -10, -8)

    panel.rows = ui.scrollList(panel, 26, ROWS, function(row)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(18, 18)
        row.icon:SetPoint("LEFT", row, "LEFT", 5, 0)
        row.name = ui.label(row, "GameFontHighlightSmall", 94)
        row.name:SetPoint("LEFT", row, "LEFT", 28, 0)
        row.minus = smallButton(row, "-", 124, function(entry) change(entry, IsShiftKeyDown() and -10 or -1) end)
        row.count = ui.label(row, "GameFontHighlightSmall", 28, "CENTER")
        row.count:SetPoint("LEFT", row, "LEFT", 143, 0)
        row.plus = smallButton(row, "+", 172, function(entry) change(entry, IsShiftKeyDown() and 10 or 1) end)
        row.status = ui.label(row, "GameFontHighlightSmall", 64, "RIGHT")
        row.status:SetPoint("LEFT", row, "LEFT", 192, 0)
        row.remove = smallButton(row, "x", 259, remove)
        row:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetItemByID(self.item.id)
            if VENDOR[self.item.id] then GameTooltip:AddLine(L["Dá para comprar esse item em um NPC."], 1, 0.82, 0, true) end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end, function(row, entry)
        row.icon:SetTexture(plain(call(C_Item.GetItemIconByID, entry.id)) or "Interface\\Icons\\INV_Misc_QuestionMark")
        row.name:SetText(nameOf(entry))
        row.count:SetText(left(entry))
        row.status:SetText(statusOf(entry))
        row.mark:SetShown(panel.current == entry)
    end)
    panel.rows:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, -42)
    panel.rows:SetSize(WIDTH - 28, ROWS * 26)
    panel.empty = ui.label(panel, "GameFontDisable", 260, "CENTER")
    panel.empty:SetWordWrap(true)
    panel.empty:SetPoint("CENTER", panel, "CENTER", 0, 30)
    panel.empty:SetText(L["Clique numa receita e use \"Adicionar à lista\"."])

    panel.note = ui.label(panel, "GameFontDisableSmall", WIDTH - 28)
    panel.note:SetWordWrap(true)
    panel.note:SetJustifyV("TOP")
    panel.note:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, -232)
    panel.total = ui.label(panel, "GameFontHighlightSmall", 220)
    panel.total:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 14, 50)
    panel.primary = ui.button(panel, "", 170, 30, primary)
    panel.primary:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 14, 12)
    panel.primary.text:SetWidth(164)
    panel.skip = ui.button(panel, L["Pular"], 54, 30, skip)
    panel.skip:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 188, 12)
    panel.clear = ui.button(panel, L["Limpar"], 58, 30, function(self)
        if buying then return end
        if not self.sure then
            self.sure = true
            self.text:SetText(L["Certeza?"])
            C_Timer.After(3, function()
                self.sure = false
                self.text:SetText(L["Limpar"])
            end)
            return
        end
        self.sure = false
        self.text:SetText(L["Limpar"])
        ns.char.shop, message = {}, nil
        clearSearches()
        ns.changed()
        refresh()
    end)
    panel.clear:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 246, 12)
    panel:SetScript("OnHide", function(self)
        self.docked = false
        ns.shopMoved()
    end)
end

-- Na casa de leilões fica do lado dela; fora, do lado da janela da guild. Se a pessoa arrastar, fica onde ela deixou.
local function place()
    panel:ClearAllPoints()
    panel.docked = false
    local saved = ns.db.options[atAuction and "shopAtAuction" or "shopPosition"]
    if saved then panel:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
    elseif atAuction and AuctionHouseFrame then panel:SetPoint("TOPLEFT", AuctionHouseFrame, "TOPRIGHT", 8, 0)
    elseif not atAuction and ns.window and ns.window:IsShown() then
        panel.docked = true -- quem escolhe o lugar é ns.shopMoved, depois que ela aparece
    else panel:SetPoint("RIGHT", UIParent, "RIGHT", -60, 0) end
end

function ns.showShop()
    if not panel then build() end
    if not panel:IsShown() then
        place()
        panel:Show()
        if panel.docked then ns.shopMoved() end
    end
    ns.changed()
    refresh()
end

function ns.toggleShop()
    if panel and panel:IsShown() then panel.close:Click() else ns.showShop() end
end

-- A janela da guild fechou: a lista que estava encostada nela fecha junto.
function ns.guildWindowClosed() if panel and panel.docked then panel:Hide() end end

ns.onChange(function() refresh() end)

---------------------------------------------------------------- eventos da casa de leilões

local events = {}
function events.AUCTION_HOUSE_SHOW()
    atAuction, checked, message = true, false, nil
    clearSearches()
    if panel then panel:Hide() end
    if ns.shopCount() > 0 then
        -- espera a janela do leilão (ou a do addon que troca ela) terminar de abrir
        C_Timer.After(0.1, function() if atAuction then ns.showShop() end end)
    end
end
function events.AUCTION_HOUSE_CLOSED()
    if not atAuction then return end
    dropPurchase()
    clearSearches()
    atAuction, checked, message = false, false, nil
    if panel then panel:Hide() end
end
function events.AUCTION_HOUSE_THROTTLED_SYSTEM_READY() if queue[1] then pump() end end
function events.ITEM_KEY_ITEM_INFO_RECEIVED(id) if asking == id and not offers[id].sent then send(id) end end
function events.COMMODITY_SEARCH_RESULTS_UPDATED(id) onCommodity(id) end
events.COMMODITY_SEARCH_RESULTS_ADDED = events.COMMODITY_SEARCH_RESULTS_UPDATED
function events.ITEM_SEARCH_RESULTS_UPDATED(key) onItem(key) end
function events.COMMODITY_PRICE_UPDATED(unit, total) onQuote(unit, total) end
function events.COMMODITY_PRICE_UNAVAILABLE() if buying and buying.state == "quoting" then failed() end end
function events.COMMODITY_PURCHASE_SUCCEEDED()
    if buying and not buying.auctionID and (buying.state == "buying" or buying.state == "unsure") then purchased() end
end
function events.COMMODITY_PURCHASE_FAILED() if buying and not buying.auctionID then failed() end end
function events.AUCTION_HOUSE_PURCHASE_COMPLETED(auctionID)
    if buying and buying.auctionID and buying.auctionID == auctionID then purchased() end
end
function events.AUCTION_HOUSE_SHOW_ERROR() if buying and (buying.state == "buying" or buying.state == "quoting") then failed() end end
function events.PLAYER_MONEY() refresh() end

local frame = CreateFrame("Frame")
frame:SetScript("OnEvent", function(_, event, ...) events[event](...) end)
for event in pairs(events) do pcall(frame.RegisterEvent, frame, event) end
