-- Lê os arquivos de masmorra do AllTheThings e escreve uma linha por boss e por item, para o gerar_loot.py.
-- Eles são código Lua: rodam aqui sem acesso a arquivos nem ao sistema, só para montar a árvore de grupos.
-- Uso: lua5.1 ler_masmorras.lua arquivo.lua ...
local env = {
    pairs = pairs, ipairs = ipairs, table = table, string = string, math = math, type = type, tostring = tostring, select = select,
}
local tree
local function node(kind)
    return function(id, body)
        if type(id) == "table" and body == nil then id, body = nil, id end
        return { kind = kind, id = id, body = type(body) == "table" and body or {} }
    end
end
for _, kind in ipairs({ "n", "e", "o", "i", "q", "m", "inst", "cl", "r", "prof", "faction", "filter", "recipe", "mount", "gather",
    "container", "ach", "achWithRep", "objective", "asset", "ig" }) do env[kind] = node(kind) end
function env.header(_, _, body) return { kind = "header", body = body or {} } end
function env.createHeader(t) return "header:" .. tostring(t.readable) end
function env.instanceroot(id, body) tree = { kind = "instance", id = id, body = body } end
function env.root() end
function env.exclude(_, second) return second end
env.WOWAPI_GetSpellName = function() return "" end
env.WOWAPI_GetItemCount = env.WOWAPI_GetSpellName
function env.bubbleDown(_, t) return t end
env.bubbleDownClassicRep = env.bubbleDown
function env.merge(first) return first end
-- constantes: TIMELINE.X vira "X", QUESTS vira "QUESTS"
setmetatable(env, { __index = function(_, name)
    if not name:find("^[A-Z][A-Z0-9_]*$") and name ~= "ExportDB" then return nil end
    return name:find("^[A-Z]+$") and (name == "MAP" or name == "TIMELINE" or name == "HEADERS" or name == "ROOTS")
        and setmetatable({}, { __index = function(_, key) return key end }) or name
end })
env.ExportDB = setmetatable({}, { __index = function(t, key) local v = {} rawset(t, key, v) return v end })

env.SymSelector = setmetatable({}, { __index = function() return function() end end })

local function out(...) io.write(table.concat({ ... }, "\t"), "\n") end
local function gone(body)
    for _, when in ipairs(type(body.timeline) == "table" and body.timeline or {}) do
        if not tostring(when):find("^ADDED") then return true end
    end
end

-- caminho: os títulos por onde se passou (RARES, a ala, ...)
local function walk(list, path, owner)
    for _, child in ipairs(list) do
        if type(child) == "table" and child.kind and not gone(child.body) then
            local kind, id, body = child.kind, child.id, child.body
            local inside = type(body.groups) == "table" and body.groups or body
            if kind == "i" then
                if owner then out("item", owner, id) end
            elseif kind == "n" and type(id) == "string" then
                -- COMMON_BOSS_DROPS dentro da lista de bosses é um dono de loot como os outros
                local common = id == "COMMON_BOSS_DROPS" and "c0" or nil
                if common then out("boss", "c0", path, "") end
                walk(inside, path .. "/" .. id:gsub("^header:", ""), common)
            elseif (kind == "n" or kind == "e" or kind == "o") and type(id) == "number" then
                local npc = type(body.creatureID) == "number" and body.creatureID or type(body.crs) == "table" and body.crs[1] or ""
                out("boss", kind .. id, path, npc)
                walk(inside, path, kind .. id)
            elseif kind == "m" then
                walk(inside, path .. "/" .. tostring(body.headerID or ""):gsub("^header:", ""), nil)
            elseif kind == "cl" or kind == "r" or kind == "filter" or kind == "header" or kind == "inst" or kind == "container" then
                walk(inside, path, owner)
            elseif kind == "prof" or kind == "recipe" or kind == "mount" then
                walk(inside, path, owner)
            end
        end
    end
end

for _, name in ipairs(arg) do
    local chunk = assert(loadfile(name))
    tree = nil
    setfenv(chunk, env)
    chunk()
    out("file", name:match("[^/]+$"), tree and tree.id or "")
    if tree then walk(tree.body.groups, "", nil) end
end
