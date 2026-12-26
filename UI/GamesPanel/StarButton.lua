--[[
    ArcadiaNexus
    UI/GamesPanel/StarButton.lua

    Stern-Button Factory.
    Erzeugt einen kleinen Stern-Button rechts auf einem Game-Button.
    Klick → Favorit togglen + alle Panels neu aufbauen.

    Exportiert:
        ArcadiaNexus.UI.MakeStarButton(parent, gameId) → star frame
        ArcadiaNexus.UI.OpenFavContextMenu(anchor, gameId)   (Rechtsklick auf ein Spiel: Favorit und Sprungziele)

    Abhängigkeiten:
        UI/GamesPanel/FavoritesManager.lua  (ArcadiaNexus.UI.FavMgr)
        UI/Core/TabsController.lua          (Tabs.SetActive(id, gameId), erst beim Klick)
]]

local ArcadiaNexus = _G.ArcadiaNexus

local _L = nil
local function L(key)
    if not _L then _L = ArcadiaNexus.GetLocaleTable("UI") end
    return _L[key]
end

-- Sprungziele des Kontextmenüs: Hub-Reiter, Text und Prüfung, ob das Spiel dort eine Seite hat.
local GAME_PAGES = {
    { tab = "SETTINGS", labelKey = "tab_settings", has = function(id)
        local SP = ArcadiaNexus.SettingsPanel
        return SP and SP.HasBuilder and SP.HasBuilder(id)
    end },
    { tab = "SCOREBOARD", labelKey = "tab_scoreboard", has = function(id)
        local LR = ArcadiaNexus.LeaderboardRegistry
        return LR and LR.GetSchema and LR.GetSchema(id) ~= nil
    end },
    { tab = "ACHIEVEMENTS", labelKey = "tab_achievements", has = function(id)
        local AM = ArcadiaNexus.AchievementManager
        if not (AM and AM.GetGameCounts) then return false end
        local _, total = AM:GetGameCounts(id)
        return total > 0
    end },
}

-- Muss vor MakeStarButton stehen: der OnMouseUp-Handler greift als Upvalue darauf zu.
--- Kontextmenü eines Spiels: Favorit umschalten, dazu Einstellungen/Bestenliste/Erfolge dieses Spiels.
--- Seiten ohne Spiel (Allgemein, Heldentaten im Erfolge-Reiter) behalten nur den Favoriten-Eintrag.
local function OpenFavContextMenu(anchor, gameId)
    local FM  = ArcadiaNexus.UI.FavMgr
    local isFav = FM:IsFavorite(gameId)
    local GR = ArcadiaNexus.GameRegistry
    local isGame = GR and GR.Exists and GR.Exists(gameId)
    MenuUtil.CreateContextMenu(anchor, function(owner, rootDescription)
        if isGame then rootDescription:CreateTitle(GR.GetLabel(gameId)) end
        if isFav then
            rootDescription:CreateButton(L("ctx_fav_remove"), function()
                FM:Remove(gameId)
                FM:RebuildAll()
            end)
        else
            rootDescription:CreateButton(L("ctx_fav_add"), function()
                FM:Add(gameId)
                FM:RebuildAll()
            end)
        end
        if not isGame then return end
        for _, page in ipairs(GAME_PAGES) do
            if page.has(gameId) then
                rootDescription:CreateButton(L(page.labelKey), function()
                    -- Über SetActive: Eine laufende Partie fragt wie bei jedem Reiterwechsel nach.
                    ArcadiaNexus.UI.Tabs.SetActive(page.tab, gameId)
                end)
            end
        end
    end)
end

local function MakeStarButton(parent, gameId)
    local FM   = ArcadiaNexus.UI.FavMgr
    local star = CreateFrame("Button", nil, parent)
    star:SetSize(10, 10)
    star:SetPoint("RIGHT", parent, "RIGHT", -10, 0)
    star:SetFrameLevel(parent:GetFrameLevel() + 3)

    local starTex = star:CreateTexture(nil, "ARTWORK", nil, 2)
    -- Anker einmalig setzen; SetAtlas(name, false) darf SetSize nicht überschreiben
    starTex:SetAllPoints(star)
    star._tex = starTex

    local function RefreshStar()
        if FM:IsFavorite(gameId) then
            starTex:SetAtlas("auctionhouse-icon-favorite", false)
            starTex:SetVertexColor(1, 1, 1, 1)
        else
            starTex:SetAtlas("auctionhouse-icon-favorite", false)
            starTex:SetVertexColor(0.60, 0.60, 0.60, 0.75)
        end
    end
    star.RefreshStar = RefreshStar
    RefreshStar()

    star:SetScript("OnMouseUp", function(self, button)
        if button == "LeftButton" then
            FM:Toggle(gameId)
            FM:RebuildAll()
        elseif button == "RightButton" then
            OpenFavContextMenu(self, gameId)
        end
    end)
    star:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    star:SetScript("OnEnter", function(self)
        self:GetParent():LockHighlight()
        if not FM:IsFavorite(gameId) then
            starTex:SetVertexColor(1.00, 0.82, 0.00, 1.0)
        end
    end)

    star:SetScript("OnLeave", function(self)
        self:GetParent():UnlockHighlight()
        if not FM:IsFavorite(gameId) then
            starTex:SetVertexColor(0.60, 0.60, 0.60, 0.75)
        end
    end)

    return star
end

-- Export
ArcadiaNexus.UI.MakeStarButton       = MakeStarButton
ArcadiaNexus.UI.OpenFavContextMenu   = OpenFavContextMenu
