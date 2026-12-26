--[[
    NEXUS GAMING HUB
    UI/GamesPanel/CategoryHeader.lua
    Widget-Konstruktion: Gruppen-Header als roter Balken (UISkin, wie Raster und Bestenliste) mit
    Plus/Minus, Label, optionalem Favoriten-Icon. Zustand und Anzahl setzt GamesPanel_Core (SetHeaderState).

    Exportiert:
        ArcadiaNexus.UI.BuildGroupHeader(sc, grp, arrowKey, hdrKey, frameName)
            → hdr (Button-Frame)
]]

local ArcadiaNexus = _G.ArcadiaNexus
local Layout = ArcadiaNexus.Layout
local CAT_W = Layout.sidebar.width

function ArcadiaNexus.UI.BuildGroupHeader(sc, grp, arrowKey, hdrKey, frameName)
    local hdr, reused = ArcadiaNexus.UI.AcquireNamedFrame("Button", frameName, sc)
    hdr:SetSize(CAT_W - 30, 24)
    grp[hdrKey] = hdr
    if reused then
        grp[arrowKey] = hdr._arrow
        hdr._lbl:SetText(grp.label)
        return hdr
    end

    local UI = ArcadiaNexus.UI
    UI.CreateRedBar(hdr)
    UI.CreateGoldHover(hdr, 3, 4, 3, 2)

    local icon = hdr:CreateTexture(nil, "ARTWORK")
    icon:SetSize(12, 12)
    icon:SetPoint("LEFT", hdr, "LEFT", 7, -1)
    hdr._arrow = icon
    grp[arrowKey] = icon

    local hdrLbl = hdr:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    hdrLbl:SetPoint("LEFT",  icon, "RIGHT", 2, 0)
    hdrLbl:SetPoint("RIGHT", hdr, "RIGHT", grp.isFavGrp and -22 or -7, -1)
    hdrLbl:SetText(grp.label)
    hdrLbl:SetTextColor(1.00, 0.82, 0.00, 1)
    hdrLbl:SetWordWrap(false)
    hdrLbl:SetJustifyH("CENTER")
    hdr._lbl = hdrLbl

    if grp.isFavGrp then
        local favIcon = hdr:CreateTexture(nil, "OVERLAY", nil, 3)
        favIcon:SetAtlas("auctionhouse-icon-favorite", false)
        favIcon:SetSize(12, 12)
        favIcon:SetPoint("RIGHT", hdr, "RIGHT", -9, 0)
    end

    return hdr
end
