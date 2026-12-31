-- Backgammon – Renderer.lua
-- Karawanenlager der Vulpera: gemaltes Brett, Steine, Würfel und Händlerin. Konzept: docs/GDD/Backgammon/01_GDD.md
-- Festes Gerüst: 24 Felder, 30 Steine, 4 Würfel. Während einer Partie entstehen keine neuen Frames.
local ArcadiaNexus = _G.ArcadiaNexus
local A, UI = ArcadiaNexus, ArcadiaNexus.UI
A.BG_Renderer = {}
local R = A.BG_Renderer
local ASSETS = "Interface\\AddOns\\ArcadiaNexus\\Games\\Backgammon\\assets\\"
local LOGO_ASSET = ASSETS .. "bgm_logo"
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local WHITE = "Interface\\Buttons\\WHITE8x8"

-- Maße in Spiel-px, Lagen ab der Ecke oben links der Öffnung (560 × 436), y nach unten.
local CFG = {
    field_x=20, field_y=36, field_w=560, field_h=436,
    frame_w=620, frame_h=514,
    head_y=-7, hint_y=-22,                            -- Kopfzeile, ab Oberkante der Leinwand
    board_h=300, edge=14, left=8, right=268, pitch=38, point_h=126,
    bar_x=236, bar_w=32, tray_x=504, tray_w=48,
    stone=36, bar_stone=32, step=22, raise=3, off_w=42, off_h=8,
    ring=42, ring_bar=38, target=42, target_hit=48,
    -- Das Ornament am unteren Rand des Tuchs beginnt bei y 419, der Kistendeckel endet darüber.
    host={x=8,y=301,size=118}, host_idle={x=6,y=222,size=200},
    logo={size=300,x=375,y=210},
    plates={{x=140,y=308},{x=350,y=308}}, plate_w=202, plate_h=32,
    dice={x=142,y=350,size=48,step=54},
    action={x=372,y=350,w=180,h=32}, undo={x=372,y=390,w=180,h=26},
    turn={x=142,y=407},
    breath=0.02, breath_t=3.2, mood_t=1.5,
    move_t=0.30, undo_t=0.15, foe_t=0.35, hit_t=0.25, roll_t=0.5, result_t=0.8, arc=16,
    fly_off=24, shadow_w=40, shadow_h=20, dust=64, dust_t=0.45, glow=90, glow_t=0.7,
    controls={start={w=144,h=32},difficulty={w=120,h=32},sync={w=130,h=32}},
}
local GOLD, BRASS, CREAM = {1,0.84,0.35}, {0.78,0.6,0.28}, {0.94,0.88,0.75}
local STONES = {"bgm_stone_ivory","bgm_stone_obsidian"}
local OFF_STONES = {"bgm_off_ivory","bgm_off_obsidian"}
local PRELOAD = {"bgm_board_midnight","bgm_trader_cheer","bgm_trader_wince","bgm_fx_dust","bgm_fx_glow","bgm_shadow","bgm_ring","bgm_target","bgm_target_hit",
    "bgm_die_1","bgm_die_2","bgm_die_3","bgm_die_4","bgm_die_5","bgm_die_6"}
-- Alles aus dem gemeinsamen Satz. Die Klänge hängen an der Anzeige, nicht an der Engine: Ein Stein klingt, wenn er aufsetzt,
-- und Züge der KI wie die des Partners im Mehrspieler klingen genau dann, wenn man sie sieht. Ein Sprung (Laden,
-- Wiederverbinden) hat keinen Weg und bleibt still.
local sounds = UI.Sounds.New({
    settings = function() return A.BG_Settings end,
    cues = {
        roll = { shared = "dice",    switch = "soundOnRoll" },
        move = { shared = "place",   switch = "soundOnMove" },
        hit  = { shared = "capture", switch = "soundOnHit" },
        off  = { shared = "chip",    switch = "soundOnBearOff" },
        win  = { shared = "win",     switch = "soundOnWin" },
        lose = { shared = "lose",    switch = "soundOnLose" },
    },
})
local RESULT_GAP = 0.35                                -- s zwischen dem letzten Stein und dem Ergebnis
local soundGuard = A.TimerGuard.New()                  -- wartendes Ergebnis; Verlassen, Lobby und neue Partie brechen es ab
local function Loc() return A.GetLocaleTable("BACKGAMMON") end
local function Engine() return A.BG_Engine end
local function SetArt(tex, name) tex:SetTexture(ASSETS .. name, "CLAMP", "CLAMP", "TRILINEAR") end
local function Art(parent, layer, name, sub)
    local tex = parent:CreateTexture(nil, layer, nil, sub)
    if name then SetArt(tex, name) end
    return tex
end
local function Label(parent, size, color)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fs:SetFont(FONT, size, "")
    fs:SetTextColor(color[1], color[2], color[3])
    return fs
end
--- Mitte eines Teils auf einen Punkt der Öffnung setzen.
local function Place(region, parent, x, y)
    region:ClearAllPoints()
    region:SetPoint("CENTER", parent, "TOPLEFT", x, -y)
end
local function Button(parent, label, cfg, callback)
    local b = UI.CreateArcadiaButton(parent, label, cfg.w, cfg.h)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", cfg.x, -cfg.y)
    b:SetScript("OnClick", callback)
    return b
end
local function Tip(frame, text)
    frame:SetScript("OnEnter", function(f)
        if GameTooltip then GameTooltip:SetOwner(f, "ANCHOR_TOP"); GameTooltip:SetText(text(f), nil, nil, nil, nil, true); GameTooltip:Show() end
    end)
    frame:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end
local function Enabled(button, yes)
    if yes then button:Enable(); button:SetAlpha(1) else button:Disable(); button:SetAlpha(0.4) end
