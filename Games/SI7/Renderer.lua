--[[
    Games/SI7/Renderer.lua
    Azeroth Intelligence – Solo-KI, Hotseat + Match-Adapter (kein C_ChatInfo).
    Aktenraum: 25 Karteikarten auf dem Ermittlertisch, Siegel, Rollenbilder. Konzept: docs/GDD/Azeroth Intelligence/01_GDD.md
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.SI7_Renderer = {}
local R = ArcadiaNexus.SI7_Renderer
R.state = "IDLE"

local ASSETS = "Interface\\AddOns\\ArcadiaNexus\\Games\\SI7\\assets\\"
local LOGO   = ASSETS .. "si7_logo"
local FONT   = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local WHITE  = "Interface\\Buttons\\WHITE8x8"

-- Maße in Spiel-px. Lagen gelten ab der Ecke oben links der Öffnung (560 × 436), y nach unten.
local CFG = {
    canvas_w = 600, canvas_h = 498,
    field_x  = 20,  field_y  = 36, field_w = 560, field_h = 436,
    frame_w  = 620, frame_h  = 514,
    head_y   = 236, head_w = 470,           -- Kopfzeile, ab Mitte der Leinwand
    logo     = 300, logo_y   = 178,

    card_w   = 104, card_h   = 54, gap_x = 8, gap_y = 6, grid_x = 4, grid_y = 42,
    quad_w   = 116, quad_h   = 58,          -- so groß wird si7_card gezeigt, die Karte darin misst 104 × 54
    pick_w   = 124, pick_h   = 62, raise = 2,
    word_w   = 96,  word_h   = 34, word_y = 35, word_max = 12, word_min = 5, word_cut = 9, line = 1.15,
    strip_w  = 100, strip_h  = 12, strip_y = 47, strip_max = 9, strip_min = 7,
    seal     = 44,  seal_y   = 19,
    mini     = 18,  mini_x   = 20, mini_y = 7,

    sign_w   = 112, sign_h   = 56, sign_y = 21, sign_red = 54, sign_blue = 506, sign_seal = 27,
    note_w   = 344, note_h   = 43, note_x = 280, note_text = 312,
    role     = 92,  role_x   = 52, role_y = 386, role_dim = 0.55,
    row_x    = 106, row_w    = 448, roles_y = 378, input_y = 405,

    -- Das Logo-Wasserzeichen der Match-Oberfläche liegt 40 Stufen über der Leinwand: Die Karten bleiben darüber lesbar.
    board_level = 45, frame_level = 70,

    stamp_t  = 0.15, glow_t  = 0.45, glow = 110,
    dim_t    = 0.60, dim     = 0.60, kill_glow = 150,
    flash_t  = 0.65,
    result_t = 0.80,                        -- Solo und Hotseat: Dialog etwas später, damit man das Siegel sieht
}

-- Meldungen je Ansicht: Mitte, Breite, Oberkante, Höhe
local NOTICE = {
    idle  = { x = 280, w = 520, y = 352, h = 76 },
    lobby = { x = 280, w = 520, y = 320, h = 108 },
    play  = { x = 330, w = 440, y = 340, h = 60 },
    roles = { x = 330, w = 440, y = 340, h = 34 },
}

-- Siegel je Kartenfarbe; tab färbt den Reiter in der Spionansicht, glow den Schein beim Aufdecken.
local SEALS = {
    R = { art = "si7_seal_red",   mini = "si7_mini_red",   mark = "R", tab = { 0.81, 0.56, 0.52 }, glow = { 1.00, 0.42, 0.28 } },
    B = { art = "si7_seal_blue",  mini = "si7_mini_blue",  mark = "B", tab = { 0.54, 0.65, 0.81 }, glow = { 0.40, 0.62, 1.00 } },
    N = { art = "si7_seal_civil", mini = "si7_mini_civil", mark = "•", tab = { 0.84, 0.78, 0.64 }, glow = { 1.00, 0.84, 0.48 } },
    X = { art = "si7_seal_kill",  mini = "si7_mini_kill",  mark = "X", tab = { 0.51, 0.49, 0.50 }, glow = { 1.00, 0.16, 0.08 } },
}

-- Eigene Rolle je Sitz: Spion und Agent Rot, Spion und Agent Blau.
local ROLE_ART = { "si7_role_spy_red", "si7_role_agent_red", "si7_role_spy_blue", "si7_role_agent_blue" }

-- Trennstellen für Einzelwörter, die sonst unter word_cut fielen (GDD §9, I5). Nur Anzeige: Wortlisten, Tooltip und
-- Regeln kennen den Bindestrich nicht. Längere Endungen stehen vor den kürzeren, die in ihnen enthalten sind.
local ENDINGS = {
    "UEBERNACHTUNG", "STADTFUEHRER", "POSTKARTE", "ABENTEUER", "REISEFOTO", "SOUVENIR", "AUSFLUG", "CAMPING", "ANREISE",
    "ABREISE", "KOFFER", "TICKET", "HOSTEL", "HOTEL", "KARTE", "ROUTE", "REISE", "FERNE", "TOUR", "PASS",
    "HAMMER", "ZITADELLE", "PLATEAU", "HORT", "SCHREINS", "TIEFEN", "ANWESEN", "GESCHMIEDETE", "ZWERGE", "DAEMMERUNG",
    "KARTELL", "KLAN", "VERARBEITUNG",
}

local PRELOAD = { "si7_card", "si7_card_open", "si7_select", "si7_fx_glow",
    "si7_seal_red", "si7_seal_blue", "si7_seal_civil", "si7_seal_kill",
    "si7_mini_red", "si7_mini_blue", "si7_mini_civil", "si7_mini_kill",
    "si7_role_spy_red", "si7_role_agent_red", "si7_role_spy_blue", "si7_role_agent_blue" }

local INK, CREAM = { 0.23, 0.14, 0.08 }, { 0.94, 0.88, 0.75 }

local _resultGuard = ArcadiaNexus.TimerGuard.New()

local function L()
    return ArcadiaNexus.GetLocaleTable("SI7")
end

local function Engine()
    return ArcadiaNexus.SI7_Engine
end

local function SetArt(tex, name) tex:SetTexture(ASSETS .. name, "CLAMP", "CLAMP", "TRILINEAR") end

local function Art(parent, layer, name, sub)
    local tex = parent:CreateTexture(nil, layer, nil, sub)
    if name then SetArt(tex, name) end
    return tex
end

local function Label(parent, size, color, flags)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fs:SetFont(FONT, size, flags or "")
    if color then fs:SetTextColor(color[1], color[2], color[3]) end
    return fs
end

--- Mitte auf (x, y) ab der Ecke oben links von parent.
local function Place(region, parent, x, y)
    region:SetPoint("CENTER", parent, "TOPLEFT", x, -y)
end

--- Größte Schrift, mit der die eine Zeile in die Breite passt.
local function FitLine(fs, width, from, to, flags)
    for size = from, to, -1 do
        fs:SetFont(FONT, size, flags or "")
        if fs:GetStringWidth() <= width then return size end
    end
    return to
end

local function FitButton(btn, width, from, to)
    if btn.text then FitLine(btn.text, width, from, to, "OUTLINE") end
end

-- ============================================================
-- Wörter: Umbruch auf der Karte, Kürzung auf dem Streifen
-- ============================================================
local Words = { fits = {}, strips = {} }
R._words = Words                            -- für Tests

--- Wie viele px die Zeile bei dieser Schrift braucht; gemessen, nicht nach Zeichen gezählt.
function Words.Measure(text, size)
    local fs = R._measureFS
    fs:SetFont(FONT, size, "")
    fs:SetText(text)
    return fs:GetStringWidth()
end

function Words.Wrap(text, size)
    local lines, line = {}, nil
    for word in text:gmatch("%S+") do
        local joined = line and (line .. " " .. word) or word
        if line and Words.Measure(joined, size) > CFG.word_w then
            lines[#lines + 1], line = line, word
        else
            line = joined
        end
    end
    lines[#lines + 1] = line
    return lines
end

--- Umbruch nur an Leerzeichen, höchstens drei Zeilen, größte passende Schrift.
function Words.FitPlain(text)
    local lines
    for size = CFG.word_max, CFG.word_min, -1 do
        lines = Words.Wrap(text, size)
        local fits = #lines <= 3 and #lines * size * CFG.line <= CFG.word_h
        for _, line in ipairs(lines) do fits = fits and Words.Measure(line, size) <= CFG.word_w end
        if fits then return size, lines end
    end
    return CFG.word_min, lines
end

function Words.Hyphenate(text)
    return (text:gsub("%S+", function(word)
        if #word < 14 then return nil end
        for _, ending in ipairs(ENDINGS) do
            if #word - #ending >= 4 and word:sub(-#ending) == ending then
                return word:sub(1, -#ending - 1) .. "- " .. ending
            end
        end
    end))
end

--- Schriftgröße und fertig umbrochener Text für eine verdeckte Karte.
function Words.Fit(text)
    local hit = Words.fits[text]
    if hit then return hit[1], hit[2] end
    local size, lines = Words.FitPlain(text)
    if size < CFG.word_cut then
        local cutSize, cutLines = Words.FitPlain(Words.Hyphenate(text))
        if cutSize > size then size, lines = cutSize, cutLines end
    end
    local out = table.concat(lines, "\n")
    -- Solange die Schrift noch lädt, misst der Client 0: dann beim nächsten Mal neu rechnen.
    if Words.Measure(text, size) > 0 then Words.fits[text] = { size, out } end
    return size, out
end

--- Eine Zeile auf dem Streifen der offenen Karte, zur Not mit „…“ gekürzt; der Tooltip zeigt das ganze Wort.
function Words.FitStrip(text)
    local hit = Words.strips[text]
    if hit then return hit[1], hit[2] end
    local width, out = CFG.strip_w - 4, text
    local size = CFG.strip_max
    while size > CFG.strip_min and Words.Measure(text, size) > width do size = size - 1 end
    local rest = text
    while Words.Measure(out, size) > width and rest ~= "" do
        rest = rest:gsub("[%z\1-\127\194-\244][\128-\191]*$", "")
        out = rest:gsub("%s+$", "") .. "…"
    end
    if Words.Measure(text, size) > 0 then Words.strips[text] = { size, out } end
    return size, out
end

function R:Init()
    if self._initialized then return end
    self._initialized = true
    self._mode = "solo_ai"
    self._clueN = 1
    self:_CreateMainFrame()
    self:_CreateField()
    self:_CreateBoard()
    self:_CreateEffects()
    self:_CreateLobby()
    self:_CreateHud()
    self:_CreateClueRow()
    self:_CreateRoles()
    self:_CreateBorder()
    self:_CreateControls()
    self:EnterIdleState()
end

function R:_CreateMainFrame()
    local gamesPanel = ArcadiaNexus.UI.Hub and ArcadiaNexus.UI.Hub.GetGamesPanel
        and ArcadiaNexus.UI.Hub.GetGamesPanel()
    if not gamesPanel then return end
    local viewport = ArcadiaNexus.UI.CreateGameViewport(gamesPanel, {
        outerName = "ArcadiaNexus_SI7_Container",
        designW   = CFG.canvas_w,
        designH   = CFG.canvas_h,
    })
    local f = viewport.outer
    f:Hide()
    self.frame = f
    self._canvas = viewport.canvas
    if _G.ArcadiaNexus then _G.ArcadiaNexus._si7Container = f end

    f:SetScript("OnHide", function()
        -- Was in der Zwischenzeit aufgedeckt wird, stempelt beim Wiederkommen nicht nach.
        R:_StopFx()
        R._gameKey = nil
        if ArcadiaNexus.MatchShell and ArcadiaNexus.MatchShell._reparenting then
            return
        end
        ArcadiaNexus.GameSession:HandleRendererHide("SI7", ArcadiaNexus.SI7_Engine, function(E)
            if E.mode ~= "hotseat" and E.mode ~= "solo_ai" and (E.state == "PLAYING" or E.state == "LOBBY" or E.state == "FINISHED") then
                E:HideView()
            elseif E.state ~= "IDLE" then
                E:StopGame()
            end
        end)
    end)
end

function R:_CreateField()
    local field = CreateFrame("Frame", nil, self._canvas)
    field:SetSize(CFG.field_w, CFG.field_h)
    field:SetPoint("TOPLEFT", self._canvas, "TOPLEFT", CFG.field_x, -CFG.field_y)
    self._fieldFrame = field

    -- Vorab laden: einmal verdeckt hinter dem deckenden Tisch, so wartet kein Wechsel auf eine Datei.
    for _, name in ipairs(PRELOAD) do
        local tex = Art(field, "BACKGROUND", name, -8)
        tex:SetSize(64, 64)
        tex:SetPoint("CENTER", field, "CENTER", 0, 0)
    end
    Art(field, "BACKGROUND", "si7_table", 0):SetAllPoints(field)

    self._logoTex = ArcadiaNexus.UI.CreateGameLogo(field, LOGO, {
        w = CFG.logo, h = CFG.logo, x = 0, y = CFG.field_h / 2 - CFG.logo_y,
    })

    self._measureFS = Label(field, CFG.word_max)
    self._measureFS:Hide()
end

--- 25 Karteikarten. Alles Gemalte und die Schrift hängen an `art`, damit sich die Karte unter der Maus anheben kann.
function R:_CreateBoard()
    local field = self._fieldFrame
    local holder = CreateFrame("Frame", nil, field)
    holder:SetSize(CFG.card_w * 5 + CFG.gap_x * 4, CFG.card_h * 5 + CFG.gap_y * 4)
    holder:SetPoint("TOPLEFT", field, "TOPLEFT", CFG.grid_x, -CFG.grid_y)
    holder:SetFrameLevel(self._canvas:GetFrameLevel() + CFG.board_level)
    self._boardHolder = holder
    self._cells = {}
    for i = 1, 25 do
        local row, col = math.floor((i - 1) / 5), (i - 1) % 5
        local b = CreateFrame("Button", nil, holder)
        b:SetSize(CFG.card_w, CFG.card_h)
        b:SetPoint("TOPLEFT", holder, "TOPLEFT", col * (CFG.card_w + CFG.gap_x), -row * (CFG.card_h + CFG.gap_y))
        b:SetFrameLevel(holder:GetFrameLevel() + 1)

        local art = CreateFrame("Frame", nil, b)
        art:SetSize(CFG.card_w, CFG.card_h)
        art:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
        art:SetFrameLevel(b:GetFrameLevel() + 1)
        art:EnableMouse(false)
        b._art = art
        local cx, cy = CFG.card_w / 2, CFG.card_h / 2

        b._shadow = Art(art, "BACKGROUND", "si7_card", -8)
        b._shadow:SetSize(CFG.quad_w, CFG.quad_h)
        b._shadow:SetVertexColor(0, 0, 0, 0.5)
        Place(b._shadow, art, cx + 3, cy + 3)
        b._card = Art(art, "BACKGROUND", "si7_card", 0)
        b._card:SetSize(CFG.quad_w, CFG.quad_h)
        Place(b._card, art, cx, cy)
        b._select = Art(art, "BACKGROUND", "si7_select", 1)
        b._select:SetSize(CFG.pick_w, CFG.pick_h)
        Place(b._select, art, cx, cy)
        b._select:Hide()

        -- Reiter in der Spionansicht: derselbe Ausschnitt der Karte ein zweites Mal, grau und in der Siegelfarbe.
        b._tab = Art(art, "BORDER", "si7_card")
        b._tab:SetSize(60, 17)
        b._tab:SetPoint("TOPLEFT", art, "TOPLEFT", 4, 2)
        b._tab:SetTexCoord(10 / CFG.quad_w, 70 / CFG.quad_w, 0, 17 / CFG.quad_h)
        b._tab:SetDesaturated(true)
        b._tab:Hide()
        b._mini = Art(art, "ARTWORK")
        b._mini:SetSize(CFG.mini, CFG.mini)
        Place(b._mini, art, CFG.mini_x, CFG.mini_y)
        b._mini:Hide()

        b._strip = art:CreateTexture(nil, "ARTWORK", nil, 0)
        b._strip:SetTexture(WHITE)
        b._strip:SetVertexColor(0.16, 0.11, 0.07, 1)
        b._strip:SetSize(CFG.strip_w, CFG.strip_h)
        Place(b._strip, art, cx, CFG.strip_y)
        b._strip:Hide()
        b._seal = Art(art, "ARTWORK", nil, 1)
        b._seal:SetSize(CFG.seal, CFG.seal)
        Place(b._seal, art, cx, CFG.seal_y)
        b._seal:Hide()

        b._label = Label(art, CFG.word_max, INK)
        b._label:SetJustifyH("CENTER")
        b._mark = Label(art, 11, { 1, 1, 1 }, "OUTLINE")
        b._mark:Hide()

        b:SetScript("OnEnter", function(cell)
            cell._over = true
            R:_UpdateHover(cell)
            if cell._fullWord and cell._fullWord ~= "" and GameTooltip then
                GameTooltip:SetOwner(cell, "ANCHOR_CURSOR")
                -- SetText nimmt in heutigen Clients keine einzelnen RGBA-Werte mehr; der Standardstil genügt.
                GameTooltip:SetText(cell._fullWord)
                GameTooltip:Show()
            end
        end)
        b:SetScript("OnLeave", function(cell)
            cell._over = false
            R:_UpdateHover(cell)
            if GameTooltip then GameTooltip:Hide() end
        end)
        b:SetScript("OnClick", function()
            local Eng = Engine()
            if Eng then Eng:Guess(i) end
        end)
        self._cells[i] = b
    end
end

--- Nur eine wählbare Karte hebt sich unter der Maus an.
function R:_UpdateHover(cell)
    local on = cell._over and cell._pick or false
    cell._select:SetShown(on)
    cell._art:ClearAllPoints()
    cell._art:SetPoint("TOPLEFT", cell, "TOPLEFT", 0, on and CFG.raise or 0)
end

-- ============================================================
-- Aufdecken: Stempel, Schein, beim Assassinen dunkelt der Tisch ab. Läuft neben dem Spiel her und sperrt nichts.
-- ============================================================
function R:_CreateEffects()
    local field, level = self._fieldFrame, self._boardHolder:GetFrameLevel()
    local dim = CreateFrame("Frame", nil, field)
    dim:SetAllPoints(field)
    dim:SetFrameLevel(level + 5)
    dim:EnableMouse(false)
    dim:Hide()
    local shade = dim:CreateTexture(nil, "BACKGROUND")
    shade:SetTexture(WHITE)
    shade:SetVertexColor(0.03, 0.01, 0.01, 1)
    shade:SetAllPoints(dim)
    self._dim = dim

    local glow = CreateFrame("Frame", nil, field)
    glow:SetSize(CFG.glow, CFG.glow)
    glow:SetFrameLevel(level + 10)
    glow:EnableMouse(false)
    glow:Hide()
    glow.tex = Art(glow, "ARTWORK", "si7_fx_glow")
    glow.tex:SetPoint("CENTER", glow, "CENTER", 0, 0)
    glow.tex:SetBlendMode("ADD")
    self._glow = glow
end

function R:_Stamp(cell, color)
    local seal, stampT = cell._seal, 0
    seal:SetSize(CFG.seal * 1.7, CFG.seal * 1.7)
    seal:SetAlpha(0.3)
    ArcadiaNexus.GameLoop.Animate(cell._art, function(dt)
        stampT = stampT + dt
        local u = math.min(1, stampT / CFG.stamp_t)
        local size = CFG.seal * (1.7 - 0.7 * u * u)
        seal:SetSize(size, size)
        seal:SetAlpha(0.3 + 0.7 * u)
        if u >= 1 then return false end
    end)

    local kill = color == "X"
    local glow, tint, glowT = self._glow, SEALS[color].glow, 0
    local full, duration = kill and CFG.kill_glow or CFG.glow, kill and CFG.dim_t or CFG.glow_t
    glow:ClearAllPoints()
    glow:SetPoint("CENTER", cell, "TOPLEFT", CFG.card_w / 2, -CFG.seal_y)
    glow.tex:SetVertexColor(tint[1], tint[2], tint[3])
    local function Draw()
        local u = math.min(1, glowT / duration)
        local size = full * (0.5 + 0.5 * math.sin(u * math.pi / 2))
        glow.tex:SetSize(size, size)
        glow:SetAlpha(u < 0.3 and 1 or (1 - u) / 0.7)
    end
    Draw()
    glow:Show()
    ArcadiaNexus.GameLoop.Animate(glow, function(dt)
        glowT = glowT + dt
        Draw()
        if glowT >= duration then glow:Hide(); return false end
    end)
    if not kill then return end

    local dim, dimT = self._dim, 0
    self:_LiftCell(cell)
    dim:SetAlpha(0)
    dim:Show()
    ArcadiaNexus.GameLoop.Animate(dim, function(dt)
        dimT = dimT + dt
        local u = math.min(1, dimT / CFG.dim_t)
        dim:SetAlpha(CFG.dim * math.min(1, u / 0.2, (1 - u) / 0.4))
        if u >= 1 then
            dim:Hide()
            R:_LiftCell(nil)
            return false
        end
    end)
end

--- Die Karte des Assassinen liegt über der Abdunklung, alle anderen darunter.
function R:_LiftCell(cell)
    local base = self._boardHolder:GetFrameLevel() + 1
    local old = self._lifted
    if old then
        old:SetFrameLevel(base)
        old._art:SetFrameLevel(base + 1)
    end
    self._lifted = cell
    if cell then
        cell:SetFrameLevel(base + 6)
        cell._art:SetFrameLevel(base + 7)
    end
end

function R:_StopFx()
    if not self._glow then return end
    local GameLoop = ArcadiaNexus.GameLoop
    for _, frame in ipairs({ self._glow, self._dim }) do
        GameLoop.StopAnimation(frame)
        frame:Hide()
    end
    self:_LiftCell(nil)
    for _, cell in ipairs(self._cells) do
        GameLoop.StopAnimation(cell._art)
        cell._seal:SetSize(CFG.seal, CFG.seal)
        cell._seal:SetAlpha(1)
    end
    if self._headGlow then
        GameLoop.StopAnimation(self._borderFrame)
        self._headGlow:SetAlpha(0)
    end
end

--- Gemalter Rahmen: Aktenschrank aus Nussholz und grünem Leder, darin die Kopfzeile.
function R:_CreateBorder()
    local canvas = self._canvas
    local bf = CreateFrame("Frame", nil, canvas)
    bf:SetSize(CFG.frame_w, CFG.frame_h)
    bf:SetPoint("CENTER", canvas, "CENTER", 0, 0)
    bf:SetFrameLevel(canvas:GetFrameLevel() + CFG.frame_level)
    self._borderFrame = bf

    Art(bf, "ARTWORK", "si7_frame"):SetAllPoints(bf)

    -- Beim Zugwechsel leuchtet die Kopfzeile kurz auf.
    self._headGlow = Art(bf, "OVERLAY", "si7_fx_glow", 1)
    self._headGlow:SetSize(420, 60)
    self._headGlow:SetPoint("CENTER", canvas, "CENTER", 0, CFG.head_y)
    self._headGlow:SetBlendMode("ADD")
    self._headGlow:SetVertexColor(1, 0.72, 0.28)
    self._headGlow:SetAlpha(0)
    self._headFS = Label(bf, 15, { 1, 0.84, 0.35 })
    self._headFS:SetPoint("CENTER", canvas, "CENTER", 0, CFG.head_y)
end

function R:_FlashHead()
    local glow, t = self._headGlow, 0
    ArcadiaNexus.GameLoop.Animate(self._borderFrame, function(dt)
        t = t + dt
        glow:SetAlpha(0.8 * math.max(0, 1 - t / CFG.flash_t))
        if t >= CFG.flash_t then return false end
    end)
end

function R:_SetHead(text)
    self._headFS:SetText(text)
    FitLine(self._headFS, CFG.head_w, 15, 11)
end

function R:_CreateLobby()
    local loc = L()
    local UI = ArcadiaNexus.UI
    local ff = self._fieldFrame
    local panel = CreateFrame("Frame", nil, ff)
    panel:SetSize(430, 194)
    panel:SetPoint("TOP", ff, "TOP", 0, -86)
    panel:Hide()
    self._lobbyPanel = panel
    self._lobbyRows = {}
    for i = 1, 4 do
        local row = CreateFrame("Frame", nil, panel)
        row:SetSize(430, 44)
        row:SetPoint("TOP", panel, "TOP", 0, -((i - 1) * 50))
        local nameFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        nameFS:SetPoint("LEFT", row, "LEFT", 8, 0)
        nameFS:SetWidth(160)
        nameFS:SetJustifyH("LEFT")
        nameFS:SetTextColor(0.95, 0.9, 0.75)
        local readyFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        readyFS:SetPoint("LEFT", nameFS, "RIGHT", 8, 0)
        readyFS:SetWidth(70)
        readyFS:SetJustifyH("LEFT")
        local aBtn = UI.CreateArcadiaButton(row, loc.btn_pair_a, 80, 24)
        aBtn:SetPoint("RIGHT", row, "RIGHT", -90, 0)
        local bBtn = UI.CreateArcadiaButton(row, loc.btn_pair_b, 80, 24)
        bBtn:SetPoint("RIGHT", row, "RIGHT", 0, 0)
        self._lobbyRows[i] = {
            row = row, nameFS = nameFS, readyFS = readyFS, aBtn = aBtn, bBtn = bBtn,
        }
    end
end

--- Schilder der Teams, Hinweiszettel, Rollenbild und Meldungen.
function R:_CreateHud()
    local ff = self._fieldFrame
    local hud = CreateFrame("Frame", nil, ff)
    hud:SetAllPoints(ff)
    hud:SetFrameLevel(ff:GetFrameLevel() + 2)
    hud:EnableMouse(false)
    hud:Hide()
    self._hud = hud

    local function Sign(x, seal, side)
        local board = Art(hud, "ARTWORK", "si7_sign")
        board:SetSize(CFG.sign_w, CFG.sign_h)
        Place(board, hud, x, CFG.sign_y)
        local icon = Art(hud, "ARTWORK", seal, 1)
        icon:SetSize(CFG.sign_seal, CFG.sign_seal)
        Place(icon, hud, x + side * 31, CFG.sign_y)
        local sign = { name = Label(hud, 10, CREAM), count = Label(hud, 15, { 1, 1, 1 }) }
        Place(sign.name, hud, x - side * 15, CFG.sign_y - 7)
        Place(sign.count, hud, x - side * 15, CFG.sign_y + 7)
        return sign
    end
    self._signs = { R = Sign(CFG.sign_red, SEALS.R.art, -1), B = Sign(CFG.sign_blue, SEALS.B.art, 1) }

    local note = Art(hud, "ARTWORK", "si7_note")
    note:SetSize(CFG.note_w, CFG.note_h)
    Place(note, hud, CFG.note_x, CFG.sign_y)
    self._clueFS = Label(hud, 13, INK)
    Place(self._clueFS, hud, CFG.note_x, CFG.sign_y - 6)
    self._historyFS = Label(hud, 10, { 0.42, 0.29, 0.17 })
    Place(self._historyFS, hud, CFG.note_x, CFG.sign_y + 9)

    self._roleTex = Art(hud, "ARTWORK")
    self._roleTex:SetSize(CFG.role, CFG.role)
    Place(self._roleTex, hud, CFG.role_x, CFG.role_y)
    self._roleTex:Hide()

    self._noticeFS = Label(ff, 12, { 1, 0.85, 0.4 })
    self._noticeFS:SetJustifyH("CENTER")
end

--- Meldung in den Platz der Ansicht setzen; reicht er nicht, wird die Schrift kleiner.
function R:_SetNotice(area, text)
    local fs, box = self._noticeFS, NOTICE[area]
    fs:ClearAllPoints()
    Place(fs, self._fieldFrame, box.x, box.y + box.h / 2)
    fs:SetWidth(box.w)
    fs:SetText(text or "")
    for size = 12, 10, -1 do
        fs:SetFont(FONT, size, "")
        if fs:GetStringHeight() <= box.h then break end
    end
end

function R:_CreateClueRow()
    local UI = ArcadiaNexus.UI
    local loc = L()
    local ff = self._fieldFrame
    local row = CreateFrame("Frame", nil, ff)
    row:SetSize(CFG.row_w, 24)
    row:SetPoint("TOPLEFT", ff, "TOPLEFT", CFG.row_x, -CFG.input_y)
    row:EnableMouse(false)
    self._clueRow = row

    local eb = CreateFrame("EditBox", nil, row, "BackdropTemplate")
    eb:SetSize(140, 24)
    eb:SetPoint("LEFT", row, "LEFT", 0, 0)
    eb:SetAutoFocus(false)
    eb:SetMaxLetters(16)
    eb:SetFontObject(GameFontHighlightSmall)
    eb:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    eb:SetBackdropColor(0.05, 0.05, 0.08, 0.9)
    eb:SetBackdropBorderColor(0.9, 0.75, 0.3, 0.8)
    eb:SetTextInsets(6, 6, 0, 0)
    self._clueBox = eb
    local placeholder = eb:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    placeholder:SetPoint("LEFT", eb, "LEFT", 7, 0)
    placeholder:SetPoint("RIGHT", eb, "RIGHT", -7, 0)
    placeholder:SetJustifyH("LEFT")
    placeholder:SetText(loc.clue_placeholder or "")
    local function RefreshPlaceholder()
        if eb:HasFocus() or eb:GetText() ~= "" then placeholder:Hide() else placeholder:Show() end
    end
    eb:SetScript("OnEditFocusGained", RefreshPlaceholder)
    eb:SetScript("OnEditFocusLost", RefreshPlaceholder)
    eb:SetScript("OnTextChanged", RefreshPlaceholder)
    self._cluePlaceholder = RefreshPlaceholder

    local nOpts = {}
    for n = 0, 9 do
        nOpts[#nOpts + 1] = { key = tostring(n), label = tostring(n) }
    end
    local nAnchor = CreateFrame("Frame", nil, row)
    self._clueNumber = nAnchor
    nAnchor:SetSize(48, 24)
    nAnchor:SetPoint("LEFT", eb, "RIGHT", 6, 0)
    self._clueNumberPicker = UI.CreateSimpleDropdown(nAnchor, 0, 0, 48, "", nOpts,
        function() return tostring(self._clueN or 1) end,
        function(v) if Engine():GetView().canClue then self._clueN = tonumber(v) or 1 end end
    )

    local clueBtn = UI.CreateArcadiaButton(row, loc.btn_clue, 78, 24)
    clueBtn:SetPoint("LEFT", nAnchor, "RIGHT", 6, 0)
    FitButton(clueBtn, 66, 13, 10)
    clueBtn:SetScript("OnClick", function()
        local Eng = Engine()
        if not Eng then return end
        local accepted = Eng:SubmitClue(eb:GetText(), self._clueN or 1)
        if Eng.mode ~= "solo_ai" or accepted then eb:SetText("") end
    end)
    self._clueBtn = clueBtn
    eb:SetScript("OnEnterPressed",function() if clueBtn:IsEnabled() then clueBtn:GetScript("OnClick")() end end)
    eb:SetScript("OnEscapePressed",function() eb:ClearFocus() end)

    local passBtn = UI.CreateArcadiaButton(row, loc.btn_pass, 74, 24)
    passBtn:SetPoint("LEFT", clueBtn, "RIGHT", 6, 0)
    FitButton(passBtn, 62, 13, 10)
    passBtn:SetScript("OnClick", function()
        local Eng = Engine()
        if Eng then Eng:Pass() end
    end)
    self._passBtn = passBtn
    local dictionary = UI.CreateArcadiaButton(row, loc.dictionary_button, 84, 24)
    dictionary:SetPoint("LEFT", passBtn, "RIGHT", 6, 0)
    FitButton(dictionary, 74, 13, 9)
    dictionary:SetScript("OnClick",function()
        local view = Engine():GetView()
        if view.mode ~= "solo_ai" or not view.canClue then return end
        local words = ArcadiaNexus.SI7_Knowledge.Dictionary(view.locale)
        local page, count = 1, math.max(1, math.ceil(#words / 8))
        local function ShowPage()
            local current = Engine():GetView()
            if current.runId ~= view.runId or not current.canClue then UI.HideChoicePopup(self._fieldFrame) return end
            local lines = {loc.dictionary_help,""}
            for i=(page-1)*8+1,math.min(page*8,#words) do lines[#lines+1]=words[i] end
            local canTurn = count > 1
            local function Step(delta)
                if not canTurn then return end
                page = (page - 1 + delta) % count + 1
                ShowPage()
            end
            UI.ShowChoicePopup({parent=self._fieldFrame,width=430,height=250,
                title=loc.dictionary_title .. " (" .. page .. "/" .. count .. ")",body=table.concat(lines,"\n"),
                buttons={
                    {label=loc.dictionary_close,onClick=function() UI.HideChoicePopup(self._fieldFrame) end},
                },
                pageNav={
                    prev={onClick=function() Step(-1) end, enabled=canTurn, tooltip=loc.dictionary_prev},
                    next={onClick=function() Step(1) end, enabled=canTurn, tooltip=loc.dictionary_next},
                }})
        end
        ShowPage()
    end)
    dictionary:Hide()
    self._dictionaryBtn = dictionary
end

function R:_CreateRoles()
    local loc = L()
    local ff = self._fieldFrame
    local row = CreateFrame("Frame", nil, ff)
    row:SetSize(CFG.row_w, 22)
    row:SetPoint("TOPLEFT", ff, "TOPLEFT", CFG.row_x, -CFG.roles_y)
    row:SetFrameLevel((ff:GetFrameLevel() or 1) + 5)
    row:EnableMouse(true)
    self._roleRow = row
    self._roleBtns = {}
    local UI = ArcadiaNexus.UI
    for i = 1, 4 do
        local btn = UI.CreateArcadiaButton(row, loc["role_" .. i], 108, 22)
        btn:SetPoint("LEFT", row, "LEFT", (i - 1) * 113, 0)
        local seat = i
        btn:SetScript("OnClick", function()
            local Eng = Engine()
            if Eng then Eng:SetViewSeat(seat) end
        end)
        self._roleBtns[i] = btn
    end
end

function R:_CreateControls()
    local loc = L()
    local UI = ArcadiaNexus.UI
    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    local cf = bar.frame
    self._controlsFrame = cf
    self._mode = "solo_ai"

    local startBtn = UI.CreateArcadiaButton(cf, loc.btn_start, 144, 32)
    startBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[2], bar.y.button)
    startBtn:SetScript("OnClick", function()
        local Eng = Engine()
        if not Eng then return end
        if R.state == "PLAYING" and Eng.mode and Eng.mode ~= "hotseat" and Eng.mode ~= "solo_ai" then
            local Shell = ArcadiaNexus.MatchShell
            if Shell and Shell.ShowEndRoundConfirm then
                Shell.ShowEndRoundConfirm(function()
                    ArcadiaNexus.UI.HideResultDialog(R._fieldFrame)
                    Eng:StopGame()
                end, R._fieldFrame)
                return
            end
        end
        if R.state == "PLAYING" or R.state == "LOBBY" or R.state == "FINISHED" then
            ArcadiaNexus.UI.HideResultDialog(R._fieldFrame)
            Eng:StopGame()
        else
            Eng:StartGame({ mode = self._mode, profile = self._soloProfile, team=self._soloTeam, role=self._soloRole })
        end
    end)
    self._startBtn = startBtn
    self._soloProfile, self._soloTeam, self._soloRole = "normal", "R", "agent"
    local function Picker(segment, xOffset, options, current, change)
        local anchor = CreateFrame("Frame", nil, cf)
        anchor:SetSize(130,32)
        anchor:SetPoint("CENTER", cf, "CENTER", bar.segX[segment] + xOffset, bar.y.dropdownOfs)
        return UI.CreateSimpleDropdown(anchor,0,0,130,"",options,current,function(value)
            if Engine().state ~= "IDLE" then return end
            change(value)
            self:EnterIdleState()
        end)
    end
    self._modePicker = Picker(1,-70,{
        {key="solo_ai",label=loc.mode_solo_ai},{key="hotseat",label=loc.mode_hotseat},
    },function() return self._mode end,function(v) self._mode=v end)
    self._difficultyPicker = Picker(1,70,{
        {key="easy",label=loc.solo_easy},{key="normal",label=loc.solo_normal},
    },function() return self._soloProfile end,function(v)
        if self._mode == "solo_ai" then self._soloProfile=v end
    end)
    self._factionPicker = Picker(3,-70,{
        {key="R",label=loc.faction_horde},{key="B",label=loc.faction_alliance},
    },function() return self._soloTeam end,function(v) self._soloTeam=v end)
    self._rolePicker = Picker(3,70,{
        {key="agent",label=loc.solo_role_agent},{key="spy",label=loc.solo_role_spy},
    },function() return self._soloRole end,function(v) self._soloRole=v end)
end

function R:RefreshConfiguration(enabled)
    for _, picker in ipairs({self._modePicker,self._difficultyPicker,self._factionPicker,self._rolePicker}) do
        if picker then picker:SetEnabled(enabled) picker:RefreshDisplay() end
    end
    if self._difficultyPicker then self._difficultyPicker:SetEnabled(enabled and self._mode == "solo_ai") end

end

--- Kennung der Partie: im Solo der Lauf, sonst Wortset und die 25 Karten (Hotseat und Mehrspieler haben keine Laufnummer).
local function GameKey(v)
    if v.runId then return "run" .. v.runId end
    local pub = v.pub or {}
    return tostring(pub.wordSet) .. ":" .. table.concat(pub.ids or {}, ",")
end

--- Eine Karte vollständig neu setzen. spyColor kommt nur aus v.key: Ohne Spionansicht bleibt an verdeckten Karten nichts
--- von der Farbe übrig, weder Bild noch Tönung noch Buchstabe.
function R:_PaintCell(cell, word, revealed, spyColor, pick)
    local open = SEALS[revealed]
    local known = not open and SEALS[spyColor] or nil
    word = word or ""
    cell._fullWord = word
    cell._pick = (pick and not open) and true or false

    SetArt(cell._card, open and "si7_card_open" or "si7_card")
    cell._seal:SetShown(open ~= nil)
    cell._strip:SetShown(open ~= nil)
    cell._tab:SetShown(known ~= nil)
    cell._mini:SetShown(known ~= nil)
    if open then SetArt(cell._seal, open.art) else cell._seal:SetTexture(nil) end
    if known then
        SetArt(cell._mini, known.mini)
        cell._tab:SetVertexColor(known.tab[1], known.tab[2], known.tab[3])
    else
        cell._mini:SetTexture(nil)
        cell._tab:SetVertexColor(1, 1, 1)
    end

    local size, text
    if open then size, text = Words.FitStrip(word) else size, text = Words.Fit(word) end
    local color = open and CREAM or INK
    cell._label:SetFont(FONT, size, "")
    cell._label:SetTextColor(color[1], color[2], color[3])
    cell._label:SetText(text)
    cell._label:ClearAllPoints()
    Place(cell._label, cell._art, CFG.card_w / 2, open and CFG.strip_y or CFG.word_y)

    local settings, shown = ArcadiaNexus.SI7_Settings, open or known
    local marked = shown and settings and settings:Get("colorblindSymbols")
    cell._mark:SetText(marked and shown.mark or "")
    cell._mark:SetShown(marked and true or false)
    cell._mark:ClearAllPoints()
    Place(cell._mark, cell._art, open and 92 or 45, open and 27 or 8)
    self:_UpdateHover(cell)
end

--- Eine noch offene Navigations-Rückfrage dieses Spiels schließen (neuer Lauf, Rückkehr in den Leerlauf).
--- Das Anheben über das Ergebnis-Overlay übernimmt ShowChoicePopup mit `cover` (PLAN_AUDIT_2026-11-22, M-09).
function R:ReleaseNavigationChrome()
    local UI = ArcadiaNexus.UI
    local refs = UI and UI.GetF and UI.GetF()
    local main = refs and refs.main
    local popup = main and UI._choicePopups and UI._choicePopups[main]
    -- Nur eine noch sichtbare Rückfrage: Beim bestätigten Verlassen ist sie schon zu, und die Absicht muss bleiben.
    if not popup or not popup.IsShown or not popup:IsShown() then return end
    local owner = UI.ChoicePopupOwner and UI.ChoicePopupOwner(main)
    if owner and owner.kind == "navigation" and owner.gameId == "SI7" and UI.Navigation and UI.Navigation.Abandon then
        UI.Navigation.Abandon()
    end
end

--- Schliesst nur den noch sichtbaren Ergebnisdialog dieses SI:7-Feldes.
function R:HideOwnResultDialog()
    _resultGuard:Cancel()
    local parent = self._fieldFrame
    local UI = ArcadiaNexus.UI
    if not parent or not UI or not UI.IsResultDialogVisible or not UI.HideResultDialog then return end
    if UI.IsResultDialogVisible(parent) then
        UI.HideResultDialog(parent)
    end
end

function R:EnterIdleState()
    self.state = "IDLE"
    local loc = L()
    self:RefreshConfiguration(true)
    self:_StopFx()
    self._gameKey, self._resultKey = nil, nil
    if self._hud then self._hud:Hide() end
    if self._boardHolder then self._boardHolder:Hide() end
    if self._clueRow then self._clueRow:Hide() end
    ArcadiaNexus.UI.HideChoicePopup(self._fieldFrame)
    self:HideOwnResultDialog()
    self:ReleaseNavigationChrome()
    if self._roleRow then self._roleRow:Hide() end
    if self._noticeFS then self:_SetNotice("idle", "") end
    if self._headFS then self:_SetHead("") end
    self._lastTurn = nil
    if self._logoTex then self._logoTex:Show() end
    if self._lobbyPanel then self._lobbyPanel:Hide() end
    if self._startBtn and self._startBtn.SetLabel then
        self._startBtn:SetLabel(loc.btn_start)
    end
end

function R:Render()
    local Eng = Engine()
    if not Eng then return end
    local v = Eng:GetView()
    local loc = L()
    self.state = v.state
    if v.mode == "solo_ai" and not v.canClue then ArcadiaNexus.UI.HideChoicePopup(self._fieldFrame) end

    if v.state == "IDLE" then
        self:EnterIdleState()
        if v.notice == "nomp" then
            self:_SetNotice("idle", loc.hud_nomp)
        elseif v.notice == "joinhint" then
            self:_SetNotice("idle", loc.hud_joinhint)
        end
        return
    end

    if self._logoTex then self._logoTex:Hide() end
    self:RefreshConfiguration(false)
    if self._modePicker then self._modePicker:SetEnabled(false) end

    if v.state == "LOBBY" then
        self:_StopFx()
        self._gameKey = nil
        self:_SetHead("")
        if self._hud then self._hud:Hide() end
        if self._boardHolder then self._boardHolder:Hide() end
        if self._clueRow then self._clueRow:Hide() end
        if self._roleRow then self._roleRow:Hide() end
        if self._lobbyPanel then self._lobbyPanel:Show() end
        local players = v.lobbyPlayers or {}
        for i = 1, 4 do
            local row = self._lobbyRows and self._lobbyRows[i]
            if row then
                local p = players[i]
                if p then
                    row.row:Show()
                    local mark = p.self and "> " or ""
                    row.nameFS:SetText(mark .. p.name)
                    row.readyFS:SetText(p.ready and loc.hud_ready_yes or loc.hud_ready_no)
                    row.readyFS:SetTextColor(p.ready and 0.4 or 1, p.ready and 0.9 or 0.55, p.ready and 0.4 or 0.4)
                    if v.isHost then
                        row.aBtn:Show()
                        row.bBtn:Show()
                        local key = p.key
                        row.aBtn:SetScript("OnClick", function()
                            local Eng = Engine()
                            if Eng then Eng:SetLobbyGroup(key, "A") end
                        end)
                        row.bBtn:SetScript("OnClick", function()
                            local Eng = Engine()
                            if Eng then Eng:SetLobbyGroup(key, "B") end
                        end)
                        if row.aBtn.glow then row.aBtn.glow:SetAlpha(p.group == "A" and 0.45 or 0) end
                        if row.bBtn.glow then row.bBtn.glow:SetAlpha(p.group == "B" and 0.45 or 0) end
                    else
                        row.aBtn:Hide()
                        row.bBtn:Hide()
                    end
                else
                    row.row:Hide()
                end
            end
        end
        local hint = v.isHost and loc.hud_lobby_host or loc.hud_lobby_guest
        if v.notice == "groups" then
            hint = loc.hud_groups_need
        elseif v.notice == "start-fail" then
            hint = loc.hud_start_fail
        end
        local setName = (loc["wordset_" .. string.lower((v.pub and v.pub.wordSet) or "AZEROTH")] or "Azeroth")
        self:_SetNotice("lobby", hint .. "\n" .. string.format(loc.hud_lobby_set, setName))
        if self._startBtn and self._startBtn.SetLabel then
            self._startBtn:SetLabel(loc.btn_exit)
        end
        return
    end

    if self._lobbyPanel then self._lobbyPanel:Hide() end
    if self._boardHolder then self._boardHolder:Show() end
    if self._hud then self._hud:Show() end

    local pub = v.pub
    local Logic = ArcadiaNexus.SI7_Logic
    if self._lastTurn and self._lastTurn ~= pub.turn then self:_FlashHead() end
    self._lastTurn = pub.turn

    -- Gestempelt wird nur, was seit dem letzten Bild derselben Partie neu aufgedeckt ist, und nur vor Zuschauern.
    local gameKey = GameKey(v)
    local before = gameKey == self._gameKey and self._lastMask or nil
    if not before then self:_StopFx() end
    self._gameKey, self._lastMask = gameKey, pub.mask or ""
    if not self.frame:IsVisible() then before = nil end
    for i = 1, 25 do
        local id = pub.ids and pub.ids[i]
        local word = id and Logic.Word(id, pub.wordSet, v.locale) or ""
        local mask = pub.mask and pub.mask:sub(i, i) or "."
        local cell = self._cells[i]
        self:_PaintCell(cell, word, mask, v.key and v.key:sub(i, i) or nil, v.canGuess)
        -- Immer aktiv lassen, damit der Karten-Tooltip auch fuer Spione,
        -- wartende Spieler und bereits belegte Felder erreichbar bleibt.
        -- Engine:Guess prueft Zug, Rolle und Maskierung selbst; ein Klick auf
        -- eine nicht erlaubte Karte kann daher keinen Spielzustand aendern.
        cell:Enable()
        if before and SEALS[mask] and before:sub(i, i) == "." then self:_Stamp(cell, mask) end
    end

    local neutral = ArcadiaNexus.SI7_WordSets and ArcadiaNexus.SI7_WordSets:IsNeutral(pub.wordSet)
    local teamName = loc[(neutral and "team_neutral_" or "team_") .. (pub.turn or "R")] or pub.turn
    local phaseKey = "hud_phase_" .. (pub.phase or "C")
    if v.state == "FINISHED" and pub.winner then
        self:_SetHead(loc[(neutral and "go_win_neutral_" or "go_win_") .. (pub.winner == "B" and "B" or "R")])
    else
        self:_SetHead(string.format(loc.hud_turn, teamName) .. " · " .. (loc[phaseKey] or ""))
    end
    for team, sign in pairs(self._signs) do
        sign.name:SetText(loc[(neutral and "team_neutral_" or "team_") .. team] or "")
        FitLine(sign.name, 58, 11, 8)
        sign.count:SetText(tostring((team == "R" and pub.red or pub.blue) or 0))
    end
    local nTxt = (pub.n == 0 and pub.phase == "G") and "∞" or tostring(pub.n or 0)
    self._clueFS:SetText(string.format(loc.hud_clue, pub.clue ~= "" and pub.clue or "—", nTxt))
    FitLine(self._clueFS, CFG.note_text, 13, 10)
    local actionTeam = loc[(neutral and "team_neutral_" or "team_") .. (pub.lastTeam or "")] or ""
    local history = ""
    if pub.lastKind == "C" then
        history = string.format(loc.hud_history_clue, actionTeam, pub.clue or "", pub.n or 0)
    elseif pub.lastKind == "G" and pub.lastIndex and pub.lastIndex > 0 then
        history = string.format(loc.hud_history_guess, actionTeam, Logic.Word(pub.ids[pub.lastIndex], pub.wordSet, v.locale))
    elseif pub.lastKind == "P" then
        history = string.format(loc.hud_history_pass, actionTeam)
    end
    self._historyFS:SetText(history)
    FitLine(self._historyFS, CFG.note_text, 10, 8)

    -- Eigene Rolle: hell am eigenen Zug, sonst abgedunkelt.
    local roleArt = ROLE_ART[v.seat or 0]
    self._roleTex:SetShown(roleArt ~= nil)
    if roleArt then
        local light = (v.state == "PLAYING" and v.team ~= pub.turn) and CFG.role_dim or 1
        SetArt(self._roleTex, roleArt)
        self._roleTex:SetVertexColor(light, light, light)
    end

    if self._roleBtns then
        for i, btn in ipairs(self._roleBtns) do
            if btn.SetLabel then btn:SetLabel(loc[(neutral and "role_neutral_" or "role_") .. i] or "") end
            FitButton(btn, 98, 11, 9)
            local on = (i == (v.seat or 0))
            if btn.glow then btn.glow:SetAlpha(on and 0.45 or 0) end
            if btn.text then
                if on then
                    btn.text:SetTextColor(1, 1, 0.55)
                else
                    btn.text:SetTextColor(1, 0.82, 0)
                end
            end
        end
    end

    local roleName = loc[(neutral and "role_neutral_" or "role_") .. tostring(v.seat or 1)] or ""
    local area = (v.mode == "hotseat" or v.duo) and "roles" or "play"
    local feedback = v.notice and loc[v.notice]
    if v.mode == "solo_ai" and v.notice ~= "solo_blocked" then
        local language = v.locale == "deDE" and "DE" or "EN"
        local strength = loc["solo_" .. (v.profile or "normal")]
        local status = v.canClue and loc.solo_your_clue or (v.canGuess and loc.solo_your_turn or loc.solo_thinking)
        if v.state == "FINISHED" then status = loc.hud_phase_O end
        local message = string.format(loc.solo_status, language, strength, status)
        if pub.lastKind == "P" and v.aiReason then
            message = message .. "\n" .. (loc["solo_" .. v.aiReason] or "")
        end
        local note = v.partnerNote
        if note and v.state == "PLAYING" then
            if note.reason == "ambiguous_clue" and #note.words > 1 and note.clue then
                message = message .. "\n" .. string.format(loc.solo_partner_tied, note.clue, table.concat(note.words, ", "))
            else
                message = message .. "\n" .. (loc["solo_" .. tostring(note.reason)] or "")
            end
        end
        if v.notice and v.notice ~= "solo_ai" then message=message .. "\n" .. (loc[v.notice] or "") end
        self:_SetNotice(area, message)
    elseif feedback then
        self:_SetNotice(area, feedback)
    elseif v.canClue then
        self:_SetNotice(area, string.format(loc.hud_view_clue, roleName))
    elseif v.canGuess then
        self:_SetNotice(area, string.format(loc.hud_view_guess, roleName))
    else
        self:_SetNotice(area, string.format(loc.hud_view_wait, roleName))
    end
    self._clueRow:Show()
    if v.mode == "solo_ai" and not v.spy then
        self._clueBox:Hide()
        self._clueNumber:Hide()
        self._clueBtn:Hide()
    else
        self._clueBox:Show()
        self._clueNumber:Show()
        self._clueBtn:Show()
    end
    if v.canClue then self._clueBtn:Enable() self._clueBox:Enable() else self._clueBtn:Disable() self._clueBox:Disable() end
    if self._clueNumberPicker then self._clueNumberPicker:SetEnabled(v.canClue) end
    if self._dictionaryBtn then
        self._dictionaryBtn:SetShown(v.mode == "solo_ai" and v.spy)
        if v.canClue then self._dictionaryBtn:Enable() else self._dictionaryBtn:Disable() end
    end
    if v.canGuess then self._passBtn:Enable() else self._passBtn:Disable() end
    if v.mode == "hotseat" or v.duo then
        self._roleRow:Show()
        local owned = {}
        if v.ownedSeats then
            for i = 1, #v.ownedSeats do owned[v.ownedSeats[i]] = true end
        end
        if self._roleBtns then
            for i, btn in ipairs(self._roleBtns) do
                if v.mode == "hotseat" or owned[i] then
                    btn:Show()
                    btn:Enable()
                else
                    btn:Hide()
                end
            end
        end
    else
        self._roleRow:Hide()
    end
    if self._startBtn and self._startBtn.SetLabel then
        self._startBtn:SetLabel(loc.btn_exit)
    end
end

--- Partie zu Ende. Im Mehrspieler kommt der Dialog sofort, in Solo und Hotseat nach result_t. War er für diese Partie
--- schon offen (gescheitertes „Nochmal“), kommt er ohne Aufschub wieder.
function R:ShowGameOver()
    local Eng = Engine()
    if not Eng then return end
    local v = Eng:GetView()
    local key = GameKey(v)
    self.state = "FINISHED"
    _resultGuard:Cancel()
    if (v.mode ~= "solo_ai" and v.mode ~= "hotseat") or self._resultKey == key then
        self:_OpenResult(Eng, v)
        return
    end
    _resultGuard:After(CFG.result_t, function()
        local now = Eng:GetView()
        if now.state ~= "FINISHED" or now.mode ~= v.mode or GameKey(now) ~= key then return end
        R._resultKey = key
        R:_OpenResult(Eng, now)
    end)
end

function R:_OpenResult(Eng, v)
    local loc = L()
    local pub = v.pub
    local winner = pub and pub.winner
    local neutral = ArcadiaNexus.SI7_WordSets and ArcadiaNexus.SI7_WordSets:IsNeutral(pub and pub.wordSet)
    local titleKey = neutral and "go_win_neutral_" or "go_win_"
    local title = loc[titleKey .. ((winner == "B") and "B" or "R")]
    local reason
    if pub and pub.winReason == "assassin" then
        local guessTeam = (winner == "B") and "R" or "B"
        reason = loc[(neutral and "go_assassin_neutral_" or "go_assassin_") .. guessTeam]
    else
        reason = loc[(neutral and "go_cleared_neutral_" or "go_cleared_") .. (winner or "R")]
    end
    local won = v.team and winner == v.team
    local lines
    if v.mode == "solo_ai" then
        lines = { reason, loc.solo_result }
    elseif v.mode == "hotseat" then
        lines = { reason, loc.go_hotseat }
        won = true
    else
        lines = { reason, won and loc.go_mp_win or loc.go_mp_loss }
    end
    ArcadiaNexus.UI.ShowArcadeResult(self._fieldFrame, {
        isCurrent = v.mode == "solo_ai" and function()
            local current = Eng:GetView()
            return current.runId == v.runId and current.state == "FINISHED"
        end or nil,
        title = title,
        titleColor = (winner == "R") and { 0.9, 0.25, 0.2 } or { 0.35, 0.55, 1 },
        gameId = "SI7",
        result = won and "WIN" or "LOSS",
        lines = lines,
        L = loc,
        xp = v.mode == "solo_ai" and 0 or nil,
        hideHighscore = v.mode == "hotseat" or v.mode == "solo_ai",
        onRetry = function()
            if v.mode == "solo_ai" then
                if not Eng:StartGame({ mode="solo_ai", locale=v.locale, profile=v.profile, team=v.team, role=v.role }) then
                    Eng:MaybeShowResult()
                end
            elseif v.mode == "hotseat" then
                Eng:StartGame({ mode = "hotseat" })
            else
                local Shell = ArcadiaNexus.MatchShell
                if Shell and Shell.Rematch then Shell.Rematch("SI7") end
            end
        end,
        onExit = function()
            Eng:StopGame()
        end,
        buttons = (v.mode ~= "hotseat" and v.mode ~= "solo_ai") and {
            {
                label = (ArcadiaNexus.GetLocaleTable("UI") or {}).btn_new_game or loc.btn_retry,
                onClick = function()
                    local Shell = ArcadiaNexus.MatchShell
                    if Shell and Shell.Rematch then Shell.Rematch("SI7") end
                end,
            },
            {
                label = (ArcadiaNexus.GetLocaleTable("UI") or {}).btn_exit or loc.btn_exit,
                onClick = function()
                    Eng:StopGame()
                end,
            },
        } or nil,
    })
end

-- Abschluss-Verhalten für Core/GameRegistry.lua (Phase 2.7).
local LIFECYCLE = {
    leave = "StopGame",
}

-- Lobby-Texte für den Mehrspieler-Reiter (PLAN_AUDIT_2026-11-22, M-01). UI/Match/MatchBrowser_UI.lua kennt kein SI7
-- mehr und fragt nur diese Felder (Vertrag in docs/Core/MinigameEntwicklung.md, „lobby“).
local WORDSET_BY_CODE = { A = "AZEROTH", E = "EVERYDAY", N = "NATURE", T = "TRAVEL" }
local function WordSetName(id)
    return id and L()["wordset_" .. string.lower(id)] or id
end
local LOBBY = {
    hint = function(v)
        local loc = L()
        if v.notice == "groups" then return loc.hud_groups_need end
        if v.notice == "start-fail" then return loc.hud_start_fail end
        local n = #(v.lobbyPlayers or {})
        if n == 4 then return v.isHost and loc.hud_lobby_quad or loc.hud_lobby_quad_guest end
        if n == 2 then return loc.hud_lobby_duo end
        return v.isHost and loc.hud_lobby_host or loc.hud_lobby_guest
    end,
    info = function(v)
        return string.format(L().hud_lobby_set, WordSetName((v.pub and v.pub.wordSet) or "AZEROTH"))
    end,
    groups = function()
        local loc = L()
        return { loc.btn_pair_a, loc.btn_pair_b }
    end,
    describe = function(extra)
        -- Der Code kommt vom Host: Unbekanntes nicht anzeigen, es könnte beliebiger Text sein (Audit P14).
        local set = extra and WORDSET_BY_CODE[extra.ws]
        return set and string.format(L().hud_lobby_set, WordSetName(set)) or nil
    end,
}

ArcadiaNexus.RegisterGame({ save = { slots = 0 }, lifecycle = LIFECYCLE, lobby = LOBBY,
    gameOfDay = false,   -- gewertet wird nur im Mehrspieler (PLAN_HUB_FEINSCHLIFF E-HF3)
    id        = "SI7",
    label     = "Azeroth Intelligence",
    renderer  = "SI7_Renderer",
    engine    = "SI7_Engine",
    container = "_si7Container",
    category   = "WORT",
    matchSeats = 4,
    matchProto = ArcadiaNexus.SI7_Logic.GAME_PROTO,
    logo      = LOGO,
    xp        = 10,
})
