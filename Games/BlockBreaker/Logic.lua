-- ============================================================
--  BlockBreaker – Logic.lua
--  Spielregeln und State. KEIN UI, KEINE WoW-API-Calls.
--
--  Power-Up-Typen (9):
--    lives     – +1 Leben (max 5)
--    score250  – Sofort +250 Punkte
--    score500  – Sofort +500 Punkte
--    big       – Paddle x2, 10s
--    bullet    – Extra-Ball (max 3 gleichzeitig); Leben erst, wenn der letzte Ball fällt
--    fast      – Kugel + Paddle +50% Speed, 8s
--    slow      – Kugel + Paddle -50% Speed, 8s
--    small     – Paddle /2, 8s (Malus)
--    strength  – durchschlägt alle Ziele, auch Eisenkristalle; nie Fels und Tor, 8s
--
--  Feld, Bausteine, Zielhilfe: docs/GDD/BlockBreaker/01_GDD.md §2 bis §5
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.BB_Logic = {}
local Logic = ArcadiaNexus.BB_Logic

-- ── Spielfeld-Konstanten (docs/GDD/BlockBreaker/01_GDD.md) ─────
Logic.SAVE_VERSION  = 3     -- neues Feld (siebte Runde); ältere Spielstände werden nicht fortgesetzt
Logic.FIELD_W       = 560
Logic.FIELD_H       = 376
Logic.FIELD_COLS    = 20
Logic.FIELD_ROWS    = 14
Logic.BLOCK_W       = 28
Logic.BLOCK_H       = 16
Logic.BLOCK_OX      = 0
Logic.BLOCK_TOP_PAD = 12
Logic.PADDLE_Y      = 336
Logic.PADDLE_SPEED  = 360
Logic.BALL_RADIUS   = 5
Logic.BASE_SPEED    = 225
Logic.DROP_SPEED    = 80
Logic.PADDLE_MIN    = 26    -- schmalstes Paddle (Kapsel „small“)
Logic.LANE_SPEED    = 40    -- Wanderblöcke, px/s
Logic.AIM_SHARE     = 0.10  -- Zielhilfe: ab diesem Anteil der Blöcke in Sicht …
Logic.AIM_MIN       = 3     -- … mindestens bei so vielen
Logic.AIM_ANGLE     = math.rad(15)  -- … dreht der Abprall am Paddle höchstens so weit auf einen Block zu
Logic.IDLE_LIMIT    = 6     -- Sekunden ohne Paddle und ohne Blocktreffer, dann wird die Bahn leicht verdreht
Logic.DRY_LIMIT     = 6     -- so viele Paddletreffer ohne Block in Folge, dann dreht der Abprall (Pendeln von Ecke zu Ecke)
Logic.FLAT_LIMIT    = 0.15  -- kleinster senkrechter Anteil der Ballbewegung
Logic.MAX_LIVES     = 5
Logic.MAX_BALLS     = 3   -- Hauptball + max 2 Extra

-- Schwierigkeits-Definitionen (Paddle-Breite an Feld 565 skaliert)
Logic.DIFFICULTY_DEFS = {
    easy   = { paddleW=72, speedMul=1.00, accelInterval=0,  accelAmt=0,    lives=5, scoreFac=1.00 },
    normal = { paddleW=52, speedMul=1.30, accelInterval=15, accelAmt=0.02, lives=3, scoreFac=1.25 },
    hard   = { paddleW=38, speedMul=1.60, accelInterval=10, accelAmt=0.05, lives=1, scoreFac=2.00 },
}

-- Blockarten: 1 Kristall, 2 Eisenkristall, 3 Fels, 4 Goldgeode, 5 Eisenkristall angeschlagen,
-- 6 Sprengkristall, 7 Wanderblock, 8 Siegel, 9 Tor. Fels und Tor sind keine Ziele.
Logic.BLOCK_POINTS = { [1]=10, [2]=25, [4]=15, [5]=25, [6]=15, [7]=20, [8]=20 }
Logic.SYMBOLS = { ["1"]=1, ["2"]=2, ["3"]=3, P=4, X=6, [">"]=7, ["<"]=7, S=8, T=9 }
function Logic.IsTarget(typ) return typ~=nil and typ>0 and typ~=3 and typ~=9 end

-- Drop-Chance für normale Blöcke (Prozent, 1–100)
Logic.PU_DROP_CHANCE = 8   -- 8% pro zerstörtem normalen Block

-- Gewichteter PU-Pool
Logic.PU_POOL = {
    "lives",
    "score250", "score250", "score250",
    "score500",
    "big",      "big",
    "bullet",   "bullet",   "bullet",
    "fast",     "fast",
    "slow",     "slow",
    "small",
    "strength", "strength",
}

Logic.PU_TYPES = {
    "lives", "score250", "score500",
    "big", "bullet", "fast", "slow", "small", "strength",
}

