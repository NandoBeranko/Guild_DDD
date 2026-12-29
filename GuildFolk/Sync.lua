-- GuildFolk: troca de dados entre quem usa o addon, pelo canal invisível da guild.
--   Q1                               "quem está aí?"
--   H1|id:skill:max:qtd:hash;...     resumo das minhas profissões
--   R1|guid|id                       "me manda as receitas dessa profissão"
--   D1|id|hash|parte|total|ids       receitas em base 16, cada uma como diferença da anterior
--   V1|0.6.0                         a versão do meu addon
--   P1|receita:preço;...              preços vistos em vendedor ou treinador, em base 16
--   W1|hash                          "meus preços são estes, alguém tem outros?"
-- Cada um só manda e só altera os próprios dados.
local _, ns = ...
local L = ns.L

-- O nome antigo do addon (Guild_DDD) fica no canal de propósito: quem ainda não atualizou continua trocando receitas com a gente.
local PREFIX = "Guild_DDD"
local CHUNK = 200
local MAX_PARTS = 40

local queue, sending = {}, false
local incoming, askedAt, sentAt = {}, {}, {}
local lastHello, lastQuery = -1000, -1000

local result = Enum and Enum.SendAddonMessageResult or {}
local RETRY = {
    [result.AddonMessageThrottle or 3] = 3,
    [result.ChannelThrottle or 8] = 3,
    [result.AddOnMessageLockdown or 11] = 15,
}

local function pump()
    local message = queue[1]
    if not message or not IsInGuild() then
        queue, sending = {}, false
        return
    end
    local ok, status = pcall(C_ChatInfo.SendAddonMessage, PREFIX, message, "GUILD")
    local wait = ok and RETRY[status]
    if not wait then
        table.remove(queue, 1)
        wait = 1.2
    end
    C_Timer.After(wait, pump)
end

