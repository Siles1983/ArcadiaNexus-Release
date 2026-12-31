-- ============================================================
--  AlchemistsSort – Renderer.lua
--  UI: Grid, Flaschen, Layer, Animation Phase-1, Overlays, HUD.
--  KEINE Spiellogik hier.
--
--  Controls: CreateGameControlsBar "wide5"
--    Seg.1 Reset | Seg.2 Undo | Seg.3 Start/Beenden | Seg.4 Tipp | Seg.5 +Röhre
--  Save-Slots: „Spiel starten“ → UI.CreateSaveSlotMenu (Logo aus, Slot-Menü ein)
--
--  Flaschen-Layout:
--    Immer 2 Reihen auf den zwei Regalbrettern des Labors. Reihe 1: ceil(N/2) Flaschen, Reihe 2: rest.
--    Flasche: 48×128 px. Fenster und Lagen: docs/GDD/AlchemistsSort/01_GDD.md §2
--
--  Schicht-Aufbau pro Flasche:
--    _layers[1..5]: waagerechte Bänder (unten→oben) mit dem Muster des Tranks, Farbe via SetVertexColor
--    _mask:         fill_mask, kippt mit dem Glas; die Bänder bleiben waagerecht (docs/GDD/AlchemistsSort/01_GDD.md §8)
--    _stream:       Strahl beim Gießen, gehört zur Zielflasche und liegt hinter deren Glas
--    _splash, _bubbles: Spritzer und Bläschen an der Oberfläche der Zielflasche
--    _bottleTex:    als_bottle als OVERLAY, innen durchsichtig; _gloss: Glanz darüber, kippt mit
--    _cork:         Korken auf voller, einfarbiger Flasche
--    _glow:         warmer Schein hinter der ausgewählten Flasche, die sich dazu anhebt
--    _arrow:        Tipp-Pfeil über Quelle und Ziel
--    _fx:           kurzer Effekt über der Flasche (Rauch beim ungültigen Zug, Schein beim Korken)
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.ALS_Renderer = {}
local R = ArcadiaNexus.ALS_Renderer

-- ── Registrierung ─────────────────────────────────────────────
ArcadiaNexus.RegisterGame({ save = { slots = 3 },
    id        = "ALCHEMISTSSORT",
    label     = "Alchemist's Sort",
    category  = "RAETSEL",
    renderer  = "ALS_Renderer",
    engine    = "ALS_Engine",
    container = "_alsContainer",
    logo      = "Interface\\AddOns\\ArcadiaNexus\\Games\\AlchemistsSort\\Assets\\als_logo",
    xp        = 10,
    -- Gamepad-Fokus (Roadmap 1.5, 6.6): Der unsichtbare Rechtsklick-Button über dem Spielfeld und das HUD-Feld
    -- „Level“ sind keine Ziele (Siles, 2026-11-18).
    input = {
        focus = { exclude = function(f)
            local R = ArcadiaNexus.ALS_Renderer
            return f == R._pfBtn or (R._hud ~= nil and f == R._hud.levelBox)
        end },
    },
})

-- ============================================================
-- CFG – alle Layout-Konstanten zentral
-- ============================================================
local CFG = {
    -- Öffnung des Fensters auf der Leinwand (_playfield), alle Lagen darunter gelten in der Öffnung
    field_x = 20, field_y = 36, field_w = 560, field_h = 436,
    frame_w = 620, frame_h = 514,       -- Rahmen um das ganze Fenster, mittig auf der Leinwand
    head_y  = 235,                      -- Mitte der Kopfzeile, ab Mitte der Leinwand

    -- Flaschen: zwei Regalbretter bei y 236 und 392
    shelf_w = 420, shelf_pad = 11, row1_y = 108, row2_y = 264, gap_max = 56,
    lift    = 10,                       -- so weit hebt sich die ausgewählte Flasche

    -- Rechte Seite: Schilder, Knöpfe 2 × 2, Alchemistin
    sign_x = 492, sign_w = 116, sign_h = 40, level_y = 28, time_y = 74, moves_y = 120,
    help_size = 36, help_icon = 26, help_x = 452, help_y = 150, help_step = 44, help_row = 42,
    alch_x = 492, alch_y = 349, alch = 130,     -- Mitte und Unterkante des Bilds: Die Füße stehen auf dem Tisch
    breath = 0.02, breath_time = 3.2,
    mood_time = 1,                      -- so lange freut sich oder erschrickt sie

    logo_size = 300,

    -- Lade-Overlay
    loading_w    = 280,
    loading_h    = 80,
    loading_ofs_x = 0,
    loading_ofs_y = -25,
    loading_title_y = 0,
    loading_dots_y  = -14,

    -- Controls-Widgets
    hud_alpha = 0.75,
    -- Gießen: hinfliegen bis pour_from, fließen bis pour_to, zurück bis anim_duration (Sekunden, wie die Engine).
    anim_duration = 0.7, pour_from = 0.20, pour_to = 0.55,
    pour_gap = 20,           -- Mündung der Quelle über der Mündung des Ziels
    pour_max_angle = 1.71,   -- 98°, erst dann läuft die Schulter leer
    pour_room = 101,         -- so weit reicht die liegende Flasche (131 px) über die Öffnung hinaus, wenn sie den Rahmen (30 px) nutzt
    stream_w = 6,
    splash = 28, bubble = 6, bubble_depth = 24, bubble_time = 0.3,
    glow_w = 96, glow_h = 160,          -- Auswahlschein
    arrow = 24, arrow_gap = 2, arrow_bob = 5, arrow_time = 0.5,
    smoke = 60, smoke_time = 0.5, shine = 84, shine_time = 0.4,
    sweep = 0.4,                        -- Level gelöst: so viel später beginnt der Schein am rechten Rand (Dauer damit 0,8 s)
    cork_w = 20, cork_h = 16, cork_y = 0, cork_drop = 40, cork_fall = 0.20, cork_bounce = 0.14, cork_hop = 4,
    win_delay = 0.8,         -- Ergebnisdialog nach dem letzten Gießen
    btn_w        = 96,
    btn_h        = 32,

    -- Win-Overlay (Nonogram-Muster)
    ov_w         = 320,
    ov_h         = 200,
    ov_ofs_x     = 0,
    ov_ofs_y     = 0,
    ov_title_y   = 55,
    ov_sub_gap   = -14,
    ov_btn_gap   = -20,
    ov_btn_w     = 160,
    ov_btn_h     = 30,
}

-- ============================================================
-- ASSET-PFADE
-- ============================================================
-- Gemalte Bilder: werden verkleinert gezeigt, darum mit Mipmaps und weicher Filterung.
local ART = "Interface\\AddOns\\ArcadiaNexus\\Games\\AlchemistsSort\\Assets\\"
local function SetArt(tex,name,wrap) tex:SetTexture(ART.."als_"..name,wrap or "CLAMP",wrap or "CLAMP","TRILINEAR") end
-- Muster je Trank (Form vor Farbe).
local PATTERN = { RED="pat_red", BLUE="pat_blue", GREEN="pat_green", YELLOW="pat_yellow",
    PURPLE="pat_purple", ORANGE="pat_orange", CYAN="pat_cyan", PINK="pat_pink" }
local PATTERN_SIZE = 32
-- Gegenden der Kampagne zu je 100 Level, danach bleibt es bei der letzten.
local REGIONS, REGION_LEVELS = 10, 100

-- ── Flaschen-Konstanten ────────────────────────────────────────
local TUBE_CAPACITY = 5
local BOTTLE_W  = 48
local BOTTLE_H  = 128

-- ── Geometrie der Flüssigkeit ─────────────────────────────────
-- Innenraum der Flasche (Mitte = 0, y nach oben), dieselbe Kontur wie fill_mask in _tools/build_als_assets.py.
local CONTOUR = {
    {-11.13,62.72},{-11.63,50.35},{-14.10,45.23},{-17.07,40.53},{-19.05,34.99},{-19.05,-52.05},{-17.07,-56.75},{-12.12,-59.31},
    {12.12,-59.31},{17.07,-56.75},{19.05,-52.05},{19.05,34.99},{17.07,40.53},{14.10,45.23},{11.63,50.35},{11.13,62.72},
}
local LIP_X, LIP_Y = 11.13, 62.72   -- Rand der Mündung, über den die Flüssigkeit läuft
local FULL_Y = 38                   -- Oberfläche der vollen, stehenden Flasche

local polyX, polyY = {}, {}
local function RotateContour(angle)
    local c,s=math.cos(angle),math.sin(angle)
    local minX,maxX,minY,maxY=math.huge,-math.huge,math.huge,-math.huge
    for i,pt in ipairs(CONTOUR) do
        local x,y=pt[1]*c-pt[2]*s,pt[1]*s+pt[2]*c
        polyX[i],polyY[i]=x,y
        minX,maxX=math.min(minX,x),math.max(maxX,x); minY,maxY=math.min(minY,y),math.max(maxY,y)
    end
    return minX,maxX,minY,maxY