end
local function Box(parent, w, h, x, y)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h); b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    return b
end
--- Linke obere Ecke eines Felds. Platz 1 bis 12 liegt oben, 13 bis 24 unten, jeweils von links.
local function SlotPos(slot)
    local col = (slot - 1) % 12
    return (col < 6 and CFG.left or CFG.right) + col % 6 * CFG.pitch,
        slot <= 12 and CFG.edge or CFG.board_h - CFG.edge - CFG.point_h
end
--- Höhe des i-ten von count Steinen; ab dem sechsten rücken sie enger zusammen.
local function StackY(top, i, count, size)
    local step = math.min(CFG.step, (CFG.point_h - size) / math.max(1, count - 1))
    local off = CFG.edge + size / 2 + (i - 1) * step
    return top and off or CFG.board_h - off
end
--- Lage des obersten von count Steinen. place: "point", "bar" oder "off" (Ablage); flip: Brett des Gasts.
local function StonePos(flip, place, point, seat, count)
    if place == "off" then
        local off = CFG.edge + 3 + CFG.off_h * (count - 0.5)
        return { x = CFG.tray_x + CFG.tray_w / 2, y = (seat == 1) == flip and off or CFG.board_h - off, size = CFG.fly_off }
    elseif place == "bar" then
        return { x = CFG.bar_x + CFG.bar_w / 2, y = StackY((seat == 1) == flip, count, count, CFG.bar_stone), size = CFG.bar_stone }
    end
    local p = flip and 25 - point or point
    local top = p > 12
    local x = SlotPos(top and p - 12 or 25 - p)
    return { x = x + CFG.pitch / 2, y = StackY(top, count, count, CFG.stone), size = CFG.stone }
end
function R:Init()
    if self.frame then return end
    local gamesPanel = ArcadiaNexus.UI.Hub and ArcadiaNexus.UI.Hub.GetGamesPanel()
    if not gamesPanel then return end
    local viewport = UI.CreateGameViewport(gamesPanel, {outerName = "ArcadiaNexus_BG_Container"})
    self.frame, self.canvas = viewport.outer, viewport.canvas
    A._bgContainer = self.frame
    self.frame:Hide()
    self.frame:SetScript("OnShow", function() self:Render() end)
    self.frame:SetScript("OnHide", function()
        if A.HasMultiplayer() and A.Match.IsPresentingBoard() then return end
        soundGuard:Cancel()
        A.GameSession:HandleRendererHide("BACKGAMMON", Engine(), function(e)
            if e.mode ~= "solo" then e:HideView() else e:SaveAndPause() end
        end)
    end)
    self:_CreateBoard()
    self:_CreateControls()
    self:Render()
