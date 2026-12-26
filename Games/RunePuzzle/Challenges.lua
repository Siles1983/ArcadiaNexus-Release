local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/RunePuzzle/Challenges.lua
-- Tages-Challenges von Rune Puzzle (GDD §8.2). Metrik "stat" liest GAME_RESULT.stats (Core/ChallengeManager.lua).

ArcadiaNexus.ChallengeManager:RegisterChallenges("RUNEPUZZLE", {
    { id = "d_rp_score", diff = "EASY", title_de = "Runenleger", title_en = "Rune Setter",
      desc_de = "Erreiche 500 Punkte in einer Partie Rune Puzzle", desc_en = "Reach 500 points in one game of Rune Puzzle",
      goal = 500, metric = "score", reward = { xp = 25, gold = 2 } },
    { id = "d_rp_lines", diff = "MEDIUM", title_de = "Tafelpflege", title_en = "Tablet Keeper",
      desc_de = "Löse heute 25 Reihen oder Spalten in Rune Puzzle auf", desc_en = "Clear 25 rows or columns in Rune Puzzle today",
      goal = 25, metric = "stat", stat = "lines", statMode = "sum", reward = { xp = 45, gold = 4 } },
    { id = "d_rp_combo", diff = "MEDIUM", title_de = "Runenkette", title_en = "Rune Chain",
      desc_de = "Erreiche in Rune Puzzle eine Combo der Stufe 6", desc_en = "Reach a level 6 combo in Rune Puzzle",
      goal = 6, metric = "stat", stat = "bestCombo", reward = { xp = 45, gold = 4 } },
    { id = "d_rp_multi", diff = "HARD", title_de = "Dreifache Glyphe", title_en = "Triple Glyph",
      desc_de = "Löse in Rune Puzzle 3 Reihen oder Spalten gleichzeitig auf",
      desc_en = "Clear 3 rows or columns at once in Rune Puzzle",
      goal = 3, metric = "stat", stat = "bestMulti", reward = { xp = 70, gold = 7 } },
})
