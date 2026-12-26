--[[
    ArcadiaNexus
    Games/ReactionStrike/Renderer.lua
    Version: 3.0.0 (Duellplatz in Dalaran, docs/GDD/ReactionStrike/01_GDD.md)

    Aufbau von hinten nach vorn: Platz (rs_arena) mit drei Schildern, Duellfeld (schneidet ab) mit Wartezeichen, Motiv und Effekten,
    Wichtel auf dem Sockel, Rahmen (rs_frame), Kopfzeile. Alle Meldungen stehen in der Kopfzeile.

    Reaktionszeit (GDD §3): Stern und Schädel sind fertig geladene Bilder auf einem Rahmen. ShowSignal und ShowFakeout zeigen sie
    sofort mit voller Deckung und Größe; kein Bildwechsel, kein Einblenden. Bewegte Effekte beginnen erst danach.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.RS_Renderer = {}
local R = ArcadiaNexus.RS_Renderer
local Logic = ArcadiaNexus.RS_Logic -- Logic.lua lädt laut TOC vor dem Renderer
local Animate, StopAnimation = ArcadiaNexus.GameLoop.Animate, ArcadiaNexus.GameLoop.StopAnimation

local CFG = {
    -- Öffnung des Fensters auf der Leinwand, alle Lagen darunter gelten in der Öffnung
    field_x    = 20,
    field_y    = 36,
    field_w    = 560,
    field_h    = 436,
    duel_x     = 10,             -- Duellfeld: linke obere Ecke und Kantenlänge
    duel_y     = 8,
    duel       = 420,
    sign_x     = 496,            -- Schilder: Mitte
    best_y     = 34,
    last_y     = 84,
    score_y    = 134,
    sign_label = 8,              -- Beschriftung über, Wert unter der Mitte des Schilds
    sign_value = -7,
    imp_x      = 496,            -- Wichtel: Mitte, Größe, Atmen in der Startansicht
    imp_y      = 262,
    imp        = 130,
    breath     = 0.025,          -- so viel höher wird er beim Einatmen, die Füße bleiben stehen
    breath_time = 2.8,
    orb        = 96,             -- Stern und Schädel
    glow       = 192,
    glow_alpha = 0.6,
    wait       = 128,            -- Wartezeichen
    hit        = 200,            -- Lichtstoß nach einem Treffer
    hit_time   = 0.5,
    miss       = 160,            -- gesprungener Runenkreis nach einem Fehlstart
    shake_amp  = 6,
    shake_time = 0.35,
    poof_time  = 0.3,            -- überstandener Schädel verpufft
    result_in  = 0.5,            -- so viel später kommt der Ergebnisdialog, damit der Treffer zu sehen ist
    sparks     = 14,             -- goldene Funken um das Schild Bestzeit
    spark_time = 1.1,
    head_y     = 235,            -- Mitte der Kopfzeile, ab Mitte der Leinwand
    logo       = 300,
    frame_w    = 620,            -- Rahmen um das ganze Fenster
    frame_h    = 514,
    dd_w       = 120,
    btn_w      = 144,
    btn_h      = 32,
}

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\ReactionStrike\\assets\\"
local LOGO = ASSET .. "rs_logo"

local IMP_ART = { wait = "rs_imp_wait", cheer = "rs_imp_cheer", laugh = "rs_imp_laugh" }
local PRELOAD = { "rs_star", "rs_skull", "rs_fx_glow", "rs_wait", "rs_fx_hit", "rs_fx_miss", "rs_fx_spark",
    "rs_imp_wait", "rs_imp_cheer", "rs_imp_laugh" }

local GLOW_COLOR = { SIGNAL = { 0.35, 0.65, 1.00 }, FAKEOUT = { 1.00, 0.35, 0.15 } }
local CLR_HEAD   = { 1.00, 0.91, 0.69 }
local CLR_SIGNAL = { 0.60, 0.85, 1.00 }
local CLR_BAD    = { 1.00, 0.35, 0.28 }
local CLR_GOOD   = { 0.40, 1.00, 0.55 }

R.frame = nil
R.state = "IDLE"

local function Text() return ArcadiaNexus.GetLocaleTable("REACTIONSTRIKE") end

local function Strike()
    local E = ArcadiaNexus.RS_Engine
    if E then E:HandleInput("STRIKE") end
end

local function Art(parent, layer, name, sub)
    local tex = parent:CreateTexture(nil, layer, nil, sub)
    if name then tex:SetTexture(ASSET .. name, "CLAMP", "CLAMP", "TRILINEAR") end
    return tex
end

-- ============================================================
-- INIT
-- ============================================================
function R:Init()
    -- Maße des Duellfelds für die Bahn des Motivs; die Wertung hängt nicht davon ab
    Logic.FIELD_W, Logic.FIELD_H, Logic.ORB_SIZE = CFG.duel, CFG.duel, CFG.orb

    self._dialogGuard = ArcadiaNexus.TimerGuard.New()
    self:_CreateMainFrame()
    self:_CreatePlayfield()
    self:_CreateDuel()
    self:_CreateImp()
    self:_CreateSigns()
    self:_CreateControls()
    self:_SetupKeyboard()
    self:EnterIdleState()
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
        outerName = "ArcadiaNexus_RS_Container",
        designW   = 600,
        designH   = 498,
    })
    local f = viewport.outer
    f:Hide()
    self.frame = f
    self._canvas = viewport.canvas
    ArcadiaNexus._rsContainer = f

    f:SetScript("OnHide", function()
        ArcadiaNexus.GameSession:HandleRendererHide("REACTIONSTRIKE", ArcadiaNexus.RS_Engine, function(E)
            E:StopGame()
        end)
    end)
