-- GuildFolk: botão no minimapa. Clique abre a janela, arrastar move em volta do mapa, clique direito mostra as opções.
local _, ns = ...
local L = ns.L

local DEFAULT_ANGLE = 200 -- graus, no sentido anti-horário a partir da direita
local OUTSIDE = 5 -- quanto o centro do botão passa da borda do mapa
local button

local function saved()
    local options = ns.db.options
    options.minimap = options.minimap or {}
    return options.minimap
end

local function place()
    -- a barra de botões de outro addon (a do EllesmereUI, por exemplo) pode ter levado o botão: aí a posição é dela
    if not button or button:GetParent() ~= Minimap then return end
    local angle = math.rad(saved().angle or DEFAULT_ANGLE)
    local x, y = math.cos(angle), math.sin(angle)
    local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
    if shape ~= "ROUND" then
        -- mapa quadrado: acompanha a borda em vez do círculo
        local side = math.max(math.abs(x), math.abs(y))
        x, y = x / side, y / side
    end
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x * (Minimap:GetWidth() / 2 + OUTSIDE), y * (Minimap:GetHeight() / 2 + OUTSIDE))
end

local function followCursor()
    local scale = Minimap:GetEffectiveScale()
    local mouseX, mouseY = GetCursorPosition()
    local centerX, centerY = Minimap:GetCenter()
    saved().angle = math.deg(math.atan2(mouseY / scale - centerY, mouseX / scale - centerX)) % 360
    place()
end

local function stopDrag(self)
    self:SetScript("OnUpdate", nil)
end

local function openMenu(self)
    GameTooltip:Hide()
    MenuUtil.CreateContextMenu(self, function(_, root)
        root:CreateTitle("GuildFolk")
        root:CreateButton(L["Abrir ou fechar a janela"], function() ns.toggle() end)
        root:CreateButton(L["Lista de compras"], function() ns.toggleShop() end)
        root:CreateDivider()
        root:CreateButton(L["Esconder este botão"], function() ns.showMinimapButton(false) end)
    end)
end

local function build()
    -- As barras de botões procuram um Button com nome, filho do Minimap, e com o ícone no campo "icon".
    button = CreateFrame("Button", "GuildFolkMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetTexture("Interface\\AddOns\\GuildFolk\\Minimap.tga")
    button.icon:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
    button.icon:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnClick", function(self, mouse)
        if mouse == "RightButton" then openMenu(self) else ns.toggle() end
    end)
    button:SetScript("OnDragStart", function(self)
        GameTooltip:Hide()
        self:SetScript("OnUpdate", followCursor)
    end)
    button:SetScript("OnDragStop", stopDrag)
    button:SetScript("OnHide", stopDrag)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("GuildFolk")
        GameTooltip:AddLine(L["Clique: abrir ou fechar"], 1, 1, 1)
        GameTooltip:AddLine(L["Arraste: mover em volta do mapa"], 1, 1, 1)
        GameTooltip:AddLine(L["Clique direito: opções"], 1, 1, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    place()
end

function ns.setupMinimapButton()
    if not Minimap then return end
    local shown = not saved().hidden
    if shown and not button then build() end
    -- SetShown, e não Hide: é o que o EllesmereUI respeita com a barra de botões dele aberta
    if button then button:SetShown(shown) end
end

function ns.showMinimapButton(shown)
    saved().hidden = not shown or nil
    ns.setupMinimapButton()
    ns.print(shown and L["o botão do minimapa voltou."] or L["botão do minimapa escondido. Para trazer de volta: /gfolk minimapa."])
end

function ns.toggleMinimapButton()
    ns.showMinimapButton(saved().hidden)
end

function ns.resetMinimapButton()
    saved().angle = nil
    place()
end
