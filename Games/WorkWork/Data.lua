local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/WorkWork/Data.lua
-- Alle Wirtschaftswerte von „Arbeit, Arbeit!“ an einer Stelle (docs/GDD/Arbeit, Arbeit!/06_Wirtschaft_und_Balancing.md).
-- Logic.lua rechnet nur mit diesen Werten; die Simulation _tools/sim_workwork.py lädt dieselbe Datei über lupa.
-- Werte ändern → Simulation neu laufen lassen und 06 nachziehen.

local D = {}
ArcadiaNexus.WW_Data = D

D.RULE_VERSION = 1

-- Stationen (06 §3): Grundkosten, Grundertrag je Stufe (Marken/s), freigeschaltet ab Ausbaustufe.
-- Im Laden zeigt das Spiel das Stationsbild; die Symbole sind nur Rückfall, falls ein Bild fehlt.
D.STATIONS = {
    { key = "forge",  cost = 15,        rate = 0.5,     stage = 1, icon = "Interface\\Icons\\Spell_Fire_Fire" },
    { key = "grind",  cost = 140,       rate = 3.5,     stage = 1, icon = "Interface\\Icons\\INV_Stone_15" },
    { key = "bench",  cost = 1800,      rate = 26,      stage = 2, icon = "Interface\\Icons\\INV_Hammer_14" },
    { key = "smelt",  cost = 26000,     rate = 190,     stage = 2, icon = "Interface\\Icons\\INV_Ingot_09" },
    { key = "rack",   cost = 420000,    rate = 1400,    stage = 3, icon = "Interface\\Icons\\INV_Sword_04" },
    { key = "steam",  cost = 7500000,   rate = 10500,   stage = 3, icon = "Interface\\Icons\\INV_Gizmo_02" },
}
-- Preis der Stufe L (0-basiert): Grundkosten · (1 + L / COST_SCALE) ^ COST_POWER. Potenz statt Exponent (06 §4):
-- Ertrag wächst mit den Verdopplungen etwa wie L², Kosten wie L³, die Kaufpause also nur etwa linear mit der Stufe.
-- Zahlen bleiben dadurch auch nach Monaten im lesbaren Bereich, es gibt keinen Stillstand und kein Durchgehen.
D.COST_SCALE = 10
D.COST_POWER = 3
D.MAX_BUY = 1000                         -- höchstens so viele Stufen in einem Kauf
D.MAX_LEVEL = 1000000                    -- höchste Stationsstufe; gilt gleich für Angebot, Kauf und Laden (Audit A-01)

-- Meilensteine je Station: Ertrag ×2 bei diesen Stufen, danach bei jeder Verdopplung der letzten Stufe
-- (200, 400, 800 …; endlos, aber seltener).
D.MILESTONE_LEVELS = { 10, 25, 50, 100 }
D.MILESTONE_FACTOR = 2

-- Bildstufen der Stationen (getrennt von den Wirtschaftsstufen): 0 = nicht gebaut, 1 ab Stufe 1, 2 ab Stufe 50.
D.TIER_LEVELS = { 1, 50 }

-- Ausbaustufen der Schmiede (Raumbild): Kosten und Ertragsfaktor auf alles.
D.STAGES = {
    { cost = 0,       mult = 1 },
    { cost = 20000,   mult = 1.5 },
    { cost = 2.5e8,   mult = 2.25 },
}

-- Ruf bei den Kunden (Lebenszeit-Marken): Ränge mit je ×1,1, danach endlose Sterne mit je ×1,05.
D.RANKS = { 0, 1e5, 1e8, 1e11, 1e14 }             -- Neutral, Freundlich, Wohlwollend, Respektvoll, Ehrfürchtig
D.RANK_FACTOR = 1.1
D.STAR_BASE = 1e15                                 -- erster Stern, jeder weitere ×STAR_STEP
D.STAR_STEP = 3
D.STAR_FACTOR = 1.05
D.MAX_STARS = 200                                  -- mehr Sterne gibt die Rufberechnung nicht

-- Hammerschlag (aktives Spiel)
D.CLICK_BASE = 1
D.STRIKE_RATE = 12          -- höchstens 12 gewertete Schläge je Sekunde (Eimer mit 12 Plätzen)
D.STRIKE_BURST = 12

-- Werkstück: alle n Schläge fertig, Lohn = Sekunden Ertrag + Vielfaches des Schlagwerts.
D.WORKPIECE_STRIKES = 40
D.WORKPIECE_SECONDS = 10
D.WORKPIECE_CLICKS = 10