end

--- Platz und Rahmen. Ein Klick zählt überall in der Öffnung; die Rahmen darüber nehmen keine Maus an.
function R:_CreatePlayfield()
    if self._fieldFrame then return end
    local field = CreateFrame("Frame", nil, self._canvas)
    field:SetSize(CFG.field_w, CFG.field_h)
    field:SetPoint("TOPLEFT", self._canvas, "TOPLEFT", CFG.field_x, -CFG.field_y)
    field:EnableMouse(true)
    field:SetScript("OnMouseDown", function(_, btn)
        if btn == "LeftButton" then Strike() end
    end)
    self._fieldFrame = field

    -- Vorab laden: Alle Bilder liegen einmal verdeckt hinter dem deckenden Platz, so wartet das erste Signal auf keine Datei.
    for _, name in ipairs(PRELOAD) do
        local tex = Art(field, "BACKGROUND", name, -8)
        tex:SetSize(CFG.orb, CFG.orb)
        tex:SetPoint("CENTER", field, "CENTER", 0, 0)
    end
    Art(field, "BACKGROUND", "rs_arena", 0):SetAllPoints(field)

    self._logoTex = ArcadiaNexus.UI.CreateGameLogo(field, LOGO, {
        w = CFG.logo, h = CFG.logo, x = CFG.duel_x + CFG.duel / 2 - CFG.field_w / 2,
        y = CFG.field_h / 2 - CFG.duel_y - CFG.duel / 2,
    })

    local border = CreateFrame("Frame", nil, self._canvas)
    border:SetSize(CFG.frame_w, CFG.frame_h)
    border:SetPoint("CENTER", self._canvas, "CENTER", 0, 0)
    border:SetFrameLevel(field:GetFrameLevel() + 40)
    Art(border, "ARTWORK", "rs_frame"):SetAllPoints(border)
    self._border = border
end

