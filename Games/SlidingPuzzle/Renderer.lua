--[[
    ArcadiaNexus
    Games/SlidingPuzzle/Renderer.lua
    Mosaic of Azeroth: Steinmetzwerkstatt (docs/GDD/SlidingPuzzle/01_GDD.md)

    Aufbau von hinten nach vorn: Werkstatt mit Steinfassung und Schildern (moa_workshop), Mörtelbett, freies Feld, Platten aus
    Bildausschnitt, Kante, Mausrand und Plakette, Zielbild, Glanz, Staub, Steinmetzin, Rahmen mit Kopfzeile. Das Vorschaufenster
    und die Dialoge liegen darüber.

    Gleiten und Lösen laufen über den Loop `presentation`, der Staub über GameLoop.Animate auf eigenen Frames.
    CancelPresentation räumt beides ab. Gebucht und gezählt wird in der Engine, hier entsteht nur Anzeige.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.SLP_Renderer = {}
local R = ArcadiaNexus.SLP_Renderer

local Animate, StopAnimation = ArcadiaNexus.GameLoop.Animate, ArcadiaNexus.GameLoop.StopAnimation

local CFG = {
    -- Öffnung des Fensters auf der Leinwand, alle Lagen darunter gelten in der Öffnung
    canvas_w     = 600,
    canvas_h     = 498,
    field_x      = 20,
    field_y      = 36,
    field_w      = 560,
    field_h      = 436,
    board_x      = 8,
    board_y      = 8,
    board        = 420,           -- durch 3, 4 und 5 teilbar
    joint        = 1,             -- so viel Mörtel bleibt an jeder Plattenseite frei
    tag          = 24,            -- Plakette mit der Kachelnummer
    tag_ofs      = 8,
    sign_x       = 498,           -- Schilder und Knopf: Mitte
    moves_y      = 28,
    time_y       = 74,
    preview_x    = 438,           -- Startlage des Vorschaufensters, Ecke oben links
    preview_y    = 130,
    btn_y        = 112,
    btn_prev_w   = 116,
    btn_prev_h   = 28,
    figure_x     = 438,           -- Steinmetzin: Ecke oben links, die Sohlen stehen bei y 429
    figure_y     = 314,
    figure       = 120,
    head_y       = 235,           -- Mitte der Kopfzeile, ab Mitte der Leinwand
    logo         = 340,
    frame_w      = 620,
    frame_h      = 514,

    preview_w=160, preview_header=24, preview_min=96, preview_grip=18,
    preview_chrome_inset=5,
    preview_edge=6, preview_top=30, preview_corner=32,  -- gemalter Rahmen: Rand, Kopf, feste Ecken

    slide_duration = 0.16,        -- wie die Frist in der Engine
    slide_stick    = 0.2,         -- Anteil, in dem die Platte noch haftet
    dust_time      = 0.25,
    dust_max       = 3,
    drop_time      = 0.25,        -- letzte Platte fällt ein
    drop_scale     = 1.35,
    shine_time     = 0.6,
    shine_size     = 700,         -- größer als das Brett, damit die Enden des Streifens nie zu sehen sind
    shine_alpha    = 0.35,        -- mehr überstrahlt helle Motive
    win_time       = 1.3,         -- die Engine öffnet den Dialog spätestens nach 1,5 s
}

local DUST_SIZE = { [3] = 56, [4] = 50, [5] = 44 }
-- So viele Züge ohne neuen Tiefstand der Entfernung, bis die Steinmetzin ratlos wird (Konzept §6)
local PUZZLED_AFTER = { [3] = 20, [4] = 40, [5] = 60 }

local ASSET   = "Interface\\AddOns\\ArcadiaNexus\\Games\\SlidingPuzzle\\assets\\"
local LOGO    = ASSET .. "moa_logo"
local FONT    = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local PRELOAD = { "moa_mason_happy", "moa_mason_puzzled", "moa_tile_edge", "moa_tile_hover", "moa_number", "moa_slot", "moa_fx_dust", "moa_fx_shine",
    "moa_preview_frame" }

local NUM_IMAGES = 19
local IMAGE_PATH = "Interface\\AddOns\\ArcadiaNexus\\Shared\\Puzzle\\"

R.frame          = nil
R._canvas        = nil
R._fieldFrame    = nil
R._borderFrame   = nil
R._logoTex       = nil
R.gridFrame      = nil
R.tileFrames     = {}   -- [pos] = Frame
R.hud            = {}
R._startBtn      = nil
R.shuffleBtn     = nil
R._controlsFrame = nil
R._cols          = 3
R._imageIdx      = 1
R._imagePath     = IMAGE_PATH .. "01"
R._revealFrame   = nil
R._previewFrame  = nil
R._previewTex    = nil
R._dust          = {}

local presentation = ArcadiaNexus.GameLoop.Create("ArcadiaNexus_Mosaic_Presentation")

local function Text() return ArcadiaNexus.GetLocaleTable("MOSAICOFAZEROTH") end

local function SetArt(tex, name) tex:SetTexture(ASSET .. name, "CLAMP", "CLAMP", "TRILINEAR") end

local function Art(parent, layer, name, sub)
    local tex = parent:CreateTexture(nil, layer, nil, sub)
    if name then SetArt(tex, name) end
    return tex
end

-- Die Dateien heißen 01 bis 09 und 010 bis 019
local function GetImagePath(idx) return IMAGE_PATH .. "0" .. idx end

-- ============================================================
-- PLATTEN
-- ============================================================
local function CreateTilePool()
    local poolParentRef = nil
    return ArcadiaNexus.UI.FramePool.New({
        name = "SlidingPuzzle.Tiles",
        create = function(poolParent)
            poolParentRef = poolParent
            local f = CreateFrame("Button", nil, poolParent)
            f._tex = f:CreateTexture(nil, "ARTWORK", nil, 0)
            f._edge = Art(f, "ARTWORK", "moa_tile_edge", 1)
            f._hover = Art(f, "ARTWORK", "moa_tile_hover", 2)
            for _, tex in ipairs({ f._tex, f._edge, f._hover }) do
                tex:SetPoint("TOPLEFT", f, "TOPLEFT", CFG.joint, -CFG.joint)
                tex:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -CFG.joint, CFG.joint)
            end
            f._hover:Hide()
            f._tag = Art(f, "ARTWORK", "moa_number", 3)
            f._tag:SetSize(CFG.tag, CFG.tag)
            f._tag:SetPoint("TOPLEFT", f, "TOPLEFT", CFG.tag_ofs, -CFG.tag_ofs)
            f._number = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            f._number:SetFont(FONT, 12, "")
            f._number:SetShadowOffset(0, 0)
            f._number:SetPoint("CENTER", f._tag, "CENTER", 0, 0)
            f._number:SetTextColor(0.141, 0.078, 0.031)
            f:RegisterForClicks("LeftButtonUp")
            return f
        end,
        onRelease = function(f)
            f:Hide()
            f:ClearAllPoints()
            f:SetScript("OnClick", nil)
            f:SetScript("OnEnter", nil)
            f:SetScript("OnLeave", nil)
            f._tilePos, f._tileID = nil, nil
            f._tex:SetTexture(nil)
            f._hover:Hide()
            if poolParentRef then f:SetParent(poolParentRef) end
        end,
    })
end

-- Alle Bilder als Dropdown-Optionen (0 = Zufällig)
local function BuildImageOptions()
    local L = Text()
    local opts = {
        { label = L and L.img_random or "Zufällig", key = 0 },
    }
    for i = 1, NUM_IMAGES do
        opts[#opts + 1] = { label = (L and L.img_prefix or "Bild ") .. i, key = i }
    end
    return opts
end

-- ============================================================
-- FENSTER
-- ============================================================
function R:CreateMainFrame()
    if self.frame then return end
    local gamesPanel = ArcadiaNexus.UI.Hub.GetGamesPanel()
    local viewport = ArcadiaNexus.UI.CreateGameViewport(gamesPanel, {
        outerName = "ArcadiaNexus_SLP_Container",
        designW   = CFG.canvas_w,
        designH   = CFG.canvas_h,
    })
    local f = viewport.outer
    f:Hide()
    self.frame = f
    self._canvas = viewport.canvas
    _G.ArcadiaNexus._slpContainer = f

    f:SetScript("OnHide", function()
        local E=ArcadiaNexus.SLP_Engine
        if not E._sessionId and (E.state=="WIN" or E.state=="RESULT_PENDING") then E:StopGame() end
        if E.state=="SLOT_MENU" then E:StopGame() end
        R:CancelPresentation()
        ArcadiaNexus.GameSession:HandleRendererHide("MOSAICOFAZEROTH", ArcadiaNexus.SLP_Engine, function(E)
            if E.state ~= "IDLE" then
                E:SaveAndPause()
            end
        end)
        R:_SetMood("check")
    end)
end

function R:_CreateFieldFrame()
    if self._fieldFrame then return end
    local field = CreateFrame("Frame", nil, self._canvas)
    field:SetSize(CFG.field_w, CFG.field_h)
    field:SetPoint("TOPLEFT", self._canvas, "TOPLEFT", CFG.field_x, -CFG.field_y)
    self._fieldFrame = field

    -- Vorab laden: Alle Bilder liegen einmal verdeckt hinter der deckenden Werkstatt, so wartet kein Wechsel auf eine Datei.
    for _, name in ipairs(PRELOAD) do
        local tex = Art(field, "BACKGROUND", name, -8)
        tex:SetSize(64, 64)
        tex:SetPoint("CENTER", field, "CENTER", 0, 0)
    end
    Art(field, "BACKGROUND", "moa_workshop", 0):SetAllPoints(field)

    -- Das Mörtelbett bleibt immer liegen: im Leerlauf unter dem Logo, im Spiel in den Fugen und im freien Feld
    local mortar = Art(field, "BACKGROUND", "moa_mortar", 1)
    mortar:SetSize(CFG.board, CFG.board)
    mortar:SetPoint("TOPLEFT", field, "TOPLEFT", CFG.board_x, -CFG.board_y)

    self._logoTex = ArcadiaNexus.UI.CreateGameLogo(field, LOGO, {
        w = CFG.logo, h = CFG.logo, x = CFG.board_x + CFG.board / 2 - CFG.field_w / 2,
        y = CFG.field_h / 2 - CFG.board_y - CFG.board / 2,
    })

    -- Ankerpunkt für die Startlage des Vorschaufensters; es selbst hängt am äußeren Fenster
    local spot = CreateFrame("Frame", nil, field)
    spot:SetSize(1, 1)
    spot:SetPoint("TOPLEFT", field, "TOPLEFT", CFG.preview_x, -CFG.preview_y)
    self._previewSpot = spot
end

--- Gemalter Rahmen um das ganze Fenster. Die Kopfzeile steht auf der Schieferplatte im oberen Band.
function R:_CreateBorderFrame()
    if self._borderFrame then return end
    local canvas = self._canvas
    local bf = CreateFrame("Frame", nil, canvas)
    bf:SetSize(CFG.frame_w, CFG.frame_h)
    bf:SetPoint("CENTER", canvas, "CENTER", 0, 0)
    bf:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 12)
    self._borderFrame = bf

    Art(bf, "ARTWORK", "moa_frame"):SetAllPoints(bf)

    self._headFS = bf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    self._headFS:SetPoint("CENTER", canvas, "CENTER", 0, CFG.head_y)
    self._headFS:SetWidth(CFG.field_w)
end

--- Das Brett mit dem freien Feld. Beim Gleiten gibt es kurz zwei: das alte wird überdeckt, das neue blendet ein.
function R:_CreateGridFrame()
    if self.gridFrame then return end
    local field = self._fieldFrame
    local gf = CreateFrame("Frame", nil, field)
    gf:SetSize(CFG.board, CFG.board)
    gf:SetPoint("TOPLEFT", field, "TOPLEFT", CFG.board_x, -CFG.board_y)
    gf:SetFrameLevel(field:GetFrameLevel() + 1)
    self.gridFrame = gf
    self._slots = { Art(gf, "BACKGROUND", "moa_slot"), Art(gf, "BACKGROUND", "moa_slot") }
    for _, slot in ipairs(self._slots) do slot:Hide() end
end

--- Die Schilder sind in der Werkstatt gemalt, hier kommt nur die Schrift darauf.
function R:_CreateHUD()
    for key, y in pairs({ movesVal = CFG.moves_y, timeVal = CFG.time_y }) do
        local fs = self._fieldFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        fs:SetPoint("CENTER", self._fieldFrame, "TOPLEFT", CFG.sign_x, -y)
        fs:SetTextColor(0.941, 0.851, 0.627)
        fs:Hide()
        self.hud[key] = fs
    end
end

-- ============================================================
-- STEINMETZIN
-- ============================================================
function R:_CreateFigure()
    if self._figureFrame then return end
    local field = self._fieldFrame
    local f = CreateFrame("Frame", nil, field)
    f:SetSize(CFG.figure, CFG.figure)
    f:SetPoint("TOPLEFT", field, "TOPLEFT", CFG.figure_x, -CFG.figure_y)
    f:SetFrameLevel(field:GetFrameLevel() + 2)
    self._figureFrame = f
    self._figure = Art(f, "ARTWORK")
    self._figure:SetAllPoints(f)
    self:_SetMood("check")
end

function R:_SetMood(mood)
    if not self._figure or mood == self._mood then return end
    self._mood = mood
    SetArt(self._figure, "moa_mason_" .. mood)
end

--- So viele Felder sind alle Platten zusammen von ihrem Ziel entfernt.
local function Distance(board, cols)
    local sum = 0
    for pos = 1, cols * cols do
        local id = board[pos]
        if id and id ~= 0 then
            sum = sum + math.abs((pos - 1) % cols - (id - 1) % cols)
                + math.abs(math.floor((pos - 1) / cols) - math.floor((id - 1) / cols))
        end
    end
    return sum
end

function R:_ResetProgress()
    self._bestDistance, self._stale = Distance(ArcadiaNexus.SLP_Logic.board, self._cols), 0
    self:_SetMood("check")
end

--- Fortschritt ist ein neuer Tiefstand in dieser Partie; gespeichert wird davon nichts.
function R:_TrackProgress()
    local now = Distance(ArcadiaNexus.SLP_Logic.board, self._cols)
    if now < (self._bestDistance or math.huge) then
        self._bestDistance, self._stale = now, 0
        self:_SetMood("check")
        return
    end
    self._stale = (self._stale or 0) + 1
    if self._stale >= PUZZLED_AFTER[self._cols] then self:_SetMood("puzzled") end
end

-- ============================================================
-- LEISTE UNTER DEM FENSTER
-- ============================================================
function R:_CreateControls()
    if self._startBtn then return end

    local L  = ArcadiaNexus.GetLocaleTable("MOSAICOFAZEROTH")
    local UI = ArcadiaNexus.UI
    local S  = ArcadiaNexus.SLP_Settings

    local dd_w  = 120
    local dd_gap = 10
    local btn_w = 144
    local btn_h = 32

    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    local cf = bar.frame
    self._controlsFrame = cf

    local diffOptions = {
        { label = L and L.diff_easy   or "Einfach", key = "easy"   },
        { label = L and L.diff_medium or "Normal",  key = "medium" },
        { label = L and L.diff_hard   or "Schwer",  key = "hard"   },
    }
    self._diffOptions=diffOptions
    self._imageOptions=BuildImageOptions()

    local pair = CreateFrame("Frame", nil, cf)
    pair:SetSize(dd_w * 2 + dd_gap, btn_h)
    pair:SetPoint("CENTER", cf, "CENTER", bar.segX[1], bar.y.dropdownOfs)

    local ddDiffAnchor = CreateFrame("Frame", nil, pair)
    ddDiffAnchor:SetSize(dd_w, btn_h)
    ddDiffAnchor:SetPoint("LEFT", pair, "LEFT", 0, 0)
    self._diffDropdown=UI.CreateSimpleDropdown(ddDiffAnchor, 0, 0, dd_w, "",
        diffOptions,
        function() local E=ArcadiaNexus.SLP_Engine; return E:IsConfigLocked() and E._difficulty or ArcadiaNexus.SLP_Settings:Get("difficulty") end,
        function(val) ArcadiaNexus.SLP_Settings:Set("difficulty", val) end
    )

    local ddImgAnchor = CreateFrame("Frame", nil, pair)
    ddImgAnchor:SetSize(dd_w, btn_h)
    ddImgAnchor:SetPoint("RIGHT", pair, "RIGHT", 0, 0)
    self._imageDropdown=UI.CreateSimpleDropdown(ddImgAnchor, 0, 0, dd_w, "",
        self._imageOptions,
        function() local E=ArcadiaNexus.SLP_Engine; return E:IsConfigLocked() and E._imageIdx or ArcadiaNexus.SLP_Settings:Get("imageIndex") end,
        function(val) ArcadiaNexus.SLP_Settings:Set("imageIndex", val) end
    )

    local startBtn = UI.CreateArcadiaButton(cf,
        L and L.btn_start or "Spiel starten", btn_w, btn_h)
    startBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[2], bar.y.button)
    startBtn:SetScript("OnClick", function()
        local E = ArcadiaNexus.SLP_Engine
        if E.state=="IDLE" then E:ShowSlots()
        elseif E.state=="INTRO" then E:SkipIntro()
        else E:SaveAndPause() end
    end)
    self._startBtn = startBtn

    local chkHolder, chk = UI.CreateBarCheckbox(cf, L and L.lbl_timer or "Timer", { w = 110, h = 36, size = 20 })
    chkHolder:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[3], bar.y.checkbox)
    chk:SetScript("OnShow", function()
        chk:SetChecked(S:Get("timerEnabled"))
    end)
    chk:SetScript("OnClick", function()
        if S then S:Set("timerEnabled", chk:GetChecked()) end
        R:UpdateHUD()
    end)
    self._timerChk = chk

    -- Knopf „Vorschau“ an der Werkstattwand unter den Schildern
    local shuffleBtn = UI.CreateArcadiaButton(self._fieldFrame,
        L and L.btn_preview or "Preview", CFG.btn_prev_w, CFG.btn_prev_h)
    shuffleBtn:SetPoint("CENTER", self._fieldFrame, "TOPLEFT", CFG.sign_x, -CFG.btn_y)
    shuffleBtn:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 3)
    shuffleBtn:SetScript("OnClick", function()
        local E = ArcadiaNexus.SLP_Engine
        if E.state=="PLAYING" or E.state=="SLIDING" then R:ToggleReference() end
    end)
    self.shuffleBtn = shuffleBtn
    shuffleBtn:SetScript("OnEnter",function()
        local loc=ArcadiaNexus.GetLocaleTable("MOSAICOFAZEROTH")
        ArcadiaNexus.UI.ShowFrameTooltip(shuffleBtn,R._referenceFrame and R._referenceFrame:IsShown() and loc.preview_hide or loc.preview_show,loc.preview_tip)
    end)
    shuffleBtn:SetScript("OnLeave",function() ArcadiaNexus.UI.HideFrameTooltip() end)
