local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Klang (Phase 1b)
    Games/ArgusFinalAssault/Render/Sound.lua

    Umsetzungsvertrag §8.6 [E O-19]: Blizzard-SoundKits über PlaySound(kit, "SFX"), Quelle ist allein der Ereignisring
    der Simulation (nie die Projektilschleife). Drosselung je Kategorie, höchstens 4 gleichzeitige Klänge (Ringliste;
    eine höhere Priorität verdrängt die älteste niedrigste mit StopSound). „nur wichtige“ spielt nur Priorität 1 und 2.
    Die SoundKit-Nummern sind Platzhalter für den Prototyp [B]; die Hörprüfung (PR-13) entscheidet Kanal und Auswahl.

    Phase 7 (E-10-7): eigene Klänge aus assets/sound (OGG) über PlaySoundFile(pfad, "SFX"); Arten mit `file` statt
    `kit`, Stimmenlänge je Art (`life`). Musik: Hintergrund je Kapitel und Bossmusik je Boss über PlayMusic (Kanal
    Musik, läuft in Schleife); StopMusic nur, wenn dieses Spiel die Musik gestartet hat. Schalter `music` in den
    Einstellungen; Snd:SyncMusic() folgt ihm im Takt. Zuordnung in Snd.MUSIC (Siles prüft und tauscht ggf.).
    Pause und Beenden stoppen die laufenden Klänge des Spiels (Snd:StopVoices, Audit 1.3.0, N-033), nicht die Musik.
]]

local A = _G.ArcadiaNexus
local Snd = {}
A.AFA_Sound = Snd

Snd.MAX_VOICES = 4
Snd.VOICE_LIFE = 0.8         -- angenommene Klanglänge (s), danach gilt die Stimme als frei
Snd.DIR = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\sound\\"

-- kit, prio (1 hoch … 4 niedrig), gap = Mindestabstand (s), perSecond = höchstens je Sekunde
-- file = Datei in assets/sound (ohne .ogg), life = Klanglänge (s) für die Stimmenbelegung
Snd.KINDS = {
    win      = { kit = 888,   prio = 2, gap = 0 },        -- LEVELUP
    loss     = { kit = 847,   prio = 2, gap = 0 },
    matrix   = { kit = 11685, prio = 2, gap = 0.2 },
    hit      = { kit = 847,   prio = 2, gap = 0.25 },
    banner   = { kit = 11685, prio = 2, gap = 1.0 },
    shield   = { file = "heal_shield",            prio = 2, gap = 0.5,  life = 0.5 },
    kill     = { file = "explosion_enemy_defeat", prio = 3, gap = 0.08, perSecond = 6, life = 0.5 },
    bossKill = { file = "explosion_boss",         prio = 2, gap = 0.15, life = 0.5 },
    mine     = { file = "explosion_mines",        prio = 3, gap = 0.1,  perSecond = 4, life = 0.5 },
    asteroid = { file = "explosion_asteroid",     prio = 3, gap = 0.1,  perSecond = 4, life = 0.5 },
    powerup  = { file = "power_up",               prio = 2, gap = 0.1,  life = 0.5 },
    laser    = { file = "laser",                  prio = 2, gap = 0.3,  life = 3.1 },
    shoot    = { file = "player_shoot",           prio = 4, gap = 0.25, life = 0.5 },
}

-- Musik (Datei ohne .ogg). Kapitel → Hintergrund; Boss-ID → Bossmusik (4 Stücke für 5 Bosse, das erste doppelt).
Snd.MUSIC = {
    chapters = { "backround_music_01", "backround_music_02", "backround_music_03", "backround_music_04",
                 "backround_music_05" },
    bosses = {
        b_garothis   = "boss_music_01",
        b_hulgrath   = "boss_music_02",
        b_xalithar   = "boss_music_03",
        b_argorok    = "boss_music_04",
        b_mothership = "boss_music_01",
    },
    credits = "backround_music_05",
}
-- Kraftfeld-Power-ups klingen wie der Schild
Snd.HEAL_POWERUPS = { shield = true, repair = true }

local function Now() return GetTime and GetTime() or 0 end

function Snd:Reset()
    self.last, self.window, self.count = {}, {}, {}
    self.voices = self.voices or {}
    for i = 1, Snd.MAX_VOICES do self.voices[i] = self.voices[i] or {}; self.voices[i].t = -1e9 end
    self.played, self.dropped = 0, 0
end
Snd:Reset()

local function Enabled(prio)
    local S = A.AFA_Settings
    if not S or not S:Get("sound") then return false end
    return prio < 3 or S:Get("soundAmount") == "all"
end