end
-- Fläche der gedrehten Kontur unter der Waagerechten y=h: Umlaufintegral von (h-y) dx über die Kanten unter h.
local function AreaBelow(h)
    local sum,n=0,#CONTOUR
    for i=1,n do
        local j=i%n+1
        local d1,d2=h-polyY[i],h-polyY[j]
        if d1>0 or d2>0 then
            local dx=polyX[j]-polyX[i]
            if d1<0 then dx=dx*d2/(d2-d1); d1=0 elseif d2<0 then dx=dx*d1/(d1-d2); d2=0 end
            sum=sum+dx*(d1+d2)/2
        end
    end
    return math.abs(sum)
end
RotateContour(0)
local LAYER_AREA = AreaBelow(FULL_Y)/TUBE_CAPACITY
local function LevelFor(area,lo,hi)
    for _=1,18 do
        local mid=(lo+hi)/2
        if AreaBelow(mid)<area then lo=mid else hi=mid end
    end
    return (lo+hi)/2
end
-- Winkel, bei dem die Oberfläche von `volume` Schichten gerade den Rand der Mündung erreicht.
local pourAngles = {}
local function SolvePourAngle(volume)
    local lo,hi=0,CFG.pour_max_angle
    for _=1,18 do
        local mid=(lo+hi)/2
        RotateContour(mid)
        if AreaBelow(-LIP_X*math.sin(mid)+LIP_Y*math.cos(mid))>volume*LAYER_AREA then lo=mid else hi=mid end
    end
    return (lo+hi)/2
end
local function PourAngle(volume)
    -- Viertelschichten einmal lösen, dazwischen linear.
    local pos=math.max(0,math.min(TUBE_CAPACITY,volume))*4
    local i=math.floor(pos)
    pourAngles[i]=pourAngles[i] or SolvePourAngle(i/4)
    if pos==i then return pourAngles[i] end
    pourAngles[i+1]=pourAngles[i+1] or SolvePourAngle((i+1)/4)
    return pourAngles[i]+(pourAngles[i+1]-pourAngles[i])*(pos-i)
end
local function Smooth(t) return t*t*(3-2*t) end

-- ── Frames / State ────────────────────────────────────────────
R._container    = nil
R._canvas       = nil
R._playfield    = nil
R._borderFrame  = nil
R._headFS       = nil
R._alch         = nil         -- Stimmung -> Textur
R._mood         = "focus"     -- Grundstimmung, kurze Reaktionen liegen darüber
R._moodGuard    = ArcadiaNexus.TimerGuard.New()
R._logoTex      = nil
R._tubeFrames   = {}
R._selected     = nil
R._hud          = {}
R._confirmFrame   = nil
R._loadingOverlay = nil
R._loadingFS      = nil
R._loadingDotsFS  = nil
R._loadingDotTimer= nil
R._loadingDotTick = 0
R._feedbackFS   = nil
R._hintGuard    = ArcadiaNexus.TimerGuard.New()
R._winGuard     = ArcadiaNexus.TimerGuard.New()
R._feedbackGuard = ArcadiaNexus.TimerGuard.New()
R._hintToken    = 0
R._hintFrames   = nil
R._controlsFrame = nil
R._slotMenu      = nil
R._exitBtn       = nil
R._levelSelect   = nil

-- ── Init ──────────────────────────────────────────────────────
function R:Init()
    self:_CreateMainFrame()
    self:_CreateBorderFrame()
    self:_CreateLogo()
    self:_CreateHUD()
    self:_CreateAlchemist()
    self:_CreateSlotMenu()
    self:_CreateLevelSelect()
    self:_CreateControls()
    self:_CreateOverlays()
    self:EnterIdle()
end

-- ── Hauptframe ────────────────────────────────────────────────
function R:HandleViewHide()
    -- Terminal runs already released their session; cancel their presentation explicitly.
    local E=ArcadiaNexus.ALS_Engine
    if not E._sessionId and E._result and (E.state=="WIN" or E.state=="RESULT_PENDING") then
        E:StopGame()
    end
    if ArcadiaNexus.ALS_Engine.state == "LEVEL_SELECT" then
        ArcadiaNexus.ALS_Engine:SaveAndStop()
    end
    ArcadiaNexus.GameSession:HandleRendererHide("ALCHEMISTSSORT", ArcadiaNexus.ALS_Engine, function(E)
        if E.state ~= "IDLE" then
            E:SaveAndStop()
        end
    end)
    if R._slotMenu and R._slotMenu:IsShown() then R:EnterIdle() end
end

function R:_CreateMainFrame()
    if self._container then return end
    local gamesPanel = ArcadiaNexus.UI.Hub and ArcadiaNexus.UI.Hub.GetGamesPanel
        and ArcadiaNexus.UI.Hub.GetGamesPanel()
    if not gamesPanel then return end

    local viewport = ArcadiaNexus.UI.CreateGameViewport(gamesPanel, {
        outerName = "ArcadiaNexus_ALS_Container",
        designW   = 600,
        designH   = 498,
    })
    local f = viewport.outer
    f:Hide()
    self._container = f
    self._canvas = viewport.canvas
    _G.ArcadiaNexus._alsContainer = f

    f:SetScript("OnHide", function() R:HandleViewHide() end)


    -- Spielfeld-Subframe (alle Flaschen hängen hier)
    local pf = CreateFrame("Frame", nil, self._canvas)
    pf:SetPoint("TOPLEFT", self._canvas, "TOPLEFT", CFG.field_x, -CFG.field_y)
    pf:SetSize(CFG.field_w, CFG.field_h)
    self._playfield = pf

    -- Unsichtbarer Button über dem Spielfeld: Rechtsklick hebt Auswahl auf
    local pfBtn = CreateFrame("Button", nil, pf)
    pfBtn:SetAllPoints(pf)
    pfBtn:SetFrameLevel(pf:GetFrameLevel() + 1)
    pfBtn:EnableMouse(true)
    pfBtn:RegisterForClicks("RightButtonUp")
    self._pfBtn = pfBtn
    pfBtn:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" then
            ArcadiaNexus.ALS_Engine:ClearSelection()
        end
    end)

    local lab = pf:CreateTexture(nil, "BACKGROUND", nil, -1)
    SetArt(lab, "lab")
    lab:SetAllPoints(pf)
end

-- ── Rahmen ────────────────────────────────────────────────────
-- Außerhalb der Öffnung deckend; Kopfzeile und Meldungen stehen im oberen Band.
function R:_CreateBorderFrame()
    local canvas = self._canvas
    local bf = CreateFrame("Frame", nil, canvas)
    bf:SetSize(CFG.frame_w, CFG.frame_h)
    bf:SetPoint("CENTER", canvas, "CENTER", 0, 0)
    bf:SetFrameLevel(canvas:GetFrameLevel() + 10)
    self._borderFrame = bf
    local art = bf:CreateTexture(nil, "ARTWORK")
    SetArt(art, "frame"); art:SetAllPoints(bf)

    local head = bf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    head:SetPoint("CENTER", canvas, "CENTER", 0, CFG.head_y)
    head:SetWidth(CFG.field_w)
    self._headFS = head
    -- Meldungen stehen an derselben Stelle und verdrängen die Kopfzeile kurz.
    local fb = bf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fb:SetPoint("CENTER", canvas, "CENTER", 0, CFG.head_y)
    fb:SetWidth(CFG.field_w); fb:SetTextColor(1, 0.7, 0.3); fb:Hide()
    self._feedbackFS = fb
end

-- ── Logo ──────────────────────────────────────────────────────
function R:_CreateLogo()
    local UI = ArcadiaNexus.UI
    self._logoTex = UI.CreateGameLogo(
        self._playfield,
        ART .. "als_logo",
        { w = CFG.logo_size, h = CFG.logo_size, x = (CFG.shelf_w - CFG.field_w) / 2, y = 0 }
    )
end

