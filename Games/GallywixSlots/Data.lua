local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/GallywixSlots/Data.lua
-- Alle Balancingwerte von „Gallywix - Fistful of Fortune“ an einer Stelle (docs/GDD/GallywixSlots/01_GDD.md §2–§6,
-- 02 §2.1). Reine Daten, keine Logik. Jede Werteänderung erhöht RULE_VERSION; laufende Partien behalten ihre Version.
-- Die Python-Referenz _tools/gws_reference.py liest diese Datei, die Suite gws_logic prüft Summen und Formen.

local D = {}
ArcadiaNexus.GWS_Data = D

D.RULE_VERSION = 1

-- Symbole in fester Reihenfolge: 1–3 Münzen, 4–8 weitere Gewinnsymbole, 9–11 Bonussymbole (Scatter).
D.SYMBOLS = { "copper", "silver", "gold", "rocket", "bomb", "gem", "chest", "gallywix", "clock", "vault", "dynamite" }
D.WEIGHTS = { 240, 190, 150, 110, 80, 60, 40, 25, 45, 35, 25 }    -- Promille, Summe 1000
D.WIN_SYMBOLS = 8                                                -- 1..8 zahlen auf Linien
D.COINS = 3                                                      -- 1..3 zahlen als Paar auf Walze 1+2
D.GALLYWIX, D.CLOCK, D.VAULT, D.DYNAMITE = 8, 9, 10, 11

-- Linienfaktoren in Viertel-Einheiten (×0,25 = 1): drei gleiche je Gewinnsymbol, Münzpaar von links.
D.THREE_Q = { 2, 4, 9, 12, 20, 40, 80, 200 }                     -- Gold ×2,25 (E-GS-B1, Startwert ×2)
D.PAIR_Q = { 1, 1, 1 }

-- Linien: Index = (Zeile − 1) · 3 + Walze; erstes Element Walze 1, zweites Walze 2.
D.LINES = { { 1, 2, 3 }, { 4, 5, 6 }, { 7, 8, 9 }, { 1, 5, 9 }, { 7, 5, 3 } }

-- Schlag: Stufenfaktor als Bruch je Anzahl erfolgreicher Schläge 0..3, geheimes Limit gleichverteilt.
D.STAGE = { { 1, 1 }, { 3, 2 }, { 2, 1 }, { 5, 1 } }
D.LIMITS = { 1, 2, 3 }
D.MAX_STRIKES = 3

-- Boni (Scatter ab D.SCATTER gleichen Symbolen an beliebigen Positionen)
D.SCATTER = 3
D.FREE_SPINS = 3
D.VAULT_H = { 1, 2, 4, 6, 10 }                                   -- Tresorwerte in Halben (×0,5 … ×5)
D.VAULT_DOORS = 5
D.VAULT_PICKS = 3
D.BONUS_ORDER = { "dyn", "vault", "free" }                       -- Reihenfolge nach der regulären Auszahlung

-- Konto und Partie
D.BETS = { 25, 50, 100, 200 }
D.START_CAPITAL = 1000
D.MIN_BET = 25
D.ROUNDS = 10

-- Höchste Einzelauszahlung je Einsatz (Ergebnisprüfung): 5 Gallywix-Linien × 50 × 5 bzw. Tresor 10.
D.MAX_PAYOUT_PER_BET = 1250