--- Duellfeld: schneidet Schein und Effekte am Rand ab. Beschnitten werden nur Kind-Rahmen.
function R:_CreateDuel()
    if self._duel then return end
    local duel = CreateFrame("Frame", nil, self._fieldFrame)
    duel:SetSize(CFG.duel, CFG.duel)
    duel:SetPoint("TOPLEFT", self._fieldFrame, "TOPLEFT", CFG.duel_x, -CFG.duel_y)
    duel:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 2)
    duel:SetClipsChildren(true)
    self._duel = duel

    local function Layer(level, size, name)
        local f = CreateFrame("Frame", nil, duel)
        f:SetSize(size, size)
        f:SetPoint("CENTER", duel, "CENTER", 0, 0)
        f:SetFrameLevel(duel:GetFrameLevel() + level)
        f:Hide()
        if name then
            local tex = Art(f, "ARTWORK", name)
            tex:SetAllPoints(f)
            tex:SetBlendMode("ADD")
        end
        return f
    end
    self._pulseFrame = Layer(1, CFG.wait, "rs_wait")
    self._missFrame  = Layer(1, CFG.miss, "rs_fx_miss")
    self._hitFrame   = Layer(3, CFG.hit, "rs_fx_hit")

    -- Motiv: Schein hinten, davor Stern und Schädel, von denen immer genau einer gezeigt wird
    local orb = Layer(2, CFG.orb)
    self._orbGlow = Art(orb, "BACKGROUND", "rs_fx_glow")
    self._orbGlow:SetSize(CFG.glow, CFG.glow)
    self._orbGlow:SetPoint("CENTER", orb, "CENTER", 0, 0)
    self._orbGlow:SetBlendMode("ADD")
    orb.art = { SIGNAL = Art(orb, "ARTWORK", "rs_star"), FAKEOUT = Art(orb, "ARTWORK", "rs_skull") }
    for _, tex in pairs(orb.art) do tex:SetAllPoints(orb) end
    self._orbFrame = orb
end

function R:_CreateImp()
    if self._impFrame then return end
    local f = CreateFrame("Frame", nil, self._fieldFrame)
    f:SetSize(CFG.imp, CFG.imp)
    f:SetPoint("CENTER", self._fieldFrame, "TOPLEFT", CFG.imp_x, -CFG.imp_y)
    f:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 3)
    self._impFrame = f
    self._imp = Art(f, "ARTWORK")
    self._imp:SetSize(CFG.imp, CFG.imp)
    self._imp:SetPoint("BOTTOM", f, "BOTTOM", 0, 0)
end

--- Schilder an der Brüstung, Funken davor und die Kopfzeile auf dem Rahmen.
function R:_CreateSigns()
    if self._headFS then return end
    local field, L = self._fieldFrame, Text()
    local function Sign(y, label)
        local title = field:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        title:SetPoint("CENTER", field, "TOPLEFT", CFG.sign_x, -y + CFG.sign_label)
        title:SetText(label)
        local value = field:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        value:SetPoint("CENTER", field, "TOPLEFT", CFG.sign_x, -y + CFG.sign_value)
        return value
    end
    self._bestFS  = Sign(CFG.best_y, L.lbl_besttime)
    self._lastFS  = Sign(CFG.last_y, L.lbl_lasttime)
    self._scoreFS = Sign(CFG.score_y, L.lbl_score)

    self._sparkFrame = CreateFrame("Frame", nil, field)
    self._sparkFrame:SetAllPoints(field)
    self._sparkFrame:SetFrameLevel(field:GetFrameLevel() + 5)
    self._sparkFrame:Hide()
    self._sparks = {}
    for i = 1, CFG.sparks do
        local spark = Art(self._sparkFrame, "OVERLAY", "rs_fx_spark")
        spark:SetBlendMode("ADD")
        spark:SetVertexColor(1.00, 0.82, 0.35)
        self._sparks[i] = spark
    end

    local head = CreateFrame("Frame", nil, self._canvas)
    head:SetAllPoints(self._canvas)
    head:SetFrameLevel(field:GetFrameLevel() + 41)
    self._headFS = head:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    self._headFS:SetPoint("CENTER", self._canvas, "CENTER", 0, CFG.head_y)
    self._headFS:SetWidth(CFG.field_w)
end