-- ── HUD (Timer, Züge, Level) ──────────────────────────────────
function R:_CreateHUD()
    local UI,L=ArcadiaNexus.UI,ArcadiaNexus.GetLocaleTable("ALCHEMISTSSORT")
    local pf=self._playfield
    local function at(frame,y) frame:ClearAllPoints(); frame:SetPoint("CENTER",pf,"TOPLEFT",CFG.sign_x,-y) end
    local function box(key,label,y)
        local frame,value=UI.CreateHudStatBox(pf,{w=CFG.sign_w,h=CFG.sign_h,alpha=CFG.hud_alpha,shown=false})
        at(frame,y); frame:SetFrameLevel(pf:GetFrameLevel()+2)
        value:ClearAllPoints(); value:SetPoint("BOTTOM",frame,"BOTTOM",0,4)
        local title=frame:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
        title:SetPoint("TOP",frame,"TOP",0,-4); title:SetText(label)
        self._hud[key]=value; return frame
    end
    self._hud.timerBox=box("timer",L.lbl_time,CFG.time_y)
    self._hud.cntBox=box("moves",L.lbl_moves,CFG.moves_y)
    local lvl=CreateFrame("Button",nil,pf,"BackdropTemplate")
    lvl:SetSize(CFG.sign_w,CFG.sign_h); at(lvl,CFG.level_y)
    UI.StyleHudStatFrame(lvl,CFG.hud_alpha); lvl:SetFrameLevel(self._hud.timerBox:GetFrameLevel())
    lvl:RegisterForClicks("LeftButtonUp"); lvl:SetScript("OnClick",function() ArcadiaNexus.ALS_Engine:OpenLevelSelect() end)
    -- Das Schild ist ein Knopf: Schein, heller Rand und Tooltip beim Überfahren (Audit 1.3.0, W-2).
    local shine=lvl:CreateTexture(nil,"ARTWORK"); shine:SetColorTexture(1,0.82,0.35,0.22)
    shine:SetPoint("TOPLEFT",lvl,"TOPLEFT",3,-3); shine:SetPoint("BOTTOMRIGHT",lvl,"BOTTOMRIGHT",-3,3); shine:Hide()
    lvl._shine=shine
    local function unhover()
        shine:Hide(); UI.StyleHudStatFrame(lvl,CFG.hud_alpha); UI.HideFrameTooltip()
    end
    lvl:SetScript("OnEnter",function()
        local loc=ArcadiaNexus.GetLocaleTable("ALCHEMISTSSORT")
        shine:Show(); lvl:SetBackdropBorderColor(1,0.95,0.6,1)
        UI.ShowFrameTooltip(lvl,loc.btn_level_select,loc.tip_level)
    end)
    lvl:SetScript("OnLeave",unhover)
    lvl:SetScript("OnHide",function() if shine:IsShown() then unhover() end end)
    local title=lvl:CreateFontString(nil,"OVERLAY","GameFontNormalSmall"); title:SetPoint("TOP",lvl,"TOP",0,-4); title:SetText(L.lbl_choose_level)
    local value=lvl:CreateFontString(nil,"OVERLAY","GameFontNormal"); value:SetPoint("BOTTOM",lvl,"BOTTOM",0,4)
    self._hud.level,self._hud.levelBox=value,lvl
end

-- Kopfzeile: im Level „Level 76 · Kräutergarten“, sonst der Name des Spiels.
function R:_UpdateHead(level)
    if not self._headFS then return end
    local L=ArcadiaNexus.GetLocaleTable("ALCHEMISTSSORT")
    if not level then self._headFS:SetText(L.game_title); return end
    local region=math.min(REGIONS,math.floor((level-1)/REGION_LEVELS)+1)
    self._headFS:SetText(string.format("%s %d · %s",L.lbl_level,level,L["region_"..region]))
end

-- ── Alchemistin ───────────────────────────────────────────────
-- Das Bild hängt an der Unterkante: Beim Atmen bleiben die Füße stehen.
function R:_CreateAlchemist()
    local f=CreateFrame("Frame",nil,self._playfield)
    f:SetSize(CFG.alch,CFG.alch); f:SetPoint("BOTTOM",self._playfield,"TOPLEFT",CFG.alch_x,-CFG.alch_y)
    f:SetFrameLevel(self._playfield:GetFrameLevel()+2)
    self._alch={}
    for _,mood in ipairs({"focus","joy","shock"}) do
        local tex=f:CreateTexture(nil,"ARTWORK"); SetArt(tex,"alchemist_"..mood)
        tex:SetSize(CFG.alch,CFG.alch); tex:SetPoint("BOTTOM",f,"BOTTOM",0,0)
        self._alch[mood]=tex
    end
    self:_SetMood("focus")
    local t=0
    ArcadiaNexus.GameLoop.Animate(f,function(dt)
        t=(t+dt)%CFG.breath_time
        local h=CFG.alch*(1+CFG.breath*(1-math.cos(t/CFG.breath_time*2*math.pi))/2)
        for _,tex in pairs(self._alch) do tex:SetHeight(h) end
    end)
end
function R:_ShowMood(mood)
    for name,tex in pairs(self._alch or {}) do tex:SetShown(name==mood) end
end
-- Grundstimmung; gilt für den Stand des Bretts, bei dem sie gesetzt wurde (_CheckMood).
function R:_SetMood(mood)
    local E=ArcadiaNexus.ALS_Engine
    self._moodGuard:Cancel(); self._mood=mood; self._moodRun,self._moodRevision=E._runId,E._revision
    self:_ShowMood(mood)
end
-- Kurze Reaktion, danach wieder die Grundstimmung.
function R:_React(mood)
    self._moodGuard:Cancel(); self:_ShowMood(mood)
    self._moodGuard:After(CFG.mood_time,function() self:_ShowMood(self._mood) end)
end
-- Schreck über die Sackgasse endet mit dem nächsten Zug, Freude über den Sieg mit dem Verlassen des Ergebnisses.
function R:_CheckMood(state)
    if self._mood=="focus" or state=="WIN" then return end
    local E=ArcadiaNexus.ALS_Engine
    if self._mood=="joy" or E._runId~=self._moodRun or E._revision~=self._moodRevision then self:_SetMood("focus") end
end

-- ── Controls (wide5) ─────────────────────────────────────────
function R:_CreateControls()
    if self._controlsFrame then return end
    local A=ArcadiaNexus; local UI,L=A.UI,A.GetLocaleTable("ALCHEMISTSSORT")
    local bar=UI.CreateGameControlsBar(self._container,"wide5"); local cf=bar.frame; self._controlsFrame=cf
    local function symbol(key,icon,col,row,action,tip)
        local b=CreateFrame("Button",nil,self._playfield,"BackdropTemplate")
        b:SetSize(CFG.help_size,CFG.help_size)
        b:SetPoint("TOPLEFT",self._playfield,"TOPLEFT",CFG.help_x+col*CFG.help_step,-(CFG.help_y+row*CFG.help_row))
        UI.StyleHudStatFrame(b,CFG.hud_alpha); b:SetFrameLevel(self._hud.levelBox:GetFrameLevel()+1)
        local tex=b:CreateTexture(nil,"ARTWORK"); tex:SetSize(CFG.help_icon,CFG.help_icon); tex:SetPoint("CENTER")
        SetArt(tex,"icon_"..icon)
        b._icon=tex; b._count=b:CreateFontString(nil,"OVERLAY","GameFontNormalSmall"); b._count:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-1,0)
        b:SetScript("OnClick",function() if b._available then action(A.ALS_Engine) end end)
        -- Keep the button focusable even when exhausted: guards and dimming disable the action,
        -- while the mouse can still explain it through OnEnter.
        b:SetScript("OnEnter",function()
            local L=A.GetLocaleTable("ALCHEMISTSSORT")
            if not GameTooltip then return end
            GameTooltip:SetOwner(b,"ANCHOR_TOP"); GameTooltip:SetText(L[key])
            GameTooltip:AddLine(string.format(L[tip],b._remaining or 0),1,1,1,true); GameTooltip:Show()
        end)
        b:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
        function b:SetAvailable(yes,count)
            self._available=yes; self._remaining=count
            self._icon:SetAlpha(yes and 1 or 0.35); self._count:SetText(count and tostring(count) or "")
        end
        b:Hide(); return b
    end
    self._btnReset=symbol("btn_reset","reset",0,0,function(E) E:ResetLevel() end,"tip_reset")
    self._btnUndo=symbol("btn_undo","undo",1,0,function(E) E:Undo() end,"tip_undo")
    self._btnHint=symbol("btn_hint","hint",0,1,function(E) E:RequestHint() end,"tip_hint")
    self._btnAdd=symbol("btn_add_tube","tube",1,1,function(E) E:AddEmptyTube() end,"tip_add")
    local start=UI.CreateArcadiaButton(cf,L.btn_start,144,32)
    start:SetPoint("BOTTOM",cf,"BOTTOM",bar.segX[3],bar.y.button); start:SetScript("OnClick",function() R:EnterSlotMenu() end); self._btnStart=start
    local exit=UI.CreateArcadiaButton(cf,L.btn_exit,144,32)
    exit:SetPoint("BOTTOM",cf,"BOTTOM",bar.segX[3],bar.y.button)
    exit:SetScript("OnClick",function() if R._slotMenu and R._slotMenu:IsShown() then R:EnterIdle() else A.ALS_Engine:SaveAndStop() end end)
    exit:Hide(); self._exitBtn=exit
