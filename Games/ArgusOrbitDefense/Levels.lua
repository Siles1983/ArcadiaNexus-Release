-- ============================================================
--  ArgusOrbitDefense – Levels.lua
--  Die 30 Level (docs/GDD/ArgusOrbitDefense/01_GDD.md §6): drei Kapitel zu zehn, am Ende je ein Boss.
--
--  Felder:
--    kind    "clear" räumen | "protect" Naaru-Kristall | "collect" Kristalle | "survive" Zeit | "convoy" | "boss"
--    rocks   { groß, mittel, klein } zu Beginn
--    ice/fel Anteil der Brocken aus Eis bzw. Teufelsgestein (0 bis 1)
--    foes    Gegner zu Beginn: "hunter", "mine", "shield"
--    waves   protect: { groß, mittel, klein, Gegner … } je Welle
--    need, cores     collect: Kristalle insgesamt, so viele Felsen mit Kern gleichzeitig
--    time            survive: Sekunden
--    cap, every      Nachschub: alle `every` s ein Fels, solange weniger als `cap` da sind
--    more, moreEvery Nachschub an Gegnern der Reihe nach, höchstens zwei gleichzeitig
--    value   Punktwert ohne Schwierigkeitsfaktor. Er gleicht dem Höchstwert desselben Levels in 1.3.0, damit die
--            Bestenlisten vergleichbar bleiben (§9). Nicht ändern.
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
local Logic = ArcadiaNexus.AOD_Logic

Logic.LEVELS = {
    -- Kapitel 1: Trümmergürtel
    { value=1040, kind="clear",   rocks={2,0,0} },
    { value=1560, kind="clear",   rocks={3,0,0} },
    { value=1810, kind="collect", rocks={0,1,0}, need=4, cores=2 },
    { value=2060, kind="clear",   rocks={3,2,0} },
    { value=2160, kind="survive", rocks={2,1,0}, time=45, cap=6, every=4.5 },
    { value=2430, kind="protect", waves={ {1,1,0}, {1,2,0}, {2,1,0} } },
    { value=2680, kind="clear",   rocks={3,2,1}, foes={"hunter"} },
    { value=2780, kind="convoy",  rocks={2,1,0}, cap=6, every=6 },
    { value=2930, kind="collect", rocks={1,1,0}, need=6, cores=2, foes={"hunter"} },
    { value=3300, kind="boss",    boss=1 },
    -- Kapitel 2: Eisschleier
    { value=3550, kind="clear",   rocks={3,2,0}, ice=0.6, foes={"hunter"} },
    { value=3800, kind="protect", ice=0.4, waves={ {1,2,0}, {2,1,0}, {2,2,0,"hunter"} } },
    { value=3900, kind="survive", rocks={2,2,0}, ice=0.5, time=60, cap=8, every=4, more={"hunter"}, moreEvery=20 },
    { value=4070, kind="convoy",  rocks={2,2,0}, ice=0.5, cap=7, every=5.5, foes={"hunter"} },
    { value=4570, kind="clear",   rocks={4,2,0}, ice=0.4, foes={"mine","hunter"} },
    { value=4670, kind="collect", rocks={1,2,0}, ice=0.5, need=7, cores=2, foes={"mine"} },
    { value=4820, kind="protect", ice=0.4, waves={ {2,1,0}, {2,2,0,"hunter"}, {2,2,1,"mine"} } },
    { value=5190, kind="convoy",  rocks={3,1,0}, ice=0.4, cap=8, every=5, foes={"mine","hunter"} },
    { value=5440, kind="survive", rocks={3,1,0}, ice=0.5, time=65, cap=9, every=3.6, more={"hunter","mine"}, moreEvery=16 },
    { value=5790, kind="boss",    boss=2, ice=0.7 },
    -- Kapitel 3: Glut von Argus
    { value=5940, kind="clear",   rocks={4,1,0}, fel=0.6, foes={"hunter"} },
    { value=6310, kind="collect", rocks={1,2,0}, ice=0.2, fel=0.4, need=7, cores=3, foes={"hunter","hunter"} },
    { value=6560, kind="convoy",  rocks={3,1,0}, ice=0.2, fel=0.4, cap=8, every=5, foes={"hunter","mine"} },
    { value=6910, kind="clear",   rocks={4,3,0}, ice=0.2, fel=0.3, foes={"shield","hunter"} },
    { value=7080, kind="protect", ice=0.2, fel=0.3, waves={ {2,2,0,"shield"}, {3,1,0,"hunter"}, {3,2,0,"hunter","mine"} } },
    { value=7430, kind="survive", rocks={3,2,0}, ice=0.3, fel=0.3, time=75, cap=10, every=3.3, more={"hunter","shield","mine"}, moreEvery=14 },
    { value=7680, kind="collect", rocks={2,2,0}, ice=0.2, fel=0.3, need=8, cores=3, foes={"shield","mine"} },
    { value=8200, kind="convoy",  rocks={3,2,0}, ice=0.2, fel=0.3, cap=9, every=4.5, foes={"shield","hunter"} },
    { value=8450, kind="protect", ice=0.2, fel=0.3, waves={ {3,1,0,"hunter"}, {3,2,0,"shield","mine"}, {3,3,0,"hunter","shield"} } },
    { value=8800, kind="boss",    boss=3, fel=1 },
}

Logic.LEVEL_COUNT = #Logic.LEVELS
Logic.KILL_SHARE  = 0.6            -- so viel vom Levelwert bringen Abschüsse höchstens
Logic.CLEAR_MIN, Logic.CLEAR_BONUS = 0.9, 0.2   -- Abschluss: 90 % plus bis zu 20 % für die Güte

function Logic:Chapter(level) return math.min(3, math.floor((level - 1) / 10) + 1) end