-- ============================================================
-- CONTROLS
-- ============================================================
function R:_CreateControls()
    if self._controlsFrame then return end
    local L  = Text()
    local UI = ArcadiaNexus.UI
    local S  = ArcadiaNexus.RS_Settings

    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    local cf = bar.frame
    self._controlsFrame = cf

    local ddAnchor = CreateFrame("Frame", nil, cf)
    ddAnchor:SetSize(CFG.dd_w, CFG.btn_h)
    ddAnchor:SetPoint("CENTER", cf, "CENTER", bar.segX[1], bar.y.dropdownOfs)

    self._difficultyDD = UI.CreateSimpleDropdown(
        ddAnchor,
        0, 0,
        CFG.dd_w,
        "",
        {
            { key = "easy",   label = L["diff_easy"]   },
            { key = "normal", label = L["diff_normal"] },
            { key = "hard",   label = L["diff_hard"]   },
        },
        function() return S:Get("difficulty") end,
        function(key) S:Set("difficulty", key) end
    )

    local startBtn = UI.CreateArcadiaButton(cf, L["btn_start"], CFG.btn_w, CFG.btn_h)
    startBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[2], bar.y.button)
    startBtn:SetScript("OnClick", function()
        local E = ArcadiaNexus.RS_Engine
        if not E then return end
        if R.state == "PLAYING" then
            E:StopGame()
        else
            E:StartGame(S:Get("difficulty"))
        end
    end)
    self._startBtn = startBtn
end

-- ============================================================
-- KEYBOARD
-- ============================================================
function R:_SetupKeyboard()
    if self._keyFrame then return end
    local kf = CreateFrame("Frame", nil, self._canvas)
    kf:SetAllPoints(self._canvas)
    kf:EnableKeyboard(false)
    ArcadiaNexus.UI.SetKeyPropagation(kf, true)
    kf:SetScript("OnKeyDown", function(self, key)
        if ArcadiaNexus.UI.DialogTakesKey(self, key) then return end
        local E=ArcadiaNexus.RS_Engine
        local active=E and E._gameState and E.state~="RESULT" and E.state~="RESULT_PENDING"
        ArcadiaNexus.UI.SetKeyPropagation(self, key~="SPACE" or not active)
        if key == "SPACE" then
            if R._spaceHeld then return end
            R._spaceHeld=true
            if E and active then E:HandleInput("STRIKE") end
        end
    end)
    kf:SetScript("OnKeyUp",function(_,key) if key=="SPACE" then R._spaceHeld=nil end end)
    self._keyFrame = kf
end

function R:_EnableKeyboard(enable)
    if self._keyFrame then self._keyFrame:EnableKeyboard(enable) end
end

-- ============================================================
-- KOPFZEILE, SCHILDER, WICHTEL
-- ============================================================
function R:_Head(text, color)
    color = color or CLR_HEAD
    self._headFS:SetText(text)
    self._headFS:SetTextColor(color[1], color[2], color[3])
end

local function Milliseconds(ms)
    return ms and ms .. " " .. Text().lbl_ms or "--"
end

function R:_UpdateSigns(score)
    local S = ArcadiaNexus.RS_Settings
    local diff = S:Get("difficulty")
    self._bestFS:SetText(Milliseconds(S:GetBestMs(diff)))
    self._lastFS:SetText(Milliseconds(S:GetLastMs(diff)))
    if score then self._scoreFS:SetText(tostring(score)) end
end

--- Schwierigkeit geändert, zurückgesetzt oder gesperrt: Auswahl und Schilder nachziehen.
function R:RefreshConfiguration()
    if not self._difficultyDD then return end
    self._difficultyDD:SetEnabled(not ArcadiaNexus.RS_Engine._gameState)
    self._difficultyDD:RefreshDisplay()
    self:_UpdateSigns()
end

--- Stimmung des Wichtels. Beim Erscheinen von Stern oder Schädel wird sie bewusst nicht geändert (GDD §3).
function R:_SetMood(mood)
    if mood == self._mood then return end
    self._mood = mood
    self._imp:SetTexture(ASSET .. IMP_ART[mood], "CLAMP", "CLAMP", "TRILINEAR")
end

--- Atmen in der Startansicht: Das Bild hängt an der Unterkante, darum stehen die Füße fest auf dem Sockel.
function R:_SetBreath(on)
    StopAnimation(self._impFrame)
    self._imp:SetHeight(CFG.imp)
    if not on then return end
    local t = 0
    Animate(self._impFrame, function(dt)
        t = (t + dt) % CFG.breath_time
        self._imp:SetHeight(CFG.imp * (1 + CFG.breath * (1 - math.cos(t / CFG.breath_time * 2 * math.pi)) / 2))
    end)
