local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/Totemfall/CampaignMap.lua
-- Kartenseiten der Kampagne: je Kapitel eine Seite mit drei Level-Knoten (Anteil 0..1, oben links = 0/0).
-- Die Orte auf den gemalten Seiten liegen an diesen Knoten; wer sie verschiebt, braucht neue Bilder.

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\Totemfall\\assets\\"
local pages = {
    { nodes = { { 0.20, 0.68 }, { 0.50, 0.50 }, { 0.80, 0.32 } } },
    { nodes = { { 0.20, 0.34 }, { 0.50, 0.52 }, { 0.80, 0.68 } } },
    { nodes = { { 0.20, 0.66 }, { 0.50, 0.34 }, { 0.80, 0.60 } } },
    { nodes = { { 0.20, 0.70 }, { 0.46, 0.50 }, { 0.80, 0.30 } } },
}
for i, page in ipairs(pages) do page.texture = ASSET .. "tf_page_" .. i end

ArcadiaNexus.TF_CampaignMap = { PAGES = pages, GetPage = function(page) return pages[page] end }
