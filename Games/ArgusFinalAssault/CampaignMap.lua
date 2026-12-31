local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Kapitelkarten (Phase 4.4)
    Games/ArgusFinalAssault/CampaignMap.lua

    Fünf Seiten, eine je Kapitel (O-12), mit den gelieferten Bildern AFA-UI-05-1…5 (1400 × 880, Assetvertrag §6.4).
    Je Seite vier Knoten: Level 1–3 des Kapitels und der Boss. Positionen im Raster 1024 × 512 des Assetvertrags, für den
    Karten-Helper (UI.CreateCampaignMap, Format "wide") auf 0…1 normiert. Geprüft von _tools/check_afa_assets.py.
]]

local M = {}
ArcadiaNexus.AFA_CampaignMap = M

local MAP = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\map\\"
local function px(x, y) return { x / 1024, y / 512 } end

M.PAGE_SIZE = 4
M.PAGES = {
    { texture = MAP .. "afa_map_c1", titleKey = "chapter_1",
      nodes = { px(150, 400), px(360, 300), px(600, 360), px(860, 170) },
    },
    { texture = MAP .. "afa_map_c2", titleKey = "chapter_2",
      nodes = { px(140, 160), px(360, 330), px(620, 220), px(870, 380) },
    },
    { texture = MAP .. "afa_map_c3", titleKey = "chapter_3",
      nodes = { px(160, 300), px(380, 150), px(620, 330), px(860, 160) },
    },
    { texture = MAP .. "afa_map_c4", titleKey = "chapter_4",
      nodes = { px(140, 380), px(390, 220), px(610, 400), px(870, 230) },
    },
    { texture = MAP .. "afa_map_c5", titleKey = "chapter_5",
      nodes = { px(150, 220), px(380, 380), px(600, 180), px(860, 300) },
    },
}

--- Seite für den Helper: Textur, Knoten, Kapitelname (L = Spiel-Locale).
function M.GetPage(page, L)
    local p = M.PAGES[page]
    if not p then return nil end
    return { texture = p.texture, nodes = p.nodes, title = L and L[p.titleKey] or nil }
end

--- Boss-Knoten: jedes vierte Level (Kapitelende).
function M.IsBoss(level) return level % M.PAGE_SIZE == 0 end