end
function R:_CreateBoard()
    local c, loc = self.canvas, Loc()
    local field = CreateFrame("Frame", nil, c)
    field:SetSize(CFG.field_w, CFG.field_h)
    field:SetPoint("TOPLEFT", c, "TOPLEFT", CFG.field_x, -CFG.field_y)
    self.field = field
    -- Vorab laden: einmal verdeckt hinter dem deckenden Lager, so wartet kein Wechsel auf eine Datei.
    for _, name in ipairs(PRELOAD) do
        local tex = Art(field, "BACKGROUND", name, -8)
        tex:SetSize(64, 64); Place(tex, field, CFG.field_w / 2, CFG.field_h / 2)
    end
    Art(field, "BACKGROUND", "bgm_camp", 0):SetAllPoints(field)
    self._logo = UI.CreateGameLogo(field, LOGO_ASSET, {w = CFG.logo.size, h = CFG.logo.size,
        x = CFG.logo.x - CFG.field_w / 2, y = CFG.field_h / 2 - CFG.logo.y})

    local level = field:GetFrameLevel()
    self.hostFrame = CreateFrame("Frame", nil, field)
    self.hostFrame:SetFrameLevel(level + 1)
    self.host = Art(self.hostFrame, "ARTWORK", "bgm_trader_calm")
    self.host:SetPoint("BOTTOM", self.hostFrame, "BOTTOM", 0, 0)

    local board = CreateFrame("Frame", nil, field)
    board:SetSize(CFG.field_w, CFG.board_h); board:SetPoint("TOPLEFT", field, "TOPLEFT", 0, 0)
    board:SetFrameLevel(level + 1)
    self.board = board
    self.boardTex = Art(board, "BACKGROUND"); self.boardTex:SetAllPoints(board)

    self.points, self.checkers, self.counts = {}, {}, {}
    for slot = 1, 24 do
        local top, x, y = slot <= 12, SlotPos(slot)
        local b = Box(board, CFG.pitch, CFG.point_h, x, y)
        b._slot = slot
        b:SetScript("OnClick", function() self:ClickPoint(b._point) end)
        b._number = Label(board, 10, CREAM)
        Place(b._number, board, x + CFG.pitch / 2, top and CFG.edge / 2 or CFG.board_h - CFG.edge / 2)
        b.ring = Art(b, "ARTWORK"); b.ring:Hide()
        local count = Label(b, 13, {1, 1, 1})
        count:SetFont(FONT, 13, "THICKOUTLINE")
        self.points[slot], self.counts[slot] = b, count
    end
    for i = 1, 30 do
        local tex = board:CreateTexture(nil, "ARTWORK"); tex:Hide(); self.checkers[i] = tex
    end
    self.barButton = Box(board, CFG.bar_w, CFG.board_h - 2 * CFG.edge, CFG.bar_x, CFG.edge)
    self.barButton:SetScript("OnClick", function() self:ClickPoint(0) end)
    self.barButton.ring = Art(self.barButton, "ARTWORK"); self.barButton.ring:Hide()
    self.barCounts = {Label(self.barButton, 13, {1, 1, 1}), Label(self.barButton, 13, {1, 1, 1})}
    for _, fs in ipairs(self.barCounts) do fs:SetFont(FONT, 13, "THICKOUTLINE") end

    self.offButtons, self.offTexts = {}, {}
    for side = 1, 2 do                                 -- 1 unten, 2 oben
        local y = side == 1 and CFG.board_h - CFG.edge - CFG.point_h or CFG.edge
        local b = Box(board, CFG.tray_w, CFG.point_h, CFG.tray_x, y)
        b:SetScript("OnClick", function() self:ClickOff(b._seat) end)
        Tip(b, function(f) return f._hint or "" end)
        b.glow = b:CreateTexture(nil, "BACKGROUND"); b.glow:SetAllPoints(b)
        b.glow:SetColorTexture(0.36, 0.88, 0.54, 0.45); b.glow:Hide()
        self.offTexts[side] = Label(board, 10, CREAM)
        Place(self.offTexts[side], board, CFG.tray_x + CFG.tray_w / 2, side == 1 and CFG.board_h - CFG.edge / 2 or CFG.edge / 2)
        self.offButtons[side] = b
    end
    local off = Label(board, 11, CREAM)
    off:SetText(loc.off); Place(off, board, CFG.tray_x + CFG.tray_w / 2, CFG.board_h / 2)

    -- Gleitende Steine (Zug und geschlagener Stein) und Effekte über dem Brett
    local layer = CreateFrame("Frame", nil, board)
    layer:SetAllPoints(board); layer:SetFrameLevel(level + 8)
    self.motionFrame, self.flyers = layer, {}
    for i = 1, 2 do
        local f = CreateFrame("Frame", nil, layer)
        f:SetSize(CFG.stone, CFG.stone); f:EnableMouse(false); f:Hide()
        f.shadow = Art(f, "BACKGROUND", "bgm_shadow"); f.shadow:SetSize(CFG.shadow_w, CFG.shadow_h)
        f.tex = Art(f, "ARTWORK"); f.tex:SetAllPoints(f)
        self.flyers[i] = f
    end
    self.fx = {}
    for _, kind in ipairs({"dust", "glow"}) do
        local f = CreateFrame("Frame", nil, layer)
        f:SetSize(CFG[kind], CFG[kind]); f:EnableMouse(false); f:Hide()
        f.tex = Art(f, "OVERLAY", "bgm_fx_" .. kind); f.tex:SetPoint("CENTER", f, "CENTER", 0, 0)
        self.fx[kind] = f
    end
    self.fx.glow.tex:SetBlendMode("ADD"); self.fx.glow.tex:SetVertexColor(1, 0.8, 0.4)

    -- Alles unter dem Brett
    local panel = CreateFrame("Frame", nil, field)
    panel:SetAllPoints(field); panel:SetFrameLevel(level + 2)
    self.panel = panel
    self.plates, self.hudText1, self.hudText2 = {}, nil, nil
    for seat, pos in ipairs(CFG.plates) do
        local p = CreateFrame("Frame", nil, panel, "BackdropTemplate")
        p:SetSize(CFG.plate_w, CFG.plate_h); p:SetPoint("TOPLEFT", panel, "TOPLEFT", pos.x, -pos.y)
        p:SetBackdrop({bgFile = WHITE, edgeFile = WHITE, edgeSize = 2})
        p:SetBackdropColor(0.165, 0.114, 0.094, 0.95)
        p:EnableMouse(true)
        Tip(p, function() return Loc().pips_hint end)
        local icon = Art(p, "ARTWORK", STONES[seat])
        icon:SetSize(24, 24); Place(icon, p, 19, CFG.plate_h / 2)
        local text = Label(p, 13, CREAM)
        text:SetPoint("LEFT", p, "LEFT", 38, 0); text:SetWidth(CFG.plate_w - 42); text:SetJustifyH("LEFT"); text:SetWordWrap(false)
        self.plates[seat], self["hudText" .. seat] = p, text
    end
    self.hudTurnText = Label(panel, 12, CREAM)
    self.hudTurnText:SetPoint("LEFT", panel, "TOPLEFT", CFG.turn.x, -CFG.turn.y)
    self.undo = Button(panel, loc.btn_undo, CFG.undo, function() Engine():Undo() end)
    self.action = Button(panel, loc.btn_roll, CFG.action, function()
        local v = Engine():GetView()
        if v.pub.phase == "move" then Engine():Confirm() else Engine():Roll() end
    end)
    self.dice = {}
    for i = 1, 4 do
        local cfg = CFG.dice
        local b = Box(panel, cfg.size, cfg.size, cfg.x + (i - 1) * cfg.step, cfg.y)
        b.tex = Art(b, "ARTWORK"); b.tex:SetAllPoints(b)
        b.mark = b:CreateTexture(nil, "BACKGROUND")    -- goldener Rand um den gewählten Würfel
        b.mark:SetSize(cfg.size + 4, cfg.size + 4); Place(b.mark, b, cfg.size / 2, cfg.size / 2)
        b.mark:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1); b.mark:Hide()
        b.badge = Art(b, "OVERLAY"); b.badge:SetSize(20, 20); Place(b.badge, b, cfg.size - 5, cfg.size - 5); b.badge:Hide()
        b:SetScript("OnClick", function() self:_Skip(); self._die = b._die; self:Render() end)
        Tip(b, function() return Loc().dice_hint end)
        self.dice[i] = b
    end

    local bf = CreateFrame("Frame", nil, c)
    bf:SetSize(CFG.frame_w, CFG.frame_h); bf:SetPoint("CENTER", c, "CENTER", 0, 0)
    bf:SetFrameLevel(level + 12)
    Art(bf, "ARTWORK", "bgm_frame"):SetAllPoints(bf)
    self.status, self.hint = Label(bf, 14, GOLD), Label(bf, 11, CREAM)
    for fs, y in pairs({[self.status] = CFG.head_y, [self.hint] = CFG.hint_y}) do
        fs:SetPoint("CENTER", c, "TOP", 0, y); fs:SetWidth(CFG.field_w); fs:SetWordWrap(false)
    end
    self.slots = UI.CreateSaveSlotMenu({parent=c,maxSlots=3,L=loc,
        loadSlot=function(slot) return A.BG_Settings:LoadSlot(slot) end,
        deleteSlot=function(slot) A.BG_Settings:SaveSlot(slot,nil) end,
        formatInfo=function(save)
            local s = A.BG_Logic.Deserialize(save.board)
            return s and string.format(Loc().saved_info,s.turnNo,Loc()["difficulty_"..(save.difficulty or "normal")]) or Loc().bad_save
        end,
        canContinue=function(save) return Engine():CanContinue(save) end,
        onNewGame=function(slot) Engine():StartGame({slot=slot}) end,
        onContinue=function(slot) Engine():StartGame({slot=slot,resume=true}) end,
    })