end

-- ============================================================
-- EFFEKTE
-- ============================================================
--- Wartezeichen: pulsiert gleichmäßig und verrät nichts über die Restzeit.
function R:_StartPulse()
    local pulse, t = self._pulseFrame, 0
    pulse:SetAlpha(0.45)
    pulse:Show()
    Animate(pulse, function(dt)
        t = t + dt
        pulse:SetAlpha(0.45 + 0.25 * math.abs(math.sin(t * 1.5 * math.pi)))
    end)
end

function R:_StopPulse()
    StopAnimation(self._pulseFrame)
    self._pulseFrame:Hide()
end

function R:_PlaceOrb(gs)
    self._orbFrame:ClearAllPoints()
    self._orbFrame:SetPoint("CENTER", self._duel, "TOPLEFT", gs.orb.x + CFG.orb / 2, -(gs.orb.y + CFG.orb / 2))
end

function R:UpdateOrbPosition(gs)
    self:_PlaceOrb(gs)
end

--- Schein pulsieren lassen: ruhig im Duell, flackernd, wenn die Täuschung getroffen wurde.
function R:_AnimateGlow(speed, depth)
    local glow, t = self._orbGlow, 0
    Animate(self._orbFrame, function(dt)
        t = t + dt
        glow:SetAlpha(CFG.glow_alpha * (1 - depth * math.abs(math.sin(t * speed * math.pi))))
    end)
end

--- Stern oder Schädel: im selben Bild voll da. Die Bewegung des Scheins beginnt erst danach.
function R:_ShowOrb(gs, orbType)
    local orb, color = self._orbFrame, GLOW_COLOR[orbType]
    StopAnimation(orb)
    orb.art.SIGNAL:SetShown(orbType == "SIGNAL")
    orb.art.FAKEOUT:SetShown(orbType == "FAKEOUT")
    self._orbGlow:SetVertexColor(color[1], color[2], color[3])
    self._orbGlow:SetAlpha(CFG.glow_alpha)
    orb:SetSize(CFG.orb, CFG.orb)
    orb:SetAlpha(1)
    self:_PlaceOrb(gs)
    orb:Show()
    self:_AnimateGlow(0.8, 0.35)
end

function R:_HideOrb()
    StopAnimation(self._orbFrame)
    self._orbFrame:Hide()
end

--- Überstandener Schädel: wird kleiner und blasser.
function R:_PoofOrb()
    local orb, t = self._orbFrame, 0
    Animate(orb, function(dt)
        t = t + dt
        local left = 1 - t / CFG.poof_time
        if left <= 0 then
            orb:Hide()
            return false
        end
        orb:SetSize(CFG.orb * (0.4 + 0.6 * left), CFG.orb * (0.4 + 0.6 * left))
        orb:SetAlpha(left)
    end)
end

--- Lichtstoß an der Stelle des Sterns.
function R:_PlayHit(gs)
    local hit, t = self._hitFrame, 0
    hit:ClearAllPoints()
    hit:SetPoint("CENTER", self._duel, "TOPLEFT", gs.orb.x + CFG.orb / 2, -(gs.orb.y + CFG.orb / 2))
    hit:SetSize(CFG.hit * 0.7, CFG.hit * 0.7)
    hit:SetAlpha(1)
    hit:Show()
    Animate(hit, function(dt)
        t = t + dt
        local u = t / CFG.hit_time
        if u >= 1 then
            hit:Hide()
            return false
        end
        local size = CFG.hit * (1 - 0.3 * (1 - u) ^ 3)
        hit:SetSize(size, size)
        hit:SetAlpha(u < 0.4 and 1 or (1 - u) / 0.6)
    end)
end

--- Gesprungener Runenkreis: wackelt kurz und bleibt bis zum Ende der Strafe.
function R:_PlayMiss()
    local miss, t = self._missFrame, 0
    miss:SetPoint("CENTER", self._duel, "CENTER", 0, 0)
    miss:Show()
    Animate(miss, function(dt)
        t = math.min(t + dt, CFG.shake_time)
        local u = t / CFG.shake_time
        miss:SetPoint("CENTER", self._duel, "CENTER", CFG.shake_amp * (1 - u) * math.sin(u * 6 * math.pi), 0)
        return u < 1
    end)