end

-- ============================================================
-- STARTBILD
-- ============================================================

--- Das ganze Bild liegt über den Platten und blendet aus, so tauchen die Fugen darin auf.
function R:_EnsurePreviewFrame()
    if self._previewFrame then return end
    local pf = CreateFrame("Frame", nil, self._fieldFrame)
    pf:SetAllPoints(self.gridFrame)
    pf:SetFrameLevel(self.gridFrame:GetFrameLevel() + 6)
    pf:SetAlpha(0)
    pf:Hide()
    local tex = pf:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints(pf)
    self._previewFrame = pf
    self._previewTex   = tex
end

function R:ShowPreview(imagePath)
    self:_EnsurePreviewFrame()
    self._previewTex:SetTexture(imagePath)
    self._previewFrame:SetAlpha(1)
    self._previewFrame:Show()
end

function R:_HidePreview()
    if self._previewFrame then
        self._previewFrame:Hide()
        self._previewFrame:SetAlpha(0)
    end
end

function R:_GetTileOffset(pos)
    local size = CFG.board / self._cols
    return (pos - 1) % self._cols * size, -math.floor((pos - 1) / self._cols) * size
end

function R:_PlaceTile(f, x, y)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", self.gridFrame, "TOPLEFT", x, y)
end

--- Innenschatten des freien Felds; das zweite Feld gibt es nur während des Gleitens.
function R:_PlaceSlot(index, pos, alpha)
    local slot = self._slots[index]
    slot:SetShown(pos ~= nil)
    if not pos then return end
    local size, x, y = CFG.board / self._cols, self:_GetTileOffset(pos)
    slot:ClearAllPoints()
    slot:SetPoint("TOPLEFT", self.gridFrame, "TOPLEFT", x, y)
    slot:SetSize(size, size)
    slot:SetAlpha(alpha or 1)
