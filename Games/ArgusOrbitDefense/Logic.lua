-- ============================================================
--  ArgusOrbitDefense – Logic.lua
--  Flug, Felsen, Power-ups, Punkte, Spielstand und Spieltakt. KEIN UI, KEINE WoW-API-Calls.
--
--  Aufgeteilt (docs/GDD/ArgusOrbitDefense/01_GDD.md), alles hängt an ArcadiaNexus.AOD_Logic:
--    Levels.lua    die 30 Level und der Punktwert je Level
--    Foes.lua      Jäger, Minenleger, Schildträger, Minen und Bosse
--    Missions.lua  Aufträge: aufbauen, Nachschub, geschafft oder gescheitert
--    Upgrades.lua  Verbesserungen des laufenden Durchgangs
--
--  Tick() gibt eine actions-Tabelle zurück. Zerstörte Objekte tragen im laufenden Schritt `dead` und werden am Ende
--  des Schritts entfernt. Koordinaten: x nach rechts, y nach oben. Winkel 0 zeigt nach unten (Nase der Schiffsbilder).
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.AOD_Logic = {}
local Logic = ArcadiaNexus.AOD_Logic

-- ── Spielfeld-Konstanten ──────────────────────────────────────
-- Breite wie in 1.3.0 (655 x 445), nur höher; der Renderer verkleinert das ganze Feld (GDD §4).
Logic.FIELD_W      = 655
Logic.FIELD_H      = 510

function Logic:SetFieldSize(w, h)
    self.FIELD_W = w
    self.FIELD_H = h
end

-- Schiff
Logic.TURN_SPEED   = 3.2      -- Rad/s
Logic.THRUST       = 260      -- Pixel/s²
Logic.DRAG         = 1.2      -- Dämpfung pro Sekunde
Logic.MAX_SPEED    = 320      -- Pixel/s
Logic.SHIP_RADIUS  = 14
Logic.RESPAWN_INV  = 3.0      -- Sekunden Unverwundbarkeit nach Respawn

-- Projektile
Logic.BULLET_SPEED    = 480   -- Pixel/s
Logic.BULLET_LIFETIME = 1.4   -- Sekunden
Logic.SHOOT_COOLDOWN  = 0.35  -- Sekunden zwischen Schüssen (normal)
Logic.RAPID_COOLDOWN  = 0.12  -- Sekunden (Rapid Fire)
-- Gleichzeitige Schüsse: so hoch, dass Cooldown+Lifetime limitieren, nicht der Cap.
-- Rapid (0.12s) × Spread (3) × Lifetime (1.4s) ≈ 35; Puffer für Wrap/Trägheit.
Logic.MAX_BULLETS     = 40
Logic.MAX_BULLETS_UPGRADED = 72   -- mit Weitschuss und Zwillingsrohr
Logic.BULLET_RADIUS      = 3
Logic.BULLET_WRAP_RADIUS = 28   -- Wrap-Trigger: entspricht WRAP_MARGIN damit Bullet sofort an der Feldkante wrappt

-- Meteore
-- radius     = Kollisions-Hitbox (CircleHit)
-- wrapRadius = Wrap-Trigger (Rand-Wechsel) — entspricht dem Sprite-Radius
Logic.METEOR_DEFS = {
    BIG    = { radius=20, wrapRadius=38, speedMin=40,  speedMax=70,  points=20  },
    MEDIUM = { radius=12, wrapRadius=22, speedMin=70,  speedMax=110, points=50  },
    SMALL  = { radius=7,  wrapRadius=14, speedMin=110, speedMax=170, points=100 },
}
Logic.SPLIT_ANGLE_OFFSET_MIN = math.rad(20)
Logic.SPLIT_ANGLE_OFFSET_MAX = math.rad(50)
Logic.SPLIT_SPEED_MIN = 1.3
Logic.SPLIT_SPEED_MAX = 1.6

-- Gesteinsarten: kind = nil (Fels) | "ice" | "fel"
Logic.ICE_SPEED       = 1.25   -- Eisstücke rutschen schneller weg
Logic.ICE_SHARD_POINTS= 66     -- drei Splitter statt zwei kleiner Brocken, zusammen gleich viele Punkte
Logic.FEL_FUSE        = 0.6    -- Sekunden vom Treffer bis zur Explosion
Logic.FEL_RADIUS      = 70

-- Fel Hunter
Logic.HUNTER_RADIUS     = 10
Logic.HUNTER_SPEED_MIN  = 90
Logic.HUNTER_SPEED_MAX  = 140
Logic.HUNTER_ACCEL      = 120   -- Pixel/s² Tracking-Beschleunigung
Logic.MAX_HUNTER_SPEED  = 160
Logic.HUNTER_POINTS     = 250
Logic.HUNTER_BULLET_RADIUS   = 4
Logic.HUNTER_BULLET_SPEED    = 260
Logic.HUNTER_BULLET_LIFETIME = 2.0

-- Power-Ups
Logic.PU_LIFETIME      = 8.0   -- Sekunden bis Drop verschwindet
Logic.PU_COLLECT_RADIUS= 12
Logic.PU_DROP_RADIUS   = 8
Logic.SHIELD_DURATION  = 6.0
Logic.RAPID_DURATION   = 8.0
Logic.SPREAD_DURATION  = 8.0
Logic.BOMB_RADIUS      = 120   -- Naaru-Bombe Wirkungsradius
Logic.MAX_LIVES        = 5

-- Wave/Endless
Logic.WAVE_SPEED_SCALE = 1.08  -- Geschwindigkeitsmultiplikator pro Wave
Logic.BETWEEN_WAVES    = 2.0   -- Sekunden Pause zwischen Waves

