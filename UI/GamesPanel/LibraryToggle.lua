local ArcadiaNexus = _G.ArcadiaNexus
--[[
    ArcadiaNexus
    UI/GamesPanel/LibraryToggle.lua

    Umschalter Liste/Raster neben dem Suchfeld (docs/rebuild/PLAN_BIBLIOTHEK_UMSCHALTER.md, Schritt 1, E-UM1/E-UM2).
    Zwei Symbolknöpfe als ein Block: Liste (drei Striche) und Raster (2 × 2 Quadrate). Die Symbole sind aus
    Farbflächen gezeichnet (E-UM11): keine Datei, auf jeder UI-Skalierung scharf, Gold wie der Suchrahmen.
    Der aktive Knopf ist hell, der andere gedimmt; beide bleiben aktiviert, damit die Gamepad-Navigation sie findet.
    Kein eigener Zustand: Anzeige aus UI.GetLibraryView(), Klick ruft UI.SetLibraryView(view). Nach jedem Wechsel
    (auch über das Dropdown auf „Darstellung“) frischen sich alle Blöcke über UI.OnLibraryViewChanged auf.
    Bei laufendem Spiel frei bedienbar (E-UM3: der Wechsel verschiebt das Spiel nur).

    Exportiert:
        ArcadiaNexus.UI.CreateLibraryViewToggle(parent, name) → block (Frame, Größe LT.WIDTH × LT.HEIGHT)
            block:Refresh()             Anzeige nach der gespeicherten Ansicht
            block.buttons.list / .grid  die beiden Knöpfe (Button, ._view)
        ArcadiaNexus.UI.LibraryToggle   (LT.WIDTH, LT.HEIGHT, LT.BTN, LT.GAP)
]]

local A  = ArcadiaNexus
local UI = A.UI

local LT = {}
UI.LibraryToggle = LT

LT.BTN, LT.GAP = 22, 2
LT.WIDTH, LT.HEIGHT = LT.BTN * 2 + LT.GAP, LT.BTN

local GOLD = { 0.90, 0.75, 0.30 }
local ALPHA_ON, ALPHA_OFF = 1.0, 0.40
local ORDER = { "list", "grid" }

local function L(key)
    return A.LocaleText("UI", key)
end

local function Bar(btn, w, h, x, y)
    local t = btn:CreateTexture(nil, "ARTWORK")
    t:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
    t:SetSize(w, h)
    t:SetPoint("CENTER", btn, "CENTER", x, y)
    btn._icon[#btn._icon + 1] = t
end

local ICONS = {
    -- drei waagrechte Striche
    list = function(btn)
        for _, y in ipairs({ 4, 0, -4 }) do Bar(btn, 12, 2, 0, y) end
    end,
    -- 2 × 2 Quadrate
    grid = function(btn)
        for _, x in ipairs({ -3, 3 }) do
            for _, y in ipairs({ 3, -3 }) do Bar(btn, 5, 5, x, y) end
        end
    end,
}

local function SetActive(btn, active)
    btn._active = active and true or false
    for _, t in ipairs(btn._icon) do t:SetAlpha(active and ALPHA_ON or ALPHA_OFF) end
    if active then
        btn:SetBackdropColor(0.22, 0.17, 0.05, 0.95)
        btn:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 1)
    else
        btn:SetBackdropColor(0.05, 0.05, 0.08, 0.92)
        btn:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 0.55)
    end
end

local function CreateViewButton(block, view, name)
    local btn = CreateFrame("Button", name, block, "BackdropTemplate")
    btn:SetSize(LT.BTN, LT.BTN)
    btn:SetBackdrop({
        bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileEdge = true, tileSize = 16, edgeSize = 10,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    btn._view = view
    btn._icon = {}
    ICONS[view](btn)

    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetColorTexture(1, 0.85, 0.40, 0.15)
    hl:SetPoint("TOPLEFT", btn, "TOPLEFT", 3, -3)
    hl:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -3, 3)

    btn:SetScript("OnClick", function(self)
        if UI.GetLibraryView and UI.GetLibraryView() ~= self._view and UI.SetLibraryView then
            UI.SetLibraryView(self._view)
        end
    end)
    btn:SetScript("OnEnter", function(self)
        if UI.ShowFrameTooltip then
            UI.ShowFrameTooltip(self, L("library_view_" .. self._view) or self._view,
                L("library_view_" .. self._view .. "_tt") or "")
        end
    end)
    btn:SetScript("OnLeave", function() if UI.HideFrameTooltip then UI.HideFrameTooltip() end end)
    return btn
end

local blocks = setmetatable({}, { __mode = "k" })

local function Refresh(block)
    local view = UI.GetLibraryView and UI.GetLibraryView() or "list"
    for _, v in ipairs(ORDER) do SetActive(block.buttons[v], v == view) end
end

function UI.CreateLibraryViewToggle(parent, name)
    local block = CreateFrame("Frame", name, parent)
    block:SetSize(LT.WIDTH, LT.HEIGHT)
    block.buttons = {}
    local prev
    for _, v in ipairs(ORDER) do
        local btn = CreateViewButton(block, v, name and (name .. (v == "list" and "List" or "Grid")) or nil)
        if prev then
            btn:SetPoint("LEFT", prev, "RIGHT", LT.GAP, 0)
        else
            btn:SetPoint("LEFT", block, "LEFT", 0, 0)
        end
        block.buttons[v] = btn
        prev = btn
    end
    block.Refresh = Refresh
    Refresh(block)
    blocks[block] = true
    return block
end

if UI.OnLibraryViewChanged then
    UI.OnLibraryViewChanged(function()
        for block in pairs(blocks) do Refresh(block) end
    end)
end
