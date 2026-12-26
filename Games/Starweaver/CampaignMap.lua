-- ArcadiaNexus – Games/Starweaver/CampaignMap.lua
-- Kartenseiten der Kampagne (PLAN_STARWEAVER Schritt 4): Bild und zehn Level-Knoten je Seite (Anteil 0..1, oben links
-- = 0/0). Startwerte aus docs/GDD/Starweaver/Assets/manifest.json (an den gemalten Lichtungen abgelesen);
-- Feinjustierung ingame mit /anmap im Dev-Addon, das kopierte Lua ersetzt die Zeilen unten.
-- Nur Darstellung: Maße und Bedienung gehören dem gemeinsamen Helper UI/Dialogs/CampaignMap.lua.
local ArcadiaNexus = _G.ArcadiaNexus
local MAP = "Interface\\AddOns\\ArcadiaNexus\\Games\\Starweaver\\assets\\map\\"
local pages = {
    { texture = MAP .. "page_01_moonlit_meadow", nodes = {{0.16,0.76},{0.31,0.59},{0.41,0.7},{0.71,0.66},{0.55,0.55},{0.45,0.42},{0.3,0.37},{0.55,0.32},{0.67,0.26},{0.85,0.2}} },
    { texture = MAP .. "page_02_silverbough_forest", nodes = {{0.15,0.74},{0.27,0.54},{0.3,0.34},{0.45,0.45},{0.42,0.66},{0.72,0.62},{0.78,0.5},{0.57,0.36},{0.69,0.28},{0.84,0.23}} },
    { texture = MAP .. "page_03_starlit_shore", nodes = {{0.15,0.76},{0.25,0.52},{0.42,0.7},{0.7,0.66},{0.71,0.55},{0.51,0.45},{0.39,0.34},{0.57,0.28},{0.72,0.37},{0.85,0.21}} },
    { texture = MAP .. "page_04_frostglass_peaks", nodes = {{0.16,0.76},{0.25,0.57},{0.28,0.36},{0.51,0.31},{0.48,0.42},{0.44,0.67},{0.66,0.56},{0.8,0.46},{0.7,0.27},{0.83,0.2}} },
    { texture = MAP .. "page_05_dune_of_whispers", nodes = {{0.15,0.77},{0.33,0.65},{0.6,0.71},{0.55,0.55},{0.39,0.41},{0.19,0.36},{0.42,0.3},{0.62,0.25},{0.72,0.44},{0.83,0.21}} },
    { texture = MAP .. "page_06_emberlight_caldera", nodes = {{0.16,0.77},{0.2,0.59},{0.43,0.5},{0.31,0.43},{0.38,0.34},{0.54,0.27},{0.63,0.34},{0.68,0.61},{0.77,0.42},{0.83,0.21}} },
    { texture = MAP .. "page_07_glowcap_marsh", nodes = {{0.15,0.76},{0.31,0.65},{0.27,0.44},{0.38,0.27},{0.49,0.37},{0.48,0.55},{0.71,0.68},{0.72,0.48},{0.69,0.32},{0.82,0.23}} },
    { texture = MAP .. "page_08_sunken_observatory", nodes = {{0.15,0.75},{0.3,0.66},{0.23,0.51},{0.26,0.34},{0.47,0.29},{0.5,0.43},{0.59,0.6},{0.77,0.39},{0.66,0.25},{0.84,0.2}} },
    { texture = MAP .. "page_09_astral_terraces", nodes = {{0.15,0.76},{0.19,0.45},{0.25,0.3},{0.42,0.4},{0.45,0.52},{0.45,0.67},{0.79,0.57},{0.83,0.35},{0.62,0.28},{0.83,0.21}} },
    { texture = MAP .. "page_10_zenith_spire", nodes = {{0.14,0.79},{0.28,0.72},{0.44,0.64},{0.42,0.49},{0.35,0.37},{0.52,0.3},{0.63,0.42},{0.66,0.56},{0.7,0.24},{0.83,0.18}} },
}
ArcadiaNexus.SW_CampaignMap = { PAGES = pages, GetPage = function(page) return pages[page] end }