end
function R:_CreateControls()
    local loc = Loc()
    local bar = UI.CreateGameControlsBar(self.frame,"narrow")
    local control=CFG.controls
    self.start = UI.CreateArcadiaButton(bar.frame,loc.btn_start,control.start.w,control.start.h)
    self.start:SetPoint("BOTTOM",bar.frame,"BOTTOM",bar.segX[2],bar.y.button)
    self.start:SetScript("OnClick",function()
        local e = Engine()
        if e.state ~= "IDLE" and e.mode and e.mode ~= "solo" then
            local Shell = ArcadiaNexus.MatchShell
            if Shell and Shell.ShowEndRoundConfirm then
                Shell.ShowEndRoundConfirm(function()
                    UI.HideResultDialog(self.canvas)
                    e:SaveAndPause()
                    e:StopGame()
                end, self.canvas)
                return
            end
        end
        UI.HideResultDialog(self.canvas)
        if e.state ~= "IDLE" then self:RequestExit()
        elseif self.slots:IsShown() then self.slots:Hide(); self:Render()
        else self.slots:Show(); self:Render() end
    end)
    local ddAnchor=CreateFrame("Frame",nil,bar.frame)
    ddAnchor:SetSize(control.difficulty.w,control.difficulty.h)
    ddAnchor:SetPoint("CENTER",bar.frame,"CENTER",bar.segX[1],
        bar.y.dropdownOfs)
    self.difficulty=UI.CreateSimpleDropdown(ddAnchor,0,0,control.difficulty.w,"",{
        {key="easy",label=loc.difficulty_easy},{key="normal",label=loc.difficulty_normal},{key="hard",label=loc.difficulty_hard},
    },function() return A.BG_Settings:Get("difficulty") end,function(key) A.BG_Settings:Set("difficulty",key) end)
    self.sync = UI.CreateArcadiaButton(bar.frame,loc.btn_sync,control.sync.w,control.sync.h)
    self.sync:SetPoint("BOTTOM",bar.frame,"BOTTOM",bar.segX[3],bar.y.button)
    self.sync:SetScript("OnClick",function() Engine():Resync() end)
end
function R:ClickPoint(point)
    self:_Skip()
    local v=Engine():GetView()
    if not v.canAct or v.pub.phase~="move" then return end
    if self._selected ~= nil then
        for _,m in ipairs(v.moves) do
            if m.from==self._selected and m.to==point and (not self._die or m.die==self._die) then
                self._selected=nil; Engine():Move(m.from,m.to,m.die); return
            end
        end
    end
    for _,m in ipairs(v.moves) do
        if m.from==point then
            self._selected=point
            -- Picking another checker must not leave a now-unusable die selected.
            local usable=false
            for _,x in ipairs(v.moves) do if x.from==point and x.die==self._die then usable=true end end
            if not usable then self._die=nil end
            self:Render(); return
        end
    end
    self._selected=nil; self:Render()
end
function R:ClickOff(seat)
    self:_Skip()
    local v=Engine():GetView()
    if not v.canAct or seat~=v.pub.turn then return end
    for _,m in ipairs(v.moves) do
        if m.to==0 and m.from==self._selected and (not self._die or self._die==m.die) then
            self._selected=nil; Engine():Move(m.from,0,m.die); return
        end
    end
end
--- Startansicht: groß und atmend. Partie: klein neben den Schildern. Die Kiste bleibt immer stehen.
function R:_ShowHost(mode)
    if self._hostMode == mode then return end
    self._hostMode = mode
    A.GameLoop.StopAnimation(self.hostFrame)
    self.hostFrame:SetShown(mode ~= "hidden")
    if mode == "hidden" then return end
    local cfg = mode == "idle" and CFG.host_idle or CFG.host
    self.hostFrame:SetSize(cfg.size, cfg.size)
    self.hostFrame:ClearAllPoints()
    self.hostFrame:SetPoint("TOPLEFT", self.field, "TOPLEFT", cfg.x, -cfg.y)
    self.host:SetSize(cfg.size, cfg.size)
    if mode ~= "idle" then return end
    local t = 0
    A.GameLoop.Animate(self.hostFrame, function(dt)
        t = (t + dt) % CFG.breath_t
        self.host:SetHeight(cfg.size * (1 + CFG.breath * (1 - math.cos(t / CFG.breath_t * 2 * math.pi)) / 2))
    end)
end
function R:_UpdateMood()
    local mood = self._endMood or self._reaction or "calm"
    if self._mood ~= mood then self._mood = mood; SetArt(self.host, "bgm_trader_" .. mood) end
end
--- Kurze Regung der Händlerin während der Partie.
function R:_React(mood)
    self._reaction = mood; self:_UpdateMood()
    local t = 0
    A.GameLoop.Animate(self.hostFrame, function(dt)
        t = t + dt
        if t >= CFG.mood_t then self._reaction = nil; self:_UpdateMood(); return false end
    end)
end
function R:_PlayFx(kind, pos)
    local f, size, dur, t = self.fx[kind], CFG[kind], CFG[kind .. "_t"], 0
    Place(f, self.board, pos.x, pos.y)
    local function Draw()
        local u = math.min(1, t / dur)
        local s = size * (0.45 + 0.55 * math.sin(u * math.pi / 2))
        f.tex:SetSize(s, s); f:SetAlpha(u < 0.35 and 1 or (1 - u) / 0.65)
    end
    Draw(); f:Show()
    A.GameLoop.Animate(f, function(dt)
        t = t + dt; Draw()
        if t >= dur then f:Hide(); return false end
    end)