-- ── Schwierigkeits-Definitionen ───────────────────────────────
Logic.DIFFICULTY_DEFS = {
    easy   = {
        startMeteors   = 3,
        speedMul       = 0.8,
        hunterWave     = 5,
        hunterShootRate= 5.0,
        puDropRate     = 0.30,
        scoreFac       = 1.0,
        startLives     = 5,
    },
    normal = {
        startMeteors   = 4,
        speedMul       = 1.0,
        hunterWave     = 3,
        hunterShootRate= 4.0,
        puDropRate     = 0.20,
        scoreFac       = 1.5,
        startLives     = 3,
    },
    hard   = {
        startMeteors   = 5,
        speedMul       = 1.3,
        hunterWave     = 2,
        hunterShootRate= 2.5,
        puDropRate     = 0.10,
        scoreFac       = 2.5,
        startLives     = 3,
    },
}

-- ── Hilfsfunktionen (interne Mathematik) ─────────────────────
local function RandBetween(a, b)
    return a + math.random() * (b - a)
end

-- Swept paths are local to one fixed simulation step, never persisted.
local motion = {}
local function CircleHit(a,b)
    local pa,pb=motion[a],motion[b]; local radius=a.radius+b.radius
    if not pa and not pb then return (a.x-b.x)^2+(a.y-b.y)^2<=radius^2 end
    local aa=pa or {{t0=0,t1=1,x=a.x,y=a.y,dx=0,dy=0,minx=a.x,maxx=a.x,miny=a.y,maxy=a.y}}
    local bb=pb or {{t0=0,t1=1,x=b.x,y=b.y,dx=0,dy=0,minx=b.x,maxx=b.x,miny=b.y,maxy=b.y}}
    local i,j=1,1
    while i<=#aa and j<=#bb do
        local p,q=aa[i],bb[j]
        local lo,hi=math.max(p.t0,q.t0),math.min(p.t1,q.t1)
        if hi>=lo and p.minx<=q.maxx+radius and q.minx<=p.maxx+radius
            and p.miny<=q.maxy+radius and q.miny<=p.maxy+radius then
            local x=p.x+p.dx*(lo-p.t0)-q.x-q.dx*(lo-q.t0)
            local y=p.y+p.dy*(lo-p.t0)-q.y-q.dy*(lo-q.t0)
            local dx,dy=(p.dx-q.dx)*(hi-lo),(p.dy-q.dy)*(hi-lo)
            local len=dx*dx+dy*dy
            local t=len>0 and math.max(0,math.min(1,-(x*dx+y*dy)/len)) or 0
            if (x+dx*t)^2+(y+dy*t)^2<=radius^2 then return true end
        end
        if p.t1<=q.t1 then i=i+1 else j=j+1 end
    end
    return false
end

-- WRAP_MARGIN: Pixel-Überlauf über den Rand bevor der Wrap auslöst.
-- 0  = Wrap sobald der Sprite-Rand die Feldkante berührt
-- >0 = Objekt muss N Pixel in den Rand eindringen bevor Wrap feuert
-- Wert 28 = kalibriert auf das Schiff-Sprite (28×28px, Radius 14)
local WRAP_MARGIN = 28

local function Wrap(obj, W, H)
    local r=(obj.wrapRadius or obj.radius or 0)-WRAP_MARGIN
    obj.x=(obj.x+r)%(W+2*r)-r
    obj.y=(obj.y+r)%(H+2*r)-r