end

-- ── Overlays ──────────────────────────────────────────────────
function R:_CreateOverlays()
    local canvas = self._canvas
    local UI = ArcadiaNexus.UI
    local L  = ArcadiaNexus.GetLocaleTable("ALCHEMISTSSORT")

    -- Lade-Overlay (asynchrone Level-Generierung)
    local lo = CreateFrame("Frame", nil, canvas, "BackdropTemplate")
    lo:SetSize(CFG.loading_w, CFG.loading_h)
    lo:SetPoint("CENTER", self._playfield, "CENTER", CFG.loading_ofs_x, CFG.loading_ofs_y)
    lo:SetFrameLevel(canvas:GetFrameLevel() + 40)
    lo:SetBackdrop({ bgFile="Interface\\Buttons\\WHITE8X8", edgeFile="Interface\\Buttons\\WHITE8X8", edgeSize=1 })
    lo:SetBackdropColor(0.04, 0.03, 0.02, 0.92)
    lo:SetBackdropBorderColor(0.50, 0.42, 0.18, 0.9)
    lo:Hide()
    self._loadingOverlay = lo

    local loadingFS = lo:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    loadingFS:SetPoint("CENTER", lo, "CENTER", 0, CFG.loading_title_y)
    loadingFS:SetTextColor(0.85, 0.75, 0.40)
    loadingFS:SetText("")
    self._loadingFS = loadingFS

    local loadingDots = lo:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    loadingDots:SetPoint("CENTER", lo, "CENTER", 0, CFG.loading_dots_y)
    loadingDots:SetTextColor(0.55, 0.50, 0.35)
    loadingDots:SetText("")
    self._loadingDotsFS = loadingDots

    -- Confirm-Overlay (Reset)
    local co = CreateFrame("Frame", nil, canvas, "BackdropTemplate")
    co:SetSize(260, 80)
    co:SetPoint("CENTER", self._playfield, "CENTER", 0, 0)
    co:SetFrameLevel(canvas:GetFrameLevel() + 30)
    co:SetBackdrop({ bgFile="Interface\\Buttons\\WHITE8X8", edgeFile="Interface\\Buttons\\WHITE8X8", edgeSize=1 })
    co:SetBackdropColor(0.08, 0.06, 0.04, 0.95)
    co:SetBackdropBorderColor(0.5, 0.4, 0.15, 1)
    co:Hide()
    self._confirmFrame = co

    local confText = co:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    confText:SetPoint("TOP", co, "TOP", 0, -12)
    confText:SetWidth(230)
    confText:SetWordWrap(true)
    confText:SetText(L and L.confirm_reset or "Level neu starten?")
    confText:SetTextColor(0.9, 0.85, 0.65)
    self._confirmText = confText

    local btnYes = UI.CreateArcadiaButton(co, L and L.confirm_yes or "Ja", 80, 28)
    btnYes:SetPoint("BOTTOMLEFT", co, "BOTTOMLEFT", 20, 10)
    local btnNo = UI.CreateArcadiaButton(co, L and L.confirm_no or "Nein", 80, 28)
    btnNo:SetPoint("BOTTOMRIGHT", co, "BOTTOMRIGHT", -20, 10)
    self._confirmYes = btnYes
    self._confirmNo  = btnNo
end

-- ── Lade-Overlay ──────────────────────────────────────────────

function R:ShowLoading()
    if not self._loadingOverlay then return end
    local L = ArcadiaNexus.GetLocaleTable("ALCHEMISTSSORT")
    local baseText = (L and L.lbl_loading) or "Bereite Rätsel vor"
    self._loadingFS:SetText(baseText)
    self._loadingDotsFS:SetText("")
    self._loadingOverlay:Show()

    self._loadingDotTick = 0
    -- Ticker über einen TimerGuard (PLAN_AUDIT_2026-11-22, G-02); ein erneutes ShowLoading ersetzt den alten.
    self._loadingGuard = self._loadingGuard or ArcadiaNexus.TimerGuard.New()
    self._loadingGuard:Cancel()
    self._loadingDotTimer = self._loadingGuard:EveryTicker(0.4, function()
        if not self._loadingOverlay or not self._loadingOverlay:IsShown() then return end
        self._loadingDotTick = (self._loadingDotTick or 0) + 1
        local dots = string.rep(".", (self._loadingDotTick % 4))
        self._loadingDotsFS:SetText(dots ~= "" and dots or " ")
    end)
end

function R:HideLoading()
    if not self._loadingOverlay then return end
    if self._loadingGuard then self._loadingGuard:Cancel() end
    self._loadingDotTimer = nil
    self._loadingOverlay:Hide()
end

-- ── Grid aufbauen ─────────────────────────────────────────────

function R:BuildGrid(tubes, numTubes)
    for i, tf in ipairs(self._tubeFrames) do
        if i <= numTubes then
            tf:Show()
        else
            tf:Hide()
        end
    end

    local row1Count = math.ceil(numTubes / 2)
    local row2Count = numTubes - row1Count

    -- Sechs Flaschen füllen das Brett; weniger stehen mit etwas mehr Abstand in der Mitte.
    local function CalcLayout(count)
        if count == 0 then return 0, 0 end
        local free = CFG.shelf_w - 2 * CFG.shelf_pad - count * BOTTLE_W
        local gap  = count > 1 and math.min(CFG.gap_max, math.floor(free / (count - 1))) or 0
        return math.floor((CFG.shelf_w - (count * BOTTLE_W + (count - 1) * gap)) / 2), gap
    end

    local r1StartX, r1Gap = CalcLayout(row1Count)
    local r2StartX, r2Gap = CalcLayout(row2Count)
    local r1Y, r2Y = CFG.row1_y, CFG.row2_y

    for i = 1, numTubes do
        local row    = i <= row1Count and 1 or 2
        local col    = row == 1 and i or (i - row1Count)
        local startX = row == 1 and r1StartX or r2StartX
        local gap    = row == 1 and r1Gap    or r2Gap
        local posY   = row == 1 and r1Y      or r2Y
        local posX   = startX + (col - 1) * (BOTTLE_W + gap)

        local tf = self._tubeFrames[i]
        if not tf then
            tf = self:_CreateTubeFrame(i)
            self._tubeFrames[i] = tf
        end

        tf._layoutX,tf._layoutY=posX,posY
        self:_PlaceTube(tf)
        tf:SetSize(BOTTLE_W, BOTTLE_H)
        tf:Show()
        tf:SetFrameLevel(self._playfield:GetFrameLevel() + 2 + row)
    end
end

-- Platz auf dem Brett, angehoben (Auswahl) und um dx versetzt (Wackeln).
function R:_PlaceTube(tf,dx)
    tf:ClearAllPoints()
    tf:SetPoint("TOPLEFT",self._playfield,"TOPLEFT",tf._layoutX+(dx or 0),-tf._layoutY+(tf._lift or 0))
end

-- ── Flasche erstellen ─────────────────────────────────────────