end
-- Bewegung: reine Anzeige. Der Spielzustand gilt schon, _motion spielt nur den Weg dorthin nach.
-- _motion = { steps, i, t, board = Stand nach den fertigen Schritten, hit = geschlagener Stein im Flug,
--             dice/used = Würfel des Gegners, roll = Würfel rollen, tail = Pause vor dem Ergebnis }
local function Fly(f, from, to, u, arc)
    u = math.min(1, u)
    local k = u * u * (3 - 2 * u)
    local x, y, size = from.x + (to.x - from.x) * k, from.y + (to.y - from.y) * k, from.size + (to.size - from.size) * k
    local lift = arc * math.sin(u * math.pi)
    f:SetSize(size, size); Place(f, R.board, x, y - lift)
    Place(f.shadow, R.board, x + 2, y + size * 0.35); f.shadow:SetAlpha(0.4 + 0.6 * lift / CFG.arc)
end
local function Without(board, seat, from)
    local b = A.BG_Logic.Copy(board)
    if from == 0 then b.bar[seat] = b.bar[seat] - 1
    else b.points[from] = b.points[from] - (seat == 1 and 1 or -1) end
    return b
end
local function Count(board, seat, point, bar)
    if point > 0 then return math.abs(board.points[point]) end
    return bar and board.bar[seat] or board.off[seat]
end
function R:_Play(name) if self.frame:IsVisible() then sounds:Play(name) end end
--- Aufsetzen: ein Klang für alles, was zwischen den beiden Ständen geschah (beim Abkürzen mehrere Schritte).
function R:_PlayLanding(before, after, seat)
    local foe = 3 - seat
    self._landedAt = GetTime()
    self:_Play(after.bar[foe] > before.bar[foe] and "hit" or after.off[seat] > before.off[seat] and "off" or "move")
end
--- Ergebnis, wenn alle Steine liegen. Im Mehrspieler kommt der Dialog schon, während der Partner noch zieht.
function R:_PlayResult(won)
    local M, wait = self._motion, 0
    if M then
        for i = M.i, #M.steps do wait = wait + M.steps[i].time end
        wait = wait - M.t + RESULT_GAP
    elseif self._landedAt then wait = RESULT_GAP - (GetTime() - self._landedAt) end
    local name = won and "win" or "lose"
    if wait > 0 then soundGuard:After(wait, function() self:_Play(name) end) else self:_Play(name) end
end
--- Regung und Effekt eines Schritts; board ist der Stand davor.
function R:_StepEffect(step, board, quiet)
    local m, me = step.move, step.seat == self._me
    if m.to == 0 then
        if not quiet then self:_PlayFx("glow", StonePos(self._flip, "off", 0, step.seat, board.off[step.seat] + 1)) end
        if me and board.off[step.seat] == 0 then self:_React("cheer") end
    elseif board.points[m.to] == (step.seat == 1 and -1 or 1) then
        if not quiet then self:_PlayFx("dust", StonePos(self._flip, "point", m.to, step.seat, 1)) end
        self:_React(me and "cheer" or "wince")
        return true
    end
end
function R:_MotionBoard(M)
    local b = M.view
    if M.hit then b = A.BG_Logic.Copy(b); b.bar[M.hit.seat] = b.bar[M.hit.seat] - 1 end
    self:_DrawBoard(b, self._flip)
end
function R:_BeginStep(M)
    M.i, M.t = M.i + 1, 0
    local step = M.steps[M.i]
    local m, seat, before = step.move, step.seat, step.back or M.board
    M.after = step.back or A.BG_Logic.Step(M.board, seat, m)
    M.view = Without(before, seat, m.from)
    local full = step.back and M.board or M.after
    local source = StonePos(self._flip, m.from == 0 and "bar" or "point", m.from, seat, Count(before, seat, m.from, true))
    local target = StonePos(self._flip, m.to == 0 and "off" or "point", m.to, seat, Count(full, seat, m.to))
    M.from, M.to = step.back and target or source, step.back and source or target
    local f = self.flyers[1]
    SetArt(f.tex, STONES[seat]); Fly(f, M.from, M.to, 0, CFG.arc); f:Show()
    self:_MotionBoard(M)
end
function R:_EndStep(M)
    local step = M.steps[M.i]
    local m, seat, board = step.move, step.seat, M.board
    self.flyers[1]:Hide()
    if not step.back then self:_PlayLanding(board, M.after, seat) end
    if not step.back and self:_StepEffect(step, board) then
        local foe = 3 - seat
        M.hit = { seat = foe, t = 0, from = StonePos(self._flip, "point", m.to, foe, 1),
            to = StonePos(self._flip, "bar", 0, foe, M.after.bar[foe]) }
        local f = self.flyers[2]
        SetArt(f.tex, STONES[foe]); Fly(f, M.hit.from, M.hit.to, 0, CFG.arc); f:Show()
    end
    M.board, M.view = M.after, M.after
    if M.dice then
        for i, die in ipairs(M.dice) do if die == m.die and not M.used[i] then M.used[i] = true; break end end
        self:_DrawFoeDice(M)
    end
    if M.steps[M.i + 1] then self:_BeginStep(M) else self:_MotionBoard(M) end
end
function R:_Tick(dt)
    local M = self._motion
    if M.hit then
        M.hit.t = M.hit.t + dt
        Fly(self.flyers[2], M.hit.from, M.hit.to, M.hit.t / CFG.hit_t, CFG.arc)
        if M.hit.t >= CFG.hit_t then M.hit = nil; self.flyers[2]:Hide(); self:_MotionBoard(M) end
    end
    M.t = M.t + dt
    local step = M.steps[M.i]
    if step then
        Fly(self.flyers[1], M.from, M.to, M.t / step.time, step.back and 0 or CFG.arc)
        if M.t >= step.time then
            self:_EndStep(M)
            if not M.steps[M.i + 1] and M.t > 0 then M.i, M.t = M.i + 1, 0 end
        end
        return
    end
    if M.roll and M.t < CFG.roll_t then self:_Tumble(M.t); return end
    if M.hit or M.t < (M.tail or 0) then return end
    self:_FinishMotion(); self:Render()