end
local function Move(obj,dt,W,H)
    local r=(obj.wrapRadius or obj.radius or 0)-WRAP_MARGIN
    local low=-r; local xp,yp=W+2*r,H+2*r
    local x,y,dx,dy=obj.x,obj.y,obj.vx*dt,obj.vy*dt
    local cuts={0,1}
    local function crossings(base,delta,period)
        if delta==0 then return end
        local lo,hi=math.min(base,base+delta),math.max(base,base+delta)
        for n=math.floor((lo-low)/period)+1,math.floor((hi-low)/period) do
            local t=(low+n*period-base)/delta
            if t>0 and t<1 then cuts[#cuts+1]=t end
        end
    end
    crossings(x,dx,xp); crossings(y,dy,yp); table.sort(cuts)
    local parts={}
    for i=1,#cuts-1 do
        local t0,t1=cuts[i],cuts[i+1]; local mid=(t0+t1)/2
        local sx=x+dx*t0-math.floor((x+dx*mid-low)/xp)*xp
        local sy=y+dy*t0-math.floor((y+dy*mid-low)/yp)*yp
        local ex,ey=sx+dx*(t1-t0),sy+dy*(t1-t0)
        parts[#parts+1]={t0=t0,t1=t1,x=sx,y=sy,dx=dx,dy=dy,
            minx=math.min(sx,ex),maxx=math.max(sx,ex),miny=math.min(sy,ey),maxy=math.max(sy,ey)}
    end
    motion[obj]=parts
    obj.x=x+dx; obj.y=y+dy; Wrap(obj,W,H)
end

-- Zufälliger Punkt am Rand mit Mindestabstand zu einem Punkt
local function SafeSpawnPos(W, H, shipX, shipY, minDist)
    local x, y, tries = 0, 0, 0
    repeat
        local edge = math.random(4)
        if edge == 1 then      x = RandBetween(0, W); y = 0
        elseif edge == 2 then  x = RandBetween(0, W); y = H
        elseif edge == 3 then  x = 0;                  y = RandBetween(0, H)
        else                   x = W;                  y = RandBetween(0, H)
        end
        tries = tries + 1
        local dx = x - shipX
        local dy = y - shipY
        if dx*dx + dy*dy >= minDist*minDist then break end
    until tries > 20
    return x, y
end

-- Für Foes.lua, Missions.lua und Upgrades.lua
Logic.Rand, Logic.Hit, Logic.Move, Logic.EdgePos = RandBetween, CircleHit, Move, SafeSpawnPos

function Logic.Dist2(a, b) return (a.x-b.x)^2 + (a.y-b.y)^2 end

--- Entfernt alle Objekte mit `dead`.
function Logic.Sweep(list)
    for i = #list, 1, -1 do if list[i].dead then table.remove(list, i) end end
end

-- ── State ─────────────────────────────────────────────────────
function Logic:NewState(difficulty, gameMode, savedProgress)
    local def  = self.DIFFICULTY_DEFS[difficulty] or self.DIFFICULTY_DEFS.normal
    local mode = gameMode or "endless"

    local s = {
        fieldW=self.FIELD_W, fieldH=self.FIELD_H,
        difficulty   = difficulty or "normal",
        gameMode     = mode,
        diffDef      = def,

        -- Schiff
        ship = {
            x        = self.FIELD_W / 2,
            y        = self.FIELD_H / 2,
            vx       = 0,
            vy       = 0,
            angle    = 0,        -- 0 = nach oben (negatives Y)
            radius   = self.SHIP_RADIUS,
            invTimer = self.RESPAWN_INV,   -- Unverwundbarkeit zu Spielbeginn
            thrusting= false,
            alive    = true,
            respawnTimer = 0,    -- > 0 während Explosion + Pause vor Respawn
        },

        -- Tastatur-Flags (kontinuierlich im Tick ausgewertet)
        keyLeft    = false,
        keyRight   = false,
        keyThrust  = false,
        keyFire    = false,

        -- Projektile (Spieler)
        bullets    = {},
        shootTimer = 0,   -- Abkühlzeit bis nächster Schuss

        -- Meteore: { x,y,vx,vy,radius,size,points,rotAngle,rotSpeed }
        meteors    = {},

        -- Fel Hunter: { x,y,vx,vy,radius,shootTimer,points }
        hunters    = {},

        -- Hunter-Projektile: { x,y,vx,vy,radius,lifetime }
        hunterBullets = {},

        -- Power-Up Drops: { x,y,puType,lifetime,radius }
        powerDrops = {},

        mines      = {},   -- { x,y,radius,arm,lifetime,fuse }
        shards     = {},   -- geborgene Kristalle: { x,y,vx,vy,radius,lifetime }
        upgrades   = {},   -- Verbesserungen: { [id] = Stufe }
        picks      = 0,    -- so oft wurde in diesem Durchgang gewählt
        -- mission, boss, offer: Missions.lua, Foes.lua, Upgrades.lua

        -- Aktive Power-Ups
        shieldTimer = nil,
        rapidTimer  = nil,
        spreadTimer = nil,

        -- Score & Leben
        score      = 0,
        scoreFac   = def.scoreFac,
        lives      = def.startLives,

        -- Wave / Level
        wave       = 1,
        level      = 1,
        waveTimer  = 0,     -- Countdown zwischen Waves (Endless)
        wavePause  = false, -- true während Zwischen-Wave-Pause
        meteorCount= 0,     -- Verbleibende Meteore (inkl. noch zu spawnende Splits)
        allClear   = false, -- true wenn alle Meteore + Hunter weg

        -- Endless: Geschwindigkeitsmultiplikator (steigt pro Wave)
        waveSpeedMul = 1.0,

        -- Spielzustand
        gameOver   = false,
        win        = false,  -- Level-Modus: alle 30 Level geschafft
    }

    -- Gespeicherten Fortschritt laden
    if savedProgress and savedProgress.version then
        return self:Restore(savedProgress)
    end
    -- Altstände ohne version (1.2.x) werden nicht mehr als Altfortsetzung geladen (Altformate Stufe B).
    if savedProgress then return nil end

    s.ruleVersion=2; s.stageNo=0; s.meteorsKilled=0; s.huntersKilled=0
    s.clearedWave=0; s.clearedLevel=0; s.stagesCleared=0
    s.hardLevelsCleared=0; s.bombLevelsCleared=0; s.simRemainder=0
    return s
end

function Logic:Copy(v)
    if type(v)~="table" then return v end
    local t={} for k,x in pairs(v) do t[k]=self:Copy(x) end return t
end
-- version 2: 1.3.0 (ohne Aufträge). version 3: Aufträge, Gegnerarten, Bosse, Verbesserungen.
Logic.SAVE_VERSION = 3

function Logic:Snapshot(state,phase)
    if not state or state.gameOver or state.win then return nil end
    local save=self:Copy(state)
    save.keyLeft,save.keyRight,save.keyThrust,save.keyFire=false,false,false,false
    save.ship.thrusting=false
    save.version=self.SAVE_VERSION; save.phase=phase or "PLAYING"
    save.diff=state.difficulty; save.mode=state.gameMode
    return save
end
function Logic:Restore(save)
    local function finite(n) return type(n)=="number" and n==n and math.abs(n)<math.huge end
    local function integer(n) return finite(n) and n>=0 and n%1==0 end
    if type(save)~="table" or save.version~=2 and save.version~=3 or save.ruleVersion~=2
        or save.gameOver or save.win or type(save.runId)~="string"
        or not self.DIFFICULTY_DEFS[save.difficulty]
        or save.gameMode~="levels" and save.gameMode~="endless"
        or save.phase~="PLAYING" and save.phase~="PAUSED" and save.phase~="WAVE_CLEAR"
        or type(save.ship)~="table" or type(save.lives)~="number" or save.lives<=0
        or type(save.wave)~="number" or save.wave<1
        or type(save.level)~="number" or save.level<1 or save.level>30 then return nil end
    for _,key in ipairs({"score","lives","wave","level","stageNo","meteorsKilled","huntersKilled","clearedWave","clearedLevel","stagesCleared","hardLevelsCleared","bombLevelsCleared"}) do
        if not integer(save[key]) then return nil end
    end
    if save.lives>self.MAX_LIVES or save.stageNo<1
        or save.stageId~=save.runId..":stage:"..save.stageNo
        or save.clearedLevel>30 or save.hardLevelsCleared>save.stagesCleared or save.bombLevelsCleared>save.stagesCleared
        or save.phase=="WAVE_CLEAR" and (save.gameMode~="levels" or not save.allClear or save.level>=30)
        or save.gameMode=="levels" and save.allClear and save.phase~="WAVE_CLEAR" then return nil end
    for _,key in ipairs({"fieldW","fieldH","waveSpeedMul","waveTimer","shootTimer","simRemainder"}) do
        if not finite(save[key]) then return nil end
    end
    if save.fieldW<=56 or save.fieldH<=56 or save.waveSpeedMul<=0 or save.simRemainder<0 or save.simRemainder>=1/240+1e-8 then return nil end
    for _,key in ipairs({"shieldTimer","rapidTimer","spreadTimer"}) do
        if save[key]~=nil and (not finite(save[key]) or save[key]<0) then return nil end
    end
    for _,key in ipairs({"x","y","vx","vy","angle","radius","invTimer","respawnTimer"}) do
        if not finite(save.ship[key]) then return nil end
    end
    -- Ältere Saves: nach dem Respawn blieb ein Rundungsrest knapp unter 0 stehen (Schiff lebt bereits).
    if save.ship.alive==true and save.ship.respawnTimer<0 and save.ship.respawnTimer>-1 then save.ship.respawnTimer=0 end
    if type(save.ship.alive)~="boolean" or save.ship.radius~=self.SHIP_RADIUS or save.ship.invTimer<0 or save.ship.respawnTimer<0 then return nil end
    for _,key in ipairs({"meteors","hunters","bullets","hunterBullets","powerDrops"}) do
        if type(save[key])~="table" then return nil end
        for _,obj in ipairs(save[key]) do
            if type(obj)~="table" then return nil end
            for _,field in ipairs(key=="powerDrops" and {"x","y","radius","lifetime"} or {"x","y","vx","vy","radius"}) do
                if not finite(obj[field]) then return nil end
            end
            if obj.radius<=0 or obj.wrapRadius and (not finite(obj.wrapRadius) or obj.wrapRadius<0) then return nil end
            if key=="meteors" and (not self.METEOR_DEFS[obj.size] or not finite(obj.rotAngle) or not finite(obj.rotSpeed) or not integer(obj.points)) then return nil end
            if key=="meteors" and obj.kind~=nil and obj.kind~="ice" and obj.kind~="fel" then return nil end
            if key=="hunters" and not self.FOE_KINDS[obj.kind or "hunter"] then return nil end
            if key=="hunters" and (not finite(obj.shootTimer) or not integer(obj.points) or not finite(obj.maxSpeed)) then return nil end
            if (key=="bullets" or key=="hunterBullets") and (not finite(obj.lifetime) or obj.lifetime<=0) then return nil end
            if key=="powerDrops" and (not ({SHIELD=true,RAPID=true,SPREAD=true,BOMB=true,LIFE=true})[obj.puType] or obj.lifetime<=0) then return nil end
        end
    end
    local state=self:Copy(save)
    if save.version==2 then
        -- 1.3.0: Das Feld wird nur höher, alle Positionen bleiben. Das angefangene Level geht als „Feld räumen“ zu Ende.
        state.version=nil
        state.fieldW,state.fieldH=self.FIELD_W,self.FIELD_H
        state.mines,state.shards,state.upgrades,state.picks={},{},{},0
        state.mission=state.gameMode=="levels" and {kind="clear",legacy=true} or nil
        state.boss,state.offer=nil,nil
    elseif not self:ValidUpgrades(state) or not self:ValidMission(state,finite) then return nil end
    state.keyLeft,state.keyRight,state.keyThrust,state.keyFire=false,false,false,false
    state.ship.thrusting=false
    state.diffDef=self.DIFFICULTY_DEFS[state.difficulty]
    state.scoreFac=state.diffDef.scoreFac
    return state
end
function Logic:MeteorPoints(state,meteor)
    local bonus=state.gameMode=="endless" and (1+(state.wave-1)*0.05) or 1
    return math.floor(meteor.points*state.scoreFac*bonus)
end

--- Punkte gutschreiben. In Leveln zählen Abschüsse zusammen höchstens KILL_SHARE des Levelwerts; ein neuer Versuch
--- zählt nur, was über den besten bisherigen hinausgeht. Der Punktestand sinkt nie.
function Logic:AddScore(state,points)
    local m=state.gameMode=="levels" and state.mission or nil
    if not m or m.legacy then state.score=state.score+points; return end
    m.earned=m.earned+points
    local best=math.min(m.earned,math.floor(m.value*self.KILL_SHARE))
    if best>m.best then state.score=state.score+best-m.best; m.best=best end
end

-- ── Welle/Level initialisieren ───────────────────────────────
--- retry: Das Level beginnt nach einem gescheiterten Auftrag neu.
function Logic:SpawnWave(state, retry)
    state.stageNo=(state.stageNo or 0)+1
    state.stageId=tostring(state.runId or "test")..":stage:"..state.stageNo
    state.usedBomb=false
    local def     = state.diffDef
    local W, H    = state.fieldW or self.FIELD_W, state.fieldH or self.FIELD_H
    local sx, sy  = state.ship.x, state.ship.y

    if state.gameMode == "levels" then
        self:StartMission(state, retry)
    else
        -- Endless-Modus: pro Wave +1 BIG, alle 5 Wellen zusätzlicher Bonus
        local baseCount = (def.startMeteors or 4) + (state.wave - 1)
        local bonusCount = math.floor((state.wave - 1) / 5)  -- +1 pro 5 Wellen
        for _ = 1, baseCount + bonusCount do
            local mx, my = SafeSpawnPos(W, H, sx, sy, 120)
            local kind
            if state.wave >= self.ENDLESS_ROCK_WAVE then
                local roll = math.random()
                kind = roll < 0.25 and "ice" or roll < 0.40 and "fel" or nil
            end
            self:_SpawnMeteorAt("BIG", mx, my, def.speedMul * state.waveSpeedMul, state, kind)
        end

        -- Fel Hunter ab definierter Wave
        local hunterWave = def.hunterWave or 3
        if state.wave >= hunterWave then
            local numHunters = math.floor((state.wave - hunterWave) / 2) + 1
            numHunters = math.min(numHunters, 4)
            for _ = 1, numHunters do
                local hx, hy = SafeSpawnPos(W, H, sx, sy, 150)
                local kind
                if state.wave >= self.ENDLESS_FOE_WAVE then
                    local roll = math.random()
                    kind = roll < 0.2 and "mine" or roll < 0.4 and "shield" or nil
                end
                self:_SpawnHunter(hx, hy, def, state, kind)
            end
        end
    end

    state.allClear = false
    state.wavePause = false
end
Logic.ENDLESS_ROCK_WAVE, Logic.ENDLESS_FOE_WAVE = 6, 8

-- Meteor spawnen (interner Helper)
function Logic:_SpawnMeteorAt(size, x, y, speedMul, state, kind)
    local def  = self.METEOR_DEFS[size]
    local spd  = RandBetween(def.speedMin, def.speedMax) * (speedMul or 1.0)
    local ang  = math.random() * math.pi * 2
    local m = {
        x        = x,
        y        = y,
        vx       = math.cos(ang) * spd,
        vy       = math.sin(ang) * spd,
        radius     = def.radius,
        wrapRadius = def.wrapRadius,
        size     = size,
        kind     = kind,
        points   = def.points,
        rotAngle = math.random() * math.pi * 2,
        rotSpeed = RandBetween(0.5, 2.5) * (math.random(2) == 1 and 1 or -1),
        texType  = math.random(3),   -- wählt eine der beiden Formen des Gesteins
    }
    table.insert(state.meteors, m)
    return m
end

-- Meteor splitten
function Logic:_SplitMeteor(meteor, state)
    local currSpeed = math.sqrt(meteor.vx^2 + meteor.vy^2)
    local currAngle = math.atan2(meteor.vy, meteor.vx)

    local nextSize = nil
    if meteor.size == "BIG"    then nextSize = "MEDIUM"
    elseif meteor.size == "MEDIUM" then nextSize = "SMALL"
    end
    if not nextSize then return end

    local ice    = meteor.kind == "ice"
    local shards = ice and nextSize == "SMALL"
    for i = 1, shards and 3 or 2 do
        local offset = RandBetween(self.SPLIT_ANGLE_OFFSET_MIN, self.SPLIT_ANGLE_OFFSET_MAX)
        local sign   = (i == 1) and 1 or (i == 2) and -1 or 0
        local ang    = currAngle + offset * sign
        local spd    = currSpeed * RandBetween(self.SPLIT_SPEED_MIN, self.SPLIT_SPEED_MAX) * (ice and self.ICE_SPEED or 1)
        local def    = self.METEOR_DEFS[nextSize]
        local m = {
            x        = meteor.x,
            y        = meteor.y,
            vx       = math.cos(ang) * spd,
            vy       = math.sin(ang) * spd,
            radius     = def.radius,
            wrapRadius = def.wrapRadius,
            size     = nextSize,
            kind     = meteor.kind,
            points   = shards and self.ICE_SHARD_POINTS or def.points,
            rotAngle = math.random() * math.pi * 2,
            rotSpeed = RandBetween(0.5, 2.5) * (math.random(2) == 1 and 1 or -1),
            texType  = meteor.texType or math.random(3),  -- erbt Typ vom Eltern-Meteor
        }
        table.insert(state.meteors, m)
    end
end

-- ── Felsen treffen ────────────────────────────────────────────
--- how: "shot" | "blast" (Explosion) | "bomb" (kein Split, keine Drops) | "ram" (prallt auf Kristall/Konvoi: keine Punkte).
function Logic:_HitMeteor(state, m, how, actions)
    if m.dead then return end
    -- Teufelsgestein glüht erst auf; ein zweiter Treffer ändert daran nichts.
    if (how == "shot" or how == "blast") and m.kind == "fel" and m.size ~= "SMALL" then
        if not m.fuse then
            m.fuse = self.FEL_FUSE
            table.insert(actions, { type="fel_lit", meteor=m })
        end
        return
    end
    self:_BreakMeteor(state, m, how, actions)
end

function Logic:_BreakMeteor(state, m, how, actions)
    m.dead = true
    if m.core then self:_DropShard(state, m) end
    if how ~= "ram" then self:AddScore(state, self:MeteorPoints(state,m)) end
    table.insert(actions, { type="meteor_destroyed", meteor=m, bomb=how == "bomb" or nil })
    if how ~= "ram" then table.insert(actions, { type="stat_meteor" }) end
    if how == "bomb" or how == "ram" then return end
    if m.size ~= "SMALL" then
        self:_SplitMeteor(m, state)
        self:_MaybeDropPowerUp(m.x, m.y, self:DropRate(state), state)
    end
end

--- Explosion von Teufelsgestein: trifft Felsen, Gegner, Boss, Minen und das Schiff, nie Kristall oder Konvoi.
function Logic:_Blast(state, src, radius, actions)
    table.insert(actions, { type="blast", x=src.x, y=src.y, radius=radius })
    local rocks, foes = {}, {}
    for i, m in ipairs(state.meteors) do rocks[i] = m end
    for i, h in ipairs(state.hunters) do foes[i] = h end
    local function near(o) return not o.dead and self.Dist2(o, src) <= (radius + o.radius)^2 end
    for _, m in ipairs(rocks) do if m ~= src and near(m) then self:_HitMeteor(state, m, "blast", actions) end end
    for _, h in ipairs(foes) do if near(h) then self:_HitFoe(state, h, 2, "blast", actions) end end
    for _, mine in ipairs(state.mines) do if near(mine) then mine.dead = true end end
    if state.boss and near(state.boss) then self:_HitBoss(state, 3, actions) end
    if near(state.ship) then self:_HurtShip(state, actions) end
end

--- Tödlicher Treffer, wenn das Schiff verwundbar ist. true = getroffen.
function Logic:_HurtShip(state, actions)
    local ship = state.ship
    if state.gameOver or not ship.alive or ship.invTimer > 0 or (state.shieldTimer or 0) > 0 then return false end
    self:_TriggerDeath(state, actions)
    return true
end

-- ── Power-Up Drop ─────────────────────────────────────────────
local PU_TYPES = { "SHIELD", "RAPID", "SPREAD", "BOMB", "LIFE" }

function Logic:_MaybeDropPowerUp(x, y, dropRate, state)
    if math.random() > dropRate then return end
    local puType = PU_TYPES[math.random(#PU_TYPES)]
    table.insert(state.powerDrops, {
        x        = x,
        y        = y,
        puType   = puType,
        lifetime = self.PU_LIFETIME,
        radius   = self.PU_DROP_RADIUS,
    })
end

function Logic:_ApplyPowerUp(puType, state, actions)
    if puType == "SHIELD" then
        -- Stacking: Timer addieren, max. doppelte Laufzeit
        local current = state.shieldTimer or 0
        state.shieldTimer = math.min(current + self:ShieldTime(state), self:ShieldTime(state) * 2)
    elseif puType == "RAPID" then
        local current = state.rapidTimer or 0
        state.rapidTimer = math.min(current + self.RAPID_DURATION, self.RAPID_DURATION * 2)
    elseif puType == "SPREAD" then
        local current = state.spreadTimer or 0
        state.spreadTimer = math.min(current + self.SPREAD_DURATION, self.SPREAD_DURATION * 2)
    elseif puType == "BOMB" then
        -- Alle Objekte in Radius zerstören — kein Split, Bombe = Totalvernichtung
        state.runUsedBomb = true
        state.usedBomb = true   -- Achievement-Tracking AOD_NAARU
        local bx, by = state.ship.x, state.ship.y
        local R2 = self:BombRadius(state)^2
        local here = { x=bx, y=by }
        for _, m in ipairs(state.meteors) do
            if self.Dist2(m, here) <= R2 then self:_HitMeteor(state, m, "bomb", actions) end
        end
        for _, h in ipairs(state.hunters) do
            if self.Dist2(h, here) <= R2 then self:_HitFoe(state, h, 99, "bomb", actions) end
        end
        for _, mine in ipairs(state.mines) do if self.Dist2(mine, here) <= R2 then mine.dead = true end end
        if state.boss and self.Dist2(state.boss, here) <= R2 then self:_HitBoss(state, 5, actions) end
        self.Sweep(state.meteors); self.Sweep(state.hunters); self.Sweep(state.mines)
        table.insert(actions, { type="bomb_explode", x=bx, y=by, radius=math.sqrt(R2) })
    elseif puType == "LIFE" then
        if state.lives < self.MAX_LIVES then
            state.lives = state.lives + 1
        end
        table.insert(actions, { type="life_gained" })
    end
    if puType ~= "BOMB" and puType ~= "LIFE" then
        table.insert(actions, { type="powerup_activated", puType=puType })
    end
end

-- ── Respawn ───────────────────────────────────────────────────
function Logic:_TriggerDeath(state, actions)
    state.lives = state.lives - 1
    if state.mission and state.mission.deaths then state.mission.deaths = state.mission.deaths + 1 end
    table.insert(actions, { type="ship_died", livesLeft=state.lives })

    if state.lives <= 0 then
        state.ship.alive = false
        state.gameOver   = true
        table.insert(actions, { type="game_over" })
    else
        state.ship.alive      = false
        state.ship.respawnTimer = 2.5  -- 1.2s Explosion + 1.3s Pause
        state.ship.vx = 0
        state.ship.vy = 0
    end
end

-- ── Haupt-Tick ────────────────────────────────────────────────
-- Gibt actions-Tabelle zurück. Kein WoW-API-Call hier.
function Logic:_Step(state, dt)
    motion={}
    local actions = {}
    if state.gameOver or state.win then return actions end

    local W, H = state.fieldW or self.FIELD_W, state.fieldH or self.FIELD_H
    local ship  = state.ship

    -- ── Respawn-Timer ─────────────────────────────────────────
    if not ship.alive then
        if ship.respawnTimer > 0 then
            ship.respawnTimer = ship.respawnTimer - dt
            if ship.respawnTimer <= 0 then
                -- Respawn. Timer exakt 0: sonst bleibt ein Rundungsrest < 0 und Restore lehnt den Save ab.
                ship.respawnTimer = 0
                ship.x, ship.y = self:RespawnPos(state)
                ship.vx       = 0
                ship.vy       = 0
                ship.angle    = 0
                ship.invTimer = self.RESPAWN_INV
                ship.alive    = true
                table.insert(actions, { type="ship_respawned" })
            end
        end
        -- Während Respawn keine weiteren Updates am Schiff — handled by if ship.alive below
    end

    -- ── Schiff-Physik (nur wenn lebendig) ────────────────────
    if ship.alive then
        -- Drehen
        if state.keyLeft  then ship.angle = ship.angle - self.TURN_SPEED * dt end
        if state.keyRight then ship.angle = ship.angle + self.TURN_SPEED * dt end

        -- Schub (Winkel 0 = nach oben = negative Y-Richtung in WoW-Koordinaten)
        ship.thrusting = state.keyThrust
        if state.keyThrust then
            ship.vx = ship.vx + math.cos(ship.angle - math.pi/2) * self.THRUST * dt
            ship.vy = ship.vy + math.sin(ship.angle - math.pi/2) * self.THRUST * dt
        end

        -- Trägheit
        ship.vx = ship.vx * (1 - self.DRAG * dt)
        ship.vy = ship.vy * (1 - self.DRAG * dt)

        -- Geschwindigkeit deckeln
        local spd = math.sqrt(ship.vx^2 + ship.vy^2)
        if spd > self.MAX_SPEED then
            ship.vx = ship.vx / spd * self.MAX_SPEED
            ship.vy = ship.vy / spd * self.MAX_SPEED
        end

        -- Bewegung
        Move(ship,dt,W,H)

        -- Unverwundbarkeit dekrementieren
        if ship.invTimer > 0 then
            ship.invTimer = ship.invTimer - dt
            if ship.invTimer < 0 then ship.invTimer = 0 end
        end

        -- ── Schuss ────────────────────────────────────────────
        if state.shootTimer > 0 then
            state.shootTimer = state.shootTimer - dt
        end
        local cooldown   = (state.rapidTimer and state.rapidTimer > 0) and self.RAPID_COOLDOWN or self:ShotPause(state)
        local hasSpread  = state.spreadTimer and state.spreadTimer > 0
        local twin       = self:Upgrade(state, "TWIN") > 0
        local volley     = (hasSpread and 3 or 1) + (twin and 1 or 0)
        local life, cap  = self:ShotLife(state)

        if state.keyFire and state.shootTimer <= 0 and (#state.bullets + volley) <= cap then
            local shots = { { ship.angle, twin and -5 or 0 } }
            if twin then shots[2] = { ship.angle, 5 } end
            if hasSpread then
                table.insert(shots, 1, { ship.angle - math.rad(20), 0 })
                shots[#shots+1] = { ship.angle + math.rad(20), 0 }
            end

            for _, shot in ipairs(shots) do
                local ang, side = shot[1], shot[2]
                local dirX = math.cos(ang - math.pi/2)
                local dirY = math.sin(ang - math.pi/2)
                local nose = self.SHIP_RADIUS
                local b = {
                    x          = ship.x + dirX * nose - dirY * side,
                    y          = ship.y + dirY * nose + dirX * side,
                    vx         = dirX * self.BULLET_SPEED + ship.vx * 0.3,
                    vy         = dirY * self.BULLET_SPEED + ship.vy * 0.3,
                    angle      = ang,   -- fest beim Abschuss; folgt nicht dem Schiff
                    radius     = self.BULLET_RADIUS,
                    wrapRadius = self.BULLET_WRAP_RADIUS,
                    lifetime   = life,
                }
                table.insert(state.bullets, b)
            end
            state.shootTimer = state.shootTimer+cooldown
            table.insert(actions, { type="shoot" })
        end
    else
        ship.thrusting = false
    end

    -- ── Projektile (Spieler) bewegen & lifetime ───────────────
    do
        local toRemove = {}
        for i, b in ipairs(state.bullets) do
            Move(b,dt,W,H)
            b.lifetime = b.lifetime - dt
            if b.lifetime <= 0 then toRemove[i] = true end
        end
        for i = #state.bullets, 1, -1 do
            if toRemove[i] then table.remove(state.bullets, i) end
        end
    end

    -- ── Meteore bewegen & rotieren ────────────────────────────
    for _, m in ipairs(state.meteors) do
        Move(m,dt,W,H)
        m.rotAngle = m.rotAngle + m.rotSpeed * dt
    end
    for i = 1, #state.meteors do
        local m = state.meteors[i]
        if m.fuse and not m.dead then
            m.fuse = m.fuse - dt
            if m.fuse <= 0 then
                -- Erst die Explosion, dann der Bruch: Die eigenen Stücke bleiben verschont.
                self:_Blast(state, m, self.FEL_RADIUS, actions)
                self:_BreakMeteor(state, m, "blast", actions)
            end
        end
    end

    -- ── Gegner, Minen, Boss (Foes.lua) ────────────────────────
    self:_UpdateFoes(state, dt, actions, W, H)

    -- ── Hunter-Projektile bewegen ────────────────────────────
    do
        local toRemove = {}
        for i, b in ipairs(state.hunterBullets) do
            Move(b,dt,W,H)
            b.lifetime = b.lifetime - dt
            if b.lifetime <= 0 then toRemove[i] = true end
        end
        for i = #state.hunterBullets, 1, -1 do
            if toRemove[i] then table.remove(state.hunterBullets, i) end
        end
    end

    -- ── Power-Up Drops: lifetime ──────────────────────────────
    do
        local toRemove = {}
        for i, p in ipairs(state.powerDrops) do
            p.lifetime = p.lifetime - dt
            if p.lifetime <= 0 then toRemove[i] = true end
        end
        for i = #state.powerDrops, 1, -1 do
            if toRemove[i] then table.remove(state.powerDrops, i) end
        end
    end

    self:_PullDrops(state, dt)

    -- ── Power-Up Timer dekrementieren ────────────────────────
    do
        if state.shieldTimer and state.shieldTimer > 0 then
            state.shieldTimer = state.shieldTimer - dt
            if state.shieldTimer <= 0 then
                state.shieldTimer = nil
                table.insert(actions, { type="powerup_expired", puType="SHIELD" })
            end
        end
        if state.rapidTimer and state.rapidTimer > 0 then
            state.rapidTimer = state.rapidTimer - dt
            if state.rapidTimer <= 0 then
                state.rapidTimer = nil
                table.insert(actions, { type="powerup_expired", puType="RAPID" })
            end
        end
        if state.spreadTimer and state.spreadTimer > 0 then
            state.spreadTimer = state.spreadTimer - dt
            if state.spreadTimer <= 0 then
                state.spreadTimer = nil
                table.insert(actions, { type="powerup_expired", puType="SPREAD" })
            end
        end
    end

    -- ── Kollisionserkennung ───────────────────────────────────

    -- 1. Spieler-Projektile ↔ Felsen
    local pierce = self:Upgrade(state, "PIERCE") > 0
    for _, b in ipairs(state.bullets) do
        for _, m in ipairs(state.meteors) do
            if not m.dead and not m.fuse and CircleHit(b, m) then
                self:_HitMeteor(state, m, "shot", actions)
                if not (pierce and m.size == "SMALL") then b.dead = true; break end
            end
        end
    end
    self.Sweep(state.meteors); self.Sweep(state.bullets)

    -- 2. Spieler-Projektile ↔ Gegner, Minen, Boss
    self:_ShootFoes(state, actions)
    self.Sweep(state.hunters); self.Sweep(state.mines); self.Sweep(state.bullets)

    -- 3. Felsen, Gegner und Boss ↔ Schiff (wenn verwundbar und lebendig)
    if ship.alive and ship.invTimer <= 0 and not (state.shieldTimer and state.shieldTimer > 0) then
        local hit = self:_BossTouches(state, ship)
        for _, list in ipairs({ state.meteors, state.hunters }) do
            for _, o in ipairs(list) do
                if hit then break end
                hit = CircleHit(ship, o)
            end
        end
        if hit then self:_HurtShip(state, actions) end
    end

    -- 4. Hunter-Projektile ↔ Schiff
    if ship.alive and not (state.shieldTimer and state.shieldTimer > 0) and not state.gameOver then
        for _, b in ipairs(state.hunterBullets) do
            if CircleHit(ship, b) then
                b.dead = true
                if self:_HurtShip(state, actions) then break end
            end
        end
        self.Sweep(state.hunterBullets)
    end

    if state.gameOver then return actions end

    -- 6. Power-Up Drops ↔ Schiff
    if ship.alive then
        local toRemove = {}
        for i, p in ipairs(state.powerDrops) do
            local fake = { x=ship.x, y=ship.y, radius=self.SHIP_RADIUS }
            local pu   = { x=p.x,    y=p.y,    radius=self.PU_COLLECT_RADIUS }
            if not state.gameOver and CircleHit(fake, pu) then
                toRemove[i] = true
                self:_ApplyPowerUp(p.puType, state, actions)
                table.insert(actions, { type="powerup_collected", puType=p.puType })
            end
        end
        for i = #state.powerDrops, 1, -1 do
            if toRemove[i] then table.remove(state.powerDrops, i) end
        end
    end

    -- ── AllClear-Prüfung ─────────────────────────────────────
    local done
    if state.gameMode == "levels" then done = self:_UpdateMission(state, dt, actions)
    else done = #state.meteors == 0 and #state.hunters == 0 end
    if state.gameOver then return actions end
    if done then
        if not state.allClear then
            state.allClear = true
            state.stagesCleared=(state.stagesCleared or 0)+1
            if state.gameMode=="levels" then
                state.clearedLevel=state.level
                if state.difficulty=="hard" then state.hardLevelsCleared=(state.hardLevelsCleared or 0)+1 end
                if state.usedBomb then state.bombLevelsCleared=(state.bombLevelsCleared or 0)+1 end
            else state.clearedWave=state.wave end
            if state.gameMode == "levels" then
                if state.level >= 30 then
                    state.win = true
                    table.insert(actions, { type="game_win" })
                else
                    table.insert(actions, { type="wave_clear", level=state.level })
                end
            else
                -- Endless: Wave abgeschlossen → Pause, dann nächste Wave
                state.waveTimer = self.BETWEEN_WAVES
                state.wavePause = true
                table.insert(actions, { type="wave_clear", wave=state.wave })
            end
        end
    end

    -- ── Wave-Pause (Endless) ──────────────────────────────────
    if state.wavePause then
        state.waveTimer = state.waveTimer - dt
        if state.waveTimer <= 0 then
            state.wave        = state.wave + 1
            state.waveSpeedMul= state.waveSpeedMul * self.WAVE_SPEED_SCALE
            state.allClear    = false
            state.wavePause   = false
            self:SpawnWave(state)
            table.insert(actions, { type="wave_started", wave=state.wave })
        end
    end

    return actions
end

-- Render stalls never create catch-up volleys. Remainder is part of a save.
function Logic:Tick(state,dt)
    if state.gameOver or state.win or state.gameMode=="levels" and state.allClear then return {} end
    local step=1/240
    state.simRemainder=(state.simRemainder or 0)+math.max(0,math.min(dt or 0,0.1))
    local actions={}
    local n=math.min(24,math.floor((state.simRemainder+1e-10)/step))
    for _=1,n do
        state.simRemainder=math.max(0,state.simRemainder-step)
        for _,act in ipairs(self:_Step(state,step)) do
            actions[#actions+1]=act
            if act.type=="stat_meteor" then state.meteorsKilled=(state.meteorsKilled or 0)+1 end
            if act.type=="stat_hunter" then state.huntersKilled=(state.huntersKilled or 0)+1 end
        end
        if state.gameOver or state.win or state.gameMode=="levels" and state.allClear then state.simRemainder=0; break end
    end
    motion={}
    return actions
end