local function send(message)
    for _, waiting in ipairs(queue) do if waiting == message then return end end
    if #queue > 200 then return end
    queue[#queue + 1] = message
    if not sending then
        sending = true
        pump()
    end
end

local function sendHello()
    lastHello = GetTime()
    local parts = {}
    for id, data in pairs(ns.char.profs) do
        parts[#parts + 1] = ("%d:%d:%d:%d:%s"):format(id, data.s or 0, data.m or 0, data.r and #data.r or 0, data.h or "0")
    end
    table.sort(parts)
    send("H1|" .. table.concat(parts, ";"))
    send("V1|" .. ns.VERSION)
end

function ns.announceSoon()
    ns.debounce("hello", 5, function() if IsInGuild() then sendHello() end end)
end

function ns.askEveryone()
    if not IsInGuild() or GetTime() - lastQuery < 300 then return end
    lastQuery = GetTime()
    send("Q1")
end

---------------------------------------------------------------- preços das receitas

-- Quem vê um preço novo avisa na hora. Quem entra no jogo manda o resumo dos seus; se alguém tiver uma lista
-- diferente, responde com ela inteira. Só um responde, e no máximo uma vez a cada 10 minutos.
local PRICE_WAIT = 600
local pricesSentAt = -1000

local function priceHash()
    local ids, flat = {}, {}
    for id in pairs(ns.db.prices) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
        flat[#flat + 1] = id
        flat[#flat + 1] = ns.db.prices[id]
    end
    return ns.recipeHash(flat), ids
end

function ns.sharePrices(ids)
    if not IsInGuild() then return end
    local current = ""
    for _, id in ipairs(ids) do
        local piece = ("%x:%x"):format(id, ns.db.prices[id])
        if #current + #piece + 1 > CHUNK then
            send("P1|" .. current)
            current = ""
        end
        current = current == "" and piece or current .. ";" .. piece
    end
    if current ~= "" then send("P1|" .. current) end
end

local function onPrices(body)
    -- outro colega já está respondendo: não preciso mandar a minha lista também
    if #body > CHUNK / 2 then pricesSentAt = GetTime() end
    local learned = false
    for id, price in body:gmatch("(%x+):(%x+)") do
        if #id <= 6 and #price <= 7 and ns.learnPrice(tonumber(id, 16), tonumber(price, 16)) then learned = true end
    end
    if learned then ns.changed() end
end

local function onPriceHash(hash)
    if not next(ns.db.prices) or priceHash() == hash then return end
    ns.debounce("prices", 5 + math.random() * 20, function()
        if GetTime() - pricesSentAt < PRICE_WAIT then return end
        pricesSentAt = GetTime()
        local _, ids = priceHash()
        ns.sharePrices(ids)
    end)
end

---------------------------------------------------------------- versão nova

-- Addon não acessa a internet: a versão nova só é conhecida quando um colega de guild já está com ela.
local function versionNumber(text)
    local major, minor, patch = tostring(text):match("^(%d%d?)%.(%d%d?)%.(%d%d?)$")
    return major and major * 10000 + minor * 100 + patch
end

function ns.newVersion()
    local newest = versionNumber(ns.db.newest)
    if newest and newest > versionNumber(ns.VERSION) then return ns.db.newest end
end

local notified
local function notifyVersion()
    local version = ns.newVersion()
    if not version or notified == version then return end
    notified = version
    ns.print((L["saiu a versão %s, a sua é a %s. Atualize pelo WowUp ou em github.com/NandoBeranko/GuildFolk/releases"]):format(version, ns.VERSION))
    ns.changed()
end

local function onVersion(text)
    local version = versionNumber(text)
    if not version or version <= (versionNumber(ns.db.newest) or versionNumber(ns.VERSION)) then return end
    ns.db.newest = text
    notifyVersion()
end

function ns.startSync()
    notifyVersion()
    if not IsInGuild() then return end
    pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
    sendHello()
    ns.askEveryone()
    send("W1|" .. (priceHash()))
end

function ns.encodeRecipes(ids)
    local chunks, current, previous = {}, "", 0
    for _, id in ipairs(ids) do
        local piece = ("%x"):format(id - previous)
        previous = id
        if #current + #piece + 1 > CHUNK then
            chunks[#chunks + 1] = current
            current = piece
        else
            current = current == "" and piece or (current .. "," .. piece)
        end
    end
    chunks[#chunks + 1] = current
    return chunks
end

function ns.decodeRecipes(text)
    local ids, previous = {}, 0
    for piece in text:gmatch("[^,]+") do
        local step = tonumber(piece, 16)
        if not step or step < 1 then return nil end
        previous = previous + step
        ids[#ids + 1] = previous
        if #ids > 1500 or previous > 9999999 then return nil end
    end
    return ids
end

local function sendRecipes(id)
    local data = ns.char.profs[id]
    if not data or not data.r then return end
    if sentAt[id] and GetTime() - sentAt[id] < 30 then return end
    sentAt[id] = GetTime()
    local chunks = ns.encodeRecipes(data.r)
    for part, chunk in ipairs(chunks) do
        send(("D1|%d|%s|%d|%d|%s"):format(id, data.h, part, #chunks, chunk))
    end
end

local function onHello(guid, body)
    local record = ns.record(guid, true)
    if not record then return end
    local profs = {}
    for entry in body:gmatch("[^;]+") do
        local id, skill, max, count, hash = entry:match("^(%d+):(%d+):(%d+):(%d+):(%x+)$")
        id, skill, max, count = tonumber(id), tonumber(skill), tonumber(max), tonumber(count)
        if id and ns.profById[id] and skill <= 999 and max <= 999 then
            local old = record.profs[id]
            -- mantém as receitas antigas até as novas chegarem
            profs[id] = { s = skill, m = max, r = old and old.r, h = old and old.h, src = "addon" }
            if count > 0 and not (old and old.r and old.h == hash) then
                local key = guid .. id
                -- espera um tempo sorteado: se outro pedir antes, aproveita a resposta dele
                C_Timer.After(1 + math.random() * 8, function()
                    local current = ns.record(guid)
                    current = current and current.profs[id]
                    if not current or (current.r and current.h == hash) then return end
                    if askedAt[key] and GetTime() - askedAt[key] < 60 then return end
                    askedAt[key] = GetTime()
                    send(("R1|%s|%d"):format(guid, id))
                end)
            end
        end
    end
    record.profs, record.t, record.addon = profs, ns.now(), true
    ns.changed()
end

local function onData(guid, body)
    local id, hash, part, total, text = body:match("^(%d+)|(%x+)|(%d+)|(%d+)|([%x,]+)$")
    id, part, total = tonumber(id), tonumber(part), tonumber(total)
    if not id or not ns.profById[id] or total < 1 or total > MAX_PARTS or part < 1 or part > total then return end
    local key = guid .. id
    local job = incoming[key]
    if not job or job.hash ~= hash or job.total ~= total then
        job = { hash = hash, total = total, parts = {}, have = 0 }
        incoming[key] = job
    end
    if not job.parts[part] then
        job.parts[part] = text
        job.have = job.have + 1
    end
    if job.have < total then return end
    incoming[key] = nil
    local ids = ns.decodeRecipes(table.concat(job.parts, ","))
    if not ids or ns.recipeHash(ids) ~= hash then return end
    local record = ns.record(guid, true)
    if not record then return end
    local data = record.profs[id] or { s = 0, m = 0 }
    data.r, data.h, data.src = ids, hash, "addon"
    record.profs[id], record.t, record.addon = data, ns.now(), true
    ns.changed()
end

function ns.onMessage(prefix, text, channel, sender)
    prefix, text, channel, sender = ns.plain(prefix), ns.plain(text), ns.plain(channel), ns.plain(sender)
    if prefix ~= PREFIX or channel ~= "GUILD" or not text or not ns.char then return end
    local guid = ns.guidByName(sender)
    if not guid or guid == ns.me then return end
    local kind, body = text:match("^(%u1)|?(.*)$")
    if kind == "Q1" then
        if GetTime() - lastHello > 60 then
            ns.debounce("answer", 2 + math.random() * 10, sendHello)
        end
    elseif kind == "H1" then
        onHello(guid, body)
    elseif kind == "V1" then
        onVersion(body)
    elseif kind == "R1" then
        local target, id = body:match("^(Player%-[%w%-]+)|(%d+)$")
        id = tonumber(id)
        if not id then return end
        if target == ns.me then sendRecipes(id) else askedAt[target .. id] = GetTime() end
    elseif kind == "P1" then
        onPrices(body)
    elseif kind == "W1" then
        onPriceHash(body)
    elseif kind == "D1" then
        onData(guid, body)
    end
end