end
--- Beendet die Bewegung sofort; das nächste Render zeigt den Endstand.
function R:_FinishMotion()
    local M = self._motion
    if not M then return end
    self._motion = nil
    A.GameLoop.StopAnimation(self.motionFrame)
    for _, f in ipairs(self.flyers) do f:Hide() end
    local board, seat = M.board, nil
    for i = math.max(1, M.i), #M.steps do
        local step = M.steps[i]
        if not step.back then self:_StepEffect(step, board, true); board, seat = A.BG_Logic.Step(board, step.seat, step.move), step.seat end
    end
    if seat then self:_PlayLanding(M.board, board, seat) end
    for _, b in ipairs(self.dice) do b.tex:SetRotation(0) end
end
function R:_Skip() if self._motion then self:_FinishMotion(); self:Render() end end
function R:_StopMotion()
    soundGuard:Cancel()
    self._motion, self._shown = nil, nil
    A.GameLoop.StopAnimation(self.motionFrame)
    for _, f in ipairs(self.flyers) do f:Hide() end
    for _, f in pairs(self.fx) do A.GameLoop.StopAnimation(f); f:Hide() end
    for _, b in ipairs(self.dice) do b.tex:SetRotation(0) end
    if self._reaction then A.GameLoop.StopAnimation(self.hostFrame) end
    self._reaction, self._endMood = nil, nil
    self:_UpdateMood()