end

--- Neue Bestzeit: goldene Funken rings um das Schild.
function R:_PlaySparks()
    for i, spark in ipairs(self._sparks) do
        local angle, size = (i + math.random()) / CFG.sparks * 2 * math.pi, math.random(12, 20)
        spark:SetSize(size, size)
        spark:SetAlpha(0)
        spark._dx, spark._dy = math.cos(angle), math.sin(angle)
        spark._life = 0.5 + math.random() * 0.3
        spark._from = math.random() * (CFG.spark_time - spark._life)
    end
    self._sparkFrame:Show()
    local t = 0
    Animate(self._sparkFrame, function(dt)
        t = t + dt
        if t >= CFG.spark_time then
            self._sparkFrame:Hide()
            return false
        end
        for _, spark in ipairs(self._sparks) do
            local u = (t - spark._from) / spark._life
            if u > 0 and u < 1 then
                spark:SetPoint("CENTER", self._fieldFrame, "TOPLEFT",
                    CFG.sign_x + spark._dx * (46 + 14 * u), spark._dy * (16 + 12 * u) - CFG.best_y)
                spark:SetAlpha(math.sin(u * math.pi))
            else
                spark:SetAlpha(0)
            end
        end
    end)
end

--- Alles weg, auch ein noch ausstehender oder offener Ergebnisdialog.
function R:_ClearStage()
    self._dialogGuard:Cancel()
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    self:_HideOrb()
    self:_StopPulse()
    for _, f in ipairs({ self._hitFrame, self._missFrame, self._sparkFrame }) do
        StopAnimation(f)
        f:Hide()
    end
end

-- ============================================================
-- STATE-ANZEIGEN (aufgerufen vom Engine)
-- ============================================================
function R:OnGameStarted(gs)
    self.state = "PLAYING"
    self._logoTex:Hide()
    self._startBtn:SetLabel(Text()["btn_exit"])
    self:_EnableKeyboard(true)
    self:RefreshConfiguration()
    self:_UpdateSigns(gs.score or 0)
end

function R:ShowWaiting(_)
    self:_ClearStage()
    self:_EnableKeyboard(true)
    self:_SetBreath(false)
    self:_SetMood("wait")
    self:_UpdateSigns(0)
    self:_Head(Text().state_waiting)
    self:_StartPulse()
end

function R:ShowSignal(gs)
    self:_StopPulse()
    self:_ShowOrb(gs, "SIGNAL")
    self:_Head(Text().state_signal, CLR_SIGNAL)
end

function R:ShowFakeout(gs)
    self:_StopPulse()
    self:_ShowOrb(gs, "FAKEOUT")
    self:_Head(Text().state_fakeout_hint, CLR_BAD)
end

function R:ShowFakeoutSurvived(_)
    self:_PoofOrb()
    self:_SetMood("cheer")
    self:_Head(Text().fakeout_survived, CLR_GOOD)
end

function R:ShowResult(gs)
    local L  = Text()
    local UI = ArcadiaNexus.UI
    local E  = ArcadiaNexus.RS_Engine

    self:_ClearStage()
    self:_SetMood("cheer")
    self:_PlayHit(gs)
    self:_UpdateSigns(gs.score or 0)

    local ms = gs.reactionMs or 0
    local key,color="result_slow",{0.75,0.80,0.90}
    if ms<200 then key,color="result_great",{0.20,1.00,0.20}
    elseif ms<350 then key,color="result_good",{1.00,0.84,0.00}
    elseif ms<500 then key,color="result_ok",{1.00,0.65,0.10} end
    self:_Head(L[key], color)

    local data=gs.resultData or {}
    if data.newMetricRecords and data.newMetricRecords.bestTimes then self:_PlaySparks() end

    local sid,runId=E._sessionId,gs.runId
    local function owned() return E._sessionId==sid and E._gameState==gs and gs.runId==runId end
    -- Gebucht ist schon; nur der Dialog wartet, bis der Treffer zu sehen war.
    self._dialogGuard:After(CFG.result_in, function()
        if not owned() then return end
        UI.ShowArcadeResult(self._fieldFrame, {
            title      = L[key],
            titleColor = color,
            subtitle   = Milliseconds(ms),
            score      = gs.score,
            result     = "WIN",
            xp         = data.awardedXP or 0,
            gold       = data.awardedGold or 0,
            hideHighscore = true,
            lines      = { L.lbl_besttime .. ": " .. Milliseconds(ArcadiaNexus.RS_Settings:GetBestMs(gs.difficulty) or ms) },
            gameId     = "REACTIONSTRIKE",
            difficulty = gs.difficulty,
            L          = L,
            isCurrent  = owned,
            onRetry    = function() if owned() then E:Retry() end end,
            onExit     = function() if owned() then E:StopGame() end end,
        })
    end)