-- ── State ─────────────────────────────────────────────────────
function Logic:NewState(difficulty)
    difficulty = self.DIFFICULTY_DEFS[difficulty] and difficulty or "easy"
    local def = self.DIFFICULTY_DEFS[difficulty]
    local s = {
        difficulty        = difficulty,
        ruleVersion=self.SAVE_VERSION, layoutVersion=self.SAVE_VERSION, phase="PLAYING", simRemainder=0,
        clearedLevel=0, stagesCleared=0, regularCleared=0, levelId=1, levelStartScore=0, levelStartTime=0, maxCombo=0,
        paddleW           = def.paddleW,
        paddleX           = (self.FIELD_W - def.paddleW) / 2,
        ballX             = self.FIELD_W / 2,
        ballY             = self.PADDLE_Y - self.BALL_RADIUS - 5,
        ballVX            = 0,
        ballVY            = 0,
        ballActive        = true,
        ballDocked        = true,
        balls             = {},
        speedMul          = 1.0,
        baseSpeed         = self.BASE_SPEED * def.speedMul,
        accelInterval     = def.accelInterval,
        accelAmt          = def.accelAmt,
        accelTimer        = 0,
        lives             = def.lives,
        score             = 0,
        scoreFac          = def.scoreFac,
        comboCount        = 0,
        keyLeft           = false,
        keyRight          = false,
        level             = 1,
        endlessMode       = false,
        endlessSpeedBonus = 0,
        grid              = {},
        blocksLeft        = 0,
        blocksTotal       = 0,
        sealsLeft         = 0,
        laneClock         = 0,    -- Uhr der Wanderblöcke; ihre Lage folgt allein daraus
        idleTime          = 0,    -- Zeit ohne Paddle und ohne Blocktreffer
        dryHits           = 0,    -- Paddletreffer seit dem letzten Block
        elapsedSecs       = 0,
        -- PU-Timer
        bigTimer          = nil,
        fastTimer         = nil,
        slowTimer         = nil,
        smallTimer        = nil,
        strengthTimer     = nil,
        -- Fallender PU-Drop
        droppedPUs        = {},   -- Liste aktiver PU-Drops (mehrere gleichzeitig möglich)
        activePUText      = nil,
        gameOver          = false,
        won               = false,
    }
    return s
end

function Logic:RefreshBlockMetrics()
    local cols = self.FIELD_COLS
    self.BLOCK_W = math.max(1, math.floor(self.FIELD_W / cols))
    local used = self.BLOCK_W * cols
    self.BLOCK_OX = math.floor((self.FIELD_W - used) / 2)
end