end
--- Was sich seit der letzten Anzeige bewegt hat. Ohne bekannten Weg: nil, das Brett springt.
function R:_Plan(old, v)
    local e, s, steps, plan = Engine(), v.pub, {}, {}
    if s.revision == old.revision then
        if #v.draft == #old.draft + 1 then
            steps[1] = { move = v.draft[#v.draft], seat = s.turn, time = CFG.move_t }
        elseif #v.draft == #old.draft - 1 then
            steps[1] = { move = old.draft[#old.draft], seat = s.turn, time = CFG.undo_t, back = v.board }
        end
    elseif s.revision == old.revision + 1 then
        if old.phase ~= "move" then plan.roll = #s.dice > 0
        elseif #old.draft == 0 and not e.SameBoard(old.board, v.board) then
            for i, m in ipairs(e:StepsTo(old.revision, v.board) or {}) do
                steps[i] = { move = m, seat = old.turn, time = CFG.foe_t }
            end
            if steps[1] then plan.dice, plan.used = old.dice, {} else self:_PlayLanding(old.board, v.board, old.turn) end
        end
    end
    if s.winner ~= 0 and not v.mp and not e._dialogShown then plan.tail = CFG.result_t end
    if not steps[1] and not plan.roll and not plan.tail then return nil end
    plan.steps, plan.i, plan.t, plan.board, plan.view = steps, 0, 0, old.board, old.board
    return plan
end
--- Vergleicht mit der letzten Anzeige und startet bei Bedarf eine Bewegung.
function R:_Follow(v)
    local e, s, old = Engine(), v.pub, self._shown
    local key = v.mp and e.match or e.public
    if old and old.key ~= key then self:_StopMotion(); old = nil end
    if old and old.revision == s.revision and #old.draft == #v.draft then return end
    self:_FinishMotion()
    self._flip, self._me = v.mp and v.seat == 2 or false, v.seat
    local plan = old and self:_Plan(old, v)
    local draft, dice = {}, {}
    for i, m in ipairs(v.draft) do draft[i] = m end
    for i, d in ipairs(s.dice) do dice[i] = d end
    self._live = old and s.revision == old.revision + 1    -- dabei gewesen, nicht erst geladen oder wiederverbunden
    self._shown = { key = key, revision = s.revision, phase = s.phase, turn = s.turn, draft = draft, dice = dice,
        board = A.BG_Logic.Copy(v.board) }
    if not plan then return end
    self._motion = plan
    if plan.roll then self:_Play("roll") end
    if plan.steps[1] then self:_BeginStep(plan) else plan.i = 1; self:_DrawBoard(plan.roll and plan.board or v.board, self._flip) end
    A.GameLoop.Animate(self.motionFrame, function(dt) self:_Tick(dt) end)
end
local function Ring(button, name, size, x, y, alpha)
    local ring = button.ring
    SetArt(ring, name); ring:SetSize(size, size); ring:SetAlpha(alpha or 1)
    Place(ring, R.board, x, y); ring:Show()
end
--- Steine und Ablage; mit v auch die Zeichen für ziehbare Steine und Ziele.
function R:_DrawBoard(board, flip, v)
    local sources, targets = {}, {}
    local turn = v and v.pub.turn
    local active = v and v.canAct
    if active then
        for _,m in ipairs(v.moves) do
            sources[m.from]=true
            if m.from==self._selected and (not self._die or m.die==self._die) then targets[m.to]=true end
        end
    end
    local used=0
    local function Stone(seat,x,y,order,size)
        used=used+1
        local tex=self.checkers[used]
        SetArt(tex,STONES[seat]); tex:SetVertexColor(1,1,1); tex:SetSize(size,size)
        tex:SetDrawLayer("ARTWORK",order-8); Place(tex,self.board,x,y); tex:Show()
    end
    for slot,b in ipairs(self.points) do
        local top,col=slot<=12,(slot-1)%12
        local point=top and (13+col) or (12-col)
        if flip then point=25-point end
        b._point=point; b._number:SetText(point)
        local count,seat=math.abs(board.points[point]),board.points[point]>0 and 1 or 2
        local x=SlotPos(slot)+CFG.pitch/2
        local selected=active and self._selected==point
        local y
        for i=1,count do
            y=StackY(top,i,count,CFG.stone)
            if selected and i==count then y=y-CFG.raise end
            Stone(seat,x,y,i,CFG.stone)
        end
        self.counts[slot]:SetText(count>5 and tostring(count) or "")
        if count>5 then Place(self.counts[slot],self.board,x,y) end
        b.ring:Hide()
        if targets[point] then
            if count==1 and seat~=turn then Ring(b,"bgm_target_hit",CFG.target_hit,x,y)
            else Ring(b,"bgm_target",CFG.target,x,StackY(top,count+1,count+1,CFG.stone)) end
        elseif selected then Ring(b,"bgm_ring",CFG.ring,x,y)
        elseif sources[point] then Ring(b,"bgm_ring",CFG.ring,x,y,0.45) end
    end
    self.barButton.ring:Hide()
    for seat=1,2 do
        local top=(seat==1)==flip
        local count,x,y=board.bar[seat],CFG.bar_x+CFG.bar_w/2,nil
        for i=1,count do y=StackY(top,i,count,CFG.bar_stone); Stone(seat,x,y,i,CFG.bar_stone) end
        self.barCounts[seat]:SetText(count>5 and tostring(count) or "")
        if count>5 then Place(self.barCounts[seat],self.board,x,y) end
        if y and seat==turn and sources[0] then Ring(self.barButton,"bgm_ring",CFG.ring_bar,x,y,self._selected==0 and 1 or 0.45) end
    end
    local loc=Loc()
    for side=1,2 do
        local seat=flip and 3-side or side
        local b=self.offButtons[side]
        b._seat=seat
        b._hint=string.format(loc.off_hint,loc["player_"..seat],loc["home_"..seat])
        self.offTexts[side]:SetText(board.off[seat].."/15")
        b.glow:SetShown(targets[0]==true and seat==turn)
        for i=1,board.off[seat] do
            used=used+1
            local tex,off=self.checkers[used],CFG.edge+3+CFG.off_h*(i-0.5)
            SetArt(tex,OFF_STONES[seat]); tex:SetVertexColor(1,1,1)
            tex:SetSize(CFG.off_w,CFG.off_h); tex:SetDrawLayer("ARTWORK",0)
            Place(tex,self.board,CFG.tray_x+CFG.tray_w/2,side==1 and CFG.board_h-off or off); tex:Show()
        end
    end
    for i=used+1,30 do self.checkers[i]:Hide() end
end
local function Shade(b, on)
    local shade=on and 1 or 0.38
    b.tex:SetVertexColor(shade,shade,shade)
end
--- Würfel des Gegners: liegen bis zum letzten Schritt und werden einer nach dem anderen dunkel.
function R:_DrawFoeDice(M)
    for i,b in ipairs(self.dice) do
        b:SetShown(M.dice[i]~=nil)
        if M.dice[i] then
            SetArt(b.tex,"bgm_die_"..M.dice[i]); Shade(b,not M.used[i]); b:Disable(); b.mark:Hide(); b.badge:Hide()
        end
    end
end
--- Rollen: Die Seiten dazwischen sind Schmuck, am Ende zeichnet _DrawDice die Zahl der Logik.
function R:_Tumble(t)
    local face=math.floor(t/0.06)
    local left=1-t/CFG.roll_t
    for i,b in ipairs(self.dice) do
        if b:IsShown() then SetArt(b.tex,"bgm_die_"..((face*(i+1)+i)%6+1)) end
        b.tex:SetRotation(left*(i%2==0 and -5 or 5))
    end
end
function R:_DrawDice(v, remaining)
    local s=v.pub
    local tie=s.phase=="opening" and #s.dice==2
    for i,b in ipairs(self.dice) do
        local die=s.dice[i]
        b:SetShown(die~=nil)
        if die then
            local available=(remaining[die] or 0)>0
            remaining[die]=math.max(0,(remaining[die] or 0)-1)
            b._die=die; SetArt(b.tex,"bgm_die_"..die)
            Shade(b,available or tie)
            if available and v.canAct and s.phase=="move" then b:Enable() else b:Disable() end
            b.mark:SetShown(available and self._die==die)
            b.badge:SetShown(tie)
            if tie then SetArt(b.badge,STONES[i]) end
        end
    end
end
--- Meldung und Hinweis für die Kopfzeile.
function R:_Status(v)
    local loc,s=Loc(),v.pub
    local actor=loc["player_"..(s.phase=="opening" and 1 or s.turn)]
    if s.phase=="over" then return string.format(loc.victory,loc["player_"..s.winner]),loc["win_"..s.pointsWon]
    elseif v.computing then return loc.computing
    elseif v.pending then return loc.sending
    -- Unbekannte Codes (z. B. Abbruchgründe aus dem Mehrspieler) nicht roh anzeigen (PLAN_AUDIT_2026-11-22, M-11).
    elseif v.notice then return loc[v.notice] or loc.aborted end
    local rolls
    if s.phase=="opening" and #s.dice==2 then
        rolls=loc.player_1..": "..s.dice[1].."  ·  "..loc.player_2..": "..s.dice[2]
    end
    if not v.canAct then return string.format(loc.waiting,actor),rolls
    elseif s.phase=="opening" then return rolls and loc.tie or loc.opening,rolls
    elseif s.phase=="roll" then return string.format(loc.roll,actor)
    elseif v.complete then return v.draftCount==0 and loc.blocked or loc.confirm end
    return v.board.bar[s.turn]>0 and loc.bar_first or A.BG_Logic.AllHome(v.board,s.turn) and loc.home_ready or loc.select,
        v.draftCount>0 and loc.preview_hint or #s.dice==4 and loc.doubles_hint or loc.usage_hint
end
function R:Render()
    if not self.frame or not self.start then return end
    local e,loc=Engine(),Loc()
    local v=e:GetView()
    local active=v.state=="PLAYING" or v.state=="FINISHED"
    local slots=self.slots:IsShown() and not active
    if active then self.slots:Hide() end
    self.state=v.state
    self.board:SetShown(active); self.panel:SetShown(active)
    if not active then self:_StopMotion() end
    self:_ShowHost(active and "game" or slots and "hidden" or "idle")
    self._logo:SetShown(not active and not slots)
    self.difficulty:SetShown(not v.mp)
    self.sync:SetShown(v.mp and active and not v.isHost)
    self.difficulty:RefreshDisplay()
    self.difficulty:SetEnabled(not active and not v.mp)
    self.start:SetLabel(active and (v.mp and loc.btn_exit or loc.btn_save) or (slots and loc.btn_back or loc.btn_start))
    if not active then
        UI.HideResultDialog(self.canvas)
        self.status:SetText("Backgammon"); self.hint:SetText(loc.subtitle)
        self._selected,self._die=nil,nil; return
    end
    local s,board=v.pub,v.board
    if self._revision~=s.revision then self._selected,self._die,self._revision=nil,nil,s.revision end
    SetArt(self.boardTex,A.BG_Settings:Get("theme")=="midnight" and "bgm_board_midnight" or "bgm_board_walnut")
    for seat,plate in ipairs(self.plates) do
        local name=loc["player_"..seat]
        if seat==v.seat then name=string.format(loc.you,name) end
        self["hudText"..seat]:SetText(string.format(loc.pip,name,A.BG_Logic.Pips(board,seat)))
        local turn=s.phase~="opening" and s.phase~="over" and s.turn==seat
        local color=turn and GOLD or BRASS
        plate:SetBackdropBorderColor(color[1],color[2],color[3],turn and 1 or 0.45)
    end
    self.hudTurnText:SetText(string.format(loc.turn,s.turnNo,v.mp and loc.multiplayer or loc["difficulty_"..v.difficulty]))
    local remaining={}
    for _,d in ipairs(v.remaining) do remaining[d]=(remaining[d] or 0)+1 end
    if self._die and not remaining[self._die] then self._die=nil end
    if self._selected then
        local possible=false
        for _,m in ipairs(v.moves) do if m.from==self._selected then possible=true end end
        if not possible then self._selected=nil end
    end
    self:_Follow(v)
    local M=self._motion
    if not M then self:_DrawBoard(board,self._flip,v) end
    if M and M.dice and M.steps[M.i] then self:_DrawFoeDice(M) else self:_DrawDice(v,remaining) end
    if M and M.roll then self:_Tumble(M.t) end
    self._endMood=s.winner~=0 and not M and (s.winner==v.seat and "cheer" or "wince") or nil
    self:_UpdateMood()
    local status,hint=self:_Status(v)
    self.status:SetText(status); self.hint:SetText(hint or "")
    self.action:SetLabel(s.phase=="move" and (v.complete and v.draftCount==0 and loc.btn_pass or loc.btn_confirm) or loc.btn_roll)
    Enabled(self.action,v.canAct and (s.phase=="roll" or s.phase=="opening" or v.complete))
    Enabled(self.undo,v.canAct and v.draftCount>0)
    if s.winner~=0 and v.state=="FINISHED" and e._resultEmitted and not e._dialogShown and (v.mp or not M) and self.frame:IsShown() then
        e._dialogShown=true; self:ShowGameOver(v)
        if self._live then self:_PlayResult(s.winner==v.seat) end
    end
end
function R:ShowGameOver(v)
    local loc,e=Loc(),Engine()
    local won=v.pub.winner==v.seat
    local lines={loc["win_"..v.pub.pointsWon]}
    UI.ShowArcadeResult(self.canvas,{gameId="BACKGAMMON",L=loc,
        difficulty=v.difficulty,
        xp=not v.mp and (e.resultData and e.resultData.awardedXP or 0) or nil,
        gold=not v.mp and (e.resultData and e.resultData.awardedGold or 0) or nil,
        isCurrent=function() return e.state=="FINISHED" and e:Board()==v.pub end,
        title=string.format(loc.victory,loc["player_"..v.pub.winner]),
        result=won and "WIN" or "LOSS",lines=lines,hideHighscore=true,
        onRetry=function()
            if v.mp then
                local Shell = ArcadiaNexus.MatchShell
                if Shell and Shell.Rematch then Shell.Rematch("BACKGAMMON") end
            else
                e:StartGame({slot=e.slot,difficulty=v.difficulty})
            end
        end,
        onExit=function() e:StopGame() end,
    })
end
function R:RequestExit()
    local e=Engine()
    if e.mode~="solo" then
        local Shell=A.MatchShell
        if Shell and Shell.ShowEndRoundConfirm then
            Shell.ShowEndRoundConfirm(function() e:SaveAndPause(); e:StopGame() end,self.canvas)
        end
        return
    end
    e:SaveAndPause()
    self:ShowDiscardedDraftNotice()
end
--- Hinweis auf verworfene Vorschau-Schritte. Engine:SaveAndPause setzt _discardedDraft;
--- gilt für den Spielknopf und das gemeinsame Verlassen (GameRegistry → EnterIdleState).
function R:ShowDiscardedDraftNotice()
    local e=Engine()
    if not e._discardedDraft then return end
    e._discardedDraft=nil
    if UI.ShowChoicePopup and self.frame:IsShown() then
        UI.ShowChoicePopup({parent=self.canvas,title=Loc().saved_title,body=Loc().saved_preview,
            buttons={{label=Loc().btn_back,onClick=function() UI.HideChoicePopup(self.canvas) end}}})
    end
end
function R:EnterIdleState() self:Render(); self:ShowDiscardedDraftNotice() end
A.RegisterGame({ save = { slots = 3 },id="BACKGAMMON",label="Backgammon",renderer="BG_Renderer",engine="BG_Engine",
    container="_bgContainer",category="STRATEGIE",matchSeats=2,matchProto=A.BG_Logic.GAME_PROTO,logo=LOGO_ASSET,xp=10})