-- Eilauftrag des Goblin-Kuriers (nur bei geöffneter Schmiede).
D.COURIER_FIRST = 45        -- Sekunden nach dem Öffnen bis zum ersten Kurier
D.COURIER_MIN = 90          -- Abstand zwischen zwei Kurieren (gleichverteilt)
D.COURIER_MAX = 150
D.COURIER_STAY = 12         -- so lange wartet er
D.RUSH_SECONDS = 20
D.RUSH_FACTOR = 3           -- Ertrag und Schläge ×3

-- Abwesenheit (06 §6): Anteil des Ertrags und Obergrenze in Sekunden.
D.OFFLINE_EFF = 0.5
D.OFFLINE_CAP = 8 * 3600
D.CLOCK_REPAIR = 86400      -- Zeitstempel mehr als so weit in der Zukunft gilt als beschädigt und wird repariert (E-WW18)
D.SESSION_MAX_STEP = 60     -- größter Zeitschritt in der offenen Schmiede (Ladebildschirm, Ruckler)

-- Werkzeuge: einmalige Käufe. effect: clickMult, clickShare (Anteil am Ertrag je Schlag), station (Index, ×2),
-- courierStay, rushSeconds, workpiece (Schläge), offlineEff, offlineCap. need: Ausbaustufe und/oder Stationsstufe.
D.TOOLS = {
    { id = "hammer1",  cost = 60,      clickMult = 2,                       icon = "Interface\\Icons\\Spell_Nature_ThunderClap" },
    { id = "apron",    cost = 700,     clickShare = 0.02,                   icon = "Interface\\Icons\\INV_Misc_LeatherScrap_02" },
    { id = "bellows",  cost = 1500,    station = 1, need = { station = 1, level = 25 }, icon = "Interface\\Icons\\Spell_Fire_SelfDestruct" },
    { id = "whistle",  cost = 4000,    courierStay = 18,                    icon = "Interface\\Icons\\INV_Misc_Horn_01" },
    { id = "tongs",    cost = 9000,    workpiece = 30,                      icon = "Interface\\Icons\\INV_Misc_Gear_02" },
    { id = "diamond",  cost = 14000,   station = 2, need = { station = 2, level = 25 }, icon = "Interface\\Icons\\INV_Misc_Gem_Diamond_01" },
    { id = "hammer2",  cost = 25000,   clickMult = 2, need = { stage = 2 }, icon = "Interface\\Icons\\INV_Hammer_14" },
    { id = "contract", cost = 60000,   rushSeconds = 30, need = { stage = 2 }, icon = "Interface\\Icons\\INV_Letter_17" },
    { id = "toolkit",  cost = 180000,  station = 3, need = { station = 3, level = 25 }, icon = "Interface\\Icons\\INV_Misc_EngGizmos_05" },
    { id = "night1",   cost = 250000,  offlineEff = 0.75, need = { stage = 2 }, icon = "Interface\\Icons\\INV_Misc_PocketWatch_01" },
    { id = "crucible", cost = 2.6e6,   station = 4, need = { station = 4, level = 25 }, icon = "Interface\\Icons\\INV_Ore_Thorium_01" },
    { id = "hammer3",  cost = 5e6,     clickMult = 2, clickShare = 0.03, need = { stage = 3 }, icon = "Interface\\Icons\\Spell_Holy_SealOfRighteousness" },
    { id = "lantern",  cost = 2e7,     offlineCap = 16 * 3600, need = { stage = 3 }, icon = "Interface\\Icons\\Spell_Holy_AuraOfLight" },
    { id = "display",  cost = 4.2e7,   station = 5, need = { station = 5, level = 25 }, icon = "Interface\\Icons\\INV_Misc_Coin_04" },
    { id = "valve",    cost = 7.5e8,   station = 6, need = { station = 6, level = 25 }, icon = "Interface\\Icons\\Spell_Nature_Cyclone" },
    { id = "anvil",    cost = 2e9,     clickShare = 0.03, need = { stage = 3 }, icon = "Interface\\Icons\\Trade_BlackSmithing" },
    { id = "ember",    cost = 5e10,    offlineCap = 24 * 3600, need = { stage = 3 }, icon = "Interface\\Icons\\Spell_Fire_SealOfFire" },
}

-- Schichtbericht (02 §4): ab wann eine Schicht verbucht wird und wann sie spätestens schließt.
D.SHIFT_MIN_SECONDS = 120
D.SHIFT_MIN_ACTIONS = 10
D.SHIFT_MAX_SECONDS = 20 * 60
