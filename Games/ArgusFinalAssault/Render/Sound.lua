local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Klang und Musik (Remaster, docs/GDD/ArgusFinalAssault/Remaster/07_KLANGKONZEPT.md)
    Games/ArgusFinalAssault/Render/Sound.lua

    Alle Klänge laufen über UI.Sounds. Anlässe im Level sind die Ereignisse der Simulation (OnEvent) und der Stand des
    Schiffs je Bild (Frame), nie die Projektilschleife; den Funk meldet Render/Exarch.lua, die Werft Render/Hangar.lua.
    Höchstens MAX_VOICES Klänge zugleich: Rang 1 ist der wichtigste und verdrängt den ältesten mit dem niedrigsten Rang.
    „Nur wichtige“ (soundAmount) spielt Rang 1 und 2. Dateien erzeugt _tools/gen_afa_sounds.py.

    Musik (assets/music): Hintergrund je Kapitel, Bossmusik je Boss. Schalter `music`; Snd:SyncMusic() folgt ihm im Takt.
    Pause und Beenden stoppen die Klänge des Spiels (Snd:StopVoices, Audit 1.3.0, N-033), die Pause nicht die Musik.
]]

local A = ArcadiaNexus
local Snd = {}
A.AFA_Sound = Snd

Snd.MAX_VOICES = 6
Snd.BOSS_REST = 2.4          -- so lange gehört der Untergang eines Bosses sich selbst, erst dann folgt der Sieg (s)

local SHOTS, BLASTS, SHIP, WARN, RADIO = "soundShots", "soundBlasts", "soundShip", "soundWarnings", "soundRadio"
local set = A.UI.Sounds.New({
    dir      = "Games\\ArgusFinalAssault\\assets\\sound\\",
    settings = function() return A.AFA_Settings end,
    master   = "sound",
    cues     = {
        shot         = { file = { "afa_shot1", "afa_shot2", "afa_shot3" }, switch = SHOTS },
        hit_shield   = { file = "afa_hit_shield", switch = SHIP },
        hit_hull     = { file = "afa_hit_hull", switch = SHIP },
        low          = { file = "afa_low", switch = SHIP },
        shield       = { file = "afa_shield", switch = SHIP },
        powerup      = { file = "afa_powerup", switch = SHIP },
        matrix_ready = { file = "afa_matrix_ready", switch = SHIP },
        lightwave    = { file = "afa_lightwave", switch = SHIP },
        naaru        = { file = "afa_naaru", switch = SHIP },
        bastion      = { file = "afa_bastion", switch = SHIP },
        win          = { shared = "win", switch = SHIP },
        lose         = { shared = "lose", switch = SHIP },
        boom         = { file = { "afa_boom1", "afa_boom2", "afa_boom3" }, switch = BLASTS },
        boom_big     = { file = "afa_boom_big", switch = BLASTS },
        mine         = { file = "afa_mine", switch = BLASTS },
        rock         = { file = "afa_rock", switch = BLASTS },
        boss_part    = { file = "afa_boss_part", switch = BLASTS },
        boss_down    = { file = "afa_boss_down", switch = BLASTS },
        charge       = { file = "afa_charge", switch = WARN },
        mark         = { file = "afa_mark", switch = WARN },
        impact       = { file = "afa_impact", switch = WARN },
        laser        = { file = "afa_laser", switch = WARN },
        anomaly      = { file = "afa_anomaly", switch = WARN },
        portal       = { file = "afa_portal", switch = WARN },
        phase        = { file = "afa_phase", switch = WARN },
        alarm        = { file = "afa_alarm", switch = WARN },
        reserve      = { file = "afa_reserve", switch = WARN },
        radio        = { file = "afa_radio", switch = RADIO },
        buy          = { file = "afa_buy", switch = RADIO },
        equip        = { file = "afa_equip", switch = RADIO },
        invalid      = { shared = "invalid", switch = RADIO },
    },
})