end

function R:_SwapTilePositions(a, b)
    local fa, fb = self.tileFrames[a], self.tileFrames[b]
    self:_PlaceTile(fa, self:_GetTileOffset(b))
    self:_PlaceTile(fb, self:_GetTileOffset(a))
    self.tileFrames[a], self.tileFrames[b] = fb, fa
end

function R:StartIntroSequence(cols,img,history,done)
    self:CancelPresentation()
    local goal=ArcadiaNexus.SLP_Logic:GoalBoard(cols)
    self:_PaintBoard(goal); self:ShowPreview(self._imagePath)
    local elapsed,index,splitSound=0,1,false
    local run,rev=ArcadiaNexus.SLP_Engine._runId,ArcadiaNexus.SLP_Engine._revision
    presentation:Start(function(dt)
        local E=ArcadiaNexus.SLP_Engine
        if E._runId~=run or E._revision~=rev or E.state~="INTRO" then R:CancelPresentation(); return end
        elapsed=elapsed+dt
        if elapsed<1 then return end
        if not splitSound then E:PlayEffect("soundOnMove",SOUNDKIT and SOUNDKIT.UI_ACHIEVEMENT_TOAST_SPARK); splitSound=true end
        if elapsed<1.4 then R._previewFrame:SetAlpha(1-(elapsed-1)/.4); return end
        R:_HidePreview()
        local target=math.min(#history,math.floor((elapsed-1.4)/.75*#history)+1)
        local work=0
        while index<=target and work<16 do
            local m=history[index]; R:_SwapTilePositions(m.tilePos,m.emptyPos); R:_PlaceSlot(1,m.tilePos); index=index+1; work=work+1
        end
        if index>#history then presentation:Stop(); R:RefreshGrid(); if done then done() end end
    end)
end

-- ============================================================
-- VORSCHAUFENSTER (verschiebbar, skalierbar)
-- ============================================================
local PREVIEW_GRIP = "Interface\\AddOns\\ArcadiaNexus\\UI\\Assets\\Icons\\resize"

function R:_PreviewHost()
    return self.frame or self._canvas
end

function R:_PreviewClampFrame()
    local ui = ArcadiaNexus.UI
    local refs = ui and ui.GetF and ui.GetF()
    if refs and refs.content then return refs.content end
    return self:_PreviewHost()
end

function R:_PreviewInnerRect()
    local host = self:_PreviewClampFrame()
    if not host or not host.GetLeft then return nil end
    local l, b, r, t = host:GetLeft(), host:GetBottom(), host:GetRight(), host:GetTop()
    if not (l and b and r and t) then return nil end
    local inset = CFG.preview_chrome_inset
    return l + inset, b + inset, r - inset, t - inset
end

function R:_RaiseReference()
    local f, parent = self._referenceFrame, self:_PreviewHost()
    if not f or not parent then return end
    if f.SetParent then f:SetParent(parent) end
    local level = (parent:GetFrameLevel() or 1) + 90
    local ui = ArcadiaNexus.UI
    local refs = ui and ui.GetF and ui.GetF()
    local chrome = refs and refs.contentChrome
    if chrome and chrome.GetFrameLevel then
        level = math.max(level, (chrome:GetFrameLevel() or 0) + 2)
    end
    f:SetFrameLevel(level)
end

function R:_LayoutReference(imageW)
    local f = self._referenceFrame
    if not f then return end
    local header, grip = CFG.preview_header, CFG.preview_grip
    f._imageW = imageW
    f:SetSize(imageW, imageW + header)
    if f._head then f._head:SetSize(imageW, CFG.preview_top) end
    -- Kopf und Rand liegen im bisherigen Außenmaß, das Bild füllt genau die Lücke dazwischen
    local image = imageW - 2 * CFG.preview_edge
    if f._tex then f._tex:SetSize(image, image) end
    if f._grip then f._grip:SetSize(grip, grip) end
end

function R:_PlaceReference(screenLeft, screenBottom, imageW, keepTopLeft)
    local f, parent = self._referenceFrame, self:_PreviewHost()
    if not f or not parent then return end
    local header = CFG.preview_header
    imageW = imageW or f._imageW or CFG.preview_w
    if screenLeft == nil and f.GetLeft then screenLeft = f:GetLeft() end
    if screenBottom == nil and f.GetBottom then screenBottom = f:GetBottom() end
    local inner = {self:_PreviewInnerRect()}
    if inner[1] and screenLeft and screenBottom then
        local l, b, r, t = inner[1], inner[2], inner[3], inner[4]
        local maxBox = math.max(CFG.preview_min, math.min(r - l, (t - b) - header))
        if keepTopLeft then
            local top = (screenBottom or b) + imageW + header
            if f._resizeTop then top = f._resizeTop end
            local maxW = math.max(CFG.preview_min, math.min(maxBox, r - (screenLeft or l), top - b - header))
            imageW = math.max(CFG.preview_min, math.min(imageW, maxW))
            screenLeft = screenLeft or l
            screenBottom = top - imageW - header
            if screenLeft < l then screenLeft = l end
        else
            imageW = math.max(CFG.preview_min, math.min(imageW, maxBox))
            local h = imageW + header
            if screenLeft + imageW > r then screenLeft = r - imageW end
            if screenBottom + h > t then screenBottom = t - h end
            if screenLeft < l then screenLeft = l end
            if screenBottom < b then screenBottom = b end
        end
    end
    self:_LayoutReference(imageW)
    local pl = parent.GetLeft and parent:GetLeft()
    local pb = parent.GetBottom and parent:GetBottom()
    f:ClearAllPoints()
    if screenLeft and screenBottom and pl and pb then
        f:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", screenLeft - pl, screenBottom - pb)
    else
        f:SetPoint("TOPLEFT", self._previewSpot, "TOPLEFT", 0, 0)
    end
end

function R:_EndReferenceInteract()
    local f = self._referenceFrame
    if not f then return end
    f.moving, f.resizing = nil, nil
    f._dragOffX, f._dragOffY, f._resizeW, f._resizeLeft, f._resizeTop = nil, nil, nil, nil, nil
    ArcadiaNexus.GameLoop.StopAnimation(f)
end

function R:_TickReferenceInteract()
    local f = self._referenceFrame
    if not f or not GetCursorPosition then return end
    local scale = (f.GetEffectiveScale and f:GetEffectiveScale()) or 1
    if scale == 0 then scale = 1 end
    local cx, cy = GetCursorPosition()
    cx, cy = cx / scale, cy / scale
    if f.moving then
        self:_PlaceReference(cx - (f._dragOffX or 0), cy - (f._dragOffY or 0), f._imageW)
    elseif f.resizing then
        local dw = cx - (f._resizeCursorX or cx)
        local dh = (f._resizeCursorY or cy) - cy
        local nextW = (f._resizeW or f._imageW or CFG.preview_w) + math.max(dw, dh)
        self:_PlaceReference(f._resizeLeft, (f._resizeTop or cy) - (nextW + CFG.preview_header), nextW, true)
    end
end

function R:_BeginReferenceMove()
    local f = self._referenceFrame
    if not f then return end
    f.moving, f.resizing = true, nil
    if GetCursorPosition and f.GetLeft and f.GetBottom then
        local scale = (f.GetEffectiveScale and f:GetEffectiveScale()) or 1
        if scale == 0 then scale = 1 end
        local cx, cy = GetCursorPosition()
        f._dragOffX = cx / scale - f:GetLeft()
        f._dragOffY = cy / scale - f:GetBottom()
    end
    -- Ziehen/Skalieren über GameLoop.Animate (PLAN_AUDIT_2026-11-22, G-06); _EndReferenceInteract stoppt es.
    ArcadiaNexus.GameLoop.Animate(f, function() R:_TickReferenceInteract() end)
end

function R:_BeginReferenceResize()
    local f = self._referenceFrame
    if not f then return end
    f.resizing, f.moving = true, nil
    f._resizeW = f._imageW or CFG.preview_w
    f._resizeLeft = f.GetLeft and f:GetLeft()
    f._resizeTop = f.GetTop and f:GetTop()
    if GetCursorPosition then
        local scale = (f.GetEffectiveScale and f:GetEffectiveScale()) or 1
        if scale == 0 then scale = 1 end
        local cx, cy = GetCursorPosition()
        f._resizeCursorX, f._resizeCursorY = cx / scale, cy / scale
    end
    -- Ziehen/Skalieren über GameLoop.Animate (PLAN_AUDIT_2026-11-22, G-06); _EndReferenceInteract stoppt es.
    ArcadiaNexus.GameLoop.Animate(f, function() R:_TickReferenceInteract() end)
end

--- Rahmen in 3 x 3 Teilen (ohne Mitte): Die Ecken behalten ihr Maß, die Stücke dazwischen folgen der Fenstergröße.
local function CreatePreviewBorder(f)
    local c, parts = CFG.preview_corner, {}
    local cut = { 0, 0.25, 0.75, 1 }
    local at = { { "LEFT", 0, "LEFT", c }, { "LEFT", c, "RIGHT", -c }, { "RIGHT", -c, "RIGHT", 0 } }
    local down = { { "TOP", 0, "TOP", -c }, { "TOP", -c, "BOTTOM", c }, { "BOTTOM", c, "BOTTOM", 0 } }
    for row = 1, 3 do
        for col = 1, 3 do
            if row ~= 2 or col ~= 2 then
                local tex, h, v = Art(f, "OVERLAY", "moa_preview_frame"), at[col], down[row]
                tex:SetTexCoord(cut[col], cut[col + 1], cut[row], cut[row + 1])
                tex:SetPoint("TOPLEFT", f, v[1] .. h[1], h[2], v[2])
                tex:SetPoint("BOTTOMRIGHT", f, v[3] .. h[3], h[4], v[4])
                parts[#parts + 1] = tex
            end
        end
    end
    return parts
end

function R:_EnsureReferenceFrame()
    if self._referenceFrame then return self._referenceFrame end
    local parent = self:_PreviewHost()
    if not parent then return nil end
    local f = CreateFrame("Frame", nil, parent)
    f:SetMovable(true)
    f:EnableMouse(true)
    if f.SetClampedToScreen then f:SetClampedToScreen(false) end
    local head = CreateFrame("Button", nil, f)
    head:SetPoint("TOPLEFT", f, "TOPLEFT")
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", function() R:_BeginReferenceMove() end)
    head:SetScript("OnDragStop", function() R:_EndReferenceInteract(); R:_PlaceReference() end)
    f._head = head
    local title = head:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    title:SetPoint("CENTER", head, "CENTER")
    f._title = title
    local tex = f:CreateTexture(nil, "ARTWORK")
    tex:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", CFG.preview_edge, CFG.preview_edge)
    f._tex = tex
    f._border = CreatePreviewBorder(f)
    local grip = CreateFrame("Button", nil, f)
    grip:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    grip:RegisterForDrag("LeftButton")
    grip:SetScript("OnDragStart", function() R:_BeginReferenceResize() end)
    grip:SetScript("OnDragStop", function() R:_EndReferenceInteract(); R:_PlaceReference() end)
    local gtex = grip:CreateTexture(nil, "ARTWORK")
    gtex:SetAllPoints()
    gtex:SetTexture(PREVIEW_GRIP)
    gtex:SetVertexColor(0.90, 0.72, 0.32, 1)
    grip._tex = gtex
    f._grip = grip
    f:SetScript("OnHide", function() R:_EndReferenceInteract() end)
    self._referenceFrame = f
    self:_LayoutReference(CFG.preview_w)
    return f
end

function R:ToggleReference()
    if self._referenceFrame and self._referenceFrame:IsShown() then self._referenceFrame:Hide(); return end
    local f = self:_EnsureReferenceFrame()
    if not f then return end
    self:_RaiseReference()
    local loc = ArcadiaNexus.GetLocaleTable("MOSAICOFAZEROTH")
    f._title:SetText(loc.preview_drag)
    f._tex:SetTexture(self._imagePath)
    f._tex:SetTexCoord(0, 1, 0, 1)
    if not f._placed then
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", self._previewSpot, "TOPLEFT", 0, 0)
        f._placed = true
    end
    f:Show()
    if f.GetLeft and f:GetLeft() then self:_PlaceReference() end
end

-- ============================================================
-- STAUB
-- ============================================================

--- Kleine Wolke, Mitte bei (x, y) auf dem Brett. Höchstens drei gleichzeitig, die älteste macht Platz.
function R:_PuffDust(x, y)
    self._dustNext = (self._dustNext or 0) % CFG.dust_max + 1
    local f = self._dust[self._dustNext]
    if not f then
        f = CreateFrame("Frame", nil, self.gridFrame)
        f:SetSize(1, 1)
        f:SetFrameLevel(self.gridFrame:GetFrameLevel() + 9)
        f._tex = Art(f, "ARTWORK", "moa_fx_dust")
        f._tex:SetPoint("CENTER", f, "CENTER", 0, 0)
        self._dust[self._dustNext] = f
    end
    f:ClearAllPoints()
    f:SetPoint("CENTER", self.gridFrame, "TOPLEFT", x, y)
    local size, t = DUST_SIZE[self._cols], 0
    local function Draw()
        local u = t / CFG.dust_time
        local px = size * (0.6 + 0.4 * u * (2 - u))
        f._tex:SetSize(px, px)
        f._tex:SetAlpha(1 - u * u)
    end
    Draw()
    f:Show()
    Animate(f, function(dt)
        t = t + dt
        if t >= CFG.dust_time then f:Hide(); return false end
        Draw()
    end)
end

function R:_ClearDust()
    for _, f in ipairs(self._dust) do StopAnimation(f); f:Hide() end
end

-- ============================================================
-- BRETT
-- ============================================================

--- Beendet das Gleiten. Mit `landed` ist die Platte angekommen und wirbelt an der Anschlagkante Staub auf.
function R:_EndSlide(landed)
    local slide = self._slide
    if not slide then return end
    self._slide, self._slideFrame = nil, nil
    local f = slide.frame
    self:_PlaceTile(f, self:_GetTileOffset(f._tilePos))
    f:SetFrameLevel(self.gridFrame:GetFrameLevel() + 1)
    self:_PlaceSlot(2, nil)
    if landed then self:_PuffDust(slide.hitX, slide.hitY) end
end

--- Aufruf der Engine, wenn der Zug fertig ist.
function R:CancelSlide() self:_EndSlide(true) end

function R:CancelPresentation()
    presentation:Stop(); self:_EndSlide(false); self:_ClearDust(); self:_HidePreview(); self:_HideReveal()
    if self._referenceFrame then self._referenceFrame:Hide() end
end

function R:_EnsureTilePool()
    if not self._tilePool then
        self._tilePool = CreateTilePool()
    end
end

function R:_ClearTileGrid()
    self:_EnsureTilePool()
    self._tilePool:ReleaseAll()
    self.tileFrames = {}
end

function R:BuildGrid(cols, imageIdx)
    self:CancelPresentation()
    self:_ClearTileGrid()
    self._cols       = cols
    self._imageIdx   = imageIdx
    self._imagePath  = GetImagePath(imageIdx)
    self._hoverFrame = nil
    self._liveWin    = nil

    local size = CFG.board / cols
    for pos = 1, cols * cols do
        local f = self._tilePool:Acquire({})
        f:SetParent(self.gridFrame)
        f:SetFrameLevel(self.gridFrame:GetFrameLevel() + 1)
        f:SetSize(size, size)
        f:SetAlpha(1)             -- die einfallende letzte Platte ändert Größe und Deckkraft
        f:SetScript("OnClick", function(tile) ArcadiaNexus.SLP_Engine:OnTileClicked(tile._tilePos) end)
        f:SetScript("OnEnter", function(tile) R._hoverFrame = tile; R:_UpdateHover() end)
        f:SetScript("OnLeave", function(tile)
            if R._hoverFrame == tile then R._hoverFrame = nil end
            tile._hover:Hide()
        end)
        f:Show()
        self.tileFrames[pos] = f
    end
    self:RefreshGrid()
    self:_ResetProgress()
end

--- Heller Rand nur unter der Maus und nur, solange sich die Platte schieben lässt. Nach jedem Zug neu bestimmt.
function R:_UpdateHover()
    local f = self._hoverFrame
    if not f then return end
    f._hover:SetShown(ArcadiaNexus.SLP_Engine.state == "PLAYING" and ArcadiaNexus.SLP_Logic:CanMove(f._tilePos) and true or false)
end

--- Bildausschnitt ohne die Fuge: So liegt jede Platte genau dort, wo das ganze Bild dieselbe Stelle zeigt.
function R:_DressTile(f, id)
    local l, r, t, b = ArcadiaNexus.SLP_Logic:GetTexCoord(id, self._cols)
    local cut = CFG.joint / CFG.board
    f._tex:SetTexture(self._imagePath)
    f._tex:SetTexCoord(l + cut, r - cut, t + cut, b - cut)
    f._tex:Show()
    f._edge:Show()
end

function R:_PaintBoard(board)
    for pos = 1, self._cols * self._cols do
        local f = self.tileFrames[pos]; if not f then return end
        local id = board[pos]
        f._tileID, f._tilePos = id, pos
        self:_PlaceTile(f, self:_GetTileOffset(pos))
        if id == 0 then
            f._tex:Hide(); f._edge:Hide()
            self:_PlaceSlot(1, pos)
        else
            self:_DressTile(f, id)
        end
    end
    self:RefreshNumbers()
    self:_UpdateHover()
end

function R:RefreshGrid() self:_PaintBoard(ArcadiaNexus.SLP_Logic.board) end

function R:RefreshNumbers()
    local show = ArcadiaNexus.SLP_Settings:Get("showNumbers")
    for _, f in pairs(self.tileFrames) do
        local on = show and f._tileID ~= 0 and true or false
        f._number:SetText(f._tileID ~= 0 and tostring(f._tileID or "") or "")
        f._number:SetShown(on)
        f._tag:SetShown(on)
    end
end

--- Die Platte haftet kurz, rutscht immer schneller und stoppt hart.
function R:MoveTile(source, target, done, before)
    presentation:Stop()
    self:_EndSlide(false)
    self:_PaintBoard(before)
    local E = ArcadiaNexus.SLP_Engine
    local f, size = self.tileFrames[source], CFG.board / self._cols
    local sx, sy = self:_GetTileOffset(source)
    local tx, ty = self:_GetTileOffset(target)
    local dx, dy = (tx - sx) / size, (ty - sy) / size
    f:SetFrameLevel(self.gridFrame:GetFrameLevel() + 5)
    f._hover:Hide()
    self._slideFrame = f
    self._slide = { frame = f, hitX = tx + size * (1 + dx) / 2, hitY = ty - size * (1 - dy) / 2 }
    self._liveWin = E.state == "WIN"
    if E.state == "SLIDING" then self:_TrackProgress() end
    local elapsed, run, rev = 0, E._runId, E._revision
    presentation:Start(function(dt)
        if E._runId ~= run or E._revision ~= rev then R:_EndSlide(false); presentation:Stop(); return end
        elapsed = elapsed + dt
        local t = math.min(1, elapsed / CFG.slide_duration)
        local u = math.max(0, (t - CFG.slide_stick) / (1 - CFG.slide_stick))
        u = u * u
        if t < 1 and R._slide then
            R:_PlaceTile(f, sx + (tx - sx) * u, sy + (ty - sy) * u)
            R:_PlaceSlot(2, source, u)
            return
        end
        presentation:Stop(); R:_EndSlide(true); R:RefreshGrid()
        if done then done() end
    end)
end

-- ============================================================
-- ANZEIGE JE ZUSTAND
-- ============================================================
function R:UpdateHUD()
    local E,S,L=ArcadiaNexus.SLP_Engine,ArcadiaNexus.SLP_Settings,Text()
    if self._diffOptions then for _,opt in ipairs(self._diffOptions) do opt.label=L["diff_"..opt.key] end end
    if self._imageOptions then for _,opt in ipairs(self._imageOptions) do opt.label=opt.key==0 and L.img_random or L.img_prefix..opt.key end end
    local hud=E.state=="PLAYING" or E.state=="SLIDING" or E.state=="WIN" or E.state=="RESULT_PENDING"
    if self.hud.movesVal then self.hud.movesVal:SetText(L.lbl_moves.." "..(E._moveCount or 0)); self.hud.movesVal:SetShown(hud) end
    if self.hud.timeVal then
        self.hud.timeVal:SetText(L.lbl_time.." "..(S:Get("timerEnabled") and ArcadiaNexus.Format.SecondsMMSS(math.floor(E:GetElapsed()),false) or "--"))
        self.hud.timeVal:SetShown(hud)
    end
    if self._startBtn then
        self._startBtn:SetLabel(E.state=="IDLE" and L.btn_start or E.state=="INTRO" and L.btn_skip or L.btn_exit)
        self._startBtn:SetEnabled(E.state~="GENERATING")
    end
    if self.shuffleBtn then self.shuffleBtn:SetShown(E.state=="PLAYING" or E.state=="SLIDING") end
    for _,dd in ipairs({self._diffDropdown,self._imageDropdown}) do dd:SetEnabled(not E:IsConfigLocked()); dd:RefreshDisplay() end
    if self._timerChk then self._timerChk:SetChecked(S:Get("timerEnabled")) end
    if self._timerChk and self._timerChk._label then self._timerChk._label:SetText(L.lbl_timer) end
    if self.shuffleBtn then self.shuffleBtn:SetLabel(L.btn_preview) end
end

--- Kopfzeile: im Leerlauf ein Hinweis, sonst Größe und Bild. Fehlermeldungen stehen hier bis zum nächsten Zustand.
function R:_UpdateHead(state)
    if not self._headFS then return end
    local E, L, text = ArcadiaNexus.SLP_Engine, Text(), ""
    if state == "IDLE" then text = L.hint_start
    elseif state ~= "SLOT_MENU" and state ~= "GENERATING" then
        text = string.format(L.head_line, L["diff_" .. E._difficulty], self._cols, self._cols, self._imageIdx)
    end
    self._headFS:SetText(text)
end

function R:ShowFeedback(key)
    self._headFS:SetText(Text()[key])
end

function R:EnterIdleState()
    self:CancelPresentation(); self:HideSlotMenu()
    self.gridFrame:Hide()
    if self._logoTex then self._logoTex:Show() end
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    -- Nach einem gelösten Rätsel freut sie sich bis zur nächsten Partie
    if self._mood ~= "happy" then self:_SetMood("check") end
    self._figureFrame:Show()
    self:_UpdateHead("IDLE")
    self:UpdateHUD()
end

function R:OnStateChanged(state)
    if state=="IDLE" then self:EnterIdleState(); return end
    if self._logoTex then self._logoTex:Hide() end
    local grid=state~="SLOT_MENU" and state~="GENERATING"
    self.gridFrame:SetShown(grid)
    self._figureFrame:SetShown(state~="SLOT_MENU")
    self:_UpdateHead(state)
    self:_UpdateHover()
    self:UpdateHUD()
end

-- ============================================================
-- SPEICHERMENÜ
-- ============================================================
function R:ShowSlotMenu()
    if not self._slotMenu then
        local S=ArcadiaNexus.SLP_Settings; local loc=ArcadiaNexus.GetLocaleTable("MOSAICOFAZEROTH")
        self._slotMenu=ArcadiaNexus.UI.CreateSaveSlotMenu({parent=self._canvas,maxSlots=3,L=loc,
            prepare=function() S:CleanSlots() end,
            loadSlot=function(slot)
                local raw=S:LoadSlot(slot); if not raw then return nil end
                if type(raw)~="table" then return {invalid=true} end
                local L=ArcadiaNexus.SLP_Logic; local display=L:Copy(raw)
                if not L:Int(display.timestamp,2147483647) then display.timestamp=nil end
                return display
            end,
            deleteSlot=function(slot) if not S:GetPending(slot) then S:DeleteSlot(slot) end end,
            isPaused=function(save) return not save.completed end,
            canContinue=function(save) return not save.completed end,
            formatInfo=function(save)
                local p=save.puzzle; local L=ArcadiaNexus.SLP_Logic
                return type(p)=="table" and L:Int(p.cols,5) and p.cols>=3 and L:Int(p.imageIndex,19) and p.imageIndex>0 and L.SIZES[p.difficulty]
                    and loc["diff_"..p.difficulty].." · "..string.format(loc.slot_info,p.cols,p.cols,p.imageIndex) or loc.msg_invalid_save
            end,
            formatPaused=function(save)
                if not ArcadiaNexus.SLP_Logic:Int(save.moves) then return loc.msg_invalid_save end
                return save.moves==1 and loc.slot_moves_one or string.format(loc.slot_moves,save.moves)
            end,
            onNewGame=function(slot) ArcadiaNexus.SLP_Engine:StartGame({slot=slot,mode="new"}) end,
            onContinue=function(slot) ArcadiaNexus.SLP_Engine:StartGame({slot=slot,mode="continue"}) end})
    end
    if self._logoTex then self._logoTex:Hide() end
    self._slotMenu:Show()
end
function R:HideSlotMenu() if self._slotMenu then self._slotMenu:Hide() end end

-- ============================================================
-- GELÖST
-- ============================================================
function R:_EnsureRevealFrame()
    if self._revealFrame then return self._revealFrame end
    local reveal = CreateFrame("Frame", nil, self.gridFrame)
    reveal:SetAllPoints(self.gridFrame)
    reveal:SetFrameLevel(self.gridFrame:GetFrameLevel() + 7)
    reveal:EnableMouse(false)
    reveal._tex = reveal:CreateTexture(nil, "ARTWORK")
    reveal._tex:SetAllPoints(reveal)
    self._revealFrame = reveal

    -- Der Glanz ist größer als das Brett und wird an dessen Rand abgeschnitten
    local clip = CreateFrame("Frame", nil, self.gridFrame)
    clip:SetAllPoints(self.gridFrame)
    clip:SetFrameLevel(self.gridFrame:GetFrameLevel() + 8)
    clip:SetClipsChildren(true)
    clip:EnableMouse(false)
    local shine = CreateFrame("Frame", nil, clip)
    shine:SetSize(CFG.shine_size, CFG.shine_size)
    local tex = Art(shine, "ARTWORK", "moa_fx_shine")
    tex:SetAllPoints(shine)
    tex:SetBlendMode("ADD")
    tex:SetAlpha(CFG.shine_alpha)
    self._shineClip, self._shine = clip, shine
    return reveal
end

function R:_HideReveal()
    if not self._revealFrame then return end
    self._revealFrame:Hide()
    self._revealFrame:SetAlpha(0)
    self._shineClip:Hide()
end

--- u von 0 bis 1: der Streifen läuft von oben links nach unten rechts über das Brett.
function R:_PlaceShine(u)
    local at = (u * 1.6 - 0.3) * CFG.board
    self._shine:ClearAllPoints()
    self._shine:SetPoint("CENTER", self._shineClip, "TOPLEFT", at, -at)
end

--- Die letzte Platte liegt in dem Knopf, der bisher das freie Feld war. k ist ihre Größe, 1 = eingefallen.
function R:_PlaceLastTile(k)
    local n, size = self._cols * self._cols, CFG.board / self._cols
    local f, x, y = self.tileFrames[n], self:_GetTileOffset(n)
    local extra = size * (k - 1) / 2
    f:SetSize(size * k, size * k)
    self:_PlaceTile(f, x - extra, y + extra)
    f:SetAlpha(math.min(1, (CFG.drop_scale - k) / (CFG.drop_scale - 1) * 2))
end

function R:StartWinReveal(done)
    -- Siegessound spielt E:_PresentWin; hier kein zweiter Aufruf.
    local live = self._liveWin
    self._liveWin = nil
    presentation:Stop()
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)   -- „Ergebnis ausstehend“ nach einer geglückten Wiederholung
    if self._referenceFrame then self._referenceFrame:Hide() end
    self:_SetMood("happy")
    local f = self:_EnsureRevealFrame()
    f._tex:SetTexture(self._imagePath)
    self._shineClip:Hide()
    f:SetAlpha(live and 0 or 1)
    f:Show()
    -- Nachgeholtes Ergebnis: Das fertige Bild steht sofort da
    if not live then if done then done() end return end

    local size, elapsed, landed = CFG.board / self._cols, 0, false
    local last = self.tileFrames[self._cols * self._cols]
    self:_DressTile(last, self._cols * self._cols)
    last:SetFrameLevel(self.gridFrame:GetFrameLevel() + 5)
    self:_PlaceLastTile(CFG.drop_scale)
    local E = ArcadiaNexus.SLP_Engine
    local run, rev = E._runId, E._revision
    presentation:Start(function(dt)
        if E._runId ~= run or E._revision ~= rev or E.state ~= "WIN" then R:CancelPresentation(); return end
        elapsed = elapsed + dt
        local drop = math.min(1, elapsed / CFG.drop_time)
        if not landed then
            R:_PlaceLastTile(CFG.drop_scale - (CFG.drop_scale - 1) * drop * drop)
            if drop < 1 then return end
            landed = true
            last:SetFrameLevel(R.gridFrame:GetFrameLevel() + 1)
            R:_PuffDust(CFG.board - size, -CFG.board + size / 2)
            R:_PuffDust(CFG.board - size / 2, -CFG.board + size)
            R._shineClip:Show()
        end
        local u = math.min(1, (elapsed - CFG.drop_time) / CFG.shine_time)
        f:SetAlpha(u)
        R:_PlaceShine(u)
        if u >= 1 then R._shineClip:Hide() end
        if elapsed >= CFG.win_time then presentation:Stop(); if done then done() end end
    end)
end

function R:ShowWinResult(data)
    local L=ArcadiaNexus.GetLocaleTable("MOSAICOFAZEROTH"); local run=data.runId
    local lines={string.format(L.win_moves,data.stats.moves),string.format(L.win_time,ArcadiaNexus.Format.SecondsMMSS(data.stats.time,false)),L.records_independent}
    local S=ArcadiaNexus.SLP_Settings; local best=S:GetPuzzleBest(data.puzzle.puzzleId)
    if best then
        lines[#lines+1]=best.moves==1 and L.puzzle_best_moves_one or string.format(L.puzzle_best_moves,best.moves)
        lines[#lines+1]=string.format(L.puzzle_best_time,ArcadiaNexus.Format.SecondsMMSS(best.elapsedMs/1000,false))
    end
    if data.newMetricRecords.moves then lines[#lines+1]=L.record_moves end
    if data.newMetricRecords.time then lines[#lines+1]=L.record_time end
    ArcadiaNexus.UI.ShowArcadeResult(self._fieldFrame,{gameId="MOSAICOFAZEROTH",difficulty=data.difficulty,result="WIN",
        title=L.win_title,xp=data.awardedXP,gold=data.awardedGold,hideHighscore=true,lines=lines,L=L,
        isCurrent=function() return ArcadiaNexus.SLP_Engine._runId==run and ArcadiaNexus.SLP_Engine.state=="WIN" end,
        onRetry=function() ArcadiaNexus.SLP_Engine:RetryPuzzle() end,onExit=function() ArcadiaNexus.SLP_Engine:StopGame() end})
end
function R:ShowPendingResult()
    local E=ArcadiaNexus.SLP_Engine; local run=E._runId; local L=ArcadiaNexus.GetLocaleTable("MOSAICOFAZEROTH")
    ArcadiaNexus.UI.ShowArcadeResult(self._fieldFrame,{title=L.result_pending,xp=0,hideHighscore=true,lines={L.result_pending_tip},L=L,
        isCurrent=function() return E._runId==run and E.state=="RESULT_PENDING" end,
        onRetry=function() E:RetryResult() end,onExit=function() E:StopGame() end})
end

-- ── Init ──────────────────────────────────────────────────────

function R:Init()
    self:CreateMainFrame()
    self:_CreateFieldFrame()
    self:_CreateGridFrame()
    self:_CreateBorderFrame()
    self:_CreateHUD()
    self:_CreateFigure()
    self:_CreateControls()
    self:EnterIdleState()
end

-- ── RegisterGame ──────────────────────────────────────────────

-- Abschluss-Verhalten für Core/GameRegistry.lua (Phase 2.7).
local LIFECYCLE = {
    leave = "SaveAndPause",
}
ArcadiaNexus.RegisterGame({ save = { slots = 3 }, lifecycle = LIFECYCLE,
    id        = "MOSAICOFAZEROTH",
    label     = "Mosaic of Azeroth",
    category  = "RAETSEL",
    renderer  = "SLP_Renderer",
    engine    = "SLP_Engine",
    container = "_slpContainer",
    logo      = LOGO,
    xp        = 10,
})