end

function R:ShowResultPending(gs)
    self:_ClearStage()
    self:_SetMood("wait")
    local E,UI=ArcadiaNexus.RS_Engine,ArcadiaNexus.UI
    local sid=E._sessionId
    local L=Text()
    self:_Head(L.result_pending, CLR_BAD)
    UI.ShowResultDialog({parent=self._fieldFrame,title=L.result_pending,hideHighscore=true,buttons={
        {label=L.btn_retry,onClick=function() if E._sessionId==sid and E._gameState==gs then E:RetryResult() end end},
        {label=L.btn_exit,onClick=function() if E._sessionId==sid and E._gameState==gs then E:StopGame() end end},
    }})
end

--- Strafe: Nach einem Fehlstart der gesprungene Kreis, nach einer Täuschung bleibt der Schädel stehen und flackert.
function R:ShowPenalty(gs, duration)
    self:_ClearStage()
    self:_SetMood("laugh")
    if gs.penaltyType == "FAKEOUT" then
        self:_ShowOrb(gs, "FAKEOUT")
        self:_AnimateGlow(5, 0.7)
        self._penaltyText = Text().penalty_fakeout
    else
        self:_PlayMiss()
        self._penaltyText = Text().penalty_early
    end
    self:UpdatePenaltyCountdown(duration)
end

function R:UpdatePenaltyCountdown(remaining)
    local L = Text()
    local secs = string.format("%.1f", math.max(0, remaining)):gsub("%.", L.decimal_sep)
    self:_Head(self._penaltyText .. " " .. L.penalty_wait .. " " .. secs .. " s", CLR_BAD)
end

-- ============================================================
-- IDLE STATE
-- ============================================================
function R:EnterIdleState()
    self.state = "IDLE"
    self:_ClearStage()
    self:_EnableKeyboard(false)
    self._spaceHeld=nil
    self:RefreshConfiguration()
    self:_UpdateSigns(0)
    self:_SetMood("wait")
    self:_SetBreath(true)
    self._logoTex:Show()
    self:_Head(Text().state_idle)
    self._startBtn:SetLabel(Text()["btn_start"])
end

-- ============================================================
-- REGISTRIERUNG (Datei-Ebene)
-- ============================================================
-- [GAMEHUB_REGISTERED]
ArcadiaNexus.RegisterGame({ save = { slots = 0 },
    id        = "REACTIONSTRIKE",
    label     = "Reaction Strike",
    category  = "GESCHICK",
    renderer  = "RS_Renderer",
    engine    = "RS_Engine",
    container = "_rsContainer",
    logo      = "Interface\\AddOns\\ArcadiaNexus\\Games\\ReactionStrike\\assets\\rs_logo",
    xp        = 8,
    -- Gamepad (Roadmap 1.5, Schritt 6): derselbe Weg wie die Leertaste (E:HandleInput("STRIKE")).
    input = {
        actions = {
            { id = "STRIKE", key = "SPACE", pad = "PAD1", labelKey = "pad_action_strike" },
        },
        send = function(_, down)
            local E = ArcadiaNexus.RS_Engine
            if down and E._gameState and E.state ~= "RESULT" and E.state ~= "RESULT_PENDING" then E:HandleInput("STRIKE") end
        end,
    },
})
