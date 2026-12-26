--[[
    ArcadiaNexus
    Games/ArcadiaPairs/Renderer.lua
    Version: 3.0.0 (Spieltisch in Karazhan, docs/GDD/ArcadiaPairs/01_GDD.md)

    Aufbau von hinten nach vorn: Raum (ap_room) mit zwei Schildern, Karten auf dem Samt, Haushofmeister vor dem Fenster,
    Effekte, Rahmen (ap_frame), Kopfzeile.
    Jede Karte ist ein Button mit deckungsgleichen Bildern: Rückseite und ihr Lichtschein beim Überfahren, oder Vorderseite und Motiv.
    UpdateBoard() und FlashMismatch() ruft die Engine direkt auf; Umdrehen, Wackeln und Austeilen laufen über einen GameLoop.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.AP_Renderer = {}
local R = ArcadiaNexus.AP_Renderer

local CFG = {
    -- Öffnung des Fensters auf der Leinwand, alle Lagen darunter gelten in der Öffnung
    field_x    = 20,
    field_y    = 36,
    field_w    = 560,
    field_h    = 436,
    board_x    = 10,             -- Samt: linke obere Ecke und Kantenlänge
    board_y    = 8,
    board      = 420,
    sign_x     = 494,            -- Schilder: Mitte
    moves_y    = 46,
    time_y     = 114,
    sign_label = 11,             -- Beschriftung über, Wert unter der Mitte des Schilds
    sign_value = -7,
    steward_x  = 498,            -- Haushofmeister: Mitte, Größe, Schweben
    steward_y  = 250,
    steward    = 120,
    float_amp  = 4,
    float_time = 4.2,
    cheer_from = 3,              -- ab dem dritten Paar in Folge freut er sich, so lange
    cheer_time = 1.2,
    worry_at   = 30,             -- Restzeit in Sekunden, ab der er sich sorgt
    glow       = 1.4,            -- Schein um ein gefundenes Paar: Größe relativ zur Karte, Dauer
    glow_time  = 0.55,
    wisp       = 1.4,            -- Geisterhauch nach einem Fehlgriff: Größe und Aufstieg relativ zur Karte, Dauer
    wisp_rise  = 0.3,
    wisp_time  = 0.9,
    win_time   = 2,              -- Schein und Funken über der Spielfläche nach einem Sieg
    sparks     = 24,
    spark_rise = 45,
    head_y     = 235,            -- Mitte der Kopfzeile, ab Mitte der Leinwand
    logo       = 300,
    frame_w    = 620,            -- Rahmen um das ganze Fenster
    frame_h    = 514,
    hover      = 0.35,           -- Lichtschein auf der Rückseite unter der Maus
    dd_w       = 120,
    chk_size   = 20,
    btn_w      = 144,
    btn_h      = 32,
}
local CARD_SIZE = { [4] = 101, [6] = 66, [8] = 50 }

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArcadiaPairs\\assets\\"
local LOGO = ASSET .. "ap_logo"

local STEWARD_ART = { calm = "ap_steward_calm", cheer = "ap_steward_cheer", worry = "ap_steward_worry" }

local CLR_OPEN     = { 1, 1, 1 }
local CLR_MATCHED  = { 0.75, 0.75, 0.75 }
local SPARK_COLORS = { { 1.00, 0.82, 0.35 }, { 1.00, 0.95, 0.75 }, { 0.75, 0.50, 1.00 } }

-- Tönung der Vorderseiten, wenn nach Zeitablauf die übrigen Paare gezeigt werden
local PAIR_TINTS = {
    { 0.95, 0.45, 0.20 },
    { 0.35, 0.70, 1.00 },
    { 0.95, 0.80, 0.20 },
    { 0.55, 0.90, 0.40 },
    { 0.85, 0.40, 0.90 },
    { 0.20, 0.85, 0.80 },
    { 1.00, 0.55, 0.70 },
    { 0.70, 0.55, 0.30 },
}

local FLIP_DUR   = 0.16
local POP_DUR    = 0.22
local SHAKE_DUR  = 0.28
local DEAL_DUR   = 0.20
local DEAL_SPAN  = 0.34
local STREAK_FLOAT_DUR = 2.55

local _animLoop = ArcadiaNexus.GameLoop and ArcadiaNexus.GameLoop.Create("ArcadiaNexus_AP_AnimLoop")
local _tweens = {}
local _loopOn = false

local function Art(parent, layer, name, sub)
    local tex = parent:CreateTexture(nil, layer, nil, sub)
    if name then tex:SetTexture(ASSET .. name, "CLAMP", "CLAMP", "TRILINEAR") end
    return tex
end

--- Größe des Motivs: wide < 1 beim Umdrehen, scale für Hüpfer. Rück- und Vorderseite füllen die Karte von selbst.
local function SizeMotif(card, wide, scale)
    local size = card._size * (scale or 1)
    card.motif:SetSize(size * (wide or 1), size)
end

local function PlaceCard(card)
    if not card or not card._holder or not card._size then return end
    card:SetScale(1)
    card:SetAlpha(1)
    card:SetSize(card._size, card._size)
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", card._holder, "TOPLEFT", card._layX, -card._layY)
    SizeMotif(card)
end

--- Färbt die offene Seite: die Vorderseite mit color, das Motiv mit motifColor (sonst ebenso).
local function TintFace(card, color, motifColor)
    local m = motifColor or color
    card.front:SetVertexColor(color[1], color[2], color[3])
    card.motif:SetVertexColor(m[1], m[2], m[3])
end

local function ApplyCardVisual(card, state, cardData, canPlay)
    if not card or not cardData then return end
    local open = state == "MATCHED" or state == "FLIPPED"
    if open and cardData.icon then
        card.motif:SetTexture(ArcadiaNexus.AP_SymbolResolver:GetMotif(cardData.icon), "CLAMP", "CLAMP", "TRILINEAR")
    end
    card.front:SetShown(open)
    card.motif:SetShown(open and cardData.icon ~= nil)
    card.back:SetShown(not open)
    TintFace(card, state == "MATCHED" and CLR_MATCHED or CLR_OPEN)
    card:SetEnabled(not open and canPlay and true or false)
    card.shine:SetShown(not open and canPlay and card:IsMouseOver() and true or false)
end

local function StopAnimLoop()
    _loopOn = false
    if _animLoop then _animLoop:Stop() end
end

local function FinishTween(tw)
    local card = tw.card
    if not card then return end
    if tw.kind == "streakFloat" then
        card._busy = false
        card:SetAlpha(0)
        card:Hide()
        return
    end
    PlaceCard(card)
    if tw.kind == "flip" then
        ApplyCardVisual(card, tw.toState, tw.cardData, tw.canPlay)
        card._visState = tw.toState
        if tw.pairTint then TintFace(card, tw.pairTint, CLR_OPEN) end
    elseif tw.kind == "pop" then
        card._visState = "MATCHED"
        TintFace(card, CLR_MATCHED)
    elseif tw.kind == "deal" then
        card:Disable()
        R._dealLeft = (R._dealLeft or 1) - 1
    elseif tw.kind == "winPulse" then
        TintFace(card, CLR_MATCHED)
    end
end

local function StepTween(tw, u)
    local card = tw.card
    if not card then return end
    if tw.kind == "streakFloat" then
        local ox = -tw.ampX * math.cos(u * 2 * math.pi)
        local tY = u * u * (3 - 2 * u)
        local oy = tw.y0 + (tw.y1 - tw.y0) * tY
        card:ClearAllPoints()
        card:SetPoint("CENTER", tw.anchor, "CENTER", ox, oy)
        local fade
        if u < 0.08 then
            fade = u / 0.08
        elseif u > 0.72 then
            fade = 1 - (u - 0.72) / 0.28
        else
            fade = 1
        end
        card:SetAlpha(fade)
        local punch = 1
        if u < 0.14 then
            punch = 1.28 - 0.28 * (u / 0.14)
        end
        card:SetScale(tw.baseScale * punch)
        if card._fs then
            local flash = 0
            if u < 0.16 then flash = 1 - u / 0.16 end
            local r = tw.cr + (1 - tw.cr) * flash
            local g = tw.cg + (1 - tw.cg) * flash
            local b = tw.cb + (1 - tw.cb) * flash
            card._fs:SetTextColor(r, g, b)
        end
        if card._glow then
            local burst = (1 - u) * (tw.burst or 0.35)
            card._glow:SetAlpha(burst * fade)
        end
        return
    end
    if not card._holder then return end
    if tw.kind == "flip" then
        if u >= 0.5 and not tw.swapped then
            tw.swapped = true
            ApplyCardVisual(card, tw.toState, tw.cardData, tw.canPlay)
        end
        local sx = math.abs(1 - 2 * u)
        if sx < 0.06 then sx = 0.06 end
        card:SetWidth(card._size * sx)
        SizeMotif(card, sx)
        card:ClearAllPoints()
        card:SetPoint("CENTER", card._holder, "TOPLEFT", card._layX + card._size / 2, -(card._layY + card._size / 2))
    elseif tw.kind == "pop" then
        SizeMotif(card, 1, 1 + 0.16 * math.sin(u * math.pi))
        TintFace(card, CLR_OPEN)
    elseif tw.kind == "shake" then
        local ox = math.sin(u * math.pi * 8) * 5 * (1 - u)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", card._holder, "TOPLEFT", card._layX + ox, -card._layY)
    elseif tw.kind == "deal" then
        local e = u * u * (3 - 2 * u)
        card:SetAlpha(e)
        local drop = (1 - e) * 12
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", card._holder, "TOPLEFT", card._layX, -(card._layY + drop))
    elseif tw.kind == "winPulse" then
        SizeMotif(card, 1, 1 + 0.22 * math.sin(u * math.pi))
        TintFace(card, CLR_OPEN)
    end
end

local function TickTweens(dt)
    local i = 1
    while i <= #_tweens do
        local tw = _tweens[i]
        local step = dt
        if (tw.delay or 0) > 0 then
            tw.delay = tw.delay - step
            if tw.delay > 0 then
                i = i + 1
            else
                step = -tw.delay
                tw.delay = 0
                tw.t = tw.t + step
                local u = tw.t / tw.dur
                if u >= 1 then
                    FinishTween(tw)
                    table.remove(_tweens, i)
                else
                    StepTween(tw, u)
                    i = i + 1
                end
            end
        else
            tw.t = tw.t + step
            local u = tw.t / tw.dur
            if u >= 1 then
                FinishTween(tw)
                table.remove(_tweens, i)
            else
                StepTween(tw, u)
                i = i + 1
            end
        end
    end
    if #_tweens == 0 then StopAnimLoop() end
    if R._dealing and (R._dealLeft or 0) <= 0 then
        R._dealing = false
        R:UpdateBoard()
    end
end

local function KickAnimLoop()
    if _loopOn or not _animLoop or #_tweens == 0 then return end
    _loopOn = true
    _animLoop:Start(TickTweens, { maxDt = 0.05 })
end

local function StopCardTweens(card, apply)
    for i = #_tweens, 1, -1 do
        local tw = _tweens[i]
        if tw.card == card then
            if apply then FinishTween(tw) end
            table.remove(_tweens, i)
        end
    end
    if #_tweens == 0 then StopAnimLoop() end
end

local function StopAllCardTweens()
    for i = 1, #_tweens do
        PlaceCard(_tweens[i].card)
    end
    for i = #_tweens, 1, -1 do
        _tweens[i] = nil
    end
    StopAnimLoop()
end

local function StartCardTween(card, tw)
    StopCardTweens(card, false)
    PlaceCard(card)
    if not _animLoop then
        tw.card = card
        FinishTween(tw)
        return
    end
    tw.card = card
    tw.t = 0
    _tweens[#_tweens + 1] = tw
    KickAnimLoop()
end

local function ResetPooledCard(card)
    StopCardTweens(card, false)
    PlaceCard(card)
    card._visState = nil
    card._holder = nil
    card._layX, card._layY, card._size = nil, nil, nil
end

local function CreateCardPool()
    local poolParentRef = nil
    return ArcadiaNexus.UI.FramePool.New({
        name = "ArcadiaPairs.Cards",
        create = function(poolParent)
            poolParentRef = poolParent
            local card = CreateFrame("Button", nil, poolParent)
            card.back = Art(card, "ARTWORK", nil, 0)
            card.back:SetAllPoints(card)
            card.shine = Art(card, "ARTWORK", nil, 1)
            card.shine:SetAllPoints(card)
            card.shine:SetBlendMode("ADD")
            card.shine:SetAlpha(CFG.hover)
            card.front = Art(card, "ARTWORK", "ap_card_front", 0)
            card.front:SetAllPoints(card)
            card.motif = Art(card, "ARTWORK", nil, 1)
            card.motif:SetPoint("CENTER")
            return card
        end,
        onRelease = function(card)
            ResetPooledCard(card)
            card:Hide()
            card:ClearAllPoints()
            card:Enable()
            card:SetScript("OnClick", nil)
            card:SetScript("OnEnter", nil)
            card:SetScript("OnLeave", nil)
            card._cardIdx = nil
            card.motif:SetTexture(nil)
            TintFace(card, CLR_OPEN)
            if poolParentRef then card:SetParent(poolParentRef) end
        end,
    })
end

-- ============================================================
-- STATE
-- ============================================================
R.frame  = nil
R.state  = "IDLE"
R._cards = {}

-- ============================================================
-- INIT
-- ============================================================
function R:Init()
    self:_CreateMainFrame()
    self:_CreatePlayfield()
    self:_CreateSigns()
    self:_CreateControls()
    self:EnterIdleState()

    local Engine = ArcadiaNexus.Engine
    Engine:On("AP_GAME_STARTED",  function(s) R:OnGameStarted(s)  end)
    Engine:On("AP_TIMER_TICK",    function(s) R:OnTimerTick(s)    end)
    Engine:On("AP_GAME_WON",      function(s) R:OnGameWon(s)      end)
    Engine:On("AP_GAME_LOST",     function(s) R:OnGameLost(s)     end)
    Engine:On("AP_GAME_STOPPED",  function()  R:EnterIdleState()  end)
    -- Flip/Match/Mismatch: UpdateBoard() direkt vom Engine aufgerufen (kein Event-Delay)
end

-- ============================================================
-- FRAME-AUFBAU
-- ============================================================
function R:_CreateMainFrame()
    if self.frame then return end
    local gamesPanel = ArcadiaNexus.UI.Hub and ArcadiaNexus.UI.Hub.GetGamesPanel
        and ArcadiaNexus.UI.Hub.GetGamesPanel()
    if not gamesPanel then return end

    local viewport = ArcadiaNexus.UI.CreateGameViewport(gamesPanel, {
        outerName = "ArcadiaNexus_AP_Container",
        designW   = 600,
        designH   = 498,
    })
    local f = viewport.outer
    f:Hide()
    self.frame = f
    self._canvas = viewport.canvas
    ArcadiaNexus._apContainer = f

    f:SetScript("OnHide", function()
        if ArcadiaNexus.MatchShell and ArcadiaNexus.MatchShell._reparenting then
            return
        end
        ArcadiaNexus.GameSession:HandleRendererHide("ARCADIAPAIRS", ArcadiaNexus.AP_Engine, function(eng)
            if eng.mode ~= "hotseat" and (eng.state == "PLAYING" or eng.state == "LOBBY" or eng.state == "FINISHED") then
                eng:HideView()
            elseif eng.state ~= "IDLE" or eng.activeGame then
                eng:StopGame()
            end
        end)
    end)
end

function R:_CreatePlayfield()
    if self._fieldFrame then return end
    local field = CreateFrame("Frame", nil, self._canvas)
    field:SetSize(CFG.field_w, CFG.field_h)
    field:SetPoint("TOPLEFT", self._canvas, "TOPLEFT", CFG.field_x, -CFG.field_y)
    Art(field, "BACKGROUND", "ap_room"):SetAllPoints(field)
    self._fieldFrame = field

    -- Samt: bleibt sichtbar, an ihm hängen Karten und Einblendungen
    local area = CreateFrame("Frame", nil, field)
    area:SetSize(CFG.board, CFG.board)
    area:SetPoint("TOPLEFT", field, "TOPLEFT", CFG.board_x, -CFG.board_y)
    area:SetFrameLevel(field:GetFrameLevel() + 2)
    self._boardArea = area
    self._boardHolder = CreateFrame("Frame", nil, area)
    self._boardHolder:SetAllPoints(area)
    self._boardHolder:Hide()

    -- Schein über einem gefundenen Paar, auf eigenem Rahmen über allen Karten
    self._glowFrame = CreateFrame("Frame", nil, area)
    self._glowFrame:SetAllPoints(area)
    self._glowFrame:SetFrameLevel(area:GetFrameLevel() + 20)
    self._wispFrame = CreateFrame("Frame", nil, area)
    self._wispFrame:SetAllPoints(area)
    self._wispFrame:SetFrameLevel(area:GetFrameLevel() + 21)
    self._glows, self._wisps = {}, {}
    for i = 1, 2 do
        local glow = Art(self._glowFrame, "OVERLAY", "ap_fx_glow")
        glow:SetBlendMode("ADD")
        glow:Hide()
        self._glows[i] = glow
        local wisp = Art(self._wispFrame, "OVERLAY", "ap_fx_wisp")
        wisp:Hide()
        self._wisps[i] = wisp
    end

    -- Siegesschein und Funken: am Rand des Samts abgeschnitten. Beschnitten werden nur Kind-Rahmen.
    local clip = CreateFrame("Frame", nil, area)
    clip:SetAllPoints(area)
    clip:SetFrameLevel(area:GetFrameLevel() + 22)
    clip:SetClipsChildren(true)
    self._winFrame = CreateFrame("Frame", nil, clip)
    self._winFrame:SetAllPoints(clip)
    self._winFrame:Hide()
    self._winGlow = Art(self._winFrame, "ARTWORK", "ap_fx_glow")
    self._winGlow:SetBlendMode("ADD")
    self._winGlow:SetSize(CFG.board * CFG.glow, CFG.board * CFG.glow)
    self._winGlow:SetPoint("CENTER")
    self._sparks = {}
    for i = 1, CFG.sparks do
        local spark = Art(self._winFrame, "OVERLAY", "ap_fx_spark")
        local color = SPARK_COLORS[(i - 1) % #SPARK_COLORS + 1]
        spark:SetBlendMode("ADD")
        spark:SetVertexColor(color[1], color[2], color[3])
        self._sparks[i] = spark
    end

    self._logoTex = ArcadiaNexus.UI.CreateGameLogo(field, LOGO, {
        w = CFG.logo, h = CFG.logo, x = CFG.board_x + CFG.board / 2 - CFG.field_w / 2,
        y = CFG.field_h / 2 - CFG.board_y - CFG.board / 2,
    })

    local ghost = CreateFrame("Frame", nil, field)
    ghost:SetSize(CFG.steward, CFG.steward)
    ghost:SetPoint("CENTER", field, "TOPLEFT", CFG.steward_x, -CFG.steward_y)
    self._stewardFrame = ghost
    self._steward = Art(ghost, "ARTWORK")
    self._steward:SetSize(CFG.steward, CFG.steward)
    self._steward:SetPoint("CENTER", ghost, "CENTER", 0, 0)
    -- Schweben: ruht von selbst, solange das Spiel verborgen ist (GameLoop.Animate)
    local t = 0
    ArcadiaNexus.GameLoop.Animate(ghost, function(dt)
        t = (t + dt) % CFG.float_time
        if self._cheerLeft > 0 then
            self._cheerLeft = self._cheerLeft - dt
            if self._cheerLeft <= 0 then self:_UpdateMood() end
        end
        self._steward:SetPoint("CENTER", ghost, "CENTER", 0, CFG.float_amp * math.sin(t / CFG.float_time * 2 * math.pi))
    end)

    local border = CreateFrame("Frame", nil, self._canvas)
    border:SetSize(CFG.frame_w, CFG.frame_h)
    border:SetPoint("CENTER", self._canvas, "CENTER", 0, 0)
    border:SetFrameLevel(field:GetFrameLevel() + 40)
    Art(border, "ARTWORK", "ap_frame"):SetAllPoints(border)
end

--- Stimmung des Haushofmeisters: Ausgang der Partie vor Freude über eine Serie vor knapper Zeit, sonst ruhig.
function R:_UpdateMood()
    local mood = self._endMood or self._cheerLeft > 0 and "cheer" or self._late and "worry" or "calm"
    if mood == self._mood then return end
    self._mood = mood
    self._steward:SetTexture(ASSET .. STEWARD_ART[mood], "CLAMP", "CLAMP", "TRILINEAR")
end

function R:_ResetMood()
    self._endMood, self._cheerLeft, self._late = nil, 0, false
    self:_UpdateMood()
end

--- Legt ein Effektbild mittig auf eine Karte, um rise nach oben versetzt.
function R:_PlaceOnCard(tex, card, rise)
    tex:ClearAllPoints()
    tex:SetPoint("CENTER", self._boardHolder, "TOPLEFT", card._layX + card._size / 2, rise - (card._layY + card._size / 2))
end

--- Goldener Schein über den Karten eines Paars: kommt schnell, verklingt weich.
function R:_PlayGlow(cards)
    for i, glow in ipairs(self._glows) do
        local card = cards[i]
        if card then
            glow:SetSize(card._size * CFG.glow, card._size * CFG.glow)
            self:_PlaceOnCard(glow, card, 0)
            glow:SetAlpha(0)
        end
        glow:SetShown(card ~= nil)
    end
    local t = 0
    ArcadiaNexus.GameLoop.Animate(self._glowFrame, function(dt)
        t = t + dt
        local u = t / CFG.glow_time
        if u >= 1 then
            self:_StopGlow()
            return false
        end
        local alpha = u < 0.2 and u / 0.2 or (1 - (u - 0.2) / 0.8) ^ 1.5
        for _, glow in ipairs(self._glows) do glow:SetAlpha(alpha) end
    end)
end

function R:_StopGlow()
    ArcadiaNexus.GameLoop.StopAnimation(self._glowFrame)
    for _, glow in ipairs(self._glows) do glow:Hide() end
end

--- Geisterhauch nach einem Fehlgriff: steigt von beiden Karten auf und verweht.
function R:_PlayWisp(cards)
    for i, wisp in ipairs(self._wisps) do
        wisp:SetSize(cards[i]._size * CFG.wisp, cards[i]._size * CFG.wisp)
        self:_PlaceOnCard(wisp, cards[i], 0)
        wisp:SetAlpha(0)
        wisp:Show()
    end
    local t = 0
    ArcadiaNexus.GameLoop.Animate(self._wispFrame, function(dt)
        t = t + dt
        local u = t / CFG.wisp_time
        if u >= 1 then
            self:_StopWisp()
            return false
        end
        for i, wisp in ipairs(self._wisps) do
            self:_PlaceOnCard(wisp, cards[i], cards[i]._size * CFG.wisp_rise * u)
            wisp:SetAlpha(u < 0.2 and u / 0.2 or 1 - (u - 0.2) / 0.8)
        end
    end)
end

function R:_StopWisp()
    ArcadiaNexus.GameLoop.StopAnimation(self._wispFrame)
    for _, wisp in ipairs(self._wisps) do wisp:Hide() end
end

--- Sieg: Der Schein liegt über der ganzen Spielfläche, dazu steigen Funken auf.
function R:_PlayWinLight()
    for _, spark in ipairs(self._sparks) do
        local size = math.random(8, 22)
        spark:SetSize(size, size)
        spark:SetAlpha(0)
        spark._x, spark._y = math.random(20, CFG.board - 20), math.random(60, CFG.board - 10)
        spark._life = 0.6 + math.random() * 0.5
        spark._from = math.random() * (CFG.win_time - spark._life)
    end
    self._winGlow:SetAlpha(0)
    self._winFrame:Show()
    local t = 0
    ArcadiaNexus.GameLoop.Animate(self._winFrame, function(dt)
        t = t + dt
        if t >= CFG.win_time then
            self:_StopWinLight()
            return false
        end
        self._winGlow:SetAlpha(math.sin(t / CFG.win_time * math.pi))
        for _, spark in ipairs(self._sparks) do
            local u = (t - spark._from) / spark._life
            if u > 0 and u < 1 then
                spark:ClearAllPoints()
                spark:SetPoint("CENTER", self._winFrame, "TOPLEFT", spark._x, u * CFG.spark_rise - spark._y)
                spark:SetAlpha(math.sin(u * math.pi))
            else
                spark:SetAlpha(0)
            end
        end
    end)
end

function R:_StopWinLight()
    ArcadiaNexus.GameLoop.StopAnimation(self._winFrame)
    self._winFrame:Hide()
end

--- Schilder an der Wand und die Kopfzeile über dem Fenster.
function R:_CreateSigns()
    local field = self._fieldFrame
    local function Sign(y)
        local label = field:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        label:SetPoint("CENTER", field, "TOPLEFT", CFG.sign_x, -y + CFG.sign_label)
        local value = field:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
        value:SetPoint("CENTER", field, "TOPLEFT", CFG.sign_x, -y + CFG.sign_value)
        return value, label
    end
    self._movesFS, self._movesLbl = Sign(CFG.moves_y)
    self._movesLbl:SetText(ArcadiaNexus.GetLocaleTable("ARCADIAPAIRS").lbl_moves)
    self._timeFS, self._timeLbl = Sign(CFG.time_y)

    local head = CreateFrame("Frame", nil, self._canvas)
    head:SetAllPoints(self._canvas)
    head:SetFrameLevel(field:GetFrameLevel() + 41)
    self._headFS = head:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    self._headFS:SetPoint("CENTER", self._canvas, "CENTER", 0, CFG.head_y)
    self._headFS:SetWidth(CFG.field_w)
end

--- Unteres Schild: Restzeit, im Duell die gefundenen Paare, sonst der Bestwert der Schwierigkeit.
function R:_UpdateSecondSign(board, difficulty)
    local L = ArcadiaNexus.GetLocaleTable("ARCADIAPAIRS")
    if board and board.myScore ~= nil then
        self._timeLbl:SetText(L.lbl_pairs)
        self._timeFS:SetText(string.format("%d / %d", board.matchedPairs or 0, board.pairs or 0))
    elseif board and board.timerActive then
        local text, level, r, g, b = ArcadiaNexus.Format.SecondsWithUrgency(board.timerLeft or 0, {
            warn = 60, crit = 30, padMinutes = false,
        })
        if level ~= "normal" then
            text = string.format("|cff%02x%02x%02x%s|r",
                math.floor(r * 255), math.floor(g * 255), math.floor(b * 255), text)
        end
        self._timeLbl:SetText(L.lbl_time)
        self._timeFS:SetText(text)
    else
        self._timeLbl:SetText(L.lbl_best)
        self._timeFS:SetText(tostring(ArcadiaNexus.ScoreManager:GetBestScore("ARCADIAPAIRS", difficulty) or 0))
    end
end

function R:_UpdateHUD(board)
    if not board then return end
    local L = ArcadiaNexus.GetLocaleTable("ARCADIAPAIRS")
    self._movesFS:SetText(tostring(board.moves or 0))
    self._late = board.timerActive and (board.timerLeft or 0) <= CFG.worry_at and true or false
    self:_UpdateMood()
    self:_UpdateSecondSign(board, board.difficulty)
    if board.myScore == nil then
        self._headFS:SetText(string.format(L.head_pairs, board.matchedPairs or 0, board.pairs or 0))
        return
    end
    local head = string.format(L.head_mp, board.myScore, board.oppScore or 0)
    if not board.gameOver then
        head = head .. "  ·  " .. (board.turn == board.localSeat and L.head_turn_me or L.head_turn_opp)
    end
    self._headFS:SetText(head)
end

function R:_ShowIdleSigns(head)
    local S = ArcadiaNexus.AP_Settings
    self._movesFS:SetText("0")
    self:_UpdateSecondSign(nil, S and S:Get("difficulty") or "easy")
    self._headFS:SetText(head)
end

function R:_StopStreakTween()
    for i = #_tweens, 1, -1 do
        local kind = _tweens[i].kind
        if kind == "streakFloat" or kind == "streak" or kind == "streakIn" or kind == "streakOut" then
            local fr = _tweens[i].card
            if fr then
                fr._busy = false
                fr:Hide()
            end
            table.remove(_tweens, i)
        end
    end
    if #_tweens == 0 then StopAnimLoop() end
end

function R:_EnsureStreakPool()
    if self._streakPool then return end
    self._streakPool = {}
end

function R:_NewStreakFloat()
    local parent = self._fieldFrame
    if not parent then return nil end
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(320, 56)
    f:EnableMouse(false)
    local glow = f:CreateFontString(nil, "ARTWORK")
    glow:SetPoint("CENTER", 0, 0)
    glow:SetTextColor(1, 0.9, 0.4)
    local fs = f:CreateFontString(nil, "OVERLAY")
    fs:SetPoint("CENTER")
    f._fs = fs
    f._glow = glow
    f._busy = false
    return f
end

function R:_AcquireStreakFloat()
    self:_EnsureStreakPool()
    for i = 1, #self._streakPool do
        local f = self._streakPool[i]
        if f and not f._busy then return f end
    end
    local f = self:_NewStreakFloat()
    if not f then return nil end
    self._streakPool[#self._streakPool + 1] = f
    return f
end

function R:_ResetStreak()
    self._streak = 0
    self._streakDir = 1
    self:_StopStreakTween()
end

function R:_BreakStreak()
    self._streak = 0
end

local function ApplyStreakFont(fs, size, outline)
    if not fs then return end
    local ok = pcall(function()
        fs:SetFont("Fonts\\FRIZQT__.TTF", size, outline and "OUTLINE" or "")
    end)
    if not ok then
        fs:SetFontObject("GameFontNormalHuge")
    end
end

function R:_SpawnBoardFloat(text, opts)
    opts = opts or {}
    local f = self:_AcquireStreakFloat()
    if not f or not f._fs then return end
    local size = opts.size or 22
    ApplyStreakFont(f._fs, size, true)
    ApplyStreakFont(f._glow, size + 10, true)
    f._fs:SetText(text)
    f._glow:SetText(text)
    local cr, cg, cb = opts.cr or 1, opts.cg or 0.84, opts.cb or 0.22
    f._fs:SetTextColor(cr, cg, cb)
    f._glow:SetTextColor(1, 0.92, 0.45)
    f._glow:SetAlpha(opts.burst or 0.28)
    f:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 60)
    self._streakDir = -(self._streakDir or 1)
    local amp = (opts.amp or 55) * (self._streakDir)
    local y0 = opts.y0 or -165
    local y1 = opts.y1 or 155
    local scale = opts.scale or 1.05
    f._busy = true
    f:Show()
    f:SetAlpha(0)
    f:SetScale(scale * 1.25)
    f:ClearAllPoints()
    f:SetPoint("CENTER", self._boardArea, "CENTER", -amp, y0)
    if not _animLoop then
        f:SetAlpha(1)
        f:SetScale(scale)
        return
    end
    _tweens[#_tweens + 1] = {
        card = f,
        kind = "streakFloat",
        t = 0,
        dur = opts.dur or STREAK_FLOAT_DUR,
        delay = 0,
        anchor = self._boardArea,
        ampX = amp,
        y0 = y0,
        y1 = y1,
        baseScale = scale,
        cr = cr, cg = cg, cb = cb,
        burst = opts.burst or 0.28,
    }
    KickAnimLoop()
end

function R:_OnStreakMatch()
    self._streak = (self._streak or 0) + 1
    local n = self._streak
    if n < 2 then return end
    if n >= CFG.cheer_from then
        self._cheerLeft = CFG.cheer_time
        self:_UpdateMood()
    end
    local L = ArcadiaNexus.GetLocaleTable("ARCADIAPAIRS")
    local size = 22 + (n - 2) * 5
    if size > 38 then size = 38 end
    local cr, cg, cb = 1, 0.84, 0.22
    if n >= 5 then
        cr, cg, cb = 1, 0.45, 0.12
    elseif n >= 4 then
        cr, cg, cb = 1, 0.62, 0.14
    elseif n >= 3 then
        cr, cg, cb = 1, 0.75, 0.16
    end
    local scale = 1.05 + (n - 2) * 0.16
    if scale > 1.7 then scale = 1.7 end
    self:_SpawnBoardFloat(string.format(L["hud_streak"] or "Serie ×%d", n), {
        size = size,
        amp = 55 + (n - 2) * 8,
        scale = scale,
        cr = cr, cg = cg, cb = cb,
        burst = (n >= 3) and 0.55 or 0.28,
    })
end

function R:PlayWinFlourish(overrideText)
    self._endMood = "cheer"
    self:_UpdateMood()
    self:_PlayWinLight()
    local L = ArcadiaNexus.GetLocaleTable("ARCADIAPAIRS")
    self:_SpawnBoardFloat(overrideText or L["hud_win_float"] or "Alle Paare!", {
        size = 34,
        amp = 42,
        y0 = -90,
        y1 = 170,
        scale = 1.45,
        cr = 1, cg = 0.84, cb = 0.15,
        burst = 0.7,
        dur = 2.2,
    })
    if not self._cards then return end
    for idx = 1, #self._cards do
        local card = self._cards[idx]
        if card and card._visState == "MATCHED" then
            StopCardTweens(card, false)
            PlaceCard(card)
            _tweens[#_tweens + 1] = {
                card = card,
                kind = "winPulse",
                t = 0,
                dur = 0.34,
                delay = (idx - 1) * 0.018,
            }
        end
    end
    KickAnimLoop()
end

function R:PlayLoseFlourish(overrideText)
    self._endMood = "worry"
    self:_UpdateMood()
    local L = ArcadiaNexus.GetLocaleTable("ARCADIAPAIRS")
    self:_SpawnBoardFloat(overrideText or L["hud_lose_float"] or "Zeit abgelaufen!", {
        size = 32,
        amp = 38,
        y0 = -70,
        y1 = 150,
        scale = 1.35,
        cr = 1, cg = 0.28, cb = 0.22,
        burst = 0.45,
        dur = 2.2,
    })
    if not self._cards then return end
    for idx = 1, #self._cards do
        local card = self._cards[idx]
        if card and card._visState ~= "MATCHED" then
            StopCardTweens(card, false)
            PlaceCard(card)
            _tweens[#_tweens + 1] = {
                card = card,
                kind = "shake",
                t = 0,
                dur = SHAKE_DUR,
                delay = (idx - 1) * 0.012,
            }
        end
    end
    local E = ArcadiaNexus.AP_Engine
    local mp = E and E.mode and E.mode ~= "hotseat"
    local board = (not mp) and E and E.GetBoardState and E:GetBoardState()
    if board and board.cards then
        self._revealRemain = true
        local delayBase = SHAKE_DUR + 0.10
        for idx = 1, #self._cards do
            local card = self._cards[idx]
            local data = board.cards[idx]
            if card and data and data.state ~= "MATCHED" and data.icon then
                local tint = PAIR_TINTS[(((data.pairID or idx) - 1) % #PAIR_TINTS) + 1]
                _tweens[#_tweens + 1] = {
                    card = card,
                    kind = "flip",
                    t = 0,
                    dur = FLIP_DUR,
                    delay = delayBase + (idx - 1) * 0.022,
                    toState = "FLIPPED",
                    cardData = data,
                    canPlay = false,
                    swapped = false,
                    pairTint = tint,
                }
            end
        end
    end
    KickAnimLoop()
end

-- ============================================================
-- CONTROLS
-- ============================================================
function R:_CreateControls()
    local L  = ArcadiaNexus.GetLocaleTable("ARCADIAPAIRS")
    local UI = ArcadiaNexus.UI

    local bar = UI.CreateGameControlsBar(self.frame, "wide")
    local cf = bar.frame
    self._controlsFrame = cf

    -- Schwierigkeits-Dropdown (Segment 1)
    local S = ArcadiaNexus.AP_Settings
    local ddOptions = {
        { key = "easy",   label = L["diff_easy"]   },
        { key = "normal", label = L["diff_normal"]  },
        { key = "hard",   label = L["diff_hard"]    },
    }

    local ddAnchor = CreateFrame("Frame", nil, cf)
    ddAnchor:SetSize(CFG.dd_w, CFG.btn_h)
    ddAnchor:SetPoint("CENTER", cf, "CENTER", bar.segX[1], bar.y.dropdownOfs)
    self._diffAnchor = ddAnchor

    self._diffDropdown = UI.CreateSimpleDropdown(
        ddAnchor,
        0, 0,
        CFG.dd_w,
        "",
        ddOptions,
        function()
            return R:_ShownRule("difficulty") or "easy"
        end,
        function(key)
            R._lastDiff = key
            if S then S:Set("difficulty", key) end
            if R.state == "IDLE" then R:_UpdateSecondSign(nil, key) end
        end
    )

    -- Timer-Checkbox (Segment 4), Label rechts
    local chkHolder, cb = UI.CreateBarCheckbox(cf, L["timer_label"] or "Timer", { w = 110, h = 36, size = CFG.chk_size })
    chkHolder:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[4], bar.y.checkbox)
    self._timerHolder = chkHolder
    cb:SetScript("OnShow", function()
        cb:SetChecked(R:_ShownRule("timerActive") and true or false)
    end)
    cb:SetScript("OnClick", function()
        local S2 = ArcadiaNexus.AP_Settings
        if S2 then S2:Set("timerActive", cb:GetChecked() and true or false) end
    end)
    self._timerCheckbox = cb

    -- Start / Beenden Button (Segment 2)
    local startBtn = UI.CreateArcadiaButton(cf, L["btn_start"], CFG.btn_w, CFG.btn_h)
    startBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[2], bar.y.button)
    startBtn:SetScript("OnClick", function()
        local E = ArcadiaNexus.AP_Engine
        if not E then return end
        if R.state == "PLAYING" and E.mode and E.mode ~= "hotseat" then
            local Shell = ArcadiaNexus.MatchShell
            if Shell and Shell.ShowEndRoundConfirm then
                Shell.ShowEndRoundConfirm(function()
                    ArcadiaNexus.UI.HideResultDialog(R._fieldFrame)
                    E:StopGame()
                end, R._fieldFrame)
                return
            end
        end
        if R.state == "PLAYING" or R.state == "LOBBY" or R.state == "FINISHED" or R.state == "WON" or R.state == "LOST" or R.state == "GAMEOVER" then
            E:StopGame()
        else
            local diff   = R._lastDiff or (ArcadiaNexus.AP_Settings and ArcadiaNexus.AP_Settings:Get("difficulty")) or "easy"
            local theme  = ArcadiaNexus.AP_Settings and ArcadiaNexus.AP_Settings:Get("theme") or "karazhan"
            local timer = R._timerCheckbox and R._timerCheckbox:GetChecked() and true or false
            E:StartGame({ difficulty = diff, theme = theme, timerActive = timer, mode = "hotseat" })
        end
    end)
    self._startBtn = startBtn

    -- Neues Spiel Button (Segment 3)
    local newGameBtn = UI.CreateArcadiaButton(cf, L["btn_new_game"], CFG.btn_w, CFG.btn_h)
    newGameBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[3], bar.y.button)
    newGameBtn:SetScript("OnClick", function()
        local E = ArcadiaNexus.AP_Engine
        if not E then return end
        local diff   = R._lastDiff or (ArcadiaNexus.AP_Settings and ArcadiaNexus.AP_Settings:Get("difficulty")) or "easy"
        local theme  = ArcadiaNexus.AP_Settings and ArcadiaNexus.AP_Settings:Get("theme") or "karazhan"
        local timer = R._timerCheckbox and R._timerCheckbox:GetChecked() and true or false
        E:StartGame({ difficulty = diff, theme = theme, timerActive = timer })
    end)
    newGameBtn:Hide()
    self._newGameBtn = newGameBtn
end

-- ============================================================
-- KARTEN
-- ============================================================
function R:_EnsureCardPool()
    if not self._cardPool then
        self._cardPool = CreateCardPool()
    end
end

function R:BuildBoard(state)
    self:ClearBoard()

    local grid   = state.grid
    local pitch  = math.floor(CFG.board / grid)
    local size   = CARD_SIZE[grid] or pitch - 4
    local edge   = (CFG.board - pitch * grid) / 2 + (pitch - size) / 2
    local holder = self._boardHolder
    holder:Show()

    local back = ArcadiaNexus.AP_SymbolResolver:GetCardBack(ArcadiaNexus.AP_Settings:GetAll())
    self:_EnsureCardPool()

    for idx = 1, state.totalCards do
        local row = math.floor((idx - 1) / grid)
        local col = (idx - 1) % grid
        local card = self._cardPool:Acquire({})
        card:SetParent(holder)
        card._holder, card._cardIdx, card._visState = holder, idx, nil
        card._layX, card._layY, card._size = edge + col * pitch, edge + row * pitch, size
        PlaceCard(card)
        for _, tex in ipairs({ card.back, card.shine }) do
            tex:SetTexture(back, "CLAMP", "CLAMP", "TRILINEAR")
        end
        card.back:Show()
        card.shine:Hide()
        card.front:Hide()
        card.motif:Hide()
        card:Disable()

        card:SetScript("OnClick", function(btn)
            ArcadiaNexus.AP_Engine:HandleFlip(btn._cardIdx)
        end)
        card:SetScript("OnEnter", function(btn)
            local board = ArcadiaNexus.AP_Engine:GetBoardState()
            local data = board and board.cards and board.cards[btn._cardIdx]
            btn.shine:SetShown(data ~= nil and data.state == "HIDDEN")
        end)
        card:SetScript("OnLeave", function(btn) btn.shine:Hide() end)
        card:Show()

        self._cards[idx] = card
    end
end

function R:ClearBoard()
    self._dealing = false
    self._dealLeft = 0
    self._revealRemain = false
    self:_ResetStreak()
    self:_ResetMood()
    self:_StopGlow()
    self:_StopWisp()
    self:_StopWinLight()
    StopAllCardTweens()
    if self._cardPool then
        self._cardPool:ReleaseAll()
    end
    self._cards = {}
    if self._boardHolder then self._boardHolder:Hide() end
end

function R:PlayDealIn(state)
    self._dealing = false
    self._dealLeft = 0
    if not state or not self._cards then return end
    local n = state.totalCards or 0
    if n < 1 then return end
    if state.cards then
        for i = 1, n do
            local data = state.cards[i]
            if data and data.state and data.state ~= "HIDDEN" then
                return
            end
        end
    end
    if not _animLoop then return end

    self._dealing = true
    self._dealLeft = n
    local span = DEAL_SPAN
    for idx = 1, n do
        local card = self._cards[idx]
        if card then
            StopCardTweens(card, false)
            card:Disable()
            card._visState = "HIDDEN"
            card:SetAlpha(0)
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", card._holder, "TOPLEFT", card._layX, -(card._layY + 12))
            local delay = (n <= 1) and 0 or ((idx - 1) / (n - 1)) * span
            _tweens[#_tweens + 1] = {
                card = card,
                kind = "deal",
                t = 0,
                dur = DEAL_DUR,
                delay = delay,
            }
        else
            self._dealLeft = self._dealLeft - 1
        end
    end
    if self._dealLeft <= 0 then
        self._dealing = false
        self._dealLeft = 0
        return
    end
    KickAnimLoop()
end

-- ============================================================
-- BOARD UPDATE (synchron, direkt vom Engine aufgerufen)
-- ============================================================
function R:UpdateBoard()
    if self._dealing then return end
    if self._revealRemain then
        local E = ArcadiaNexus.AP_Engine
        local board = E and E.GetBoardState and E:GetBoardState()
        if board then self:_UpdateHUD(board) end
        return
    end
    local E = ArcadiaNexus.AP_Engine
    local board = E and E.GetBoardState and E:GetBoardState()
    if not board then return end

    local mp = E.mode and E.mode ~= "hotseat"
    local canPlay = not board.gameOver and not board.blocked
        and (not mp or board.turn == board.localSeat)

    local matched = {}
    local flippedBack = 0
    for idx = 1, board.totalCards do
        local card     = self._cards[idx]
        local cardData = board.cards[idx]
        if card and cardData then
            local nextState = cardData.state
            local prev = card._visState
            if prev == "FLIPPED" and nextState == "MATCHED" then
                matched[#matched + 1] = card
            elseif prev == "FLIPPED" and nextState == "HIDDEN" then
                flippedBack = flippedBack + 1
            end
            if prev == nextState then
                if nextState == "HIDDEN" then
                    local busy = false
                    for i = 1, #_tweens do
                        if _tweens[i].card == card then busy = true; break end
                    end
                    if not busy then
                        ApplyCardVisual(card, nextState, cardData, canPlay)
                    end
                end
            elseif not prev then
                ApplyCardVisual(card, nextState, cardData, canPlay)
                card._visState = nextState
            elseif (prev == "HIDDEN" and nextState == "FLIPPED")
                or (prev == "FLIPPED" and nextState == "HIDDEN") then
                card._visState = nextState
                StartCardTween(card, {
                    kind = "flip",
                    dur = FLIP_DUR,
                    toState = nextState,
                    cardData = cardData,
                    canPlay = canPlay,
                    swapped = false,
                })
            elseif nextState == "MATCHED" then
                card._visState = "MATCHED"
                ApplyCardVisual(card, "MATCHED", cardData, canPlay)
                StartCardTween(card, { kind = "pop", dur = POP_DUR })
            else
                StopCardTweens(card, false)
                PlaceCard(card)
                ApplyCardVisual(card, nextState, cardData, canPlay)
                card._visState = nextState
            end
        end
    end

    if #matched >= 2 then
        self:_PlayGlow(matched)
        self:_OnStreakMatch()
    elseif flippedBack >= 2 then
        self:_BreakStreak()
    end

    self:_UpdateHUD(board)
end

-- ============================================================
-- MISMATCH-FLASH (direkt vom Engine aufgerufen)
-- ============================================================
function R:FlashMismatch(i1, i2)
    self:_BreakStreak()
    local cards = { self._cards[i1], self._cards[i2] }
    if #cards < 2 then return end
    for _, card in ipairs(cards) do StartCardTween(card, { kind = "shake", dur = SHAKE_DUR }) end
    self:_PlayWisp(cards)
end

-- ============================================================
-- IDLE STATE
-- ============================================================
function R:EnterIdleState()
    self.state = "IDLE"
    self:ClearBoard()

    if self._fieldFrame and ArcadiaNexus.UI then
        ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    end
    if self._newGameBtn  then self._newGameBtn:Hide()  end
    self._logoTex:Show()

    if self._startBtn then
        self._startBtn:SetLabel(ArcadiaNexus.GetLocaleTable("ARCADIAPAIRS")["btn_start"])
        self._startBtn:Show()
    end
    if self._diffAnchor then self._diffAnchor:Show() end
    if self._timerHolder then self._timerHolder:Show() end

    self:_ShowIdleSigns(ArcadiaNexus.GetLocaleTable("ARCADIAPAIRS").hint_start)
    self:_ResetStreak()
    self:_SyncRules()
end

--- Schwierigkeit oder Timer: in der Einzelrunde und im Ergebnis die der Runde, sonst die Auswahl der Leiste.
function R:_ShownRule(key)
    local E, S = ArcadiaNexus.AP_Engine, ArcadiaNexus.AP_Settings
    local cfg = self.state ~= "IDLE" and E and E.activeConfig
    if cfg then return cfg[key] end
    return S and S:Get(key)
end

--- Bis zum Beenden sind beide Felder grau; im Mehrspieler sind sie ganz ausgeblendet (Render).
function R:_SyncRules()
    local open = self.state == "IDLE"
    self._diffDropdown:SetEnabled(open)
    self._diffDropdown:RefreshDisplay()
    self._timerCheckbox:SetChecked(self:_ShownRule("timerActive") and true or false)
    self._timerCheckbox:SetEnabled(open)
    self._timerHolder:SetAlpha(open and 1 or 0.45)
end

function R:Render()
    local E = ArcadiaNexus.AP_Engine
    if not E or E.mode == "hotseat" then return end
    local v = E:GetView()
    if not v then return end
    if v.state == "IDLE" or v.state == "ABORTED" then
        self:EnterIdleState()
        return
    end
    local L = ArcadiaNexus.GetLocaleTable("ARCADIAPAIRS")
    if self._diffAnchor then self._diffAnchor:Hide() end
    if self._timerHolder then self._timerHolder:Hide() end
    if self._newGameBtn then self._newGameBtn:Hide() end
    if self._startBtn then
        self._startBtn:SetLabel(L["btn_exit"] or "Beenden")
        self._startBtn:Show()
    end
    if v.state == "LOBBY" then
        self.state = "LOBBY"
        self:ClearBoard()
        if self._fieldFrame and ArcadiaNexus.UI then
            ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
        end
        self._logoTex:Show()
        self:_ShowIdleSigns("")
        return
    end
    if v.state == "PLAYING" or v.state == "FINISHED" then
        local board = E:GetBoardState()
        if not board then return end
        self._logoTex:Hide()
        if self.state ~= "PLAYING" and self.state ~= "GAMEOVER" and self.state ~= "FINISHED"
            and self.state ~= "WON" and self.state ~= "LOST" then
            self.state = "PLAYING"
            self:BuildBoard(board)
            self:PlayDealIn(board)
        end
        if self._dealing then
            self:_UpdateHUD(board)
        else
            self:UpdateBoard()
        end
        if v.state == "FINISHED" then
            self.state = "FINISHED"
        end
    end
end

-- ============================================================
-- EVENT-HANDLER
-- ============================================================
function R:OnGameStarted(state)
    self.state    = "PLAYING"
    self._lastDiff = state.difficulty

    if self._fieldFrame and ArcadiaNexus.UI then
        ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    end
    self._logoTex:Hide()

    if self._startBtn then
        self._startBtn:SetLabel(ArcadiaNexus.GetLocaleTable("ARCADIAPAIRS")["btn_exit"])
    end
    local E = ArcadiaNexus.AP_Engine
    if self._newGameBtn then
        self._newGameBtn:SetShown(not (E and E.mode and E.mode ~= "hotseat"))
    end

    self:BuildBoard(state)
    self:_ResetStreak()
    self:PlayDealIn(state)
    if not self._dealing then
        self:UpdateBoard()
    end
    self:_UpdateHUD(state)
    self:_SyncRules()
end

function R:OnTimerTick(state)
    if state then
        self:_UpdateHUD(state)
        return
    end
    local game = ArcadiaNexus.AP_Engine.activeGame
    if game then self:_UpdateHUD(game.board) end
end

function R:_StartNewGameFromResult()
    local E = ArcadiaNexus.AP_Engine
    if not E then return end
    local diff  = R._lastDiff or (ArcadiaNexus.AP_Settings and ArcadiaNexus.AP_Settings:Get("difficulty")) or "easy"
    local theme = ArcadiaNexus.AP_Settings and ArcadiaNexus.AP_Settings:Get("theme") or "karazhan"
    local timer = R._timerCheckbox and R._timerCheckbox:GetChecked() and true or false
    E:StartGame({ difficulty = diff, theme = theme, timerActive = timer })
end

function R:OnGameWon(state)
    self.state = "WON"
    self:UpdateBoard()
    if self._newGameBtn then self._newGameBtn:Hide() end
    if self._startBtn then
        self._startBtn:SetLabel(ArcadiaNexus.GetLocaleTable("ARCADIAPAIRS")["btn_exit"])
    end

    if not self._fieldFrame then return end
    local UI     = ArcadiaNexus.UI
    local L      = ArcadiaNexus.GetLocaleTable("ARCADIAPAIRS")
    local parent = self._fieldFrame

    local timeStr = ""
    if state.timerActive and state.timerLeft then
        timeStr = string.format(
            L["result_win_time"] or "\nZeit: %s",
            ArcadiaNexus.Format.SecondsMMSS(state.timerLeft, false))
    end

    UI.ShowArcadeResult(parent, {
        title      = L["result_win_title"] or "|cffffd700Alle Paare gefunden!|r",
        titleColor = {1, 0.84, 0},
        subtitle   = string.format(
            L["result_win_sub"] or "Züge: %d  Paare: %d",
            state.moves, state.pairs) .. timeStr,
        gameId     = "ARCADIAPAIRS",
        result     = "WIN",
        L          = L,
        onRetry    = function() R:_StartNewGameFromResult() end,
        onExit     = function()
            local E = ArcadiaNexus.AP_Engine
            if E then E:StopGame() end
        end,
    })
end

function R:OnGameLost(state)
    self.state = "LOST"
    self:UpdateBoard()
    if self._newGameBtn then self._newGameBtn:Hide() end
    if self._startBtn then
        self._startBtn:SetLabel(ArcadiaNexus.GetLocaleTable("ARCADIAPAIRS")["btn_exit"])
    end

    if not self._fieldFrame then return end
    local UI     = ArcadiaNexus.UI
    local L      = ArcadiaNexus.GetLocaleTable("ARCADIAPAIRS")
    local parent = self._fieldFrame

    UI.ShowArcadeResult(parent, {
        title      = L["result_lose_title"] or "|cffff4444Zeit abgelaufen!|r",
        titleColor = {1, 0.3, 0.3},
        subtitle   = string.format(
            L["result_lose_sub"] or "Paare: %d/%d  Züge: %d",
            state.matchedPairs, state.pairs, state.moves),
        gameId     = "ARCADIAPAIRS",
        result     = "LOSS",
        L          = L,
        onRetry    = function() R:_StartNewGameFromResult() end,
        onExit     = function()
            local E = ArcadiaNexus.AP_Engine
            if E then E:StopGame() end
        end,
    })
end

function R:ShowMatchResult(result, state)
    self.state = "GAMEOVER"
    state = state or {}
    local E = ArcadiaNexus.AP_Engine
    local mp = E and E.mode and E.mode ~= "hotseat"
    self:UpdateBoard()
    if self._newGameBtn then self._newGameBtn:Hide() end
    if self._startBtn then
        self._startBtn:SetLabel(ArcadiaNexus.GetLocaleTable("ARCADIAPAIRS")["btn_exit"])
    end
    if not self._fieldFrame then return end
    local UI = ArcadiaNexus.UI
    local L = ArcadiaNexus.GetLocaleTable("ARCADIAPAIRS")
    local title, titleColor, subtitle
    if result == "WIN" then
        title = L["result_mp_win"] or L["result_win_title"] or "|cffffd700Sieg!|r"
        titleColor = {1, 0.84, 0}
        subtitle = string.format(L["result_mp_sub"] or "Paare: %d–%d  Züge: %d",
            state.myScore or 0, state.oppScore or 0, state.moves or 0)
    elseif result == "LOSS" then
        title = L["result_mp_loss"] or "|cffff4444Niederlage!|r"
        titleColor = {1, 0.3, 0.3}
        subtitle = string.format(L["result_mp_sub"] or "Paare: %d–%d  Züge: %d",
            state.myScore or 0, state.oppScore or 0, state.moves or 0)
    else
        title = L["result_mp_draw"] or "Unentschieden!"
        titleColor = {0.8, 0.8, 0.8}
        subtitle = string.format(L["result_mp_sub"] or "Paare: %d–%d  Züge: %d",
            state.myScore or 0, state.oppScore or 0, state.moves or 0)
        result = "DRAW"
    end
    UI.ShowArcadeResult(self._fieldFrame, {
        title = title,
        titleColor = titleColor,
        subtitle = subtitle,
        gameId = "ARCADIAPAIRS",
        difficulty = "easy",
        result = result,
        L = L,
        onRetry = function()
            if mp then
                local Shell = ArcadiaNexus.MatchShell
                if Shell and Shell.Rematch then Shell.Rematch("ARCADIAPAIRS") end
                return
            end
            R:_StartNewGameFromResult()
        end,
        onExit = function()
            if E then E:StopGame() end
        end,
        buttons = mp and {
            {
                label = (ArcadiaNexus.GetLocaleTable("UI") or {}).btn_new_game or L["btn_new_game"],
                onClick = function()
                    local Shell = ArcadiaNexus.MatchShell
                    if Shell and Shell.Rematch then Shell.Rematch("ARCADIAPAIRS") end
                end,
            },
            {
                label = (ArcadiaNexus.GetLocaleTable("UI") or {}).btn_exit or L["btn_exit"],
                onClick = function()
                    if E then E:StopGame() end
                end,
            },
        } or nil,
    })
end

-- ============================================================
-- REGISTRIERUNG (Datei-Ebene)
-- ============================================================
-- [GAMEHUB_REGISTERED]
-- Abschluss-Verhalten für Core/GameRegistry.lua (Phase 2.7).
local LIFECYCLE = {
    leave = "StopGame",
}
ArcadiaNexus.RegisterGame({ save = { slots = 0 }, lifecycle = LIFECYCLE,
    id        = "ARCADIAPAIRS",
    label     = "Arcadia Pairs",
    category  = "KARTEN",
    renderer  = "AP_Renderer",
    engine    = "AP_Engine",
    container = "_apContainer",
    matchSeats = 2,
    matchProto = ArcadiaNexus.AP_Logic.GAME_PROTO,
    logo      = LOGO,
    xp        = 10,
})