-- rank 1 (wichtig) … 4, gap = Mindestabstand (s), life = Länge (s) für die Stimmenbelegung. win und lose folgen über Follow.
Snd.KINDS = {
    shot         = { rank = 4, gap = 0.25, life = 0.15 },
    hit_shield   = { rank = 1, gap = 0.25, life = 0.60 },
    hit_hull     = { rank = 1, gap = 0.25, life = 0.70 },
    low          = { rank = 1, gap = 1.0,  life = 1.15 },
    shield       = { rank = 2, gap = 0.5,  life = 0.95 },
    powerup      = { rank = 2, gap = 0.1,  life = 0.60 },
    matrix_ready = { rank = 2, gap = 0.5,  life = 1.00 },
    lightwave    = { rank = 1, gap = 0.2,  life = 1.35 },
    naaru        = { rank = 1, gap = 0.2,  life = 1.70 },
    bastion      = { rank = 1, gap = 0.2,  life = 1.10 },
    boom         = { rank = 3, gap = 0.10, life = 0.42 },
    boom_big     = { rank = 2, gap = 0.15, life = 1.10 },
    mine         = { rank = 3, gap = 0.12, life = 0.50 },
    rock         = { rank = 3, gap = 0.12, life = 0.60 },
    boss_part    = { rank = 2, gap = 0.1,  life = 1.20 },
    boss_down    = { rank = 1, gap = 0.5,  life = 2.60 },
    charge       = { rank = 1, gap = 0.5,  life = 0.95 },
    mark         = { rank = 2, gap = 0.6,  life = 0.38 },
    impact       = { rank = 3, gap = 0.15, life = 0.55 },
    laser        = { rank = 2, gap = 0.3,  life = 1.00 },
    anomaly      = { rank = 2, gap = 0.5,  life = 0.95 },
    portal       = { rank = 2, gap = 0.3,  life = 1.10 },
    phase        = { rank = 1, gap = 0.5,  life = 1.15 },
    alarm        = { rank = 1, gap = 1.0,  life = 0.95 },
    reserve      = { rank = 2, gap = 1.0,  life = 1.50 },
    radio        = { rank = 3, gap = 1.0,  life = 0.26 },
    buy          = { rank = 2, gap = 0.1,  life = 0.75 },
    equip        = { rank = 2, gap = 0.1,  life = 0.20 },
    invalid      = { rank = 2, gap = 0.2,  life = 0.30 },
}
Snd.BIG_RADIUS = 18          -- ab diesem Radius klingt ein Gegner groß

-- Musik (Datei ohne .ogg). Kapitel → Hintergrund; Boss-ID → Bossmusik. Schnitt und Lautheit: Remaster/bau_musik.py.
local MUSIC_DIR = "Games\\ArgusFinalAssault\\assets\\music\\"
Snd.MUSIC = {
    chapters = { "afa_music_c1", "afa_music_c2", "afa_music_c3", "afa_music_c4", "afa_music_c5" },
    bosses = {
        b_garothis   = "boss_music_01",
        b_hulgrath   = "boss_music_02",
        b_xalithar   = "boss_music_03",
        b_argorok    = "boss_music_04",
        b_mothership = "afa_music_b5",
    },
    credits = "afa_music_end",
}
-- Kraftfeld-Power-ups klingen wie der Schild
Snd.HEAL_POWERUPS = { shield = true, repair = true }

--- Neuer Versuch: alles still. st = Simulation (Stand des Schiffs, damit der erste Treffer richtig zählt).
function Snd:Reset(st)
    self:StopVoices()
    self.last, self.bossDownAt = {}, nil
    local p = st and st.player
    self.hull, self.charges, self.low = p and p.hull, p and p.charges, false
end

--- Laufende und wartende Klänge dieses Spiels beenden; Musik und fremde Klänge bleiben unberührt.
function Snd:StopVoices()
    set:Cancel()
    self.voices = self.voices or {}
    for i = 1, Snd.MAX_VOICES do
        local v = self.voices[i] or {}
        self.voices[i] = v
        if v.handle then StopSound(v.handle) end
        v.handle, v.ends = nil, 0
    end
end
Snd:Reset()

--- Freie Stimme, sonst die älteste mit dem niedrigsten Rang unter `rank` (wird gestoppt). nil = verwerfen.
function Snd:_Voice(rank, now)
    local worst
    for i = 1, Snd.MAX_VOICES do
        local v = self.voices[i]
        if now >= v.ends then return v end
        if v.rank > rank and (not worst or v.rank > worst.rank or v.rank == worst.rank and v.t < worst.t) then worst = v end
    end
    if worst and worst.handle then StopSound(worst.handle) end
    return worst
end

--- Klang spielen, wenn Schalter, Menge, Mindestabstand und Stimmen es erlauben. Rückgabe: true, wenn gespielt.
function Snd:Play(kind)
    local k, now = Snd.KINDS[kind], GetTime()
    if not set:IsOn(kind) or k.rank > 2 and A.AFA_Settings:Get("soundAmount") ~= "all" then return false end
    if now - (self.last[kind] or -1e9) < k.gap then return false end
    local v = self:_Voice(k.rank, now)
    if not v then return false end
    self.last[kind] = now
    v.t, v.ends, v.rank, v.handle = now, now + k.life, k.rank, set:Play(kind)
    return true