-- ── Level-Parser ──────────────────────────────────────────────
-- Bahnen der Wanderblöcke: freie Felder links und rechts bis zum nächsten Block oder Rand. Blöcke einer Bahn wandern
-- gemeinsam; laufen zwei aufeinander zu, endet jede Bahn in der Mitte dazwischen. Die Bahn bleibt, auch wenn ein
-- Nachbarblock zerstört ist.
function Logic:_BuildLanes(rows)
    local lanes = {}
    for row, line in ipairs(rows) do
        local movers = {}
        for col = 1, self.FIELD_COLS do
            local ch = line:sub(col, col)
            if ch == ">" or ch == "<" then movers[#movers+1] = { col=col, dir=ch==">" and 1 or -1 } end
        end
        local lane, last
        for _, m in ipairs(movers) do
            local between = last and line:sub(last.col+1, m.col-1) or nil
            local open = between and not between:find("[^%.0]")
            if not lane or not open or last.dir ~= m.dir then
                local left = m.col
                while left > 1 and line:sub(left-1, left-1):find("[%.0]") do left = left - 1 end
                left = (left - 1) * self.BLOCK_W
                if lane and open then
                    local mid = (last.col + m.col - 1) / 2 * self.BLOCK_W
                    lane.right = mid; left = mid
                end
                lane = { row=row, dir=m.dir, first=m.col, left=left }
                lanes[row] = lanes[row] or {}
                lanes[row][#lanes[row]+1] = lane
            end
            lane.last = m.col
            local right = m.col
            while right < self.FIELD_COLS and line:sub(right+1, right+1):find("[%.0]") do right = right + 1 end
            lane.right = right * self.BLOCK_W
            last = m
        end
    end
    return lanes
end

--- Verschiebung der Wanderblöcke einer Bahn in px gegenüber ihrem Startfeld.
function Logic:_LaneOffset(lane, clock)
    local min = lane.left - (lane.first - 1) * self.BLOCK_W
    local span = lane.right - lane.last * self.BLOCK_W - min
    if span <= 0 then return 0 end
    local p = ((lane.dir > 0 and -min or 2 * span + min) + self.LANE_SPEED * clock) % (2 * span)
    return min + (p <= span and p or 2 * span - p)
end

--- Linke obere Ecke eines Blocks im Feld, Wanderblöcke an ihrer jetzigen Stelle.
function Logic:BlockPos(state, row, col)
    local x = self.BLOCK_OX + (col - 1) * self.BLOCK_W
    if state.grid[row][col] == 7 then
        for _, lane in ipairs(state.lanes and state.lanes[row] or {}) do
            if col >= lane.first and col <= lane.last then x = x + self:_LaneOffset(lane, state.laneClock or 0) end
        end
    end
    return x, self.BLOCK_TOP_PAD + (row - 1) * self.BLOCK_H
end

--- Kampagnenlevel (ab 101 von vorn) oder der Entwurf aus /angbbedit
function Logic:LevelEntry(state, levelIndex)
    return state.levelDef or ArcadiaNexus.BB_Levels[(((levelIndex or state.level) - 1) % 100) + 1]
end

function Logic:ParseLevel(state, levelIndex)
    local entry = self:LevelEntry(state, levelIndex)
    local rows = entry.rows
    self:RefreshBlockMetrics()
    state.grid, state.blocksLeft, state.sealsLeft = {}, 0, 0
    for row, line in ipairs(rows) do
        state.grid[row] = {}
        for col = 1, self.FIELD_COLS do
            local typ = self.SYMBOLS[line:sub(col, col)] or 0
            state.grid[row][col] = typ
            if self.IsTarget(typ) then state.blocksLeft = state.blocksLeft + 1 end
            if typ == 8 then state.sealsLeft = state.sealsLeft + 1 end
        end
    end
    state.blocksTotal = state.blocksLeft
    state.lanes, state.laneClock = self:_BuildLanes(rows), 0
    state.idleTime = 0
    state.levelRows = #rows
    state.levelName = entry.name_de or entry.name or "?"
end

-- ── Ball am Paddle ────────────────────────────────────────────
function Logic:_StickBallToPaddle(state)
    state.ballX = (state.paddleX or 0) + (state.paddleW or 0) / 2
    state.ballY = self.PADDLE_Y - self.BALL_RADIUS - 5
end

function Logic:ResetBall(state)
    state.balls      = {}
    state.comboCount = 0
    state.ballActive = true
    state.ballDocked = true
    state.ballVX     = 0
    state.ballVY     = 0
    self:_StickBallToPaddle(state)
end

function Logic:LaunchBall(state)
    if not state or state.gameOver or not state.ballDocked then return false end
    self:_StickBallToPaddle(state)
    local angle = -math.pi / 2 + (math.random() - 0.5) * 0.8
    local spd   = self:_EffectiveSpeed(state)
    state.ballVX     = spd * math.cos(angle)
    state.ballVY     = spd * math.sin(angle)
    state.ballDocked = false
    state.ballActive = true
    return true
end

-- ── Effektive Geschwindigkeit ─────────────────────────────────
function Logic:_EffectiveSpeed(state)
    local spd = state.baseSpeed * state.speedMul
    if state.fastTimer  and state.fastTimer  > 0 then spd = spd * 1.50 end
    if state.slowTimer  and state.slowTimer  > 0 then spd = spd * 0.50 end
    return spd
end

function Logic:_EffectivePaddleSpeed(state)
    local spd = self.PADDLE_SPEED
    if state.fastTimer and state.fastTimer > 0 then spd = spd * 1.50 end
    if state.slowTimer and state.slowTimer > 0 then spd = spd * 0.50 end
    return spd
end

-- ── Haupt-Tick ────────────────────────────────────────────────
function Logic:_Step(state, dt)
    if state.gameOver or state.phase~="PLAYING" then return {} end
    local actions = {}

    -- Paddle bewegen
    local paddleSpd = self:_EffectivePaddleSpeed(state)
    if state.keyLeft  then state.paddleX = math.max(0, state.paddleX - paddleSpd * dt) end
    if state.keyRight then state.paddleX = math.min(self.FIELD_W - state.paddleW, state.paddleX + paddleSpd * dt) end

    -- Beschleunigung
    if state.accelInterval > 0 then
        state.accelTimer = state.accelTimer + dt
        if state.accelTimer >= state.accelInterval then
            state.accelTimer = state.accelTimer - state.accelInterval
            state.speedMul   = state.speedMul + state.accelAmt
        end
    end

    state.elapsedSecs = state.elapsedSecs + dt
    state.laneClock = (state.laneClock or 0) + dt
    state.idleTime = state.ballDocked and 0 or (state.idleTime or 0) + dt
    self:_TickPowerUps(state, dt, actions)
    state.paddleX=math.max(0,math.min(self.FIELD_W-state.paddleW,state.paddleX))

    if state.ballDocked then
        self:_StickBallToPaddle(state)
    elseif state.ballActive then
        self:_MoveBall(state, dt, actions)
    end

    local i = 1
    while i <= #state.balls do
        self:_MoveBallObj(state, state.balls[i], dt, actions)
        if state.balls[i]._lost then table.remove(state.balls, i)
        else i = i + 1 end
    end

    -- Leben nur, wenn kein Ball mehr im Feld ist (Arkanoid-Regel).
    self:_PromoteOrLoseLife(state, actions)

    if state.phase=="PLAYING" then
        self:_MovePowerUpDrops(state, dt, actions)
        self:_CheckWin(state, actions)
    end
    return actions
end

-- ── Ball-Bewegung ─────────────────────────────────────────────
function Logic:_MoveBall(state, dt, actions)
    local obj = { x=state.ballX, y=state.ballY, vx=state.ballVX, vy=state.ballVY, _lost=false }
    self:_MoveBallObj(state, obj, dt, actions)
    if obj._lost then
        state.ballActive = false
    else
        state.ballX=obj.x; state.ballY=obj.y
        state.ballVX=obj.vx; state.ballVY=obj.vy
    end
end

function Logic:_PromoteOrLoseLife(state, actions)
    if state.ballActive or state.phase~="PLAYING" then return end
    if #state.balls > 0 then
        local nextBall = table.remove(state.balls, 1)
        state.ballX  = nextBall.x
        state.ballY  = nextBall.y
        state.ballVX = nextBall.vx
        state.ballVY = nextBall.vy
        state.ballActive = true
        state.ballDocked = false
        return
    end
    state.lives = state.lives - 1
    state.droppedPUs = {}
    state.bigTimer = nil; state.fastTimer = nil; state.slowTimer = nil
    state.smallTimer = nil; state.strengthTimer = nil
    state.activePUText = nil
    local def = self.DIFFICULTY_DEFS[state.difficulty] or self.DIFFICULTY_DEFS.easy
    state.paddleW = def.paddleW
    state.paddleX=math.max(0,math.min(self.FIELD_W-state.paddleW,state.paddleX))
    actions[#actions+1] = { type="life_lost" }
    if state.lives <= 0 and not state.practice and not state.devPlaytest then
        -- Gewerteter Lauf (Siles 2026-11-14): kein Lauf-Ende beim letzten Ball. Das Level startet von vorn
        -- mit 1 Ball; Punkte des Fehlversuchs verfallen (kein Farmen), Lauf und geschaffte Level bleiben.
        state.score = state.levelStartScore or state.score
        state.lives = 1
        self:ReloadLevel(state)
        actions[#actions+1] = { type="level_restart" }
    elseif state.lives <= 0 then
        state.gameOver = true; state.won = false; state.phase="GAMEOVER"
        actions[#actions+1] = { type="game_over" }
    else
        state.phase="RESPAWNING"; state.transitionRemaining=1
    end
end

-- Exact circle sweep: rectangle face strips plus rounded corner contacts.
local function SweepCircle(x,y,dx,dy,r,rx,ry,rw,rh)
    local cx=math.max(rx,math.min(x,rx+rw)); local cy=math.max(ry,math.min(y,ry+rh))
    local ox,oy=x-cx,y-cy; local distance=math.sqrt(ox*ox+oy*oy)
    if distance>0 and distance<r-1e-7 then return 0,ox/distance,oy/distance,r-distance end
    if distance==0 then
        local faces={{x-rx,-1,0},{rx+rw-x,1,0},{y-ry,0,-1},{ry+rh-y,0,1}}
        table.sort(faces,function(a,b) return a[1]<b[1] end)
        return 0,faces[1][2],faces[1][3],r+faces[1][1]
    end
    local best,nx,ny
    local function accept(t,a,b)
        if t>=-1e-9 and t<=1+1e-9 and dx*a+dy*b< -1e-9 and (not best or t<best) then
            best,nx,ny=math.max(0,t),a,b
        end
    end
    if dx~=0 then
        local t=(rx-r-x)/dx; local yy=y+dy*t
        if yy>=ry and yy<=ry+rh then accept(t,-1,0) end
        t=(rx+rw+r-x)/dx; yy=y+dy*t
        if yy>=ry and yy<=ry+rh then accept(t,1,0) end
    end
    if dy~=0 then
        local t=(ry-r-y)/dy; local xx=x+dx*t
        if xx>=rx and xx<=rx+rw then accept(t,0,-1) end
        t=(ry+rh+r-y)/dy; xx=x+dx*t
        if xx>=rx and xx<=rx+rw then accept(t,0,1) end
    end
    local aa=dx*dx+dy*dy
    if aa>0 then
        for _,corner in ipairs({{rx,ry,-1,-1},{rx+rw,ry,1,-1},{rx,ry+rh,-1,1},{rx+rw,ry+rh,1,1}}) do
            local ox,oy=x-corner[1],y-corner[2]
            local bb=2*(ox*dx+oy*dy); local cc=ox*ox+oy*oy-r*r
            local discr=bb*bb-4*aa*cc
            if discr>=0 then
                local t=(-bb-math.sqrt(discr))/(2*aa)
                local hx,hy=ox+dx*t,oy+dy*t
                if hx*corner[3]>=-1e-8 and hy*corner[4]>=-1e-8 then accept(t,hx/r,hy/r) end
            end
        end
    end
    return best,nx,ny
end

function Logic:_MoveBallObj(state, ball, dt, actions)
    local r=self.BALL_RADIUS
    if ball.y>=self.FIELD_H-r and ball.vy>0 then ball._lost=true; return end
    if ball.x<r then
        ball.x=r
        if ball.vx<0 then ball.vx=-ball.vx; actions[#actions+1]={type="bounce_wall",side="left"} end
    elseif ball.x>self.FIELD_W-r then
        ball.x=self.FIELD_W-r
        if ball.vx>0 then ball.vx=-ball.vx; actions[#actions+1]={type="bounce_wall",side="right"} end
    end
    if ball.y<r then ball.y=r; if ball.vy<0 then ball.vy=-ball.vy; actions[#actions+1]={type="bounce_wall",side="top"} end end
    local spd=self:_EffectiveSpeed(state)
    local len=math.sqrt(ball.vx*ball.vx+ball.vy*ball.vy)
    if len>0 then ball.vx=ball.vx/len*spd; ball.vy=ball.vy/len*spd end
    local remaining=dt
    for contact=1,48 do
        if remaining<=1e-10 then return end
        local dx,dy=ball.vx*remaining,ball.vy*remaining
        local best,hit,nx,ny
        local function offer(t,kind,a,b,row,col,penetration)
            if t and t>=-1e-9 and t<=1+1e-9 and (not best or t<best-1e-9) then
                best,hit,nx,ny=math.max(0,t),{kind=kind,row=row,col=col,penetration=penetration},a,b
            end
        end
        if dx<0 then offer((r-ball.x)/dx,"left",1,0)
        elseif dx>0 then offer((self.FIELD_W-r-ball.x)/dx,"right",-1,0) end
        if dy<0 then offer((r-ball.y)/dy,"top",0,1)
        elseif dy>0 then offer((self.FIELD_H-r-ball.y)/dy,"lost",0,-1) end
        if dy>0 then
            local t,a,b,push=SweepCircle(ball.x,ball.y,dx,dy,r,state.paddleX,self.PADDLE_Y,state.paddleW,8)
            offer(t,"paddle",a,b,nil,nil,push)
        end
        local c0=math.max(1,math.floor((math.min(ball.x,ball.x+dx)-r-self.BLOCK_OX)/self.BLOCK_W)+1)
        local c1=math.min(self.FIELD_COLS,math.floor((math.max(ball.x,ball.x+dx)+r-self.BLOCK_OX)/self.BLOCK_W)+1)
        local r0=math.max(1,math.floor((math.min(ball.y,ball.y+dy)-r-self.BLOCK_TOP_PAD)/self.BLOCK_H)+1)
        local r1=math.min(state.levelRows or self.FIELD_ROWS,math.floor((math.max(ball.y,ball.y+dy)+r-self.BLOCK_TOP_PAD)/self.BLOCK_H)+1)
        for row=r0,r1 do for col=c0,c1 do
            local typ=state.grid[row] and state.grid[row][col]
            if typ and typ>0 and typ~=7 then
                local t,a,b,push=SweepCircle(ball.x,ball.y,dx,dy,r,self.BLOCK_OX+(col-1)*self.BLOCK_W,
                    self.BLOCK_TOP_PAD+(row-1)*self.BLOCK_H,self.BLOCK_W,self.BLOCK_H)
                offer(t,"block",a,b,row,col,push)
            end
        end
        for _,lane in ipairs(state.lanes and state.lanes[row] or {}) do for col=lane.first,lane.last do
            if state.grid[row][col]==7 then
                local bx,by=self:BlockPos(state,row,col)
                local t,a,b,push=SweepCircle(ball.x,ball.y,dx,dy,r,bx,by,self.BLOCK_W,self.BLOCK_H)
                offer(t,"block",a,b,row,col,push)
            end
        end end end
        if not best then ball.x=ball.x+dx; ball.y=ball.y+dy; return end
        ball.x=ball.x+dx*best; ball.y=ball.y+dy*best
        remaining=remaining*(1-best)
        if hit.kind=="lost" then ball._lost=true; return end
        local pierce=false
        if hit.kind=="block" then
            local typ=state.grid[hit.row][hit.col]
            pierce=state.strengthTimer and state.strengthTimer>0 and self.IsTarget(typ)
            self:_HitBlock(state,ball,hit.row,hit.col,typ,actions)
        end
        if hit.kind=="paddle" then
            local hitPos=math.max(-1,math.min(1,(ball.x-(state.paddleX+state.paddleW/2))/(state.paddleW/2)))
            local angle=hitPos*(math.pi*0.4)
            angle=self:_AimHelp(state,ball,angle)
            state.idleTime=0; state.dryHits=(state.dryHits or 0)+1
            if state.dryHits>self.DRY_LIMIT then
                state.dryHits=0
                angle=angle-(angle<0 and -1 or 1)*math.rad(10+10*math.random())     -- zur Mitte hin, nie flacher
            end
            ball.vx=spd*math.sin(angle); ball.vy=-math.abs(spd*math.cos(angle))
            ball.y=math.min(ball.y,self.PADDLE_Y-r-1e-6)
            state.comboCount=0; actions[#actions+1]={type="bounce_paddle"}
        elseif not pierce then
            local dot=ball.vx*nx+ball.vy*ny
            if dot<0 then ball.vx=ball.vx-2*dot*nx; ball.vy=ball.vy-2*dot*ny end
            self:_Unstick(state,ball,spd)
            local push=(hit.penetration or 0)+1e-6
            ball.x=ball.x+nx*push; ball.y=ball.y+ny*push
            if hit.kind~="block" then actions[#actions+1]={type="bounce_wall",side=hit.kind} end
        end
        if state.blocksLeft<=0 then return end
    end
    state.contactLimitHits=(state.contactLimitHits or 0)+1
end

--- Flache Bahnen und Endlosschleifen auflösen: kleinster senkrechter Anteil, nach langem Leerlauf eine leichte Drehung.
function Logic:_Unstick(state, ball, spd)
    if (state.idleTime or 0) >= self.IDLE_LIMIT then
        state.idleTime = 0
        local a = math.atan2(ball.vy, ball.vx) + (math.random() < 0.5 and -1 or 1) * math.rad(10 + 10 * math.random())
        ball.vx, ball.vy = spd * math.cos(a), spd * math.sin(a)
    end
    local least = self.FLAT_LIMIT * spd
    if math.abs(ball.vy) < least then
        ball.vy = ball.vy < 0 and -least or least
        ball.vx = (ball.vx < 0 and -1 or 1) * math.sqrt(spd * spd - least * least)
    end
end

--- Freie Sicht vom Ball zu einem Punkt: kein Fels und kein Tor dazwischen (andere Blöcke darf der Ball treffen).
function Logic:_InSight(state, x0, y0, x1, y1)
    local steps = math.ceil(math.sqrt((x1-x0)^2 + (y1-y0)^2) / 6)
    local left, right = self.BALL_RADIUS, self.FIELD_W - self.BALL_RADIUS
    for i = 1, steps - 1 do
        local x, y = x0 + (x1-x0) * i / steps, y0 + (y1-y0) * i / steps
        if x < left then x = 2 * left - x elseif x > right then x = 2 * right - x end    -- Weg über die Bande
        local row = state.grid[math.floor((y - self.BLOCK_TOP_PAD) / self.BLOCK_H) + 1]
        local typ = row and row[math.floor((x - self.BLOCK_OX) / self.BLOCK_W) + 1]
        if typ == 3 or typ == 9 then return false end
    end
    return true
end

--- Zielhilfe: Sind vom Paddle aus nur noch wenige Ziele in Sicht, dreht der Abprall höchstens um AIM_ANGLE auf das am
--- besten passende zu. Was hinter Fels oder geschlossenem Tor liegt, zählt nicht mit.
function Logic:_AimHelp(state, ball, angle)
    local limit, seen, best = math.max(self.AIM_MIN, (state.blocksTotal or 0) * self.AIM_SHARE), 0, nil
    for row = 1, state.levelRows do for col = 1, self.FIELD_COLS do
        if self.IsTarget(state.grid[row][col]) then
            local x, y = self:BlockPos(state, row, col)
            x, y = x + self.BLOCK_W / 2, y + self.BLOCK_H / 2
            -- Direkt oder einmal über die linke oder rechte Wand (gespiegeltes Ziel)
            for i = 1, 3 do
                local tx = i == 1 and x or 2 * (i == 2 and self.BALL_RADIUS or self.FIELD_W - self.BALL_RADIUS) - x
                if self:_InSight(state, ball.x, ball.y, tx, y) then
                    if i == 1 then seen = seen + 1 end
                    if seen > limit then return angle end
                    local turn = math.atan2(tx - ball.x, ball.y - y) - angle
                    if not best or math.abs(turn) < math.abs(best) then best = turn end
                end
            end
        end
    end end
    return best and angle + math.max(-self.AIM_ANGLE, math.min(self.AIM_ANGLE, best)) or angle
end

function Logic:_DropPowerUp(state, x, y, actions)
    local puType = self.PU_POOL[math.random(#self.PU_POOL)]
    table.insert(state.droppedPUs, { x=x, y=y, type=puType, vy=self.DROP_SPEED })
    actions[#actions+1] = { type="powerup_drop", puType=puType, x=x, y=y }
end

--- Einen Block zerstören. wave: 0 = vom Ball getroffen, ab 1 = Welle der Sprengung (nur für die Anzeige).
function Logic:_DestroyBlock(state, row, col, typ, wave, actions)
    local x, y = self:BlockPos(state, row, col)
    local cx, cy = x + self.BLOCK_W / 2, y + self.BLOCK_H / 2
    state.grid[row][col] = 0
    state.blocksLeft = math.max(0, state.blocksLeft-1)
    local speed = 1.0 + math.floor((state.speedMul-1.0)/0.10)*0.10
    local combo = 1.0 + math.max(0, state.comboCount-1)*0.10
    local gain  = math.floor((self.BLOCK_POINTS[typ] or 10) * (state.scoreFac or 1.0) * speed * combo)
    state.score = state.score + gain
    -- Goldgeode: sicherer Drop, sonst PU_DROP_CHANCE.
    if typ == 4 or math.random(100) <= self.PU_DROP_CHANCE then self:_DropPowerUp(state, cx, cy, actions) end
    actions[#actions+1] = { type="break_block", row=row, col=col, blockType=typ, points=gain, x=cx, y=cy, wave=wave }
    if typ == 8 then
        state.sealsLeft = state.sealsLeft - 1
        if state.sealsLeft <= 0 then
            for r = 1, state.levelRows do for c = 1, self.FIELD_COLS do
                if state.grid[r][c] == 9 then state.grid[r][c] = 0 end
            end end
            actions[#actions+1] = { type="gate_open" }
        end
    end
    return cx, cy
end

--- Sprengkristall: reißt alle Ziele auf den acht Nachbarfeldern mit, auch gepanzerte und weitere Sprengkristalle.
function Logic:_Blast(state, cx, cy, actions)
    local queue, i = { { cx, cy, 1 } }, 1
    while queue[i] do
        local x0, y0, wave = queue[i][1], queue[i][2], queue[i][3]
        actions[#actions+1] = { type="blast", x=x0, y=y0, wave=wave-1 }
        for row = 1, state.levelRows do for col = 1, self.FIELD_COLS do
            local typ = state.grid[row][col]
            if self.IsTarget(typ) then
                local x, y = self:BlockPos(state, row, col)
                if math.abs(x + self.BLOCK_W/2 - x0) < self.BLOCK_W * 1.5 - 1 and math.abs(y + self.BLOCK_H/2 - y0) < self.BLOCK_H * 1.5 - 1 then
                    local bx, by = self:_DestroyBlock(state, row, col, typ, wave, actions)
                    if typ == 6 then queue[#queue+1] = { bx, by, wave + 1 } end
                end
            end
        end end
        i = i + 1
    end
end

function Logic:_HitBlock(state, ball, row, col, typ, actions)
    if not self.IsTarget(typ) then return end
    state.idleTime = 0; state.dryHits = 0
    if typ == 2 and not (state.strengthTimer and state.strengthTimer > 0) then
        state.grid[row][col] = 5
        actions[#actions+1] = { type="damage_block", row=row, col=col, newTyp=5 }
        return
    end
    -- Eine Sprengung zählt für die Combo als ein Treffer, egal wie viele Blöcke sie mitreißt.
    state.comboCount = state.comboCount + 1
    if state.comboCount > (state.maxCombo or 0) then state.maxCombo = state.comboCount end
    local cx, cy = self:_DestroyBlock(state, row, col, typ, 0, actions)
    if typ == 6 then self:_Blast(state, cx, cy, actions) end
end

-- ── Power-Up-Drop ─────────────────────────────────────────────
function Logic:_MovePowerUpDrops(state, dt, actions)
    local px, py, pw = state.paddleX, self.PADDLE_Y, state.paddleW
    local i = 1
    while i <= #state.droppedPUs do
        local pu = state.droppedPUs[i]
        pu.y = pu.y + pu.vy * dt
        -- Paddle-Kollision
        if pu.x >= px and pu.x <= px+pw and pu.y+16 >= py and pu.y <= py+8 then
            self:_ActivatePowerUp(state, pu.type, actions)
            table.remove(state.droppedPUs, i)
        -- Unterer Rand
        elseif pu.y > self.FIELD_H + 30 then
            table.remove(state.droppedPUs, i)
        else
            i = i + 1
        end
    end
end

function Logic:_ActivatePowerUp(state, puType, actions)
    actions[#actions+1] = { type="powerup_collect", puType=puType }
    local def = self.DIFFICULTY_DEFS[state.difficulty] or self.DIFFICULTY_DEFS.easy

    if puType == "lives" then
        state.lives = math.min(state.lives + 1, self.MAX_LIVES)
        actions[#actions+1] = { type="lives_gained" }

    elseif puType == "score250" then
        state.score = state.score + 250
        actions[#actions+1] = { type="score_bonus", amount=250 }

    elseif puType == "score500" then
        state.score = state.score + 500
        actions[#actions+1] = { type="score_bonus", amount=500 }

    elseif puType == "big" then
        state.smallTimer = nil
        state.paddleW    = def.paddleW * 2
        state.bigTimer   = 10
        state.activePUText = "big"

    elseif puType == "bullet" then
        -- Extra-Ball hinzufügen (max MAX_BALLS-1 Extra-Bälle); nicht während Serve
        local totalBalls = 1 + #state.balls
        if not state.ballDocked and totalBalls < self.MAX_BALLS then
            local angle = math.atan2(state.ballVY, state.ballVX)
            local spd   = self:_EffectiveSpeed(state)
            local off   = math.pi / 6
            state.balls[#state.balls+1] = {
                x=state.ballX, y=state.ballY,
                vx=spd*math.cos(angle+off), vy=spd*math.sin(angle+off),
                _lost=false,
            }
        end
        state.activePUText = "bullet"

    elseif puType == "fast" then
        state.slowTimer = nil
        state.fastTimer = 8
        state.activePUText = "fast"

    elseif puType == "slow" then
        state.fastTimer = nil
        state.slowTimer = 8
        state.activePUText = "slow"

    elseif puType == "small" then
        state.bigTimer   = nil
        state.paddleW    = math.max(self.PADDLE_MIN, math.floor(def.paddleW * 0.5))
        state.smallTimer = 8
        state.activePUText = "small"

    elseif puType == "strength" then
        state.strengthTimer = 8
        state.activePUText  = "strength"
    end
    state.paddleX=math.max(0,math.min(self.FIELD_W-state.paddleW,state.paddleX))
end

-- ── PU-Timer dekrementieren ───────────────────────────────────
function Logic:_TickPowerUps(state, dt, actions)
    local def = self.DIFFICULTY_DEFS[state.difficulty] or self.DIFFICULTY_DEFS.easy
    local function tick(field, label, onExpire)
        if state[field] and state[field] > 0 then
            state[field] = state[field] - dt
            if state[field] <= 0 then
                state[field] = nil
                if onExpire then onExpire() end
                actions[#actions+1] = { type="powerup_expired", puType=label }
            end
        end
    end
    tick("bigTimer",      "big",      function() state.paddleW = def.paddleW end)
    tick("fastTimer",     "fast",     nil)
    tick("slowTimer",     "slow",     nil)
    tick("smallTimer",    "small",    function() state.paddleW = def.paddleW end)
    tick("strengthTimer", "strength", nil)
end

-- ── Spielende ─────────────────────────────────────────────────
function Logic:_CheckWin(state, actions)
    if state.gameOver then return end
    if state.blocksLeft <= 0 then
        state.gameOver = true; state.won = true; state.phase="LEVEL_CLEAR"
        state.transitionRemaining=0.45; state.clearReady=false; state.levelWon=true
        state.clearedLevel=state.level; state.stagesCleared=state.stagesCleared+1
        if state.level<=100 then state.regularCleared=state.regularCleared+1 end
        state.levelPerformance={id=state.levelId,level=state.level,score=state.score-state.levelStartScore,
            elapsedMs=math.floor((state.elapsedSecs-state.levelStartTime)*1000+0.5)}
        actions[#actions+1] = { type="level_win" }
    end
end

function Logic:ReloadLevel(state)
    state.speedMul      = 1.0 + (state.endlessSpeedBonus or 0)
    state.accelTimer    = 0; state.comboCount = 0
    state.gameOver      = false; state.won = false
    state.phase="PLAYING"; state.transitionRemaining=nil; state.clearReady=nil; state.levelWon=false
    state.levelStartScore=state.score; state.levelStartTime=state.elapsedSecs; state.simRemainder=0
    state.droppedPUs    = {}
    state.bigTimer      = nil; state.fastTimer    = nil
    state.slowTimer     = nil; state.smallTimer   = nil
    state.strengthTimer = nil; state.activePUText = nil
    state.balls         = {}
    local def = self.DIFFICULTY_DEFS[state.difficulty] or self.DIFFICULTY_DEFS.easy
    state.paddleW = def.paddleW
    self:ResetBall(state)
    self:ParseLevel(state, state.level)
end

function Logic:AdvanceLevel(state)
    if state.levelDef then       -- Entwurf aus dem Dev-Addon (nur devPlaytest): noch einmal
        state.levelId = (state.levelId or 1) + 1
        self:ReloadLevel(state)
        return
    end
    state.level = state.level + 1
    state.levelId=(state.levelId or 1)+1
    if state.level > 100 then
        state.endlessMode       = true
        state.endlessSpeedBonus = state.endlessSpeedBonus + 0.20
    end
    self:ReloadLevel(state)
end

function Logic:RetryLevel(state)
    if not state.devPlaytest then return false end
    self:ReloadLevel(state)
end

-- DevMode: Power-Up über dem Paddle fallen lassen.
function Logic:DevDropPowerUp(state, puType)
    if not state or state.gameOver or type(puType) ~= "string" then return false end
    if not self._puTypeSet then
        self._puTypeSet = {}
        for i = 1, #self.PU_TYPES do
            self._puTypeSet[self.PU_TYPES[i]] = true
        end
    end
    if not self._puTypeSet[puType] then return false end
    local pw = state.paddleW or 80
    local x  = (state.paddleX or 0) + pw / 2
    state.droppedPUs = state.droppedPUs or {}
    state.droppedPUs[#state.droppedPUs + 1] = { x = x, y = 24, type = puType, vy = self.DROP_SPEED }
    return true
end

Logic:RefreshBlockMetrics()


function Logic:Neutralize(state)
    if state then state.keyLeft=false; state.keyRight=false end
end
function Logic:Copy(v)
    if type(v)~="table" then return v end
    local out={} for k,x in pairs(v) do out[k]=self:Copy(x) end return out
end
function Logic:Tick(state,dt)
    if not state or state.phase~="PLAYING" or state.gameOver then return {} end
    state.simRemainder=(state.simRemainder or 0)+math.max(0,math.min(0.1,dt or 0))
    local events={}
    for _=1,12 do
        if state.simRemainder+1e-10<1/120 then break end
        state.simRemainder=math.max(0,state.simRemainder-1/120)
        for _,event in ipairs(self:_Step(state,1/120)) do events[#events+1]=event end
        if state.phase~="PLAYING" then state.simRemainder=0; self:Neutralize(state); break end
    end
    return events
end
function Logic:Snapshot(state,engineState)
    if not state or state.devPlaytest or state.phase=="GAMEOVER" or state.runClosed or state.lives<=0 then return nil end
    local save=self:Copy(state); self:Neutralize(save)
    save.version=self.SAVE_VERSION; save.engineState=engineState or state.phase; save.diff=state.difficulty
    save.resultData=nil; save.highScore=nil; save.clearPresented=nil
    return save
end
function Logic:Restore(save)
    local function finite(n) return type(n)=="number" and n==n and math.abs(n)<math.huge end
    local function integer(n) return finite(n) and n>=0 and n%1==0 end
    if type(save)~="table" or save.version~=self.SAVE_VERSION or save.ruleVersion~=self.SAVE_VERSION or save.layoutVersion~=self.SAVE_VERSION
        or not self.DIFFICULTY_DEFS[save.difficulty] or type(save.runId)~="string" or save.devPlaytest or save.runClosed
        or not ({PLAYING=true,RESPAWNING=true,LEVEL_CLEAR=true})[save.phase]
        or save.engineState~=save.phase and save.engineState~="PAUSED" then return nil end
    for _,key in ipairs({"score","lives","level","levelId","comboCount","maxCombo","blocksLeft","clearedLevel","stagesCleared","regularCleared","blocksTotal","sealsLeft","dryHits"}) do
        if not integer(save[key]) then return nil end
    end
    if save.lives<1 or save.lives>5 or save.level<1 or save.levelId<1 or save.regularCleared>100 or save.comboCount>save.maxCombo
        or save.regularCleared>save.stagesCleared or save.clearedLevel>save.level then return nil end
    for _,key in ipairs({"paddleX","paddleW","ballX","ballY","ballVX","ballVY","baseSpeed","speedMul","endlessSpeedBonus",
        "accelTimer","elapsedSecs","levelStartScore","levelStartTime","simRemainder","laneClock","idleTime"}) do if not finite(save[key]) then return nil end end
    local def=self.DIFFICULTY_DEFS[save.difficulty]
    if save.baseSpeed~=self.BASE_SPEED*def.speedMul or save.scoreFac~=def.scoreFac or save.accelInterval~=def.accelInterval or save.accelAmt~=def.accelAmt
        or save.speedMul<1+save.endlessSpeedBonus-1e-8 or save.endlessSpeedBonus<0 or save.elapsedSecs<0 or save.accelTimer<0
        or math.abs(save.endlessSpeedBonus-math.max(0,save.level-100)*0.2)>1e-6
        or save.levelStartScore<0 or save.levelStartScore%1~=0 or save.levelStartScore>save.score or save.levelStartTime<0 or save.levelStartTime>save.elapsedSecs
        or save.laneClock<0 or save.idleTime<0 or save.paddleW<self.PADDLE_MIN or save.paddleW>def.paddleW*2 or save.paddleX<0 or save.paddleX>self.FIELD_W-save.paddleW
        or save.simRemainder<0 or save.simRemainder>=1/120+1e-8
        or type(save.endlessMode)~="boolean" or save.endlessMode~=(save.level>100)
        or type(save.ballActive)~="boolean" or type(save.ballDocked)~="boolean" or type(save.gameOver)~="boolean" or type(save.won)~="boolean"
        or type(save.balls)~="table" or #save.balls>2 or type(save.droppedPUs)~="table" or #save.droppedPUs>320
        or type(save.grid)~="table" or not integer(save.levelRows) or save.levelRows<1 or save.levelRows>self.FIELD_ROWS+1 then return nil end
    for _,key in ipairs({"bigTimer","smallTimer","fastTimer","slowTimer","strengthTimer"}) do
        if save[key]~=nil and (not finite(save[key]) or save[key]<0 or save[key]>(key=="bigTimer" and 10 or 8)) then return nil end
    end
    if save.bigTimer and save.smallTimer or save.fastTimer and save.slowTimer then return nil end
    if self:_EffectiveSpeed(save)>=math.huge then return nil end
    for _,b in ipairs(save.balls) do
        if type(b)~="table" then return nil end
        for _,key in ipairs({"x","y","vx","vy"}) do if not finite(b[key]) then return nil end end
    end
    local types={} for _,key in ipairs(self.PU_TYPES) do types[key]=true end
    for _,b in ipairs(save.droppedPUs) do if type(b)~="table" or not types[b.type] then return nil end
        for _,key in ipairs({"x","y","vy"}) do if not finite(b[key]) then return nil end end
    end
    local template=self:NewState(save.difficulty); self:ParseLevel(template,save.level)
    if template.levelRows~=save.levelRows or template.blocksTotal~=save.blocksTotal then return nil end
    local left,seals=0,0
    for row=1,save.levelRows do
        if type(save.grid[row])~="table" then return nil end
        for col=1,self.FIELD_COLS do
            local typ,original=save.grid[row][col],template.grid[row][col]
            if not integer(typ) or typ>9 or original==9 and typ~=(save.sealsLeft>0 and 9 or 0) or original==3 and typ~=3 or original==0 and typ~=0
                or original~=3 and typ==3 or typ~=0 and typ~=original and not (original==2 and typ==5) then return nil end
            if self.IsTarget(typ) then left=left+1 end
            if typ==8 then seals=seals+1 end
        end
    end
    if left~=save.blocksLeft or seals~=save.sealsLeft or save.phase=="LEVEL_CLEAR" and (left~=0 or not save.won or not save.gameOver or not save.levelWon)
        or save.phase=="PLAYING" and (save.gameOver or save.won or not save.ballActive and #save.balls==0)
        or save.phase=="RESPAWNING" and (save.gameOver or save.ballActive or #save.balls>0) then return nil end
    if save.phase~="PLAYING" and (not finite(save.transitionRemaining) or save.transitionRemaining<0 or save.transitionRemaining>1) then return nil end
    if save.runResult~=nil and save.runResult~="WIN" then return nil end
    if save.runResult=="WIN" and save.regularCleared~=100 then return nil end
    if save.levelPerformance then
        local p=save.levelPerformance
        if type(p)~="table" or not integer(p.id) or p.id>save.levelId or not integer(p.level) or p.level>save.level
            or not integer(p.score) or p.score>save.score or not integer(p.elapsedMs) then return nil end
    end
    local state=self:Copy(save); self:Neutralize(state)
    state.lanes=template.lanes      -- Bahnen immer aus dem Level, nie aus dem Spielstand
    return state
end

-- Read-only projection of a resumable run. No stars or inferred unlocks.
-- Altstände ohne version (1.2.x) haben keine Übersicht mehr (Altformate Stufe B).
function Logic:RunOverview(save)
    if type(save)~="table" or not save.version then return nil end
    local gs=self:Restore(save)
    if not gs then return nil end
    return {level=gs.level,currentLevel=math.min(gs.level,100),difficulty=gs.difficulty,
        score=gs.score,lives=gs.lives,
        completedFrom=math.max(1,gs.level-gs.stagesCleared+(gs.phase=="LEVEL_CLEAR" and 1 or 0)),
        clearedLevel=math.min(gs.clearedLevel,100),runId=gs.runId,endless=gs.level>100}
end