--- Stimme wählen: freie zuerst, sonst die älteste mit niedrigerer Priorität (wird gestoppt). nil = verwerfen.
function Snd:_Voice(prio, now)
    local best, bestScore
    for i = 1, Snd.MAX_VOICES do
        local v = self.voices[i]
        if now - v.t >= (v.life or Snd.VOICE_LIFE) then return v end
        if v.prio > prio then
            local score = v.prio * 1000 - v.t
            if not bestScore or score > bestScore then best, bestScore = v, score end
        end
    end
    if best and best.handle and StopSound then StopSound(best.handle) end
    return best
end

--- Laufende Klänge dieses Spiels stoppen und ihre Stimmen freigeben; Musik und fremde Klänge bleiben unberührt.
function Snd:StopVoices()
    for i = 1, Snd.MAX_VOICES do
        local v = self.voices[i]
        if v.handle and StopSound then StopSound(v.handle) end
        v.handle, v.t = nil, -1e9
    end
end

--- Klang einer Kategorie spielen (mit Drosselung). Rückgabe: true, wenn gespielt.
function Snd:Play(kind)
    local k = Snd.KINDS[kind]
    if not k or not Enabled(k.prio) then return false end
    local now = Now()
    if now - (self.last[kind] or -1e9) < k.gap then self.dropped = self.dropped + 1; return false end
    if k.perSecond then
        if now - (self.window[kind] or -1e9) >= 1 then self.window[kind], self.count[kind] = now, 0 end
        if (self.count[kind] or 0) >= k.perSecond then self.dropped = self.dropped + 1; return false end
        self.count[kind] = (self.count[kind] or 0) + 1
    end
    local v = self:_Voice(k.prio, now)
    if not v then self.dropped = self.dropped + 1; return false end
    self.last[kind] = now
    local _, handle
    if k.file then
        if PlaySoundFile then _, handle = PlaySoundFile(Snd.DIR .. k.file .. ".ogg", "SFX") end
    else
        _, handle = PlaySound(k.kit, "SFX")
    end
    v.t, v.prio, v.handle, v.life = now, k.prio, handle, k.life or Snd.VOICE_LIFE
    self.played = self.played + 1
    return true
end

--- Ereignis aus dem Simulationsring (AFA_Sim.EV) auf eine Kategorie abbilden. st = Simulation (Bossmusik).
function Snd:OnEvent(code, a, b, st)
    local EV = A.AFA_Sim.EV
    if code == EV.KILL then
        self:Play((b and b % 4 >= 2) and "bossKill" or "kill")          -- b-Bit 2 = Bosskomponente
    elseif code == EV.HIT or code == EV.BODY then self:Play("hit")
    elseif code == EV.MATRIX then self:Play("matrix")
    elseif code == EV.SHIELD_UP then self:Play("shield")
    elseif code == EV.POWERUP then
        local kind = A.AFA_Data and A.AFA_Data.PowerUps and A.AFA_Data.PowerUps.order[a]
        self:Play(Snd.HEAL_POWERUPS[kind] and "shield" or "powerup")
    elseif code == EV.EXPIRE and a == 1 then self:Play("mine")
    elseif code == EV.OBSTACLE_DOWN then self:Play("asteroid")
    elseif code == EV.LASER then self:Play("laser")
    elseif code == EV.BOSS_DOWN then self:Play("bossKill")
    elseif code == EV.BOSS_START then
        local boss = st and st.boss
        if boss and boss.kind == "boss" then self:StartMusic(Snd.MUSIC.bosses[boss.id]) end
    elseif code == EV.WIN then self:Play("win")
    elseif code == EV.LOSS then self:Play("loss")
    elseif code == EV.BANNER and a then self:Play("banner")
    end
end

-- ── Musik ───────────────────────────────────────────────────────
local function MusicOn()
    local S = A.AFA_Settings
    return S and S:Get("music") and true or false
end

--- Musikstück wählen und (wenn erlaubt) spielen. nil = nichts ändern. Merkt sich den Wunsch auch bei aus.
function Snd:StartMusic(name)
    if not name then return false end
    self.wantMusic = name
    if not MusicOn() then return false end
    if self.musicPlaying == name then return true end
    if PlayMusic then PlayMusic(Snd.DIR .. name .. ".ogg") end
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
    if StopMusic then StopMusic() end
end

--- Dem Schalter `music` folgen (im Takt): aus → stoppen, wieder an → gewünschtes Stück fortsetzen.
function Snd:SyncMusic()
    local on = MusicOn()
    if not on and self.musicPlaying then self:StopMusic(true)
    elseif on and self.wantMusic and self.musicPlaying ~= self.wantMusic then self:StartMusic(self.wantMusic) end
end
