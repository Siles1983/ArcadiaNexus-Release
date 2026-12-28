--[[
    ArcadiaNexus – Core/ProfileTransfer.lua
    Roadmap 1.5, Schritt 5 (Plan Abschnitt 7): Fortschritt als Text exportieren und in ein NEUES Profil importieren.

    Format:  ANX1:<prüfsumme hex8>:<base64(payload)>
        payload = eigener, längenpräfixierter Serialisierer (kein loadstring beim Import):
            n<zahl>;   s<länge>:<bytes>   T / F   { schlüssel wert … }
        Prüfsumme = Adler-32 über payload. Schützt vor Kopierfehlern, nicht vor Manipulation.

    Umfang (E-X1, wie 7.2): Profil (Level, XP, Zähler, Titel), Achievements, Bestenlisten, Login-Serie,
    Challenge-Summen, Verlauf, Tavern Gold (Stand/Gesamtsumme), Sammlungen. Nie: Spielstände, Belege, aktive Challenges,
    Match-Buchungen, Einstellungen (E-X2).

    Import (7.3): Text prüfen → in eine leere Arbeitskopie lesen → jeden Bereich gegen seinen Vertrag prüfen
    (Typen, Grenzen, bekannte Achievements/Spiele) → erst dann neues Profil (ProfileListStore.CreateFrom).
    Das aktive Profil wird nie überschrieben. Bei jedem Fehler bleibt alles unverändert.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local PT = {}
ArcadiaNexus.ProfileTransfer = PT

PT.HEADER = "ANX1"
PT.FORMAT_VERSION = 1
PT.MAX_TEXT = 1024 * 1024
local MAX_DEPTH = 12
local MAX_NODES = 300000
local MAX_NUMBER = 1e12

PT.AREAS = { "profile", "achievements", "leaderboard", "streak", "challenges", "history", "tavernGold", "collection" }

-- ── Serialisierer ────────────────────────────────────────────

local function SortedKeys(t)
    local keys = {}
    for k in pairs(t) do
        local tk = type(k)
        if tk == "string" or tk == "number" then keys[#keys + 1] = k end
    end
    table.sort(keys, function(a, b)
        local ta, tb = type(a), type(b)
        if ta ~= tb then return ta == "number" end
        return a < b
    end)
    return keys
end

local function Finite(v) return v == v and v ~= math.huge and v ~= -math.huge end

local function Encode(v, out, depth)
    local tv = type(v)
    if tv == "number" then
        if not Finite(v) then error("non-finite number") end
        out[#out + 1] = "n" .. string.format("%.17g", v) .. ";"
    elseif tv == "string" then
        out[#out + 1] = "s" .. #v .. ":" .. v
    elseif tv == "boolean" then
        out[#out + 1] = v and "T" or "F"
    elseif tv == "table" then
        if depth > MAX_DEPTH then error("too deep") end
        out[#out + 1] = "{"
        for _, k in ipairs(SortedKeys(v)) do
            local val = v[k]
            local tval = type(val)
            if tval == "number" or tval == "string" or tval == "boolean" or tval == "table" then
                Encode(k, out, depth + 1)
                Encode(val, out, depth + 1)
            end
        end
        out[#out + 1] = "}"
    else
        error("unsupported type " .. tv)
    end
end

function PT.Serialize(v)
    local out = {}
    Encode(v, out, 0)
    return table.concat(out)
end

--- Liest den Payload ohne loadstring. Rückgabe: wert | nil, grund.
function PT.Deserialize(s)
    local pos, nodes = 1, 0
    local function read(depth)
        nodes = nodes + 1
        if nodes > MAX_NODES then error("too many values") end
        local c = s:sub(pos, pos)
        if c == "n" then
            local e = s:find(";", pos + 1, true)
            if not e then error("number") end
            local num = tonumber(s:sub(pos + 1, e - 1))
            if not num or not Finite(num) then error("number") end
            pos = e + 1
            return num
        elseif c == "s" then
            local colon = s:find(":", pos + 1, true)
            local len = colon and tonumber(s:sub(pos + 1, colon - 1))
            if not len or len < 0 or len ~= math.floor(len) or colon + len > #s then error("string") end
            local str = s:sub(colon + 1, colon + len)
            pos = colon + len + 1
            return str
        elseif c == "T" or c == "F" then
            pos = pos + 1
            return c == "T"
        elseif c == "{" then
            if depth > MAX_DEPTH then error("too deep") end
            pos = pos + 1
            local t = {}
            while s:sub(pos, pos) ~= "}" do
                if pos > #s then error("table") end
                local k = read(depth + 1)
                if type(k) ~= "string" and type(k) ~= "number" then error("key") end
                t[k] = read(depth + 1)
            end
            pos = pos + 1
            return t
        end
        error("unexpected '" .. c .. "'")
    end
    local ok, value = pcall(read, 0)
    if not ok then return nil, tostring(value) end
    if pos ~= #s + 1 then return nil, "trailing data" end
    return value
end

-- ── Base64 und Prüfsumme (rein arithmetisch, Lua 5.1 ohne bit) ──

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64_INDEX = {}
for i = 1, 64 do B64_INDEX[B64:sub(i, i)] = i - 1 end

function PT.Base64Encode(data)
    local out = {}
    for i = 1, #data, 3 do
        local a, b, c = data:byte(i, i + 2)
        local n = a * 65536 + (b or 0) * 256 + (c or 0)
        local c1 = math.floor(n / 262144) % 64
        local c2 = math.floor(n / 4096) % 64
        local c3 = math.floor(n / 64) % 64
        local c4 = n % 64
        out[#out + 1] = B64:sub(c1 + 1, c1 + 1) .. B64:sub(c2 + 1, c2 + 1)
            .. (b and B64:sub(c3 + 1, c3 + 1) or "=") .. (c and B64:sub(c4 + 1, c4 + 1) or "=")
    end
    return table.concat(out)
end

function PT.Base64Decode(text)
    text = text:gsub("%s", "")
    if #text % 4 ~= 0 or text:find("[^%w%+/=]") then return nil end
    local out = {}
    for i = 1, #text, 4 do
        local chunk = text:sub(i, i + 3)
        local pad = select(2, chunk:gsub("=", ""))
        if pad > 2 or (pad > 0 and i + 3 < #text) or chunk:sub(1, 4 - pad):find("=") then return nil end
        local n = 0
        for j = 1, 4 do
            local ch = chunk:sub(j, j)
            n = n * 64 + (ch == "=" and 0 or B64_INDEX[ch])
        end
        local b1, b2, b3 = math.floor(n / 65536) % 256, math.floor(n / 256) % 256, n % 256
        if pad == 0 then out[#out + 1] = string.char(b1, b2, b3)
        elseif pad == 1 then out[#out + 1] = string.char(b1, b2)
        else out[#out + 1] = string.char(b1) end
    end
    return table.concat(out)
end

function PT.Checksum(data)
    local a, b = 1, 0
    for i = 1, #data do
        a = (a + data:byte(i)) % 65521
        b = (b + a) % 65521
    end
    return string.format("%08x", b * 65536 + a)
end

-- ── Export ───────────────────────────────────────────────────

local function Num(v) return type(v) == "number" and Finite(v) and v or nil end

--- Exportumfang aus einem Profil (nil = aktiv) zusammenstellen. Nur Werte, keine Spielstände.
function PT:Collect(profileId)
    local PLS = ArcadiaNexus.ProfileListStore
    local id = profileId or PLS.ActiveId()
    local snap = PLS.Snapshot(id, PT.AREAS)
    if not snap then return nil, "missing" end
    local entry = PLS.Get(id)
    local data = { v = PT.FORMAT_VERSION, name = entry and entry.name or nil,
        exported = GetServerTime and GetServerTime() or 0 }
    data.profile = snap.profile
    data.achievements = type(snap.achievements) == "table"
        and { unlocked = snap.achievements.unlocked, progress = snap.achievements.progress } or nil
    data.leaderboard = snap.leaderboard
    data.streak = snap.streak
    local ch = snap.challenges
    data.challenges = type(ch) == "table" and type(ch.history) == "table" and { history = ch.history } or nil
    local h = snap.history
    data.history = type(h) == "table" and { entries = h.entries } or nil
    local tg = snap.tavernGold
    data.tavernGold = type(tg) == "table" and { balance = Num(tg.balance), lifetime = Num(tg.lifetime) } or nil
    -- Ältere Versionen übergehen den Bereich; ohne Trophäen bleibt der Text wie bisher.
    local col = snap.collection
    data.collection = type(col) == "table" and type(col.unlocked) == "table" and next(col.unlocked) ~= nil
        and { unlocked = col.unlocked, revealed = col.revealed } or nil
    return data
end

--- Exporttext eines Profils (nil = aktiv). Rückgabe: text | nil, grund.
function PT:Export(profileId)
    local data, why = self:Collect(profileId)
    if not data then return nil, why end
    local ok, payload = pcall(PT.Serialize, data)
    if not ok then return nil, "serialize" end
    return PT.HEADER .. ":" .. PT.Checksum(payload) .. ":" .. PT.Base64Encode(payload)
end

-- ── Import: Text prüfen ──────────────────────────────────────

--- Rückgabe: daten | nil, grund ("empty" | "size" | "format" | "checksum" | "parse" | "version").
function PT:Decode(text)
    if type(text) ~= "string" then return nil, "empty" end
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return nil, "empty" end
    if #text > PT.MAX_TEXT then return nil, "size" end
    local head, sum, body = text:match("^(%w+):(%x%x%x%x%x%x%x%x):(.+)$")
    if head ~= PT.HEADER then return nil, "format" end
    local payload = PT.Base64Decode(body)
    if not payload then return nil, "format" end
    if PT.Checksum(payload) ~= sum:lower() then return nil, "checksum" end
    local data = PT.Deserialize(payload)
    if type(data) ~= "table" then return nil, "parse" end
    if data.v ~= PT.FORMAT_VERSION then return nil, "version" end
    return data
end

-- ── Import: Verträge je Bereich ──────────────────────────────

local function Count(n, skipped) skipped.n = skipped.n + (n or 1) end

local function NonNeg(v, maxV)
    v = Num(v)
    if not v or v < 0 or v > (maxV or MAX_NUMBER) then return nil end
    return v
end

--- Nur Zahlen, Texte (≤ 200 Zeichen) und Wahrheitswerte, begrenzte Tiefe. Unpassendes fällt weg.
--- Zahlen nur endlich, ohne Obergrenze: „Work, Work!“ zählt Marken weit über MAX_NUMBER (Audit 1.3.0, N-003).
local function PlainCopy(v, depth, skipped)
    local tv = type(v)
    if tv == "number" then if Finite(v) then return v end Count(1, skipped) return nil end
    if tv == "boolean" then return v end
    if tv == "string" then if #v <= 200 then return v end Count(1, skipped) return nil end
    if tv ~= "table" or depth > 6 then Count(1, skipped) return nil end
    local out = {}
    for k, val in pairs(v) do
        if type(k) == "string" or type(k) == "number" then out[k] = PlainCopy(val, depth + 1, skipped) end
    end
    return out
end

local PROFILE_NUMBERS = { "xp", "xpRequired", "totalXP", "totalGames", "wins", "losses", "draws" }

local function CheckProfile(p, skipped)
    if p == nil then return nil end
    if type(p) ~= "table" then return false end
    local out = {}
    local level = NonNeg(p.level, 1000)
    if not level or level < 1 or level ~= math.floor(level) then return false end
    out.level = level
    for _, k in ipairs(PROFILE_NUMBERS) do
        if p[k] ~= nil then
            local v = NonNeg(p[k])
            if v then out[k] = v else Count(1, skipped) end
        end
    end
    if type(p.activeTitle) == "string" and #p.activeTitle <= 64 then out.activeTitle = p.activeTitle end
    out.titleVisible = p.titleVisible ~= false
    return out
end

--- Fortschritt einer Gruppe: `tier` (ganzzahlig, ≥ 0) und `current` sind danach immer Zahlen (N-003).
local function CheckProgress(prog, skipped)
    local out = PlainCopy(prog, 1, skipped)
    local tier, current = out.tier, out.current
    if type(tier) ~= "number" or tier < 0 or tier ~= math.floor(tier) then
        if tier ~= nil then Count(1, skipped) end
        out.tier = 0
    end
    if type(current) ~= "number" then
        if current ~= nil then Count(1, skipped) end
        out.current = 0
    end
    return out
end

local function CheckAchievements(a, skipped)
    if a == nil then return nil end
    if type(a) ~= "table" then return false end
    local AM = ArcadiaNexus.AchievementManager
    local out = { unlocked = {}, progress = {} }
    if a.unlocked ~= nil and type(a.unlocked) ~= "table" then return false end
    for id, ts in pairs(a.unlocked or {}) do
        local known = type(id) == "string" and (not (AM and AM.FindTier) or AM:FindTier(id) ~= nil)
        if known and (type(ts) == "number" or ts == true) then out.unlocked[id] = ts else Count(1, skipped) end
    end
    if a.progress ~= nil and type(a.progress) ~= "table" then return false end
    for id, prog in pairs(a.progress or {}) do
        local known = type(id) == "string" and (not (AM and AM.HasGroup) or AM:HasGroup(id))
        if known and type(prog) == "table" then out.progress[id] = CheckProgress(prog, skipped) else Count(1, skipped) end
    end
    return out
end

--- Lebende Spiele und Spiele im Ruhestand, deren Bestenliste weiter in die Gesamterfolge zählt.
local function KnownGame(id)
    if type(id) ~= "string" then return false end
    local RC = ArcadiaNexus.RetiredContent
    if RC and RC:IsGame(id) then return RC:KeepsHistory(id) end
    local GR = ArcadiaNexus.GameRegistry
    return not (GR and GR.Exists) or GR.Exists(id) and true or false
end

local function CheckLeaderboard(lb, skipped)
    if lb == nil then return nil end
    if type(lb) ~= "table" then return false end
    local out, games = {}, 0
    for id, entry in pairs(lb) do
        if KnownGame(id) and type(entry) == "table" then
            out[id] = PlainCopy(entry, 1, skipped)
            games = games + 1
        else
            Count(1, skipped)
        end
    end
    return out, games
end

local function CheckStreak(s, skipped)
    if s == nil then return nil end
    if type(s) ~= "table" then return false end
    local out = {}
    for _, k in ipairs({ "current", "best", "lastLogin" }) do
        local v = NonNeg(s[k])
        if v then out[k] = v elseif s[k] ~= nil then Count(1, skipped) end
    end
    out.current, out.best, out.lastLogin = out.current or 0, out.best or 0, out.lastLogin or 0
    return out
end

local function CheckChallenges(c, skipped)
    if c == nil then return nil end
    if type(c) ~= "table" or (c.history ~= nil and type(c.history) ~= "table") then return false end
    local h = c.history or {}
    local out = { completedTotal = NonNeg(h.completedTotal) or 0, goldEarned = NonNeg(h.goldEarned) or 0 }
    for _, key in ipairs({ "dailyStreak", "weeklyStreak" }) do
        local st = h[key]
        if type(st) == "table" then
            out[key] = { current = NonNeg(st.current) or 0, best = NonNeg(st.best) or 0, lastPeriod = Num(st.lastPeriod) }
        end
    end
    -- Aktive Ziele werden nie übernommen: das neue Profil lost heute selbst aus.
    return { daily = {}, weekly = {}, history = out }
end

local function CheckHistory(h, skipped)
    if h == nil then return nil end
    if type(h) ~= "table" or (h.entries ~= nil and type(h.entries) ~= "table") then return false end
    local HS = ArcadiaNexus.HistoryStore
    local kinds = HS and HS.KINDS or {}
    local max = HS and HS.MAX or 300
    local out = {}
    for _, e in ipairs(h.entries or {}) do
        if type(e) == "table" and kinds[e.k] and type(e.id) == "string" and #e.id <= 100 and Num(e.t) then
            out[#out + 1] = { t = e.t, k = e.k, id = e.id, v = Num(e.v) }
        else
            Count(1, skipped)
        end
    end
    while #out > max do table.remove(out, 1); Count(1, skipped) end
    return { entries = out }
end

local function CheckGold(g, skipped)
    if g == nil then return nil end
    if type(g) ~= "table" then return false end
    local balance, lifetime = NonNeg(g.balance), NonNeg(g.lifetime)
    if (g.balance ~= nil and not balance) or (g.lifetime ~= nil and not lifetime) then return false end
    balance, lifetime = math.floor(balance or 0), math.floor(lifetime or 0)
    if lifetime < balance then lifetime = balance; Count(1, skipped) end
    return { balance = balance, lifetime = lifetime, lastFirstGameDay = 0 }
end

--- Sammlungen: nur bekannte Trophäen; enthüllt sein kann nur, was verdient ist.
local function CheckCollection(c, skipped)
    if c == nil then return nil end
    if type(c) ~= "table" or (c.unlocked ~= nil and type(c.unlocked) ~= "table")
        or (c.revealed ~= nil and type(c.revealed) ~= "table") then return false end
    local CM = ArcadiaNexus.CollectionManager
    local out = { unlocked = {}, revealed = {} }
    for id, ts in pairs(c.unlocked or {}) do
        if CM and CM:GetTrophy(id) and NonNeg(ts) then out.unlocked[id] = ts else Count(1, skipped) end
    end
    for id, on in pairs(c.revealed or {}) do
        if on == true and out.unlocked[id] then out.revealed[id] = true end
    end
    return out
end

local CHECKS = {
    { "profile", CheckProfile }, { "achievements", CheckAchievements }, { "leaderboard", CheckLeaderboard },
    { "streak", CheckStreak }, { "challenges", CheckChallenges }, { "history", CheckHistory },
    { "tavernGold", CheckGold }, { "collection", CheckCollection },
}

--- Prüft alle Bereiche in eine neue Arbeitskopie. Rückgabe: areas, summary | nil, "area", bereich.
function PT:Validate(data)
    if type(data) ~= "table" then return nil, "parse" end
    local areas, skipped = {}, { n = 0 }
    local summary = { games = 0 }
    for _, spec in ipairs(CHECKS) do
        local key, fn = spec[1], spec[2]
        local ok, value, extra = pcall(fn, data[key], skipped)
        if not ok or value == false then return nil, "area", key end
        if value ~= nil then areas[key] = value end
        if key == "leaderboard" and extra then summary.games = extra end
    end
    local count = 0
    for _ in pairs(areas.achievements and areas.achievements.unlocked or {}) do count = count + 1 end
    summary.achievements = count
    summary.level = areas.profile and areas.profile.level or 1
    summary.gold = areas.tavernGold and areas.tavernGold.balance or 0
    summary.skipped = skipped.n
    return areas, summary
end

--- Text → neues Profil. Rückgabe: id, summary | nil, grund, bereich.
function PT:Import(text, name)
    local data, why = self:Decode(text)
    if not data then return nil, why end
    local areas, summary, area = self:Validate(data)
    if not areas then return nil, summary, area end
    local PLS = ArcadiaNexus.ProfileListStore
    name = PLS.NormalizeName(name) or PLS.NormalizeName(data.name)
    if not name then return nil, "name" end
    local id, reason = PLS.CreateFrom(name, areas)
    if not id then return nil, reason end
    return id, summary
end