function R:_CreateTubeFrame(idx)
    local pf = self._playfield
    local tf = CreateFrame("Button", nil, pf, "BackdropTemplate")
    tf:SetSize(BOTTLE_W, BOTTLE_H)
    tf:SetFrameLevel(pf:GetFrameLevel() + 2)
    tf:RegisterForClicks("LeftButtonUp")

    tf:SetScript("OnClick", function()
        ArcadiaNexus.ALS_Engine:OnTubeClicked(idx)
    end)

    tf._layers = {}
    tf._mask=tf:CreateMaskTexture(nil,"ARTWORK")
    tf._mask:SetTexture("Interface\\AddOns\\ArcadiaNexus\\Games\\AlchemistsSort\\Assets\\tiles\\fill_mask","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
    tf._mask:SetAllPoints(tf)
    for i=1,5 do
        local layer=tf:CreateTexture(nil,"BACKGROUND")
        layer:AddMaskTexture(tf._mask); layer:Hide(); tf._layers[i]=layer
    end
    local glow=tf:CreateTexture(nil,"BACKGROUND",nil,-8)
    SetArt(glow,"select_glow"); glow:SetSize(CFG.glow_w,CFG.glow_h); glow:SetPoint("CENTER",tf,"CENTER",0,0); glow:Hide(); tf._glow=glow
    local stream=tf:CreateTexture(nil,"BACKGROUND",nil,2)
    SetArt(stream,"stream"); stream:Hide(); tf._stream=stream
    -- Spritzer und Bläschen bleiben im Glas (Maske).
    local splash=tf:CreateTexture(nil,"ARTWORK",nil,1)
    SetArt(splash,"fx_splash"); splash:AddMaskTexture(tf._mask); splash:Hide(); tf._splash=splash
    tf._bubbles={}
    for i=1,3 do
        local bubble=tf:CreateTexture(nil,"ARTWORK")
        SetArt(bubble,"fx_bubble"); bubble:AddMaskTexture(tf._mask); bubble:Hide(); tf._bubbles[i]=bubble
    end
    local cork=tf:CreateTexture(nil,"OVERLAY",nil,2)
    SetArt(cork,"cork"); cork:SetSize(CFG.cork_w,CFG.cork_h); cork:Hide()
    tf._cork=cork

    local bottleTex = tf:CreateTexture(nil, "OVERLAY")
    SetArt(bottleTex,"bottle")
    bottleTex:SetAllPoints(tf)
    tf._bottleTex = bottleTex
    local gloss = tf:CreateTexture(nil, "OVERLAY", nil, 1)
    SetArt(gloss,"gloss"); gloss:SetAllPoints(tf)
    tf._gloss = gloss

    -- Pfeil und Effekt liegen über allen Flaschen, darum je ein eigener Frame.
    local arrow = CreateFrame("Frame", nil, tf)
    arrow:SetFrameLevel(pf:GetFrameLevel() + 12); arrow:SetSize(CFG.arrow, CFG.arrow); arrow:Hide()
    local arrowTex = arrow:CreateTexture(nil, "ARTWORK")
    SetArt(arrowTex,"hint_arrow"); arrowTex:SetAllPoints(arrow)
    tf._arrow = arrow
    local fx = CreateFrame("Frame", nil, tf)
    fx:SetFrameLevel(pf:GetFrameLevel() + 12); fx:SetSize(CFG.shine, CFG.shine); fx:Hide()
    fx.smoke = fx:CreateTexture(nil, "ARTWORK"); SetArt(fx.smoke,"fx_smoke"); fx.smoke:SetPoint("CENTER",fx,"CENTER",0,0)
    fx.shine = fx:CreateTexture(nil, "ARTWORK"); SetArt(fx.shine,"fx_glow"); fx.shine:SetPoint("CENTER",fx,"CENTER",0,0)
    fx.shine:SetBlendMode("ADD")
    tf._fx = fx

    tf._idx = idx
    return tf
end

-- ── Flasche aktualisieren ─────────────────────────────────────

function R:RefreshTube(tubeIdx)
    local tf   = self._tubeFrames[tubeIdx]
    local tube = ArcadiaNexus.ALS_Engine._tubes and ArcadiaNexus.ALS_Engine._tubes[tubeIdx]
    if not tf or not tube then return end

    self:_DrawTube(tf,tube)
end

-- Muster in fester Größe, an der Unterkante des Bands ausgerichtet: So ist in jeder Schicht ein ganzes Motiv zu sehen.
local function SetPattern(layer,color,w,h)
    local pattern=PATTERN[color]
    if layer._pattern~=pattern then layer._pattern=pattern; SetArt(layer,pattern,"REPEAT") end
    layer:SetTexCoord(0,w/PATTERN_SIZE,1-h/PATTERN_SIZE,1)
end

-- Zeichnet `volume` Schichten (auch Bruchteile) von `tube` (oberste zuerst) als waagerechte, flächentreue Bänder.
function R:_DrawLiquid(tf,tube,volume,angle)
    local Colors=ArcadiaNexus.ALS_Colors
    local minX,maxX,minY,maxY=RotateContour(angle)
    local below=minY-1
    for i,layer in ipairs(tf._layers) do
        local top=math.min(i,volume)
        if top-(i-1)>1e-6 then
            local y=LevelFor(top*LAYER_AREA,minY,maxY)
            local color=tube[#tube+1-i]
            local c=Colors:Get(color)
            layer:SetVertexColor(c[1],c[2],c[3],1)
            layer:ClearAllPoints(); layer:SetPoint("BOTTOMLEFT",tf,"CENTER",minX-1,below)
            -- Ein halber Pixel Überlappung, damit zwischen zwei Bändern keine Fuge flimmert.
            local w,h=maxX-minX+2,y-below+(volume>i and 0.5 or 0)
            layer:SetSize(w,h); SetPattern(layer,color,w,h)
            layer:Show(); below=y
        else layer:Hide() end
    end
    tf._volume,tf._surfaceY=volume,below
end

function R:_DrawTube(tf,tube)
    self:_DrawLiquid(tf,tube,#tube,0)
    local solved = #tube == TUBE_CAPACITY and ArcadiaNexus.ALS_Logic:TopCount(tube) == TUBE_CAPACITY
    if not solved then self:_SetCork(tf,false)
    elseif not tf._corkFalling then self:_SetCork(tf,true) end
end

-- ── Korken ────────────────────────────────────────────────────

local function PlaceCork(tf,height)
    tf._cork:ClearAllPoints(); tf._cork:SetPoint("CENTER",tf,"TOP",0,CFG.cork_y+height)
end
-- Setzt den Korken ohne Bewegung (Laden, Rückgängig, Neuaufbau, Abbruch).
function R:_SetCork(tf,shown)
    if tf._corkFalling then ArcadiaNexus.GameLoop.StopAnimation(tf); tf._corkFalling=nil end
    PlaceCork(tf,0); tf._cork:SetShown(shown)
end
-- Nur nach einem Gießen: Der Korken fällt auf den Hals und federt einmal nach.
function R:_DropCork(tf)
    tf._corkFalling=true; tf._corkDrops=(tf._corkDrops or 0)+1
    self:_PlayFx(tf,"shine",CFG.cork_fall)
    if self._winDelayed then self:_SetMood("joy") else self:_React("joy") end
    PlaceCork(tf,CFG.cork_drop); tf._cork:Show()
    local elapsed,landed=0,false
    ArcadiaNexus.GameLoop.Animate(tf,function(dt)
        elapsed=elapsed+dt
        local hop=(elapsed-CFG.cork_fall)/CFG.cork_bounce
        if hop>=0 and not landed then landed=true; ArcadiaNexus.ALS_Engine.sounds:Play("cork") end
        if hop>=1 then PlaceCork(tf,0); tf._corkFalling=nil; return false end
        if hop<0 then PlaceCork(tf,CFG.cork_drop*(1-(elapsed/CFG.cork_fall)^2))
        else PlaceCork(tf,CFG.cork_hop*4*hop*(1-hop)) end
    end)
end

-- ── Kurze Effekte über der Flasche ────────────────────────────

function R:_StopFx(tf)
    if not tf._fx then return end
    ArcadiaNexus.GameLoop.StopAnimation(tf._fx); tf._fx:Hide()
end
-- "smoke": Wölkchen steigt vom Hals auf. "shine": Schein am Hals, mit y in der Mitte der Flasche.
function R:_PlayFx(tf,kind,delay,y)
    local fx=tf._fx
    if not fx then return end
    local smoke=kind=="smoke"
    local tex,size,time=fx[kind],smoke and CFG.smoke or CFG.shine,smoke and CFG.smoke_time or CFG.shine_time
    local elapsed=-(delay or 0)
    fx.smoke:Hide(); fx.shine:Hide(); fx:Show()
    ArcadiaNexus.GameLoop.Animate(fx,function(dt)
        elapsed=elapsed+dt
        if elapsed<0 then return end
        local k=elapsed/time
        if k>=1 then fx:Hide(); return false end
        local grow=smoke and 0.45+0.55*Smooth(k) or 0.6+0.4*math.sin(k*math.pi)
        fx:ClearAllPoints(); fx:SetPoint("CENTER",tf,"TOP",0,(y or 0)+(smoke and 6+14*k or 0))
        tex:SetSize(size*grow,size*grow); tex:SetAlpha(smoke and math.min(1,2*(1-k)) or math.sin(k*math.pi)); tex:Show()
    end)
end
-- Level gelöst: Der Schein läuft von links nach rechts über alle Flaschen, bis der Ergebnisdialog kommt.
function R:_PlaySweep()
    for _,tf in ipairs(self._tubeFrames) do
        if tf:IsShown() and not tf._corkFalling then self:_PlayFx(tf,"shine",CFG.sweep*tf._layoutX/CFG.shelf_w,-BOTTLE_H/2) end
    end
end

function R:RefreshAll(tubes)
    for i = 1, #self._tubeFrames do
        if self._tubeFrames[i]:IsShown() then
            self:RefreshTube(i)
        end
    end
end

-- ── Auswahl-Highlight ─────────────────────────────────────────

function R:SetSelected(tubeIdx)
    for i, tf in ipairs(self._tubeFrames) do
        tf._glow:SetShown(i == tubeIdx)
        local lift = i == tubeIdx and CFG.lift or 0
        if lift ~= (tf._lift or 0) then tf._lift = lift; self:_PlaceTube(tf) end
    end
end

-- ── Gießen ────────────────────────────────────────────────────

-- Flaschenmitte (Spielfeld, y nach unten), wenn der Rand der Mündung bei Winkel `angle` auf (lipX,lipY) steht.
local function CenterForLip(lipX,lipY,angle,sign)
    local c,s=math.cos(angle),math.sin(angle)
    local x,y=-sign*LIP_X,LIP_Y
    return lipX-(x*c-y*s),lipY+(x*s+y*c)
end

-- Spritzer auf der Oberfläche, Bläschen steigen darunter auf.
local function DrawSplash(tf,elapsed)
    local y=tf._surfaceY
    local size=CFG.splash*(1+0.12*math.sin(elapsed*45))
    tf._splash:ClearAllPoints(); tf._splash:SetPoint("BOTTOM",tf,"CENTER",0,y-4)
    tf._splash:SetSize(size,size); tf._splash:Show()
    local depth=math.min(CFG.bubble_depth,y-CONTOUR[7][2])
    for i,bubble in ipairs(tf._bubbles) do
        local k=(elapsed/CFG.bubble_time+i/3)%1
        local d=CFG.bubble*(0.7+0.15*i)
        bubble:ClearAllPoints(); bubble:SetPoint("CENTER",tf,"CENTER",(i-2)*11+2*math.sin(elapsed*20+i),y-depth*(1-k))
        bubble:SetSize(d,d); bubble:SetAlpha(1-k*k); bubble:Show()
    end
end
local function HideStream(tf)
    tf._stream:Hide(); tf._splash:Hide()
    for _,bubble in ipairs(tf._bubbles) do bubble:Hide() end
end

function R:AnimatePour(srcIdx,dstIdx,color,count,onDone,before,after)
    self:CancelPour(); self._winDelayed=nil
    local src,dst=self._tubeFrames[srcIdx],self._tubeFrames[dstIdx]
    if not src or not dst or not before or not after then if onDone then onDone() end; return end
    local p=self._pourProxy
    if not p then
        p=self:_CreateTubeFrame(0); p:EnableMouse(false); self._pourProxy=p
        self._pourLoop=ArcadiaNexus.GameLoop.Create("ArcadiaNexus_ALS_Pour")
    end
    local A=ArcadiaNexus; local Logic=A.ALS_Logic
    local srcTube,dstTube=before[srcIdx],after[dstIdx]
    local srcFull,dstFull=#srcTube,#before[dstIdx]
    local corks=#dstTube==TUBE_CAPACITY and Logic:TopCount(dstTube)==TUBE_CAPACITY
    -- Nur ein schon gebuchter Sieg wartet auf Korken und Dialog; offene Ergebnisse zeigen ihren Dialog sofort.
    self._winDelayed=corks and A.ALS_Engine.state=="WIN" or nil
    p:SetFrameLevel(self._playfield:GetFrameLevel()+15)
    self:_DrawTube(p,srcTube); self:_SetCork(p,false)
    local sx,sy=src._layoutX+BOTTLE_W/2,src._layoutY+BOTTLE_H/2
    local lift=src._lift or 0       -- die Quelle ist noch von der Auswahl angehoben
    p:ClearAllPoints(); p:SetPoint("CENTER",self._playfield,"TOPLEFT",sx,-sy+lift)
    p:Show(); src:SetAlpha(0)
    self._pourSource,self._pourTarget=src,dst; self._pourToken=(self._pourToken or 0)+1; local token=self._pourToken
    local c=A.ALS_Colors:Get(color); dst._stream:SetVertexColor(c[1],c[2],c[3],1)
    -- Spritzer und Bläschen heller als der Trank, sonst gehen sie in ihm unter.
    local r,g,b=0.5+c[1]/2,0.5+c[2]/2,0.5+c[3]/2
    dst._splash:SetVertexColor(r,g,b,1)
    for _,bubble in ipairs(dst._bubbles) do bubble:SetVertexColor(r,g,b,1) end
    -- Gießplatz: Der Rand der Mündung steht über der Mitte der Zielmündung. Der Bauch bleibt auf der Seite, von der
    -- die Quelle kommt; steht das Ziel fast genau darüber oder darunter, bleibt er auf der Seite der Brettmitte.
    -- Positiver Winkel (y nach oben) kippt die Mündung nach links.
    local lipX,lipY=dst._layoutX+BOTTLE_W/2,dst._layoutY-CFG.pour_gap
    local side=sx-lipX
    if math.abs(side)<BOTTLE_W/2 then side=CFG.shelf_w/2-lipX end
    -- Links vom Ziel braucht die liegende Flasche Platz bis zum Außenrand des Rahmens.
    if side<0 and lipX<CFG.pour_room then side=1 end
    local sign=side<0 and -1 or 1
    local fromAngle,toAngle=PourAngle(srcFull),PourAngle(srcFull-count)
    local fromX,fromY=CenterForLip(lipX,lipY,sign*fromAngle,sign)
    local toX,toY=CenterForLip(lipX,lipY,sign*toAngle,sign)
    local elapsed,corked=0,false
    A.ALS_Engine.sounds:Play("pour")
    self._pourLoop:Start(function(dt)
        if self._pourToken~=token then return end
        elapsed=elapsed+dt
        local poured=math.max(0,math.min(1,(elapsed-CFG.pour_from)/(CFG.pour_to-CFG.pour_from)))
        local x,y,angle
        if elapsed<CFG.pour_from then
            local k=Smooth(elapsed/CFG.pour_from)
            x,y,angle=sx+(fromX-sx)*k,(sy-lift)+(fromY-sy+lift)*k,sign*fromAngle*k
        elseif elapsed<=CFG.pour_to then
            angle=sign*PourAngle(srcFull-count*poured)
            x,y=CenterForLip(lipX,lipY,angle,sign)
        else
            local k=1-Smooth(math.min(1,(elapsed-CFG.pour_to)/(CFG.anim_duration-CFG.pour_to)))
            x,y,angle=sx+(toX-sx)*k,sy+(toY-sy)*k,sign*toAngle*k
        end
        p:ClearAllPoints(); p:SetPoint("CENTER",self._playfield,"TOPLEFT",x,-y)
        self:_PoseBottle(p,angle)
        self:_DrawLiquid(p,srcTube,srcFull-count*poured,angle)
        self:_DrawLiquid(dst,dstTube,dstFull+count*poured,0)
        local stream=dst._stream
        if poured>0 and poured<1 then
            local top=BOTTLE_H/2+CFG.pour_gap
            stream:ClearAllPoints(); stream:SetPoint("TOP",dst,"CENTER",0,top)
            stream:SetSize(CFG.stream_w+0.8*math.sin(elapsed*70),top-dst._surfaceY); stream:Show()
            DrawSplash(dst,elapsed)
        else HideStream(dst) end
        if corks and not corked and poured>=1 then corked=true; self:_DropCork(dst) end
        if elapsed>=CFG.anim_duration then self:CancelPour(); if onDone then onDone() end end
    end)
end
-- Kippt Glas und Maske um dieselbe Mitte. Gedreht wird das Viereck selbst, nicht seine Texturkoordinaten: Die hohe
-- Flasche würde sonst an ihrem 48x128-Rechteck abgeschnitten. Die Bänder kippen nicht mit.
function R:_PoseBottle(p,angle)
    local corners={{-24,64},{-24,-64},{24,64},{24,-64}}
    local c,s=math.cos(angle),math.sin(angle)
    for i,pt in ipairs(corners) do
        local x,y=pt[1],pt[2]; local ox,oy=x*c-y*s-x,x*s+y*c-y
        p._bottleTex:SetVertexOffset(i,ox,oy); p._gloss:SetVertexOffset(i,ox,oy); p._mask:SetVertexOffset(i,ox,oy)
    end
    p._angle=angle
end
function R:CancelPour()
    self._pourToken=(self._pourToken or 0)+1
    if self._pourLoop then self._pourLoop:Stop() end
    if self._pourTarget then ArcadiaNexus.ALS_Engine.sounds:Stop("pour",80) end
    if self._pourSource then self._pourSource:SetAlpha(1); self._pourSource=nil end
    if self._pourTarget then HideStream(self._pourTarget); self._pourTarget=nil end
    local p=self._pourProxy
    if p then
        self:_PoseBottle(p,0)
        p:Hide()
    end
end

-- ── Shake (ungültiger Zug) ────────────────────────────────────

local function IsCurrentSession(sid)
    local E = ArcadiaNexus.ALS_Engine
    return sid and E and E._sessionId == sid
        and ArcadiaNexus.GameSession:IsSession(E, sid)
end

function R:_ClearHint()
    for _, tf in ipairs(self._hintFrames or {}) do
        ArcadiaNexus.GameLoop.StopAnimation(tf._arrow); tf._arrow:Hide()
    end
    self._hintFrames = nil
end

function R:CancelTransientEffects()
    self:CancelPour()
    self._hintGuard:Cancel()
    self._feedbackGuard:Cancel()
    self._winGuard:Cancel(); self._winDelayed=nil
    self._moodGuard:Cancel(); self:_ShowMood(self._mood)
    self._hintToken = self._hintToken + 1
    self:_ClearHint()
    self:_HideFeedback()
    for _, tf in ipairs(self._tubeFrames) do
        if tf._corkFalling then self:_SetCork(tf,true) end
        self:_StopFx(tf)
        if tf._shakeGuard then tf._shakeGuard:Cancel() end
        if tf._shaking then tf._shaking=nil; self:_PlaceTube(tf) end
    end
end

function R:ShakeTube(tubeIdx)
    local tf = self._tubeFrames[tubeIdx]
    if not tf then return end

    tf._shakeGuard = tf._shakeGuard or ArcadiaNexus.TimerGuard.New()
    tf._shakeGuard:Cancel()
    local sid = ArcadiaNexus.ALS_Engine._sessionId
    if not IsCurrentSession(sid) then return end

    self:_PlayFx(tf, "smoke"); self:_React("shock")
    tf._shaking = true
    local offsets = { 5, -5, 4, -4, 2, -2, 1, 0 }
    local step    = 0

    local function DoShake()
        if not IsCurrentSession(sid) or self._tubeFrames[tubeIdx] ~= tf then return end
        step = step + 1
        self:_PlaceTube(tf, offsets[step])
        if step < #offsets then
            tf._shakeGuard:After(0.04, DoShake)
        else
            tf._shaking = nil
        end
    end
    DoShake()
end

-- ── Tipp-Pfeile ───────────────────────────────────────────────

-- Der Pfeil wippt über der Mündung und pulsiert dabei.
local function ShowArrow(tf)
    local arrow,t=tf._arrow,0
    local function Place()
        local k=(1-math.cos(t/CFG.arrow_time*2*math.pi))/2
        arrow:ClearAllPoints(); arrow:SetPoint("BOTTOM",tf,"TOP",0,CFG.arrow_gap+CFG.arrow_bob*k); arrow:SetAlpha(1-0.35*k)
    end
    Place(); arrow:Show()
    ArcadiaNexus.GameLoop.Animate(arrow,function(dt) t=t+dt; Place() end)
end

function R:ShowHint(srcIdx, dstIdx, onDone)
    self._hintGuard:Cancel()
    self._hintToken = self._hintToken + 1
    self:_ClearHint()
    local token = self._hintToken
    local sid = ArcadiaNexus.ALS_Engine._sessionId
    local srcTF = self._tubeFrames[srcIdx]
    local dstTF = self._tubeFrames[dstIdx]
    if not srcTF or not dstTF then
        if onDone then onDone() end
        return
    end

    ShowArrow(srcTF)
    ShowArrow(dstTF)
    self._hintFrames = { srcTF, dstTF }

    self._hintGuard:After(2.0, function()
        if token ~= self._hintToken or not IsCurrentSession(sid) then return end
        self:_ClearHint()
        if onDone then onDone() end
    end)
end

-- ── Feedback-Meldung ──────────────────────────────────────────

function R:_HideFeedback()
    if self._feedbackFS then self._feedbackFS:Hide() end
    if self._headFS then self._headFS:Show() end
end

function R:ShowFeedback(msgKey)
    local L = ArcadiaNexus.GetLocaleTable("ALCHEMISTSSORT")
    local msg = L and L[msgKey] or msgKey
    if msgKey == "msg_deadlock" then self:_SetMood("shock") end
    if not self._feedbackFS then return end
    self._feedbackGuard:Cancel()
    local sid = ArcadiaNexus.ALS_Engine._sessionId
    self._feedbackFS:SetText(msg)
    self._feedbackFS:Show()
    if self._headFS then self._headFS:Hide() end
    self._feedbackGuard:After(1.5, function()
        if not IsCurrentSession(sid) then return end
        self:_HideFeedback()
    end)
end

-- ── HUD aktualisieren ─────────────────────────────────────────

function R:UpdateHUD()
    local E=ArcadiaNexus.ALS_Engine
    if E._level and (E.state~="IDLE" and E.state~="LEVEL_SELECT") then self:_UpdateHead(E._level) else self:_UpdateHead() end
    if self._hud.level then self._hud.level:SetText(tostring(E._level or ArcadiaNexus.ALS_Settings:GetCurrentLevel())) end
    if self._hud.timer then self._hud.timer:SetText(ArcadiaNexus.Format.SecondsMMSS(math.floor(E:GetElapsed()),false)) end
    if self._hud.moves then self._hud.moves:SetText(tostring(E._moveCount or 0)) end
    local active=E:CanAct()
    if self._btnReset then self._btnReset:SetAvailable(active) end
    if self._btnUndo then self._btnUndo:SetAvailable(active and E._undosLeft>0 and #E._undoStack>0,E._undosLeft) end
    if self._btnHint then self._btnHint:SetAvailable(active and E._hintsLeft>0,E._hintsLeft) end
    if self._btnAdd then self._btnAdd:SetAvailable(active and not E._addedTube,E._addedTube and 0 or 1) end
end

-- ── Win-Overlay ───────────────────────────────────────────────

-- Direkt nach dem letzten Gießen wartet der Dialog kurz, damit der Korken zu sehen ist. Gebucht ist da schon.
function R:ShowWinOverlay(data)
    if self._winDelayed then
        self._winDelayed=nil; self._winGuard:Cancel(); self:_PlaySweep()
        self._winGuard:After(CFG.win_delay,function()
            local E=ArcadiaNexus.ALS_Engine
            if E.state=="WIN" and E._result==data then self:ShowWinOverlay(data) end
        end)
        return
    end
    self:_SetMood("joy")
    local A=ArcadiaNexus; local UI,L=A.UI,A.GetLocaleTable("ALCHEMISTSSORT"); local E=A.ALS_Engine
    local stats=data.stats; local lines={string.format(L.result_stars,stats.stars,data.bestStars or stats.stars),
        string.format(L.win_moves,stats.moves),string.format(L.win_time,A.Format.SecondsMMSS(math.floor(stats.elapsedMs/1000),false))}
    if data.newMetricRecords and not data.localReplay then
        if data.newMetricRecords.moves then lines[#lines+1]=L.record_moves end
        if data.newMetricRecords.time then lines[#lines+1]=L.record_time end
    end
    if data.minimum.kind=="exact" and not stats.usedAddTube then lines[#lines+1]=string.format(L.minimum_exact,data.minimum.moves) end
    local function go(fn)
        return function() UI.HideResultDialog(self._playfield); fn() end
    end
    UI.ShowResultDialog({parent=self._playfield,title=L.state_win,result="WIN",gameId="ALCHEMISTSSORT",difficulty="normal",
        hideHighscore=true,xp=data.awardedXP or 0,gold=data.awardedGold or 0,lines=lines,
        buttons=UI.ResultDialogButtons.Campaign(L,
            go(function() E:StartLevel(data.level+1) end),
            go(function() E:OpenLevelSelect() end),
            go(function() E:StartLevel(data.level) end),
            go(function() E:SaveAndStop() end))})
end
function R:ShowPendingResult()
    local A=ArcadiaNexus; local L=A.GetLocaleTable("ALCHEMISTSSORT")
    A.UI.ShowResultDialog({parent=self._playfield,title=L.msg_result_pending,xp=0,hideHighscore=true,
        lines={L.pending_help},buttons={{label=L.btn_retry_result,onClick=function() A.ALS_Engine:RetryResult() end},
            {label=L.btn_exit,onClick=function() A.ALS_Engine:SaveAndStop() end}}})
end

-- ── Confirm-Reset ─────────────────────────────────────────────

function R:ShowConfirmReset(onConfirm,onCancel)
    if self._confirmText then
        local L=ArcadiaNexus.GetLocaleTable("ALCHEMISTSSORT")
        self._confirmText:SetText(L and L.confirm_reset or "Level neu starten?")
    end
    local co = self._confirmFrame
    if not co then
        if onConfirm then onConfirm() end
        return
    end

    co:Show()
    if self._confirmYes then
        self._confirmYes:SetScript("OnClick", function()
            co:Hide()
            if onConfirm then onConfirm() end
        end)
    end
    if self._confirmNo then
        self._confirmNo:SetScript("OnClick", function()
            co:Hide()
            if onCancel then onCancel() end
        end)
    end
end

-- Liegt über der Levelkarte und sperrt sie (`cover`); als angemeldeter Dialog auch mit dem Gamepad bedienbar (N-057).
function R:ShowConfirmLeave(onYes, onNo)
    local UI=ArcadiaNexus.UI
    local L=ArcadiaNexus.GetLocaleTable("ALCHEMISTSSORT")
    local function choice(fn)
        return function() UI.HideChoicePopup(self._playfield); fn() end
    end
    UI.ShowChoicePopup({parent=self._playfield,cover=self._levelSelect and self._levelSelect.frame,
        title=L.confirm_leave_level,height=140,
        buttons={{label=L.confirm_yes,onClick=choice(onYes)},{label=L.confirm_no,onClick=choice(onNo)}}})
end

-- ── Levelauswahl ──────────────────────────────────────────────

function R:_CreateLevelSelect()
    if self._levelSelect or not self._canvas then return end
    self._levelSelect = ArcadiaNexus.UI.CreateCampaignMap({
        parent = self._canvas,
        chapterSize = ArcadiaNexus.ALS_CampaignMap.REGION_PAGES, -- 100 Level je Gegend
        getPage = function(page)
            return ArcadiaNexus.ALS_CampaignMap.GetPage(page, ArcadiaNexus.GetLocaleTable("ALCHEMISTSSORT"))
        end,
        getView = function()
            local S = ArcadiaNexus.ALS_Settings
            local L = ArcadiaNexus.GetLocaleTable("ALCHEMISTSSORT") or {}
            local unlocked = math.max(1, tonumber(S:GetUnlockedLevel()) or 1)
            local catalog = ArcadiaNexus.ALS_Catalog
            local catalogCount = type(catalog) == "table" and #catalog or 1000
            local save = S:LoadSlot(S:GetActiveSlot())
            return {
                levelCount = math.max(catalogCount, unlocked),
                currentLevel = S:GetCurrentLevel(),
                titleFormat = L.map_title,
                subtitle = string.format(L.map_progress or "Frei bis %d · Sterne: %d", unlocked, S:SumStars(save)),
                lockedText = L.map_locked or "—",
                actionLabel = save and save.midGame and (L.btn_resume_level or "Fortsetzen") or nil,
                getLevel = function(level)
                    local classes = S:GetLevelBests(level)
                    local best = nil
                    local stars = S:GetStar(save, level)
                    local moves = best and best.moves and string.format(L.level_best_moves or "%d Züge", best.moves)
                    local elapsed = best and best.time and string.format(L.level_best_time or "%s",
                        ArcadiaNexus.Format.SecondsMMSS(math.floor(best.time), false))
                    local details={string.format(L.level_stars or "Sterne: %d / 3",stars),L.best_independent}
                    for _,aid in ipairs({"unassisted","hint_or_undo","extra_bottle"}) do
                        local b=classes[aid]
                        if b then details[#details+1]=string.format(L.map_best_class,L["aid_"..aid],b.moves,
                            ArcadiaNexus.Format.SecondsMMSS(math.floor(b.elapsedMs/1000),false)) end
                    end
                    return {
                        unlocked = level <= unlocked,
                        stars = stars,
                        tooltipTitle = (L.lbl_level or "Level") .. " " .. level,
                        tooltipText = table.concat(details,"\n"),
                    }
                end,
            }
        end,
        onSelect = function(level) ArcadiaNexus.ALS_Engine:SelectLevel(level) end,
        onAction = function() ArcadiaNexus.ALS_Engine:ResumeSelectedLevel() end,
    })
    -- Gamepad: Auf der Karte ist „Beenden“ nicht erreichbar, Kreis führt zurück zu den Speicherplätzen.
    self._levelSelect.frame._padBack = function()
        ArcadiaNexus.ALS_Engine:SaveAndStop(); R:EnterSlotMenu()
    end
end

function R:ShowLevelSelect(save)
    if self._levelSelect then self._levelSelect:Show(save and save.currentLevel or 1) end
end

function R:HideLevelSelect()
    -- Die Rückfrage gehört zur Karte und geht mit ihr zu.
    ArcadiaNexus.UI.HideChoicePopup(self._playfield)
    if self._levelSelect then self._levelSelect:Hide() end
end

-- ── Slot-Menü ─────────────────────────────────────────────────

function R:_CreateSlotMenu()
    local UI = ArcadiaNexus.UI
    local L  = ArcadiaNexus.GetLocaleTable("ALCHEMISTSSORT")
    local S  = ArcadiaNexus.ALS_Settings
    if not UI or not UI.CreateSaveSlotMenu or not self._playfield then return end

    self._slotMenu = UI.CreateSaveSlotMenu({
        parent        = self._playfield,
        confirmParent = self._playfield,
        maxSlots      = (S and S.MAX_SLOTS) or 3,
        L             = L,
        title         = L and L.menu_title,
        loadSlot      = function(slot) return S and S:LoadSlot(slot) end,
        deleteSlot    = function(slot) if S then S:DeleteSlot(slot) end end,
        formatInfo    = function(save, loc)
            return string.format(loc.slot_info_unlocked or "L%d · frei bis %d · %d Sterne",
                save.currentLevel or 1, save.unlockedLevel or save.currentLevel or 1, S:SumStars(save))
        end,
        isPaused      = function(save) return save.midGame ~= nil end,
        formatPaused  = function(save, loc)
            return string.format(loc.slot_paused or "Level %d läuft", save.currentLevel or 1)
        end,
        onNewGame     = function(slot)
            local E = ArcadiaNexus.ALS_Engine
            if E then E:StartGame({ slot = slot, mode = "new" }) end
        end,
        onContinue    = function(slot)
            local E = ArcadiaNexus.ALS_Engine
            if E then E:StartGame({ slot = slot, mode = "continue" }) end
        end,
    })
end

function R:EnterSlotMenu()
    ArcadiaNexus.UI.HideResultDialog(self._playfield)
    if self._logoTex  then self._logoTex:Hide()  end
    if self._btnStart then self._btnStart:Hide() end
    if self._exitBtn  then self._exitBtn:Show()  end
    if self._slotMenu then self._slotMenu:Show() end
end

-- ── State-Changes ─────────────────────────────────────────────

function R:OnStateChanged(state)
    if state=="IDLE" then self:EnterIdle(); return end
    self:_CheckMood(state)
    local board=state~="LEVEL_SELECT" and state~="GENERATING"
    if state~="WIN" then ArcadiaNexus.UI.HideResultDialog(self._playfield) end
    if not board then for _,tf in ipairs(self._tubeFrames) do tf:Hide() end end
    for _,box in pairs({self._hud.levelBox,self._hud.timerBox,self._hud.cntBox}) do box:SetShown(board) end
    for _,btn in pairs({self._btnReset,self._btnUndo,self._btnHint,self._btnAdd}) do btn:SetShown(board) end
    if self._logoTex then self._logoTex:Hide() end
    if self._slotMenu then self._slotMenu:Hide() end
    if self._btnStart then self._btnStart:Hide() end
    if self._exitBtn then self._exitBtn:Show() end
    if state=="PLAYING" then self:HideLevelSelect() end
    self:UpdateHUD()
end

function R:EnterIdle()
    self:CancelTransientEffects()
    self:_SetMood("focus")
    self:HideLevelSelect()
    local L = ArcadiaNexus.GetLocaleTable("ALCHEMISTSSORT")
    -- Flaschen ausblenden
    for _, tf in ipairs(self._tubeFrames) do
        tf:Hide()
    end
    -- HUD-Boxen ausblenden
    if self._hud.levelBox then self._hud.levelBox:Hide() end
    if self._hud.timerBox then self._hud.timerBox:Hide() end
    if self._hud.cntBox   then self._hud.cntBox:Hide()   end
    -- Overlays zurücksetzen
    ArcadiaNexus.UI.HideResultDialog(self._playfield)
    if self._confirmFrame then self._confirmFrame:Hide() end
    self:_HideFeedback()
    self:_UpdateHead()
    self:HideLoading()
    -- Logo einblenden
    if self._logoTex then self._logoTex:Show() end
    if self._slotMenu then self._slotMenu:Hide() end
    if self._btnStart then
        self._btnStart:SetLabel(L and L.btn_start or "Spiel starten")
        self._btnStart:Show()
    end
    if self._exitBtn then self._exitBtn:Hide() end
    if self._btnReset then self._btnReset:SetShown(false) end
    if self._btnUndo  then self._btnUndo:SetShown(false)  end
    if self._btnHint  then self._btnHint:SetShown(false)  end
    if self._btnAdd   then self._btnAdd:SetShown(false)   end
end
