-- Alchemist's Sort: Bilder und Knoten der Kampagnenkarte. Maße und Bedienung gehören UI/Dialogs/CampaignMap.lua.
-- Zehn Gegenden zu je zehn Seiten. Jedes Bild zeigt zwei Wege an derselben Stelle; ungerade Seiten nutzen den linken,
-- gerade den rechten, damit man das Blättern sieht.
local ArcadiaNexus = _G.ArcadiaNexus

local ART = "Interface\\AddOns\\ArcadiaNexus\\Games\\AlchemistsSort\\Assets\\"
local REGIONS, REGION_PAGES, PAGE_LEVELS = 10, 10, 10
local LEFT  = {{0.1279,0.7656},{0.2910,0.7656},{0.4033,0.6855},{0.3145,0.5820},{0.1553,0.5674},{0.1514,0.4199},{0.3096,0.4014},{0.4033,0.3027},{0.2910,0.2227},{0.1279,0.2227}}
local RIGHT = {{0.5967,0.7656},{0.7617,0.7656},{0.8760,0.6855},{0.7861,0.5820},{0.6230,0.5684},{0.6201,0.4180},{0.7812,0.4014},{0.8760,0.3027},{0.7617,0.2227},{0.5967,0.2227}}

local M = { REGIONS = REGIONS, REGION_PAGES = REGION_PAGES }
ArcadiaNexus.ALS_CampaignMap = M

-- Zufallsstufen ab Level 1001 bleiben in der letzten Gegend.
function M.RegionOf(page)
    return math.min(REGIONS, math.floor((page - 1) / REGION_PAGES) + 1)
end

function M.GetPage(page, L)
    local region, last = M.RegionOf(page), page * PAGE_LEVELS
    return {
        texture = ART .. string.format("als_map_%02d", region),
        nodes = page % 2 == 1 and LEFT or RIGHT,
        title = string.format(L.map_region_title, L["region_" .. region], last - PAGE_LEVELS + 1, last),
    }
end