end

--- Sieg oder Niederlage: nach dem letzten Klang, nach einem Boss erst, wenn dessen Explosion verklungen ist.
function Snd:_Ending(kind)
    local now = GetTime()
    set:Touch()
    set:Follow(kind, math.max(0.35, (self.bossDownAt or -1e9) + Snd.BOSS_REST - now))
end

--- Ereignis aus dem Simulationsring (AFA_Sim.EV). size = Radius am Ort des Ereignisses.
function Snd:OnEvent(code, a, b, st, size)
    local EV = A.AFA_Sim.EV
    if code == EV.KILL then
        self:Play((b or 0) % 4 >= 2 and "boss_part" or (size or 0) >= Snd.BIG_RADIUS and "boom_big" or "boom")   -- b-Bit 2 = Bosskomponente
    elseif code == EV.HIT or code == EV.BODY then
        self:Play(b < (self.hull or b + 1) and "hit_hull" or "hit_shield")
        self.hull = b
    elseif code == EV.MATRIX then self:Play(A.AFA_Data.Upgrades.abilityOrder[b])
    elseif code == EV.SHIELD_UP then self:Play("shield")
    elseif code == EV.POWERUP then
        self:Play(Snd.HEAL_POWERUPS[A.AFA_Data.PowerUps.order[a]] and "shield" or "powerup")
    elseif code == EV.EXPIRE and a == 1 then self:Play("mine")
    elseif code == EV.OBSTACLE_DOWN then self:Play("rock")
    elseif code == EV.LASER then self:Play("laser")
    elseif code == EV.ZONE then self:Play(a == 1 and "mark" or "impact")
    elseif code == EV.ANOMALY and a == 1 then self:Play("anomaly")
    elseif (code == EV.PORTAL or code == EV.SITE) and a >= 1 then self:Play("portal")
    elseif code == EV.RESERVE and a == 1 then self:Play("reserve")
    elseif code == EV.BOSS_WARN then self:Play("charge")
    elseif code == EV.BOSS_PHASE then self:Play("phase")
    elseif code == EV.BOSS_DOWN then
        if self:Play("boss_down") then self.bossDownAt = GetTime() end
    elseif code == EV.BOSS_START then
        local boss = st and st.boss
        if boss and boss.kind == "boss" then self:StartMusic(Snd.MUSIC.bosses[boss.id]) end
    elseif code == EV.WIN then self:_Ending("win")
    elseif code == EV.LOSS then self:_Ending("lose")
    end
end

--- Je Bild nach den Ereignissen: eigener Schuss, Matrix wieder bereit, Hülle fast leer (einmal je Notlage).
function Snd:Frame(st, fired)
    self:SyncMusic()
    if st.result then return end
    local p, limit = st.player, A.AFA_Renderer.CFG.radio.lowHull
    if fired then self:Play("shot") end
    if p.charges > (self.charges or p.charges) then self:Play("matrix_ready") end
    local low = not p.dead and p.hull <= limit and p.hullMax > limit
    if low and not self.low then self:Play("low") end
    self.hull, self.charges, self.low = p.hull, p.charges, low
end

-- ── Musik ───────────────────────────────────────────────────────
--- Musikstück wählen und (wenn erlaubt) spielen. nil = nichts ändern. Merkt sich den Wunsch auch bei aus.
function Snd:StartMusic(name)
    if not name then return false end
    self.wantMusic = name
    if not A.AFA_Settings:Get("music") then return false end
    if self.musicPlaying == name then return true end
    A.UI.Sounds.StartMusic(MUSIC_DIR, name)
    self.musicPlaying = name
    return true
end

--- Hintergrundmusik eines Kapitels (1…5).
function Snd:StartChapterMusic(chapter)
    local list = Snd.MUSIC.chapters
    return self:StartMusic(list[chapter] or list[1])
end

--- Musik beenden (nur unsere). keepWish = Wunsch behalten (Schalter aus), sonst vergessen.
function Snd:StopMusic(keepWish)
    if not keepWish then self.wantMusic = nil end
    if not self.musicPlaying then return end
    self.musicPlaying = nil
    A.UI.Sounds.StopMusic()
end

--- Dem Schalter `music` folgen (im Takt): aus → stoppen, wieder an → gewünschtes Stück fortsetzen.
function Snd:SyncMusic()
    local on = A.AFA_Settings:Get("music")
    if not on and self.musicPlaying then self:StopMusic(true)
    elseif on and self.wantMusic and self.musicPlaying ~= self.wantMusic then self:StartMusic(self.wantMusic) end
end
