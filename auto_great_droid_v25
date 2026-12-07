-- =====================================================================
--  INSTALLER V25 - AUTO GREAT DROID
--  1) controlla che lo script compili (mostra l'errore VERO se non va)
--  2) lo salva in "workspace" come AutoGreatDroid.lua e verifica la lettura
--  3) lo avvia subito (metti RUN_NOW = false per solo salvare)
-- =====================================================================

local FILE_NAME = "AutoGreatDroid.lua"
local RUN_NOW = true

local SOURCE = [==[
-- =====================================================================
--  AUTO GREAT DROID - V25
--  Novita' V25 (fix e miglioramenti partendo dalla V22):
--   * FIX: FARM COMPLETO ora accende anche le funzioni create con CreateToggle diretto
--     (Godmode, EquipTools, Orb->Pole, Fusione, Camera sul boss). Prima, premendo
--     FARM COMPLETO, quelle 5 funzioni restavano spente perche' il loro loop interno
--     non veniva mai avviato.
--   * FIX: Godmode V2 si ferma davvero quando spegni il toggle o premi Stop/Freno
--     d'emergenza (prima la connessione Heartbeat poteva restare attiva).
--   * FIX: Auto Drain non dipende piu' da getClosestBoss dichiarato dopo: usa la
--     stessa funzione delle altre schede (dichiarata prima di ogni uso).
--   * MIGLIORATO: click UI a prova di executor (Delta): firesignal -> getconnections ->
--     mouse simulato -> VirtualUser; se firesignal non funziona su un pulsante, lo script
--     se ne accorge e passa al metodo successivo senza fermarsi.
--   * MIGLIORATO: contatore giri con debounce e correzione dei falsi doppi conteggi.
--   * Nuovo pulsante in Farm: "Prova i metodi di click (debug)" per capire subito se il
--     tuo executor permette firesignal (serve per Leave/Play Again/Ricompense).
-- =====================================================================
--  (base V22/V21 - compilato e verificato con Luau 0.600 -> 0.749, tutti i livelli di ottimizzazione)
--  Novita' V21: nella scheda Avanzate puoi incollare TU il percorso (o il testo) del pulsante di
--   conferma di Leave, senza aspettare una nuova versione. Il percorso accetta sia
--   Players.NOME.PlayerGui... (come lo scrive "Cattura finestra di conferma") sia
--   game:GetService("Players").LocalPlayer.PlayerGui... (come lo copia Dex).
--  V20: (1) il lock sul boss non viene piu' premuto se il boss e' un modello senza corpo
--   (il tasto Q premuto a ripetizione su un boss sparito faceva impazzire il lock del gioco);
--   (2) se il tuo executor blocca i teleport ("Verify Teleports") lo script se ne accorge, smette
--   di insistere e ti dice cosa disattivare; (3) il rapporto del tentativo di uscita va anche nella
--   console (F9); (4) se uscita e rientro falliscono, dopo 2 minuti riprova da capo.
--  V19: ANTI-BLOCCO PIU' RAPIDO E A PROVA DI CONFERMA. Soglie 10/30/90 secondi. L'uscita dal
--   dungeon prova 3 metodi di click (segnale, mouse, tastiera) sia su DungeonLeave sia sulla conferma;
--   se non riesce a uscire rientra nel server subito. Dopo l'uscita ricomincia il giro da zero
--   (cerchio -> Droid Underground Hard). Pulsante Debug per PROVARE l'uscita in qualsiasi momento.
--  V18: conferma di "Leave" cercata in modo largo (PlayerGui e CoreGui, anche testi che
--   non sono pulsanti) e strumento Debug "Cattura finestra di conferma" per trovarne il percorso.
--  V17: anti-blocco corretto. Il boss "sparito" lasciava il modello vuoto nel gioco e
--   lo script lo contava come mob vivo: ora conta solo cio' che si puo' davvero colpire.
--   Pulsante Leave preso dal percorso esatto (Topbar.RightFrame.DungeonLeave), richiamo del
--   boss con Player:RequestStreamAroundAsync, stato dell'anti-blocco nella scheda Farm e
--   pulsante Debug "Copia stato del boss adesso".
--  V16: ANTI-BLOCCO. Se il boss sparisce e il personaggio resta fermo senza fare
--   piu' niente, lo script lo riconosce e interviene a gradini: 1) prova a ritrovare il boss,
--   2) esce dal dungeon con il pulsante Leave, 3) rientra nel server. Rapporto in Debug.
--  V15: RITORNO DALL'ORB. Quando lo "SSJG Legend Orb" (slot 3, compare da solo con la
--   trasformazione) viene equipaggiato, lo script torna subito alla pole (slot 2).
--   Numero evento ZAP aggiornato a 34 (Cobalt, 5 dic 2026).
--  Novita' V14 (dopo l'aggiornamento del gioco):
--   * FRENO D'EMERGENZA: se il gioco risponde "Insufficient ... Zenny/Gold/Gems" due volte
--     in 3 secondi ferma TUTTO e ti mostra le ultime azioni inviate.
--   * Il pacchetto ZAP dell'arma principale (numero evento da Cobalt) resta BLOCCATO finche'
--     non lo confermi per la versione corrente del gioco: un update puo' cambiare i numeri
--     e lo stesso pacchetto diventa un ACQUISTO.
--   * Registro delle ultime azioni (Debug > Copia le ultime azioni).
--  V13: Rayfield con mirror, arresto pulito al rilancio, loader di rientro con errore vero.
-- =====================================================================

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local TeleportService = game:GetService("TeleportService")
local CoreGui = nil
pcall(function()
    CoreGui = game:GetService("CoreGui")
end)

local LocalPlayer = Players.LocalPlayer

local VirtualInputManager = nil
pcall(function()
    VirtualInputManager = game:GetService("VirtualInputManager")
end)

local VirtualUser = nil
pcall(function()
    VirtualUser = game:GetService("VirtualUser")
end)

-- ---------------------------------------------------------------------
-- Istanza unica: se rilanci lo script, la copia precedente viene fermata
-- ---------------------------------------------------------------------
local GENV = (type(getgenv) == "function" and getgenv()) or _G
local Alive = true
local Janitor = {}

local function connect(signal, handler)
    local connection = signal:Connect(handler)
    table.insert(Janitor, connection)
    return connection
end

do
    local previous = GENV.__AutoGreatDroid
    if type(previous) == "table" and type(previous.Stop) == "function" then
        pcall(previous.Stop)
    end
    GENV.__AutoGreatDroid = nil
end

-- ---------------------------------------------------------------------
-- Registro delle ultime azioni inviate (serve al freno d'emergenza)
-- ---------------------------------------------------------------------
local Guard = { recent = {}, hits = {}, lastTrip = -math.huge, lastReport = "nessun intervento finora" }

local function note(text)
    local list = Guard.recent
    list[#list + 1] = { t = os.clock(), text = text }
    if #list > 40 then
        table.remove(list, 1)
    end
end

-- ---------------------------------------------------------------------
-- Rayfield
-- ---------------------------------------------------------------------
local Rayfield = nil
do
    local urls = {
        "https://sirius.menu/rayfield",
        "https://raw.githubusercontent.com/SiriusSoftwareLtd/Rayfield/main/source.lua",
    }
    local lastError = "nessun tentativo eseguito"
    for _, url in ipairs(urls) do
        local ok, result = pcall(function()
            local body = game:HttpGet(url)
            local chunk, compileError = loadstring(body)
            if not chunk then
                error("compilazione fallita: " .. tostring(compileError), 0)
            end
            return chunk()
        end)
        if ok and type(result) == "table" then
            Rayfield = result
            break
        end
        lastError = url .. " -> " .. tostring(result)
        warn("[Auto Great Droid] Rayfield non caricato da " .. lastError)
    end
    if not Rayfield then
        warn("[Auto Great Droid] Impossibile caricare Rayfield. Ultimo errore: " .. lastError)
        return
    end
end

local Window = Rayfield:CreateWindow({
    Name = "Auto Great Droid",
    LoadingTitle = "Loading...",
    LoadingSubtitle = "by You",
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "RayConfig",
        FileName = "AutoGreatDroid",
    },
    Discord = { Enabled = false },
    KeySystem = false,
})

local FarmTab = Window:CreateTab("Farm", 4483362458)
local CombatTab = Window:CreateTab("Combattimento", 4483362458)
local RaidTab = Window:CreateTab("Raid", 4483362458)
local ExtraTab = Window:CreateTab("Extra", 4483362458)
local AdvTab = Window:CreateTab("Avanzate", 4483362458)

-- ---------------------------------------------------------------------
-- Configurazioni e stati condivisi (raggruppati per non superare il limite di local)
-- ---------------------------------------------------------------------
local TYPE_KEY = "Typ\208\181"

local BossCfg = { Name = "Great Droid" }
local Bubble = { active = false, anchor = false, mobCount = 0, mobPos = nil, mobModel = nil }
local RateCfg = { Limit = 25, tokens = 25, lastRefill = os.clock(), sent = 0, skipped = 0 }
local Running = {}
local LastError = {}
local Toggles = {}
local Stats = { laps = 0, firstEdge = nil, lastEdge = nil, lastLap = nil }
local FarmEnabled = false

local RangeCfg = { ResizeRoot = false }
local DrainCfg = {
    SkillId = "108",
    Interval = 0.1,
    AimAtBoss = true,
    OnlyWhenLowHp = true,
    HpThreshold = 80000,
    floorTarget = nil,
    floorAt = 0,
}
local AttackCfg = { OnlyWithBoss = true }
local CastState = { busy = false, buffWaiting = 0, castingSince = nil }
local GodCfg = { HEIGHT_ABOVE = 7, SKILL_RANGE = 30, SKILL_INTERVAL = 0.1, PoleSkill = false, BubbleHeight = 20 }

local MaxDmgCfg = {
    OrbSlot = 1,
    PoleSlot = 2,
    EquipDelay = 0.25,
    GlobalGap = 0.1,
    Skills = {
        BigBang   = { Label = "Big Bang Attack",  Enabled = true, Cooldown = 15,  Gap = 0.3,  Hold = 0 },
        GalickGun = { Label = "Super Galick Gun", Enabled = true, Cooldown = 10,  Gap = 0.3,  Hold = 0 },
        DeathBeam = { Label = "Death Beam",       Enabled = true, Cooldown = 7.5, Gap = 0.15 },
    },
    Order = { "BigBang", "GalickGun", "DeathBeam" },
    next = {},
    busyUntil = 0,
    lastText = "nessuna",
    lastAt = 0,
    nextBlast = 0,
    equippedSlot = nil,
    equippedChar = nil,
}
local BeamCfg = { Extend = 60 }

local BubbleCfg = {
    Enabled = true,
    ReleaseLock = true,
    SkillId = "101",
    Cooldown = 0.4,
    unlockAttempts = 0,
    lastUnlockAt = 0,
    lastLockAt = 0,
}

local EquipCfg = {
    SelectedTool = 2,
    EventId = 34,
    Flag = 1,
    File = "AutoGreatDroid_equip.txt",
    verified = false,
    version = "?",
    lockToasted = false,
    On = false,
    burstUntil = 0,
    burstRunning = false,
    lastSentAt = 0,
    sentCount = 0,
    lastModeBurst = 0,
}

-- Ritorno dall'orb (SSJG Legend Orb): compare nello slot 3 con la trasformazione
local OrbCfg = {
    On = false,
    Mode = "deselect", -- "deselect" = pacchetto [id,0] (quello che invia il gioco da orb a pole); "select" = [id,1,slot pole]
    OrbSlot = 3,
    Delay = 0.3,
    present = false,
    info = "in attesa",
    sentCount = 0,
    lastAt = 0,
}

-- Anti-blocco (watchdog): soglie in secondi dall'ultimo "segno di vita" del farm
local StuckCfg = {
    On = false,
    Level1 = 10,
    Level2 = 30,
    Level3 = 90,
    AllowLeave = true,
    AllowRejoin = true,
    lastProgress = 0,
    level = 0,
    episodes = 0,
    lastBossPos = nil,
    lastBossSeen = -math.huge,
    lastLaps = 0,
    lastRoot = nil,
    RetryAfter = 120,
    confirmPath = "",
    confirmText = "",
    snapshot = "nessun blocco rilevato finora",
    statusText = "Anti-blocco: in attesa dei dati...",
    uiSince = nil,
    leaveLog = "nessun tentativo di uscita finora",
}
local UiHelpers = {}

do
    local ok, version = pcall(function()
        return tostring(game.PlaceVersion)
    end)
    EquipCfg.version = ok and version or "?"
end

local function confirmEquip()
    EquipCfg.verified = true
    EquipCfg.lockToasted = false
    if type(writefile) == "function" then
        pcall(writefile, EquipCfg.File, string.format("build=15\nversion=%s\nid=%d", EquipCfg.version, EquipCfg.EventId))
    end
end

do
    -- Un file salvato dalla V14 (senza "build=15") non e' piu' valido: poteva contenere il vecchio 27.
    local loaded = false
    if type(isfile) == "function" and type(readfile) == "function" then
        local ok, text = pcall(function()
            return isfile(EquipCfg.File) and readfile(EquipCfg.File) or nil
        end)
        if ok and type(text) == "string" and string.find(text, "build=15", 1, true) then
            local savedVersion = string.match(text, "version=([^\r\n]+)")
            local savedId = tonumber(string.match(text, "id=(%d+)"))
            if savedVersion == EquipCfg.version and savedId and savedId >= 0 and savedId <= 255 then
                EquipCfg.EventId = savedId
                EquipCfg.verified = true
                loaded = true
            end
        end
    end
    -- Prima installazione: il numero 34 e' stato rilevato con Cobalt il 5 dic 2026 (versione del gioco di quel giorno).
    -- Si fida solo fino al 9 dic 2026; dopo, o dopo un nuovo aggiornamento, serve la conferma manuale.
    if not loaded and os.time() <= 1796860740 then
        EquipCfg.EventId = 34
        confirmEquip()
    end
end

local BuffCfg = {
    Fusion = { SkillId = "9", Toggle = true, Buff = "FusionBuff", misses = 0 },
    Kaioken = { SkillId = "8", Buff = "TechniqueBuff", Cooldown = 0.1, misses = 0 },
}

local LockKeyCfg = { Key = "Q", Retry = 1.5 }
local LockCfg = { Refresh = 0.1, lockedAtom = nil, lockedChar = nil, lockedAt = 0 }

local DungeonCfg = { Map = "Droid Underground", Difficulty = "Hard", stage = 1, stageSince = 0 }
local CircleCfg = {
    File = "AutoAtomMax_circle.txt",
    Position = nil,
    IdleSeconds = 20,
    Cooldown = 60,
    idleSince = nil,
    lastTry = -math.huge,
}

local Rejoin = {
    Enabled = false,
    Delay = 5,
    Retry = 15,
    MaxAttempts = 10,
    ScriptFile = "AutoGreatDroid.lua",
    StateFile = "AutoGreatDroid_resume.txt",
    blocked = false,
    MainPlaceFile = "AutoAtomMax_mainplace.txt",
    MainPlaceId = nil,
    Rejoining = false,
    Queued = false,
}

-- ---------------------------------------------------------------------
-- Helper: ricerca oggetti, remote e utility
-- ---------------------------------------------------------------------
local function resolve(root, ...)
    local node = root
    for _, name in ipairs({ ... }) do
        node = node and node:FindFirstChild(name)
        if not node then
            return nil
        end
    end
    return node
end

local getRemote, logOnce
do
    local remoteCache = {}
    local missUntil = {}
    local announced = {}

    logOnce = function(key, message)
        if not announced[key] then
            announced[key] = true
            warn("[Auto Great Droid] " .. message)
        end
    end

    local function searchRemote(service, name)
        local fallback = nil
        for _, inst in ipairs(ReplicatedStorage:GetDescendants()) do
            if inst.Name == name and (inst:IsA("BaseRemoteEvent") or inst:IsA("RemoteFunction")) then
                if inst:FindFirstAncestor(service) then
                    return inst
                end
                fallback = fallback or inst
            end
        end
        return fallback
    end

    getRemote = function(service, folder, name)
        local key = service .. "/" .. folder .. "/" .. name
        local cached = remoteCache[key]
        if cached and cached.Parent then
            return cached
        end
        if (missUntil[key] or 0) > os.clock() then
            return nil
        end

        local remote = resolve(ReplicatedStorage, "Network", service, folder, name)
            or resolve(ReplicatedStorage, "Packages", "_Index", "sleitnick_knit@1.4.7", "knit", "Services", service, folder, name)

        if not remote then
            remote = searchRemote(service, name)
            if remote then
                logOnce("found:" .. key, "remote " .. name .. " trovato in " .. remote:GetFullName())
            end
        end

        remoteCache[key] = remote
        if not remote then
            missUntil[key] = os.clock() + 5
            logOnce("miss:" .. key, "remote " .. name .. " NON trovato (cercato " .. service .. "." .. folder .. "." .. name .. ")")
        end
        return remote
    end
end

local function getSkillRemote()
    return resolve(ReplicatedStorage, "Remotes", "SkillRemote")
end

local function getCharacter()
    local folder = workspace:FindFirstChild("Characters")
    return (folder and folder:FindFirstChild(LocalPlayer.Name)) or LocalPlayer.Character
end

local function getRoot()
    local char = getCharacter()
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function getEventMobs()
    return resolve(workspace, "World Mobs", "Event Mobs")
end

local function getAtomMax()
    return resolve(workspace, "World Mobs", "Event Mobs", BossCfg.Name)
end

local function getClosestBoss(fromPosition)
    local boss = getAtomMax()
    local humanoid = boss and boss:FindFirstChildOfClass("Humanoid")
    local root = boss and boss:FindFirstChild("HumanoidRootPart")
    if humanoid and root and humanoid.Health > 0 then
        return root, (fromPosition - root.Position).Magnitude
    end
    return nil, math.huge
end

local function buildIgnoreList()
    local list = {}
    local char = getCharacter()
    local mobs = getEventMobs()
    if char then table.insert(list, char) end
    if mobs then table.insert(list, mobs) end
    return list
end

local function toast(title, content)
    pcall(function()
        Rayfield:Notify({ Title = title, Content = content, Duration = 6 })
    end)
end

local function fmtTime(seconds)
    seconds = math.floor(seconds)
    local h = math.floor(seconds / 3600)
    local m = math.floor((seconds % 3600) / 60)
    local s = seconds % 60
    if h > 0 then
        return string.format("%d:%02d:%02d", h, m, s)
    end
    return string.format("%d:%02d", m, s)
end

-- ---------------------------------------------------------------------
-- Rilevamento fase bolla
-- ---------------------------------------------------------------------
local function bubbleAnchorPresent()
    local boss = getAtomMax()
    if not boss then
        return false
    end
    for _, child in ipairs(boss:GetChildren()) do
        if string.find(child.Name, "^id%-Transform_Anchor") then
            return true
        end
    end
    return false
end

local function getBubbleMobRoots(fromPosition)
    local list = {}
    local folder = getEventMobs()
    if not folder then
        return list
    end
    for _, mob in ipairs(folder:GetChildren()) do
        if mob.Name ~= BossCfg.Name then
            local humanoid = mob:FindFirstChildOfClass("Humanoid")
            if humanoid and humanoid.Health > 0 then
                local root = mob:FindFirstChild("HumanoidRootPart")
                local position = root and root:IsA("BasePart") and root.Position or nil
                if not position and mob:IsA("Model") then
                    local ok, pivot = pcall(function()
                        return mob:GetPivot().Position
                    end)
                    position = ok and pivot or nil
                end
                if position then
                    table.insert(list, { pos = position, dist = (fromPosition - position).Magnitude, model = mob })
                end
            end
        end
    end
    table.sort(list, function(a, b)
        return a.dist < b.dist
    end)
    return list
end

task.spawn(function()
    while Alive do
        pcall(function()
            local root = getRoot()
            local mobs = getBubbleMobRoots(root and root.Position or Vector3.zero)
            Bubble.anchor = bubbleAnchorPresent()
            Bubble.mobCount = #mobs
            Bubble.mobPos = mobs[1] and mobs[1].pos or nil
            Bubble.mobModel = mobs[1] and mobs[1].model or nil
            Bubble.active = Bubble.anchor or #mobs > 0
        end)
        task.wait(0.1)
    end
end)

local function hasBuff(char, name)
    local buffs = resolve(char, "Status", "Buffs")
    if buffs then
        return buffs:FindFirstChild(name) ~= nil
    end
    return char:FindFirstChild(name, true) ~= nil
end

-- ---------------------------------------------------------------------
-- Rate limiter e invio skill
-- ---------------------------------------------------------------------
local function canSend(priority)
    local limit = RateCfg.Limit
    if limit <= 0 then
        RateCfg.sent = RateCfg.sent + 1
        return true
    end

    local now = os.clock()
    RateCfg.tokens = math.min(limit, RateCfg.tokens + (now - RateCfg.lastRefill) * limit)
    RateCfg.lastRefill = now

    local needed = (priority == "low") and (limit * 0.5) or 1
    if RateCfg.tokens >= needed then
        RateCfg.tokens = RateCfg.tokens - 1
        RateCfg.sent = RateCfg.sent + 1
        return true
    end

    RateCfg.skipped = RateCfg.skipped + 1
    return false
end

local function fireSkill(skillId, sendToggle, targetPosition, priority)
    local remote = getSkillRemote()
    local root = getRoot()
    if not remote or not root or not canSend(priority) then
        return false
    end

    local camera = workspace.CurrentCamera
    local rootPosition = root.Position
    local rootCFrame = root.CFrame
    local aim = rootPosition + rootCFrame.LookVector * 50

    if targetPosition and (targetPosition - rootPosition).Magnitude > 0.1 then
        rootCFrame = CFrame.new(rootPosition, targetPosition)
        aim = rootPosition + (targetPosition - rootPosition).Unit * 50
    end

    local payload = {
        Camera = camera and camera.CFrame or rootCFrame,
        SkillId = skillId,
        Began = true,
        CFrame = rootCFrame,
        Aim = aim,
    }
    payload[TYPE_KEY] = 1
    if sendToggle then
        payload.Toggle = true
    end

    note("Skill " .. tostring(skillId))
    remote:FireServer(payload)
    return true
end

-- ---------------------------------------------------------------------
-- Motore dei cicli
-- ---------------------------------------------------------------------
local function stopLoop(key)
    Running[key] = (Running[key] or 0) + 1
end

local function startLoop(key, interval, step)
    local id = (Running[key] or 0) + 1
    Running[key] = id

    local function isActive()
        return Running[key] == id
    end

    task.spawn(function()
        while isActive() do
            local ok, err = pcall(step, isActive)
            if not ok then
                local message = tostring(err)
                if LastError[key] ~= message then
                    LastError[key] = message
                    warn("[Auto Great Droid] " .. key .. ": " .. message)
                end
            end
            task.wait(type(interval) == "function" and interval() or interval)
        end
    end)
end

-- Tabella dei "setup" per i toggles creati con CreateToggle diretto: FARM COMPLETO e il
-- freno d'emergenza li usano per accendere/spegnere davvero la funzione (prima si limitava
-- a cambiare l'interruttore visivo senza avviare i loop interni).
local ToggleSetup = {}

local function loopToggle(tab, name, flag, interval, step, onEnable)
    local toggle = tab:CreateToggle({
        Name = name,
        CurrentValue = false,
        Flag = flag,
        Callback = function(Value)
            if Value then
                if onEnable then
                    pcall(onEnable)
                end
                startLoop(flag, interval, step)
            else
                stopLoop(flag)
            end
        end,
    })
    Toggles[flag] = toggle
    ToggleSetup[flag] = {
        Start = function()
            if onEnable then
                pcall(onEnable)
            end
            startLoop(flag, interval, step)
        end,
        Stop = function()
            stopLoop(flag)
        end,
    }
    return toggle
end

-- =====================================================================
--  SCHEDA FARM
-- =====================================================================
local StatsLabel, NetLabel, FarmRotLabel, FarmBubbleLabel, FarmTransformLabel, FarmToolsLabel, FarmStuckLabel, FarmToggle

local function statsText()
    local avg = "-"
    if Stats.laps >= 2 and Stats.firstEdge and Stats.lastEdge then
        avg = fmtTime((Stats.lastEdge - Stats.firstEdge) / (Stats.laps - 1))
    end
    local total = Stats.firstEdge and fmtTime(os.clock() - Stats.firstEdge) or "0:00"
    local last = Stats.lastLap and fmtTime(Stats.lastLap) or "-"
    return string.format("Giri: %d  |  ultimo: %s  |  media: %s  |  tempo: %s", Stats.laps, last, avg, total)
end

do
    local FARM_FLAGS = {
        "AutoAntiAFK",
        "AutoMode",
        "AutoFusion",
        "AutoKaioken",
        "AutoRangeAtom",
        "AutoLockKey",
        "AutoGodmodeV2",
        "AutoEquipTools",
        "AutoOrbToPole",
        "AutoBubble",
        "AutoDrain",
        "AutoDanhThuong",
        "AutoStartDungeonAtomMax",
        "AutoRewardCheck",
        "AutoPlayAgain",
        "AutoStartButton",
        "AutoEnterCircle",
        "AutoNextArea",
        "AutoAntiStuck",
        "CameraLockBoss",
        "EcoMode",
    }

    FarmTab:CreateSection("Farm")

    FarmToggle = FarmTab:CreateToggle({
        Name = "FARM COMPLETO",
        CurrentValue = false,
        Flag = "FarmCompleto",
        Callback = function(Value)
            FarmEnabled = Value
            task.spawn(function()
                for _, flag in ipairs(FARM_FLAGS) do
                    local toggle = Toggles[flag]
                    if toggle then
                        pcall(function()
                            toggle:Set(Value)
                        end)
                        -- FIX V25: se il toggle e' stato creato con CreateToggle diretto (non
                        -- loopToggle), Set() cambia solo l'interruttore visivo: qui avviamo o
                        -- fermiamo davvero la sua funzione.
                        if ToggleSetup[flag] then
                            if Value then
                                pcall(ToggleSetup[flag].Start)
                            else
                                pcall(ToggleSetup[flag].Stop)
                            end
                        end
                        task.wait(0.05)
                    end
                end
            end)
        end,
    })

    FarmTab:CreateSection("Contatore giri")
    StatsLabel = FarmTab:CreateLabel(statsText())

    FarmTab:CreateButton({
        Name = "Azzera contatore giri",
        Callback = function()
            Stats.laps = 0
            Stats.firstEdge = nil
            Stats.lastEdge = nil
            Stats.lastLap = nil
            pcall(function()
                StatsLabel:Set(statsText())
            end)
        end,
    })

    FarmTab:CreateSection("Rete")
    NetLabel = FarmTab:CreateLabel("Rete: in attesa dei dati...")

    FarmTab:CreateSection("Rotazione e fase bolla")
    FarmRotLabel = FarmTab:CreateLabel("Rotazione: in attesa dei dati...")
    FarmBubbleLabel = FarmTab:CreateLabel("Bolla: in attesa dei dati...")

    FarmTab:CreateSection("Trasformazione e arma")
    FarmTransformLabel = FarmTab:CreateLabel("Trasformazione: in attesa dei dati...")
    FarmToolsLabel = FarmTab:CreateLabel("Attrezzi: in attesa dei dati...")
    FarmStuckLabel = FarmTab:CreateLabel("Anti-blocco: in attesa dei dati...")
end

-- =====================================================================
--  SCHEDA COMBATTIMENTO
-- =====================================================================
local function isCasting()
    local char = getCharacter()
    local action = char and resolve(char, "Status", "SkillAction")
    local value = action and action.Value
    if type(value) == "string" and value ~= "" and value ~= "None" then
        local now = os.clock()
        CastState.castingSince = CastState.castingSince or now
        return now - CastState.castingSince < 4
    end
    CastState.castingSince = nil
    return false
end

local function castWithPriority(fn)
    CastState.buffWaiting = CastState.buffWaiting + 1
    pcall(function()
        local deadline = os.clock() + 1
        while os.clock() < deadline and (CastState.busy or isCasting()) do
            task.wait(0.05)
        end
    end)
    CastState.buffWaiting = CastState.buffWaiting - 1

    CastState.busy = true
    local ok, result = pcall(fn)
    task.wait(MaxDmgCfg.GlobalGap)
    CastState.busy = false
    return ok and result or false
end

local function transformSignature(char)
    local parts = {}
    for _, partName in ipairs({ "Eyes", "Hair" }) do
        local object = resolve(char, "CustomizationData", "Mods", partName, "Transformation")
        if object then
            local value = object:IsA("ValueBase") and tostring(object.Value) or ""
            table.insert(parts, partName .. ":" .. #object:GetChildren() .. ":" .. value)
        else
            table.insert(parts, partName .. ":nessuna")
        end
    end
    return table.concat(parts, " | ")
end

local function toolsText()
    local zap = resolve(ReplicatedStorage, "ZAP", "ZAP_RELIABLE")
    return string.format("Arma principale: slot %s | selezioni inviate %d | ultima %s | canale ZAP %s | ID %d %s | Orb: %s (ritorni %d)",
        tostring(EquipCfg.SelectedTool), EquipCfg.sentCount,
        EquipCfg.lastSentAt > 0 and string.format("%.0fs fa", os.clock() - EquipCfg.lastSentAt) or "mai",
        zap and "trovato" or "NON TROVATO",
        EquipCfg.EventId, EquipCfg.verified and "confermato" or "BLOCCATO",
        OrbCfg.present and "PRESENTE" or "assente", OrbCfg.sentCount)
end

do
    CombatTab:CreateSection("Attacco")

    -- Auto Range
    loopToggle(CombatTab, "Auto Range Boss", "AutoRangeAtom", 0.2, function()
        local atom = getAtomMax()
        if not atom then
            return
        end
        local hitbox = atom:FindFirstChild("Hitbox")
        if not hitbox and RangeCfg.ResizeRoot then
            hitbox = atom:FindFirstChild("HumanoidRootPart") or atom.PrimaryPart
        end
        if hitbox and hitbox:IsA("BasePart") then
            hitbox.Size = Vector3.new(700, 700, 700)
            hitbox.CanCollide = false
            hitbox.Massless = true
        end
    end)

    -- Auto Drain
    local function findFloorUnder(position, ignoreList)
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = ignoreList
        local result = workspace:Raycast(position, Vector3.new(0, -400, 0), params)
        return result and result.Instance or nil
    end

    local function fireDrain()
        local remote = getSkillRemote()
        local root = getRoot()
        if not remote or not root then
            return false
        end

        local camera = workspace.CurrentCamera
        local rootPosition = root.Position
        local aim = rootPosition + root.CFrame.LookVector * 50
        local rootCFrame = root.CFrame
        local target = nil

        if DrainCfg.AimAtBoss then
            local bossRoot = getClosestBoss(rootPosition)
            if not bossRoot and AttackCfg.OnlyWithBoss then
                return false
            end
            if bossRoot then
                aim = bossRoot.Position
                rootCFrame = CFrame.new(rootPosition, aim)
                local now = os.clock()
                if now - DrainCfg.floorAt > 2 or (DrainCfg.floorTarget and not DrainCfg.floorTarget.Parent) then
                    DrainCfg.floorTarget = findFloorUnder(aim, buildIgnoreList())
                    DrainCfg.floorAt = now
                end
                target = DrainCfg.floorTarget
            end
        end

        local payload = {
            Camera = camera and camera.CFrame or rootCFrame,
            SkillId = DrainCfg.SkillId,
            Began = true,
            CFrame = rootCFrame,
            Aim = aim,
        }
        payload[TYPE_KEY] = 1
        if target then
            payload.Target = target
        end

        if not canSend("high") then
            return false
        end
        note("Drain " .. tostring(DrainCfg.SkillId))
        remote:FireServer(payload)
        return true
    end

    loopToggle(CombatTab, "Auto Drain (solo con poca vita)", "AutoDrain", function()
        return DrainCfg.Interval
    end, function()
        if DrainCfg.OnlyWhenLowHp then
            local char = getCharacter()
            local humanoid = char and char:FindFirstChildOfClass("Humanoid")
            if not humanoid or humanoid.Health >= DrainCfg.HpThreshold then
                return
            end
        end
        fireDrain()
    end)

    -- Attacco base
    loopToggle(CombatTab, "Auto đánh thường", "AutoDanhThuong", 0.2, function()
        if CastState.busy then
            return
        end
        if AttackCfg.OnlyWithBoss then
            local root = getRoot()
            if not root or not getClosestBoss(root.Position) then
                return
            end
        end
        local target = Bubble.active and Bubble.mobPos or nil
        fireSkill("1", false, target, "high")
    end)

    -- Auto Skill + Godmode V2
    local godConnection = nil
    local lastSkillTime = 0

    local function stopGodmode()
        if godConnection then
            pcall(function()
                godConnection:Disconnect()
            end)
            godConnection = nil
        end
    end

    local function startGodmode()
        stopGodmode()
        godConnection = RunService.Heartbeat:Connect(function()
            if not Alive then
                stopGodmode()
                return
            end
            local hrp = getRoot()
            if not hrp then
                return
            end

            local boss = getAtomMax()
            local bossHum = boss and boss:FindFirstChildOfClass("Humanoid")
            local closestRoot = boss and boss:FindFirstChild("HumanoidRootPart")
            if not closestRoot or not bossHum or bossHum.Health <= 0 then
                return
            end
            local closestDist = (hrp.Position - closestRoot.Position).Magnitude

            local height = Bubble.active and GodCfg.BubbleHeight or GodCfg.HEIGHT_ABOVE
            local lookTarget = (Bubble.active and Bubble.mobPos) or closestRoot.Position

            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
            hrp.CFrame = CFrame.new(
                closestRoot.Position + Vector3.new(0, height, 0),
                lookTarget
            )

            local now = os.clock()
            if closestDist <= GodCfg.SKILL_RANGE and now - lastSkillTime >= GodCfg.SKILL_INTERVAL then
                lastSkillTime = now
                local remote = getRemote("SkillManagerV2", "RE", "ExecuteSkill")
                if GodCfg.PoleSkill and remote and canSend("high") then
                    pcall(function()
                        note("Weapons_20_3")
                        remote:FireServer("Weapons_20_3", { TargetPos = closestRoot.Position }, 18)
                    end)
                end
            end
        end)
    end

    Toggles["AutoGodmodeV2"] = CombatTab:CreateToggle({
        Name = "Auto Skill + Godmode V2 (Chạy Liên Tục)",
        CurrentValue = false,
        Flag = "AutoGodmodeV2",
        Callback = function(Value)
            if Value then
                startGodmode()
            else
                stopGodmode()
            end
        end,
    })
    ToggleSetup["AutoGodmodeV2"] = { Start = startGodmode, Stop = stopGodmode }

    -- Rotazione danni massimi
    local function fireSkillAt(skillId, aimPosition, target)
        local remote = getSkillRemote()
        local root = getRoot()
        if not remote or not root or not canSend("high") then
            return false
        end

        local camera = workspace.CurrentCamera
        local cameraPosition = camera and camera.CFrame.Position or root.Position
        local rootCFrame = CFrame.new(root.Position, aimPosition)
        local cameraCFrame = (cameraPosition - aimPosition).Magnitude > 0.1
            and CFrame.new(cameraPosition, aimPosition) or rootCFrame

        local payload = {
            Camera = cameraCFrame,
            SkillId = skillId,
            Began = true,
            CFrame = rootCFrame,
            Aim = aimPosition,
        }
        payload[TYPE_KEY] = 1
        if target then
            payload.Target = target
        end

        note("Skill " .. tostring(skillId) .. " (mirata)")
        remote:FireServer(payload)
        return true
    end

    local function equipSlot(slot, force)
        local char = getCharacter()
        if char ~= MaxDmgCfg.equippedChar then
            MaxDmgCfg.equippedChar = char
            MaxDmgCfg.equippedSlot = nil
        end
        if MaxDmgCfg.equippedSlot == slot and not force then
            return
        end
        local remote = getRemote("ToolService", "RE", "UpdatePlayerToolbarSelection")
        if not remote then
            return
        end
        note("Toolbar slot " .. tostring(slot))
        remote:FireServer(slot)
        MaxDmgCfg.equippedSlot = slot
        task.wait(MaxDmgCfg.EquipDelay)
    end

    local function castOrb(key, bossRoot)
        local remote = getRemote("SkillManagerV2", "RE", "ExecuteSkill")
        if not remote then
            return false
        end

        local cfg = MaxDmgCfg.Skills[key]
        local setName, animationName, pauseFrame, resumeTime, index
        if key == "BigBang" then
            setName, animationName, pauseFrame, resumeTime, index = "UniqueSets_1_3", "Big Bang Attack", 0.75, 0.1, 5
        else
            setName, animationName, pauseFrame, resumeTime, index = "UniqueSets_1_1", "Galick Gun", 0.35, 1, 3
        end

        local animation = resolve(ReplicatedStorage, "Assets", "SkillsV2", "UniqueSets", "Seijin Ego", "Animations", animationName)
        if not animation then
            logOnce("anim:" .. animationName, "animazione " .. animationName .. " non trovata")
            return false
        end

        equipSlot(MaxDmgCfg.OrbSlot, true)
        if not getRoot() then
            return false
        end

        if key == "BigBang" then
            local special = getRemote("SkillManagerV2", "RE", "ExecuteSkill_Special")
            local char = LocalPlayer.Character or getCharacter()
            if special and char then
                if not canSend("high") then
                    return false
                end
                note("ExecuteSkill_Special " .. setName)
                special:FireServer(char, setName)
            end
        end

        local function payload()
            local root = getRoot()
            local from = root and root.Position or bossRoot.Position
            local to = bossRoot.Position
            return {
                targetPos = to,
                PauseTimeFrame = pauseFrame,
                animationInstance = animation,
                animationSpeed = 1,
                ResumeOnTimePassed = resumeTime,
                HumCFrame = CFrame.new(from, to),
            }
        end

        if not canSend("high") then
            return false
        end
        note("ExecuteSkill " .. setName)
        remote:FireServer(setName, payload(), index, true)
        task.wait(cfg.Hold)
        remote:FireServer(setName, payload(), index, false)
        return true
    end

    local function castBeam(bossRoot)
        local aim = bossRoot.Position
        local root = getRoot()
        if root then
            local direction = aim - root.Position
            if direction.Magnitude > 0.1 then
                local params = RaycastParams.new()
                params.FilterType = Enum.RaycastFilterType.Exclude
                params.FilterDescendantsInstances = buildIgnoreList()
                local hit = workspace:Raycast(root.Position, direction.Unit * 1000, params)
                if hit then
                    aim = hit.Position
                else
                    aim = aim + direction.Unit * BeamCfg.Extend
                end
            end
        end
        return fireSkillAt("106", aim, nil)
    end

    local function castSkill(key, bossRoot)
        if key == "BigBang" or key == "GalickGun" then
            return castOrb(key, bossRoot)
        end
        equipSlot(MaxDmgCfg.PoleSlot, false)
        return castBeam(bossRoot)
    end

    local function runCast(fn)
        CastState.busy = true
        local ok, result = pcall(fn)
        CastState.busy = false
        return ok and result or false
    end

    loopToggle(CombatTab, "Rotazione skill (spenta di default)", "AutoMaxDamage", 0.1, function()
        local root = getRoot()
        if not root or Bubble.active then
            return
        end

        local bossRoot = getClosestBoss(root.Position)
        if not bossRoot then
            return
        end

        local now = os.clock()
        if now < MaxDmgCfg.busyUntil or CastState.busy then
            return
        end

        for _, key in ipairs(MaxDmgCfg.Order) do
            local cfg = MaxDmgCfg.Skills[key]
            if cfg.Enabled and now >= (MaxDmgCfg.next[key] or 0) then
                local ok = runCast(function()
                    return castSkill(key, bossRoot)
                end)
                local after = os.clock()
                MaxDmgCfg.lastText = cfg.Label .. (ok and " inviata" or " NON inviata")
                MaxDmgCfg.lastAt = after
                MaxDmgCfg.next[key] = after + (ok and cfg.Cooldown or 1)
                MaxDmgCfg.busyUntil = after + math.max(ok and cfg.Gap or 0, MaxDmgCfg.GlobalGap)
                return
            end
        end

        if MaxDmgCfg.equippedSlot ~= MaxDmgCfg.PoleSlot then
            equipSlot(MaxDmgCfg.PoleSlot, false)
        end
    end)

    CombatTab:CreateSection("Buff e strumenti")

    -- Auto Mode
    loopToggle(CombatTab, "Auto Mode", "AutoMode", 1, function()
        local char = getCharacter()
        if char and not char:FindFirstChild("Mode") then
            if fireSkill("10", false, nil, "high") and os.clock() - EquipCfg.lastModeBurst > 10 then
                EquipCfg.lastModeBurst = os.clock()
                EquipCfg.burstUntil = os.clock() + 6
            end
        end
    end)

    -- Auto EquipTools
    CombatTab:CreateDropdown({
        Name = "Slot dell'arma principale (con cui fai danno)",
        Options = { "1", "2", "3", "4", "5", "6" },
        CurrentOption = { "2" },
        MultipleOptions = false,
        Flag = "EquipToolDropdown",
        Callback = function(Options)
            local value = type(Options) == "table" and Options[1] or Options
            EquipCfg.SelectedTool = tonumber(value) or EquipCfg.SelectedTool
        end,
    })

    -- Invia un pacchetto ZAP (primo byte = numero evento). Bloccato se il numero non e' confermato.
    local function sendZap(label, bytes)
        if type(buffer) ~= "table" then
            logOnce("nobuffer", "libreria buffer non disponibile")
            return false
        end
        local zap = resolve(ReplicatedStorage, "ZAP", "ZAP_RELIABLE")
        if not zap then
            logOnce("nozap", "ReplicatedStorage.ZAP.ZAP_RELIABLE NON trovato")
            return false
        end
        if not EquipCfg.verified then
            -- Dopo un aggiornamento i numeri evento ZAP possono cambiare: lo stesso pacchetto
            -- potrebbe diventare un ACQUISTO. Non si invia nulla finche' non confermi l'ID.
            logOnce("equiplock:" .. EquipCfg.version, "Pacchetti ZAP BLOCCATI: il gioco e' alla versione "
                .. EquipCfg.version .. " e il numero evento non e' confermato. Trovalo con Cobalt e scrivilo "
                .. "in Avanzate > Selezione arma (o premi Conferma se non e' cambiato).")
            if not EquipCfg.lockToasted then
                EquipCfg.lockToasted = true
                toast("Pacchetti ZAP bloccati", "Il gioco e' stato aggiornato: conferma il numero evento in Avanzate.")
            end
            return false
        end
        if not canSend("high") then
            return false
        end

        local parts = {}
        for i, value in ipairs(bytes) do
            parts[i] = tostring(value)
        end
        note(label .. " [" .. table.concat(parts, ",") .. "]")

        local data = buffer.create(#bytes)
        for i, value in ipairs(bytes) do
            buffer.writeu8(data, i - 1, value)
        end
        zap:FireServer(data, {})
        return true
    end

    local function fireEquip()
        if sendZap("ZAP equip slot " .. tostring(EquipCfg.SelectedTool),
            { EquipCfg.EventId, EquipCfg.Flag, EquipCfg.SelectedTool }) then
            EquipCfg.lastSentAt = os.clock()
            EquipCfg.sentCount = EquipCfg.sentCount + 1
        end
    end

    local function startEquipBurst(seconds)
        EquipCfg.burstUntil = os.clock() + seconds
        if EquipCfg.burstRunning or not EquipCfg.On then
            return
        end
        EquipCfg.burstRunning = true
        task.spawn(function()
            while EquipCfg.On and os.clock() < EquipCfg.burstUntil do
                pcall(fireEquip)
                task.wait(0.12)
            end
            EquipCfg.burstRunning = false
        end)
    end

    task.spawn(function()
        local lastSignature = nil
        while Alive do
            pcall(function()
                local char = getCharacter()
                if not char then
                    lastSignature = nil
                    return
                end
                local signature = transformSignature(char)
                if lastSignature ~= nil and signature ~= lastSignature then
                    startEquipBurst(5)
                end
                lastSignature = signature
            end)
            task.wait(0.1)
        end
    end)

    local function startEquipTools()
        EquipCfg.On = true
        startLoop("AutoEquipTools", function()
            return (os.clock() < EquipCfg.burstUntil) and 0.15 or 1
        end, fireEquip)
    end

    local function stopEquipTools()
        EquipCfg.On = false
        stopLoop("AutoEquipTools")
    end

    Toggles["AutoEquipTools"] = CombatTab:CreateToggle({
        Name = "Auto EquipTools (arma principale)",
        CurrentValue = false,
        Flag = "AutoEquipTools",
        Callback = function(Value)
            if Value then
                startEquipTools()
            else
                stopEquipTools()
            end
        end,
    })
    ToggleSetup["AutoEquipTools"] = { Start = startEquipTools, Stop = stopEquipTools }

    -- Ritorno dall'orb: SSJG Legend Orb (slot 3) -> pole (slot 2)
    local function getToolbarSlot(slot)
        local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
        local mainGui = playerGui and playerGui:FindFirstChild("MainGui")
        return resolve(mainGui, "Frame", "Stats", "Stack", "Rows", "TopSlide", "Top", "Toolbar", "Slots", tostring(slot))
    end

    local function slotShown(slot)
        local gui = getToolbarSlot(slot)
        if not gui then
            return false, "slot " .. tostring(slot) .. " non trovato"
        end
        if not gui:IsA("GuiObject") then
            return false, "slot " .. tostring(slot) .. " e' un " .. gui.ClassName
        end
        local size = gui.AbsoluteSize
        local shown = gui.Visible and size.X > 1 and size.Y > 1
        return shown, string.format("slot %s: Visible=%s dimensione=%dx%d", tostring(slot), tostring(gui.Visible), size.X, size.Y)
    end

    local function returnFromOrb()
        task.wait(OrbCfg.Delay)
        if not OrbCfg.On or not Alive then
            return
        end
        local sent
        if OrbCfg.Mode == "select" then
            sent = sendZap("Orb -> pole (seleziona slot " .. tostring(EquipCfg.SelectedTool) .. ")",
                { EquipCfg.EventId, 1, EquipCfg.SelectedTool })
        else
            sent = sendZap("Orb -> pole (deseleziona)", { EquipCfg.EventId, 0 })
        end
        if sent then
            OrbCfg.sentCount = OrbCfg.sentCount + 1
            OrbCfg.lastAt = os.clock()
        end
        if OrbCfg.Mode ~= "select" then
            -- poi ribadisce la pole come arma principale (una sola volta)
            task.wait(0.4)
            if OrbCfg.On and Alive then
                sendZap("Pole dopo l'orb (slot " .. tostring(EquipCfg.SelectedTool) .. ")",
                    { EquipCfg.EventId, EquipCfg.Flag, EquipCfg.SelectedTool })
            end
        end
    end

    OrbCfg.inspect = function()
        local lines = { "Stato slot e orb (versione gioco " .. EquipCfg.version .. ", ID evento " .. EquipCfg.EventId
            .. (EquipCfg.verified and " confermato" or " BLOCCATO") .. "):" }
        for slot = 1, 3 do
            local _, info = slotShown(slot)
            lines[#lines + 1] = "  " .. info
        end
        local char = getCharacter()
        local inHand, inBag = {}, {}
        if char then
            for _, child in ipairs(char:GetChildren()) do
                if child:IsA("Tool") then inHand[#inHand + 1] = child.Name end
            end
        end
        local backpack = LocalPlayer:FindFirstChild("Backpack")
        if backpack then
            for _, child in ipairs(backpack:GetChildren()) do
                if child:IsA("Tool") then inBag[#inBag + 1] = child.Name end
            end
        end
        lines[#lines + 1] = "  Tool in mano: " .. (#inHand > 0 and table.concat(inHand, ", ") or "(nessuno)")
        lines[#lines + 1] = "  Tool nello zaino: " .. (#inBag > 0 and table.concat(inBag, ", ") or "(nessuno)")
        lines[#lines + 1] = string.format("  Orb: %s | ritorni inviati %d | modalita %s",
            OrbCfg.present and "PRESENTE" or "assente", OrbCfg.sentCount, OrbCfg.Mode)
        return table.concat(lines, "\n")
    end

    task.spawn(function()
        local wasPresent = false
        while Alive do
            pcall(function()
                local shown, info = slotShown(OrbCfg.OrbSlot)
                OrbCfg.present = shown
                OrbCfg.info = info
                if not OrbCfg.On then
                    wasPresent = shown
                    return
                end
                if shown and not wasPresent then
                    wasPresent = true
                    task.spawn(returnFromOrb)
                elseif not shown then
                    wasPresent = false
                end
            end)
            task.wait(0.1)
        end
    end)

    local function startOrbToPole()
        OrbCfg.On = true
    end

    local function stopOrbToPole()
        OrbCfg.On = false
    end

    Toggles["AutoOrbToPole"] = CombatTab:CreateToggle({
        Name = "Orb della trasformazione: torna subito alla pole",
        CurrentValue = false,
        Flag = "AutoOrbToPole",
        Callback = function(Value)
            if Value then
                startOrbToPole()
            else
                stopOrbToPole()
            end
        end,
    })
    ToggleSetup["AutoOrbToPole"] = { Start = startOrbToPole, Stop = stopOrbToPole }

    -- Auto Fusione
    local FusionToggle = nil

    local function startFusion()
        BuffCfg.Fusion.misses = 0
        startLoop("AutoFusion", 0.5, function()
            if BuffCfg.Fusion.Buff == "" then
                stopLoop("AutoFusion")
                toast("Auto Fusione", "Inserisci il nome del buff nella scheda Avanzate.")
                if FusionToggle then FusionToggle:Set(false) end
                return
            end
            local char = getCharacter()
            if not char then return end
            if hasBuff(char, BuffCfg.Fusion.Buff) then
                BuffCfg.Fusion.misses = 0
                return
            end
            castWithPriority(function()
                return fireSkill(BuffCfg.Fusion.SkillId, BuffCfg.Fusion.Toggle, nil, "high")
            end)
            BuffCfg.Fusion.misses = BuffCfg.Fusion.misses + 1
            task.wait(math.min(2 * BuffCfg.Fusion.misses, 10))
        end)
    end

    local function stopFusion()
        stopLoop("AutoFusion")
    end

    FusionToggle = CombatTab:CreateToggle({
        Name = "Auto Fusione (sempre attiva)",
        CurrentValue = false,
        Flag = "AutoFusion",
        Callback = function(Value)
            if Value then
                startFusion()
            else
                stopFusion()
            end
        end,
    })
    Toggles["AutoFusion"] = FusionToggle
    ToggleSetup["AutoFusion"] = { Start = startFusion, Stop = stopFusion }

    -- Auto Kaioken
    loopToggle(CombatTab, "Auto Kaioken (click)", "AutoKaioken", 0.1, function()
        local char = getCharacter()
        if not char then return end
        local buff = BuffCfg.Kaioken.Buff
        if buff ~= "" and hasBuff(char, buff) then
            BuffCfg.Kaioken.misses = 0
            return
        end
        castWithPriority(function()
            return fireSkill(BuffCfg.Kaioken.SkillId, false, nil, "high")
        end)
        if buff == "" then
            task.wait(BuffCfg.Kaioken.Cooldown)
            return
        end
        BuffCfg.Kaioken.misses = BuffCfg.Kaioken.misses + 1
        task.wait(math.min(BuffCfg.Kaioken.Cooldown * 2 ^ (BuffCfg.Kaioken.misses - 1), 1))
    end)

    CombatTab:CreateSection("Lock sul boss")

    local LockToggleRemote = nil
    local LockToggleKey = nil
    local MOUSE_BUTTONS = { MouseLeft = 0, MouseRight = 1, MouseMiddle = 2 }

    local function pressLockKey()
        if not VirtualInputManager or LockKeyCfg.Key == "" then
            return false
        end
        local mouseButton = MOUSE_BUTTONS[LockKeyCfg.Key]
        if mouseButton then
            local camera = workspace.CurrentCamera
            local size = camera and camera.ViewportSize or Vector2.new(800, 600)
            VirtualInputManager:SendMouseButtonEvent(size.X / 2, size.Y / 2, mouseButton, true, game, 0)
            task.wait(0.05)
            VirtualInputManager:SendMouseButtonEvent(size.X / 2, size.Y / 2, mouseButton, false, game, 0)
            return true
        end
        local found, code = pcall(function()
            return Enum.KeyCode[LockKeyCfg.Key]
        end)
        if not found or not code then
            return false
        end
        VirtualInputManager:SendKeyEvent(true, code, false, game)
        task.wait(0.05)
        VirtualInputManager:SendKeyEvent(false, code, false, game)
        return true
    end

    LockToggleKey = loopToggle(CombatTab, "Auto Lock Boss (tasto del gioco)", "AutoLockKey", 0.3, function()
        if LockKeyCfg.Key == "" then
            toast("Auto Lock (tasto)", "Scrivi nella scheda Avanzate il tasto che usi per agganciare.")
            if LockToggleKey then LockToggleKey:Set(false) end
            return
        end
        local atom = getAtomMax()
        local hum = atom and atom:FindFirstChildOfClass("Humanoid")
        if not atom or (hum and hum.Health <= 0) then
            return
        end
        if not atom:FindFirstChild("HumanoidRootPart") then
            return -- modello senza corpo: agganciarlo con il tasto manda in errore il lock del gioco
        end
        if Bubble.active and BubbleCfg.ReleaseLock then
            return
        end
        local char = getCharacter()
        local lockedOn = char and resolve(char, "Status", "LockedOn")
        if lockedOn and (lockedOn.Value == atom or lockedOn.Value == atom.Name) then
            return
        end
        pressLockKey()
        task.wait(LockKeyCfg.Retry)
    end, function()
        if LockToggleRemote then LockToggleRemote:Set(false) end
    end)

    AdvTab:CreateSection("Lock remote (solo server)")
    LockToggleRemote = loopToggle(AdvTab, "Auto Lock Boss (remote, solo server)", "AutoLockAtom", 0.1, function()
        local atom = getAtomMax()
        local hum = atom and atom:FindFirstChildOfClass("Humanoid")
        if not atom or (hum and hum.Health <= 0) or not atom:FindFirstChild("HumanoidRootPart") then
            LockCfg.lockedAtom = nil
            return
        end
        local char = getCharacter()
        if not char then return end
        local now = os.clock()
        local changed = atom ~= LockCfg.lockedAtom or char ~= LockCfg.lockedChar
        if not changed and (LockCfg.Refresh <= 0 or now - LockCfg.lockedAt < LockCfg.Refresh) then
            return
        end
        local remote = getRemote("SkillManager", "RE", "LockedOnChanged")
        if not remote or not canSend("high") then
            return
        end
        note("Lock sul boss")
        remote:FireServer(atom)
        LockCfg.lockedAtom = atom
        LockCfg.lockedChar = char
        LockCfg.lockedAt = now
    end, function()
        if LockToggleKey then LockToggleKey:Set(false) end
    end)

    -- Camera sul boss
    local CAMERA_LOCK_NAME = "AutoAtomMaxCameraLock"
    Toggles["CameraLockBoss"] = CombatTab:CreateToggle({
        Name = "Camera sul boss (lock visivo)",
        CurrentValue = false,
        Flag = "CameraLockBoss",
        Callback = function(Value)
            pcall(function()
                RunService:UnbindFromRenderStep(CAMERA_LOCK_NAME)
            end)
            if not Value then
                return
            end
            RunService:BindToRenderStep(CAMERA_LOCK_NAME, Enum.RenderPriority.Camera.Value + 1, function()
                local camera = workspace.CurrentCamera
                local atom = getAtomMax()
                local root = atom and atom:FindFirstChild("HumanoidRootPart")
                local hum = atom and atom:FindFirstChildOfClass("Humanoid")
                if not camera or not root or (hum and hum.Health <= 0) then
                    return
                end
                local lookPoint = root.Position
                if Bubble.active and BubbleCfg.ReleaseLock then
                    if not Bubble.mobPos then return end
                    lookPoint = Bubble.mobPos
                end
                camera.CFrame = CFrame.new(camera.CFrame.Position, lookPoint)
            end)
        end,
    })

    -- Auto Bolla
    loopToggle(CombatTab, "Auto Bolla (lock e Energy Blast sui mob)", "AutoBubble", 0.1, function()
        if not Bubble.active then
            BubbleCfg.unlockAttempts = 0
            return
        end
        local root = getRoot()
        if not root then return end

        local now = os.clock()
        if BubbleCfg.ReleaseLock then
            local boss = getAtomMax()
            local char = getCharacter()
            local lockedOn = char and resolve(char, "Status", "LockedOn")
            local value = lockedOn and lockedOn.Value

            if boss and value == boss and BubbleCfg.unlockAttempts < 3 then
                if now - BubbleCfg.lastUnlockAt >= 1.2 then
                    BubbleCfg.lastUnlockAt = now
                    BubbleCfg.unlockAttempts = BubbleCfg.unlockAttempts + 1
                    pressLockKey()
                end
                return
            end

            local mob = Bubble.mobModel
            if mob and value ~= mob and now - BubbleCfg.lastLockAt >= 0.4 then
                local remote = getRemote("SkillManager", "RE", "LockedOnChanged")
                if remote and canSend("high") then
                    BubbleCfg.lastLockAt = now
                    note("Lock su un mob")
                    remote:FireServer(mob)
                end
            end
        end

        local mobs = getBubbleMobRoots(root.Position)
        if BubbleCfg.Enabled and #mobs > 0 and now >= MaxDmgCfg.nextBlast and not CastState.busy then
            MaxDmgCfg.nextBlast = now + BubbleCfg.Cooldown
            local ok = fireSkillAt(BubbleCfg.SkillId, mobs[1].pos, nil)
            MaxDmgCfg.lastText = "Energy Blast sui mob " .. (ok and "inviata" or "NON inviata")
            MaxDmgCfg.lastAt = os.clock()
        end
    end)
end

-- =====================================================================
--  SCHEDA RAID
-- =====================================================================
do
    RaidTab:CreateSection("Avvio e fine raid")

    loopToggle(RaidTab, "Auto StartDungeon (boss)", "AutoStartDungeonAtomMax", 0.2, function(isActive)
        local atom = getAtomMax()
        local hum = atom and atom:FindFirstChildOfClass("Humanoid")
        if not hum or hum.MaxHealth <= 0 or hum.Health < hum.MaxHealth then
            return
        end
        while isActive() and hum.Parent and hum.Health > 0 do
            task.wait(0.2)
        end
        if not isActive() then return end
        task.wait(2.8)
        if not isActive() then return end

        local remote = getRemote("DungeonLobbyService", "RF", "StartDungeon")
        if remote then
            note("StartDungeon")
            remote:InvokeServer()
        end
    end)

    local function getMainGui()
        local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
        return playerGui and playerGui:FindFirstChild("MainGui")
    end

    local function isGuiVisible(gui)
        local node = gui
        while node and not node:IsA("LayerCollector") do
            if node:IsA("GuiObject") and not node.Visible then
                return false
            end
            node = node.Parent
        end
        return node ~= nil and node.Enabled
    end

    local function guiText(gui)
        local text = gui:IsA("TextButton") and gui.Text or ""
        if text == "" then
            local label = gui:FindFirstChildWhichIsA("TextLabel", true)
            text = label and label.Text or ""
        end
        return text
    end

    local CLICK_SIGNALS = { "Activated", "MouseButton1Click", "MouseButton1Down", "MouseButton1Up" }

    local function findClickableButton(target)
        if not target or not target:IsA("GuiObject") then
            return nil
        end
        -- 1) Se è già un GuiButton, usalo
        if target:IsA("GuiButton") then
            return target
        end
        -- 2) Cerca tra i discendenti (es. TextLabel dentro un TextButton)
        local descendant = target:FindFirstChildWhichIsA("GuiButton", true)
        if descendant then
            return descendant
        end
        -- 3) Risali tra gli antenati (es. TextLabel figlio di un TextButton)
        local ancestor = target.Parent
        while ancestor and ancestor:IsA("GuiObject") do
            if ancestor:IsA("GuiButton") then
                return ancestor
            end
            ancestor = ancestor.Parent
        end
        return nil
    end

    local function clickGui(target)
        if not target:IsA("GuiObject") then
            return false
        end
        note("Click UI " .. tostring(target:GetFullName()))
        local button = findClickableButton(target)
        if not button then
            return false
        end

        if type(firesignal) == "function" then
            if type(getconnections) == "function" then
                for _, signalName in ipairs(CLICK_SIGNALS) do
                    local ok, connections = pcall(getconnections, button[signalName])
                    if ok and connections and #connections > 0 then
                        if pcall(firesignal, button[signalName]) then
                            return true
                        end
                    end
                end
            else
                local fired = pcall(firesignal, button.Activated)
                fired = pcall(firesignal, button.MouseButton1Click) or fired
                if fired then
                    return true
                end
            end
        end

        if VirtualInputManager then
            local position = button.AbsolutePosition
            local size = button.AbsoluteSize
            local screenGui = button:FindFirstAncestorWhichIsA("ScreenGui")
            local insetY = (screenGui and screenGui.IgnoreGuiInset) and 0 or GuiService:GetGuiInset().Y
            local x = position.X + size.X / 2
            local y = position.Y + size.Y / 2 + insetY
            return pcall(function()
                VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 0)
                task.wait(0.05)
                VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 0)
            end)
        end
        return false
    end

    local function findRewardCheck()
        return resolve(getMainGui(), "Frame", "Dungeon", "CenterFrame", "RewardFrame", "Frame", "ImageButton")
    end

    local function findPlayAgain()
        local frame = resolve(getMainGui(), "Frame", "Dungeon", "Frame")
        if not frame then return nil end
        local buttons = {}
        local anyText = false
        for _, child in ipairs(frame:GetChildren()) do
            if child:IsA("TextButton") then
                table.insert(buttons, child)
                local text = string.lower(guiText(child))
                if text ~= "" then
                    anyText = true
                    if string.find(text, "play again", 1, true) then
                        return child
                    end
                end
            end
        end
        if not anyText then
            return buttons[2]
        end
        return nil
    end

    loopToggle(RaidTab, "Auto Spunta ricompense", "AutoRewardCheck", 0.5, function()
        local target = findRewardCheck()
        if target and isGuiVisible(target) then
            clickGui(target)
        end
    end)

    loopToggle(RaidTab, "Auto Play Again", "AutoPlayAgain", 1, function()
        local target = findPlayAgain()
        if target and isGuiVisible(target) then
            clickGui(target)
        end
    end)

    -- Auto Start Dungeon
    loopToggle(RaidTab, "Auto Start (sceglie dungeon e difficoltà)", "AutoStartButton", 0.7, function()
        local window = resolve(getMainGui(), "Frame", "Windows", "DungeonTeleporter")
        local body = window and window:FindFirstChild("Body")
        if not window or not body or not isGuiVisible(window) then
            DungeonCfg.stage = 1
            return
        end

        local targets = {
            resolve(body, "Lobbies", "TabPanel", "Tabs", "Dungeons"),
            resolve(body, "Lobbies", "TabPanel", "Container", "Dungeons", "Container", "Frame", "Frame", "ScrollingFrame", DungeonCfg.Map),
            resolve(body, "DungeonPreview", "MapPanel", "ScrollingFrame", "Difficulty", "Frame", DungeonCfg.Difficulty),
            resolve(body, "DungeonPreview", "MapPanel", "Footer", "Start"),
        }

        local target = targets[DungeonCfg.stage]
        if target and isGuiVisible(target) then
            clickGui(target)
            DungeonCfg.stageSince = os.clock()
            if DungeonCfg.stage >= 4 then
                DungeonCfg.stage = 1
                task.wait(3)
            else
                DungeonCfg.stage = DungeonCfg.stage + 1
            end
        elseif DungeonCfg.stage > 1 and os.clock() - DungeonCfg.stageSince > 5 then
            DungeonCfg.stage = 1
        end
    end)

    -- Auto Entra nel Cerchio
    if type(isfile) == "function" and type(readfile) == "function" then
        pcall(function()
            if isfile(CircleCfg.File) then
                local text = readfile(CircleCfg.File)
                local x, y, z = string.match(text, "(-?[%d%.]+),(-?[%d%.]+),(-?[%d%.]+)")
                local nx, ny, nz = tonumber(x), tonumber(y), tonumber(z)
                if nx and ny and nz then
                    CircleCfg.Position = Vector3.new(nx, ny, nz)
                end
            end
        end)
    end

    local function dungeonWindowOpen()
        local window = resolve(getMainGui(), "Frame", "Windows", "DungeonTeleporter")
        return window ~= nil and isGuiVisible(window)
    end

    UiHelpers.click = clickGui
    UiHelpers.visible = isGuiVisible
    UiHelpers.text = guiText
    UiHelpers.rewardCheck = findRewardCheck
    UiHelpers.windowOpen = dungeonWindowOpen
    UiHelpers.mainGui = getMainGui

    local function enterCircle()
        local position = CircleCfg.Position
        if not position then return false end
        for _ = 1, 3 do
            local root = getRoot()
            if not root then return false end
            root.CFrame = CFrame.new(position + Vector3.new(0, 30, 0))
            root.AssemblyLinearVelocity = Vector3.zero
            task.wait(0.6)

            root = getRoot()
            if not root then return false end
            root.CFrame = CFrame.new(position)
            root.AssemblyLinearVelocity = Vector3.zero

            for _ = 1, 8 do
                task.wait(0.5)
                if dungeonWindowOpen() then
                    return true
                end
            end
        end
        return false
    end

    RaidTab:CreateButton({
        Name = "Salva posizione del cerchio (stai al centro)",
        Callback = function()
            local root = getRoot()
            if not root then
                toast("Cerchio", "Personaggio non trovato.")
                return
            end
            local p = root.Position
            CircleCfg.Position = p
            local saved = false
            if type(writefile) == "function" then
                saved = pcall(writefile, CircleCfg.File, string.format("%.3f,%.3f,%.3f", p.X, p.Y, p.Z))
            end
            toast("Cerchio", saved and "Posizione salvata (anche su file)." or "Posizione salvata in memoria.")
        end,
    })

    RaidTab:CreateButton({
        Name = "Vai al cerchio adesso (test)",
        Callback = function()
            if not CircleCfg.Position then
                toast("Cerchio", "Prima salva la posizione del cerchio.")
                return
            end
            task.spawn(function()
                local opened = enterCircle()
                toast("Cerchio", opened and "Finestra del dungeon aperta." or "La finestra non si è aperta.")
            end)
        end,
    })

    loopToggle(RaidTab, "Auto entra nel cerchio (apre la finestra dungeon)", "AutoEnterCircle", 1, function()
        local check = findRewardCheck()
        local busy = getAtomMax() ~= nil or (check and isGuiVisible(check)) or dungeonWindowOpen()
        if not CircleCfg.Position or not getRoot() or busy then
            CircleCfg.idleSince = nil
            return
        end
        local now = os.clock()
        CircleCfg.idleSince = CircleCfg.idleSince or now
        if now - CircleCfg.idleSince < CircleCfg.IdleSeconds or now - CircleCfg.lastTry < CircleCfg.Cooldown then
            return
        end
        CircleCfg.lastTry = now
        enterCircle()
    end, function()
        CircleCfg.idleSince = nil
        if not CircleCfg.Position then
            toast("Cerchio", "Manca la posizione del cerchio.")
        end
    end)

    -- Auto NextArea
    loopToggle(RaidTab, "Auto NextArea", "AutoNextArea", 0.2, function()
        if type(fireproximityprompt) ~= "function" then return end
        local nextArea = resolve(workspace, "Dungeon", "Stages", "0", "NextArea")
        local container = nextArea and nextArea:FindFirstChild("Container")
        if not container or not container:GetChildren()[4] then return end
        local prompt = resolve(nextArea, "Part", "Attachment", "ProximityPrompt")
        if prompt then
            note("ProximityPrompt " .. tostring(prompt:GetFullName()))
            fireproximityprompt(prompt)
        end
    end)

    -- Contatore giri
    local lapWasVisible = false
    local lapLastCount = -math.huge
    local lapWatched = nil
    local lapConnections = {}
    local lapNextResolve = 0

    local function countLap()
        local now = os.clock()
        if now - lapLastCount < 3 then return end
        if Stats.lastEdge then
            Stats.lastLap = now - Stats.lastEdge
        end
        Stats.laps = Stats.laps + 1
        Stats.firstEdge = Stats.firstEdge or now
        Stats.lastEdge = now
        lapLastCount = now
    end

    local function lapCheckVisibility()
        local visible = lapWatched ~= nil and lapWatched.Parent ~= nil and isGuiVisible(lapWatched)
        if visible and not lapWasVisible then
            countLap()
        end
        lapWasVisible = visible
    end

    local function lapWatch(button)
        for _, conn in ipairs(lapConnections) do
            conn:Disconnect()
        end
        lapConnections = {}
        lapWatched = button
        lapWasVisible = false
        if not button then return end

        table.insert(lapConnections, button.AncestryChanged:Connect(lapCheckVisibility))
        local node = button
        while node and node ~= game do
            if node:IsA("GuiObject") then
                table.insert(lapConnections, node:GetPropertyChangedSignal("Visible"):Connect(lapCheckVisibility))
            elseif node:IsA("LayerCollector") then
                table.insert(lapConnections, node:GetPropertyChangedSignal("Enabled"):Connect(lapCheckVisibility))
                break
            end
            node = node.Parent
        end
    end

    connect(RunService.Heartbeat, function()
        pcall(function()
            if not lapWatched or not lapWatched.Parent then
                local now = os.clock()
                if now >= lapNextResolve then
                    lapNextResolve = now + 0.5
                    local button = findRewardCheck()
                    if button ~= lapWatched then
                        lapWatch(button)
                    end
                end
            end
            lapCheckVisibility()
        end)
    end)

    task.spawn(function()
        local lastText, lastNetText = "", ""
        local prevSent, prevSkipped = RateCfg.sent, RateCfg.skipped
        while Alive do
            pcall(function()
                local text = statsText()
                if text ~= lastText then
                    lastText = text
                    StatsLabel:Set(text)
                end
                local sent, skipped = RateCfg.sent - prevSent, RateCfg.skipped - prevSkipped
                prevSent, prevSkipped = RateCfg.sent, RateCfg.skipped
                local limit = RateCfg.Limit > 0 and tostring(RateCfg.Limit) or "nessuno"
                local netText = string.format("Rete: %d chiamate/s inviate  |  %d saltate  |  limite %s", sent, skipped, limit)
                if netText ~= lastNetText then
                    lastNetText = netText
                    NetLabel:Set(netText)
                end
            end)
            task.wait(1)
        end
    end)
end

-- =====================================================================
--  SCHEDA EXTRA: ANTI-AFK, RISPARMIO E RIENTRO AUTOMATICO
-- =====================================================================
do
    ExtraTab:CreateSection("Anti-AFK")
    local afkConnection = nil

    Toggles["AutoAntiAFK"] = ExtraTab:CreateToggle({
        Name = "Anti-AFK",
        CurrentValue = false,
        Flag = "AutoAntiAFK",
        Callback = function(Value)
            if afkConnection then
                afkConnection:Disconnect()
                afkConnection = nil
            end
            if not Value then return end
            afkConnection = LocalPlayer.Idled:Connect(function()
                pcall(function()
                    local camera = workspace.CurrentCamera
                    local cameraCFrame = camera and camera.CFrame or CFrame.new()
                    if VirtualUser then
                        VirtualUser:CaptureController()
                        VirtualUser:Button2Down(Vector2.new(0, 0), cameraCFrame)
                        task.wait(1)
                        VirtualUser:Button2Up(Vector2.new(0, 0), cameraCFrame)
                    elseif VirtualInputManager then
                        VirtualInputManager:SendMouseButtonEvent(1, 1, 1, true, game, 0)
                        task.wait(0.1)
                        VirtualInputManager:SendMouseButtonEvent(1, 1, 1, false, game, 0)
                    end
                end)
            end)
        end,
    })

    ExtraTab:CreateSection("Modalità risparmio")
    local Eco = {
        Active = false,
        Quality = nil,
        Shadows = nil,
        Decoration = nil,
        Fps = nil,
        FpsLimit = 30,
        Changed = {},
        Connections = {},
    }
    local FX_CLASSES = { "ParticleEmitter", "Trail", "Beam", "Smoke", "Fire", "Sparkles", "PostEffect" }

    local function dimEffect(inst)
        for _, className in ipairs(FX_CLASSES) do
            if inst:IsA(className) then
                if inst.Enabled then
                    table.insert(Eco.Changed, inst)
                    inst.Enabled = false
                end
                return
            end
        end
    end

    local function scanEffects(root)
        local count = 0
        for _, inst in ipairs(root:GetDescendants()) do
            if not Eco.Active then return end
            pcall(dimEffect, inst)
            count = count + 1
            if count % 400 == 0 then task.wait() end
        end
    end

    Toggles["EcoMode"] = ExtraTab:CreateToggle({
        Name = "Grafica minima (effetti, ombre, FPS)",
        CurrentValue = false,
        Flag = "EcoMode",
        Callback = function(Value)
            if Value then
                if Eco.Active then return end
                Eco.Active = true
                pcall(function()
                    Eco.Quality = settings().Rendering.QualityLevel
                    settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
                end)
                pcall(function()
                    Eco.Shadows = Lighting.GlobalShadows
                    Lighting.GlobalShadows = false
                end)
                pcall(function()
                    Eco.Decoration = workspace.Terrain.Decoration
                    workspace.Terrain.Decoration = false
                end)
                pcall(function()
                    if type(setfpscap) == "function" then
                        Eco.Fps = type(getfpscap) == "function" and getfpscap() or 60
                        setfpscap(Eco.FpsLimit)
                    end
                end)
                table.insert(Eco.Connections, workspace.DescendantAdded:Connect(function(inst)
                    if Eco.Active then pcall(dimEffect, inst) end
                end))
                table.insert(Eco.Connections, Lighting.DescendantAdded:Connect(function(inst)
                    if Eco.Active then pcall(dimEffect, inst) end
                end))
                task.spawn(function()
                    scanEffects(Lighting)
                    scanEffects(workspace)
                end)
            else
                if not Eco.Active then return end
                Eco.Active = false
                for _, conn in ipairs(Eco.Connections) do conn:Disconnect() end
                Eco.Connections = {}
                for _, inst in ipairs(Eco.Changed) do
                    if inst.Parent then pcall(function() inst.Enabled = true end) end
                end
                Eco.Changed = {}
                pcall(function() if Eco.Quality ~= nil then settings().Rendering.QualityLevel = Eco.Quality end end)
                pcall(function() if Eco.Shadows ~= nil then Lighting.GlobalShadows = Eco.Shadows end end)
                pcall(function() if Eco.Decoration ~= nil then workspace.Terrain.Decoration = Eco.Decoration end end)
                pcall(function() if type(setfpscap) == "function" and Eco.Fps then setfpscap(Eco.Fps) end end)
            end
        end,
    })

    ExtraTab:CreateInput({
        Name = "Limite FPS in modalità risparmio",
        CurrentValue = tostring(Eco.FpsLimit),
        PlaceholderText = "es. 30",
        RemoveTextAfterFocusLost = false,
        Flag = "EcoFpsLimit",
        Callback = function(Text)
            local n = tonumber(Text)
            if n and n >= 5 then
                Eco.FpsLimit = n
                if Eco.Active and type(setfpscap) == "function" then pcall(setfpscap, n) end
            end
        end,
    })

    ExtraTab:CreateToggle({
        Name = "Schermo nero (rendering 3D spento)",
        CurrentValue = false,
        Flag = "BlackScreen",
        Callback = function(Value)
            local ok = pcall(function()
                RunService:Set3dRenderingEnabled(not Value)
            end)
            if not ok then
                toast("Schermo nero", "Il tuo executor non permette di spegnere il rendering 3D.")
            end
        end,
    })

    ExtraTab:CreateSection("Rientro automatico")

    local function canUseFiles()
        return type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
    end

    local function queueScript()
        if Rejoin.Queued then return true end
        local queue = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
        if type(queue) ~= "function" then
            return false, "queue_on_teleport non supportato"
        end
        if not canUseFiles() then
            return false, "readfile/writefile/isfile non supportati"
        end
        if not isfile(Rejoin.ScriptFile) then
            return false, "file " .. Rejoin.ScriptFile .. " non trovato in workspace"
        end
        local ok = pcall(queue, string.format("local f, e = loadstring(readfile(%q)) if f then f() else warn('[Auto Great Droid] ' .. tostring(e)) end", Rejoin.ScriptFile))
        if ok then
            Rejoin.Queued = true
            return true
        end
        return false, "queue_on_teleport ha dato errore"
    end

    if canUseFiles() and isfile(Rejoin.MainPlaceFile) then
        pcall(function()
            local text = readfile(Rejoin.MainPlaceFile)
            local id = tonumber(string.match(text, "%d+"))
            if id and id > 0 then
                Rejoin.MainPlaceId = id
            end
        end)
    end

    local function doRejoin()
        if Rejoin.Rejoining then return end
        Rejoin.Rejoining = true
        Rejoin.blocked = false
        if canUseFiles() then
            pcall(writefile, Rejoin.StateFile, string.format("time=%d\nfarm=%d\nrejoin=1", os.time(), FarmEnabled and 1 or 0))
        end
        task.wait(Rejoin.Delay)
        queueScript()
        local targetPlace = Rejoin.MainPlaceId or game.PlaceId
        for _ = 1, Rejoin.MaxAttempts do
            pcall(function()
                TeleportService:Teleport(targetPlace, LocalPlayer)
            end)
            task.wait(Rejoin.Retry)
            if Rejoin.blocked or not Alive then
                break
            end
        end
        Rejoin.Rejoining = false
    end
    Rejoin.run = doRejoin

    local function onDisconnected(reason)
        if not Rejoin.Enabled then return end
        warn("[Auto Great Droid] Disconnessione rilevata: " .. tostring(reason))
        task.spawn(doRejoin)
    end

    connect(GuiService.ErrorMessageChanged, function()
        local message = GuiService:GetErrorMessage()
        if message and message ~= "" then
            onDisconnected(message)
        end
    end)

    task.spawn(function()
        pcall(function()
            local promptGui = CoreGui:WaitForChild("RobloxPromptGui", 30)
            local overlay = promptGui and promptGui:WaitForChild("promptOverlay", 30)
            if overlay then
                connect(overlay.ChildAdded, function(child)
                    if child.Name == "ErrorPrompt" then
                        onDisconnected("ErrorPrompt")
                    end
                end)
            end
        end)
    end)

    local RejoinToggle = ExtraTab:CreateToggle({
        Name = "Rientro automatico (se la connessione si interrompe)",
        CurrentValue = false,
        Flag = "AutoRejoin",
        Callback = function(Value)
            Rejoin.Enabled = Value
            if Value then
                local queued, reason = queueScript()
                if not queued then
                    toast("Rientro automatico", "Lo script non ripartirà da solo: " .. tostring(reason))
                end
                if not Rejoin.MainPlaceId then
                    toast("Rientro automatico", "Vai nel main world e premi 'Salva questo posto come main world'.")
                end
            end
        end,
    })

    ExtraTab:CreateInput({
        Name = "Rientro - nome file dello script",
        CurrentValue = Rejoin.ScriptFile,
        PlaceholderText = "es. AutoGreatDroid.lua",
        RemoveTextAfterFocusLost = false,
        Flag = "RejoinScriptFile",
        Callback = function(Text)
            if Text ~= "" then
                Rejoin.ScriptFile = Text
                Rejoin.Queued = false
            end
        end,
    })

    ExtraTab:CreateButton({
        Name = "Salva questo posto come main world (premilo nel main world)",
        Callback = function()
            Rejoin.MainPlaceId = game.PlaceId
            local saved = canUseFiles() and pcall(writefile, Rejoin.MainPlaceFile, tostring(game.PlaceId))
            toast("Rientro automatico", saved and ("Main world salvato: " .. game.PlaceId) or ("PlaceId " .. game.PlaceId .. " salvato in memoria."))
        end,
    })

    ExtraTab:CreateInput({
        Name = "Rientro - PlaceId del main world",
        CurrentValue = Rejoin.MainPlaceId and tostring(Rejoin.MainPlaceId) or "",
        PlaceholderText = "si compila col pulsante qui sopra",
        RemoveTextAfterFocusLost = false,
        Flag = "RejoinMainPlaceId",
        Callback = function(Text)
            local id = tonumber(Text)
            if id and id > 0 then
                Rejoin.MainPlaceId = id
            end
        end,
    })

    ExtraTab:CreateButton({
        Name = "TEST: rientra adesso (esci e rientra nel gioco)",
        Callback = function()
            Rejoin.Enabled = true
            task.spawn(doRejoin)
        end,
    })

    -- Ripristino automatico dopo rientro
    task.spawn(function()
        if not canUseFiles() or not isfile(Rejoin.StateFile) then return end
        local ok, text = pcall(readfile, Rejoin.StateFile)
        if type(delfile) == "function" then pcall(delfile, Rejoin.StateFile) end
        if not ok or type(text) ~= "string" then return end

        local savedAt = tonumber(string.match(text, "time=(%d+)"))
        if not savedAt or os.time() - savedAt > 600 then return end

        local resumeFarm = string.match(text, "farm=(%d)") == "1"
        local resumeRejoin = string.match(text, "rejoin=(%d)") == "1"

        for _ = 1, 30 do
            if getCharacter() then break end
            task.wait(1)
        end
        task.wait(5)

        if resumeRejoin then pcall(function() RejoinToggle:Set(true) end) end
        if resumeFarm then pcall(function() FarmToggle:Set(true) end) end
    end)
end

-- =====================================================================
--  SCHEDA AVANZATE
-- =====================================================================
do
    AdvTab:CreateSection("Drain")
    AdvTab:CreateToggle({
        Name = "Drain - mira sul boss",
        CurrentValue = true,
        Flag = "DrainAimAtBoss",
        Callback = function(Value) DrainCfg.AimAtBoss = Value end,
    })
    AdvTab:CreateInput({
        Name = "Drain - intervallo (secondi)",
        CurrentValue = tostring(DrainCfg.Interval),
        PlaceholderText = "es. 0.1",
        RemoveTextAfterFocusLost = false,
        Flag = "DrainInterval",
        Callback = function(Text)
            local n = tonumber(Text)
            if n and n >= 0.05 then DrainCfg.Interval = n end
        end,
    })

    AdvTab:CreateSection("Fusione")
    AdvTab:CreateInput({
        Name = "Fusione - SkillId",
        CurrentValue = BuffCfg.Fusion.SkillId,
        PlaceholderText = "es. 9",
        RemoveTextAfterFocusLost = false,
        Flag = "FusionSkillId",
        Callback = function(Text) if Text ~= "" then BuffCfg.Fusion.SkillId = Text end end,
    })
    AdvTab:CreateInput({
        Name = "Fusione - nome buff",
        CurrentValue = BuffCfg.Fusion.Buff,
        PlaceholderText = "nome oggetto nel personaggio",
        RemoveTextAfterFocusLost = false,
        Flag = "FusionBuffName",
        Callback = function(Text) BuffCfg.Fusion.Buff = Text end,
    })

    AdvTab:CreateSection("Kaioken")
    AdvTab:CreateInput({
        Name = "Kaioken - SkillId",
        CurrentValue = BuffCfg.Kaioken.SkillId,
        PlaceholderText = "es. 8",
        RemoveTextAfterFocusLost = false,
        Flag = "KaiokenSkillId",
        Callback = function(Text) if Text ~= "" then BuffCfg.Kaioken.SkillId = Text end end,
    })
    AdvTab:CreateInput({
        Name = "Kaioken - nome buff (vuoto = solo cooldown)",
        CurrentValue = BuffCfg.Kaioken.Buff,
        PlaceholderText = "nome oggetto nel personaggio",
        RemoveTextAfterFocusLost = false,
        Flag = "KaiokenBuffName",
        Callback = function(Text) BuffCfg.Kaioken.Buff = Text end,
    })
    AdvTab:CreateInput({
        Name = "Kaioken - cooldown click (secondi)",
        CurrentValue = tostring(BuffCfg.Kaioken.Cooldown),
        PlaceholderText = "es. 0.1",
        RemoveTextAfterFocusLost = false,
        Flag = "KaiokenCooldown",
        Callback = function(Text)
            local n = tonumber(Text)
            if n and n >= 0.05 then BuffCfg.Kaioken.Cooldown = n end
        end,
    })

    AdvTab:CreateSection("Lock")
    AdvTab:CreateInput({
        Name = "Lock - tasto del gioco",
        CurrentValue = LockKeyCfg.Key,
        PlaceholderText = "es. Q, Tab, MouseMiddle",
        RemoveTextAfterFocusLost = false,
        Flag = "LockGameKey",
        Callback = function(Text) LockKeyCfg.Key = (Text or ""):gsub("%s", "") end,
    })
    AdvTab:CreateInput({
        Name = "Lock remote - rinnovo (secondi, 0 = solo al cambio bersaglio)",
        CurrentValue = tostring(LockCfg.Refresh),
        PlaceholderText = "es. 0.1",
        RemoveTextAfterFocusLost = false,
        Flag = "LockRefresh",
        Callback = function(Text)
            local n = tonumber(Text)
            if n and n >= 0 then LockCfg.Refresh = n end
        end,
    })

    AdvTab:CreateSection("Dungeon (scelta automatica)")
    AdvTab:CreateInput({
        Name = "Dungeon - nome della mappa",
        CurrentValue = DungeonCfg.Map,
        PlaceholderText = "es. Droid Underground",
        RemoveTextAfterFocusLost = false,
        Flag = "DungeonMapName",
        Callback = function(Text) if Text ~= "" then DungeonCfg.Map = Text end end,
    })
    AdvTab:CreateInput({
        Name = "Dungeon - difficoltà (Easy, Normal, Hard, Hell)",
        CurrentValue = DungeonCfg.Difficulty,
        PlaceholderText = "es. Hard",
        RemoveTextAfterFocusLost = false,
        Flag = "DungeonDifficulty",
        Callback = function(Text) if Text ~= "" then DungeonCfg.Difficulty = Text end end,
    })
    AdvTab:CreateInput({
        Name = "Cerchio - secondi di attesa prima di entrare",
        CurrentValue = tostring(CircleCfg.IdleSeconds),
        PlaceholderText = "es. 20",
        RemoveTextAfterFocusLost = false,
        Flag = "CircleIdleSeconds",
        Callback = function(Text)
            local n = tonumber(Text)
            if n and n >= 5 then CircleCfg.IdleSeconds = n end
        end,
    })

    AdvTab:CreateSection("Rete")
    AdvTab:CreateInput({
        Name = "Limite chiamate al secondo (0 = nessun limite)",
        CurrentValue = tostring(RateCfg.Limit),
        PlaceholderText = "es. 25",
        RemoveTextAfterFocusLost = false,
        Flag = "RateLimit",
        Callback = function(Text)
            local n = tonumber(Text)
            if n and n >= 0 then
                RateCfg.Limit = n
                RateCfg.tokens = math.min(RateCfg.tokens, n)
            end
        end,
    })
    AdvTab:CreateToggle({
        Name = "Attacchi solo con boss presente",
        CurrentValue = true,
        Flag = "AttackOnlyWithBoss",
        Callback = function(Value) AttackCfg.OnlyWithBoss = Value end,
    })

    AdvTab:CreateSection("Boss")
    AdvTab:CreateInput({
        Name = "Boss - nome (dentro World Mobs > Event Mobs)",
        CurrentValue = BossCfg.Name,
        PlaceholderText = "es. Great Droid",
        RemoveTextAfterFocusLost = false,
        Flag = "BossName",
        Callback = function(Text) if Text ~= "" then BossCfg.Name = Text end end,
    })
    AdvTab:CreateInput({
        Name = "Godmode - altezza sopra il boss",
        CurrentValue = tostring(GodCfg.HEIGHT_ABOVE),
        PlaceholderText = "es. 14",
        RemoveTextAfterFocusLost = false,
        Flag = "GodHeight",
        Callback = function(Text)
            local n = tonumber(Text)
            if n and n >= 0 then GodCfg.HEIGHT_ABOVE = n end
        end,
    })
    AdvTab:CreateToggle({
        Name = "Godmode - lancia anche la skill della pole",
        CurrentValue = GodCfg.PoleSkill,
        Flag = "GodPoleSkill",
        Callback = function(Value) GodCfg.PoleSkill = Value end,
    })

    AdvTab:CreateSection("Drain (solo con poca vita)")
    AdvTab:CreateToggle({
        Name = "Drain - solo se la vita scende sotto la soglia",
        CurrentValue = DrainCfg.OnlyWhenLowHp,
        Flag = "DrainOnlyLowHp",
        Callback = function(Value) DrainCfg.OnlyWhenLowHp = Value end,
    })
    AdvTab:CreateInput({
        Name = "Drain - soglia di vita",
        CurrentValue = tostring(DrainCfg.HpThreshold),
        PlaceholderText = "es. 80000",
        RemoveTextAfterFocusLost = false,
        Flag = "DrainHpThreshold",
        Callback = function(Text)
            local n = tonumber(Text)
            if n and n > 0 then DrainCfg.HpThreshold = n end
        end,
    })

    AdvTab:CreateSection("Rotazione danni")
    AdvTab:CreateInput({
        Name = "Slot dell'orb",
        CurrentValue = tostring(MaxDmgCfg.OrbSlot),
        PlaceholderText = "es. 1",
        RemoveTextAfterFocusLost = false,
        Flag = "MDOrbSlot",
        Callback = function(Text)
            local n = tonumber(Text)
            if n and n >= 1 then MaxDmgCfg.OrbSlot = math.floor(n) end
        end,
    })
    AdvTab:CreateInput({
        Name = "Slot della pole",
        CurrentValue = tostring(MaxDmgCfg.PoleSlot),
        PlaceholderText = "es. 2",
        RemoveTextAfterFocusLost = false,
        Flag = "MDPoleSlot",
        Callback = function(Text)
            local n = tonumber(Text)
            if n and n >= 1 then MaxDmgCfg.PoleSlot = math.floor(n) end
        end,
    })
    AdvTab:CreateInput({
        Name = "Pausa minima tra due skill (secondi)",
        CurrentValue = tostring(MaxDmgCfg.GlobalGap),
        PlaceholderText = "es. 0.3",
        RemoveTextAfterFocusLost = false,
        Flag = "MDGlobalGap",
        Callback = function(Text)
            local n = tonumber(Text)
            if n and n >= 0 then MaxDmgCfg.GlobalGap = n end
        end,
    })

    for _, key in ipairs(MaxDmgCfg.Order) do
        local cfg = MaxDmgCfg.Skills[key]
        AdvTab:CreateSection(cfg.Label)
        AdvTab:CreateToggle({
            Name = cfg.Label .. " - attiva",
            CurrentValue = cfg.Enabled,
            Flag = "MD_" .. key .. "_On",
            Callback = function(Value) cfg.Enabled = Value end,
        })
        AdvTab:CreateInput({
            Name = cfg.Label .. " - cooldown (secondi)",
            CurrentValue = tostring(cfg.Cooldown),
            PlaceholderText = "secondi",
            RemoveTextAfterFocusLost = false,
            Flag = "MD_" .. key .. "_Cooldown",
            Callback = function(Text)
                local n = tonumber(Text)
                if n and n >= 0.5 then cfg.Cooldown = n end
            end,
        })
        AdvTab:CreateInput({
            Name = cfg.Label .. " - pausa dopo il lancio (secondi)",
            CurrentValue = tostring(cfg.Gap),
            PlaceholderText = "durata dell'animazione",
            RemoveTextAfterFocusLost = false,
            Flag = "MD_" .. key .. "_Gap",
            Callback = function(Text)
                local n = tonumber(Text)
                if n and n >= 0 then cfg.Gap = n end
            end,
        })
        if cfg.Hold then
            AdvTab:CreateInput({
                Name = cfg.Label .. " - tempo di pressione (secondi)",
                CurrentValue = tostring(cfg.Hold),
                PlaceholderText = "tra pressione e rilascio",
                RemoveTextAfterFocusLost = false,
                Flag = "MD_" .. key .. "_Hold",
                Callback = function(Text)
                    local n = tonumber(Text)
                    if n and n >= 0 then cfg.Hold = n end
                end,
            })
        end
    end

    AdvTab:CreateSection("Range")
    AdvTab:CreateToggle({
        Name = "Range - allarga anche la radice del boss (puo' causare bug)",
        CurrentValue = RangeCfg.ResizeRoot,
        Flag = "RangeResizeRoot",
        Callback = function(Value) RangeCfg.ResizeRoot = Value end,
    })

    AdvTab:CreateSection("Fase bolla (Energy Blast sui mob)")
    AdvTab:CreateToggle({
        Name = "Bolla - manda Energy Blast sui mob",
        CurrentValue = BubbleCfg.Enabled,
        Flag = "BubbleEnabled",
        Callback = function(Value) BubbleCfg.Enabled = Value end,
    })
    AdvTab:CreateInput({
        Name = "Bolla - SkillId di Energy Blast",
        CurrentValue = BubbleCfg.SkillId,
        PlaceholderText = "es. 101",
        RemoveTextAfterFocusLost = false,
        Flag = "BubbleSkillId",
        Callback = function(Text) if Text ~= "" then BubbleCfg.SkillId = Text end end,
    })
    AdvTab:CreateInput({
        Name = "Bolla - cooldown di Energy Blast (secondi)",
        CurrentValue = tostring(BubbleCfg.Cooldown),
        PlaceholderText = "es. 0.4",
        RemoveTextAfterFocusLost = false,
        Flag = "BubbleCooldown",
        Callback = function(Text)
            local n = tonumber(Text)
            if n and n >= 0.1 then BubbleCfg.Cooldown = n end
        end,
    })
    AdvTab:CreateInput({
        Name = "Death Beam - mira oltre il boss se non trova il pavimento (studs)",
        CurrentValue = tostring(BeamCfg.Extend),
        PlaceholderText = "es. 60",
        RemoveTextAfterFocusLost = false,
        Flag = "BeamExtend",
        Callback = function(Text)
            local n = tonumber(Text)
            if n and n >= 0 then BeamCfg.Extend = n end
        end,
    })
    AdvTab:CreateInput({
        Name = "Godmode - altezza durante la bolla",
        CurrentValue = tostring(GodCfg.BubbleHeight),
        PlaceholderText = "es. 20",
        RemoveTextAfterFocusLost = false,
        Flag = "GodBubbleHeight",
        Callback = function(Text)
            local n = tonumber(Text)
            if n and n >= 0 then GodCfg.BubbleHeight = n end
        end,
    })
    AdvTab:CreateToggle({
        Name = "Bolla - togli il lock e la camera dal boss, poi rimettili",
        CurrentValue = BubbleCfg.ReleaseLock,
        Flag = "BubbleReleaseLock",
        Callback = function(Value) BubbleCfg.ReleaseLock = Value end,
    })

    AdvTab:CreateSection("Arma principale (selezione dello slot)")
    AdvTab:CreateInput({
        Name = "Selezione arma - numero dell'evento (da Cobalt)",
        CurrentValue = tostring(EquipCfg.EventId),
        PlaceholderText = "es. 34",
        RemoveTextAfterFocusLost = false,
        Flag = "EquipEventId",
        Callback = function(Text)
            local n = tonumber(Text)
            if n and n >= 0 and n <= 255 then
                EquipCfg.EventId = math.floor(n)
                confirmEquip()
                toast("Arma principale", "Numero evento " .. EquipCfg.EventId .. " confermato per la versione " .. EquipCfg.version .. ".")
            end
        end,
    })
    AdvTab:CreateButton({
        Name = "Conferma il numero evento attuale (se dopo l'update non e' cambiato)",
        Callback = function()
            confirmEquip()
            toast("Arma principale", "Numero evento " .. EquipCfg.EventId .. " confermato per la versione " .. EquipCfg.version .. ".")
        end,
    })
    AdvTab:CreateInput({
        Name = "Selezione arma - byte dopo il numero dell'evento",
        CurrentValue = tostring(EquipCfg.Flag),
        PlaceholderText = "es. 1",
        RemoveTextAfterFocusLost = false,
        Flag = "EquipFlag",
        Callback = function(Text)
            local n = tonumber(Text)
            if n and n >= 0 and n <= 255 then EquipCfg.Flag = math.floor(n) end
        end,
    })

    AdvTab:CreateSection("Ritorno dall'orb (SSJG Legend Orb)")
    AdvTab:CreateDropdown({
        Name = "Come tornare alla pole",
        Options = { "Deseleziona l'orb (come fa il gioco)", "Seleziona la pole (slot arma principale)" },
        CurrentOption = { "Deseleziona l'orb (come fa il gioco)" },
        MultipleOptions = false,
        Flag = "OrbReturnMode",
        Callback = function(Options)
            local value = type(Options) == "table" and Options[1] or Options
            OrbCfg.Mode = string.find(tostring(value), "Seleziona", 1, true) and "select" or "deselect"
        end,
    })
    AdvTab:CreateInput({
        Name = "Slot dell'orb (compare da solo con la trasformazione)",
        CurrentValue = tostring(OrbCfg.OrbSlot),
        PlaceholderText = "es. 3",
        RemoveTextAfterFocusLost = false,
        Flag = "OrbSlot",
        Callback = function(Text)
            local n = tonumber(Text)
            if n and n >= 1 and n <= 9 then OrbCfg.OrbSlot = math.floor(n) end
        end,
    })
    AdvTab:CreateInput({
        Name = "Attesa prima del ritorno (secondi)",
        CurrentValue = tostring(OrbCfg.Delay),
        PlaceholderText = "es. 0.3",
        RemoveTextAfterFocusLost = false,
        Flag = "OrbDelay",
        Callback = function(Text)
            local n = tonumber(Text)
            if n and n >= 0 and n <= 5 then OrbCfg.Delay = n end
        end,
    })
end

-- =====================================================================
--  SCHEDA DEBUG
-- =====================================================================
do
    local DebugTab = Window:CreateTab("Debug", 4483362458)

    DebugTab:CreateSection("Stato in tempo reale")
    local lblMe = DebugTab:CreateLabel("Io: in attesa dei dati...")
    local lblBoss = DebugTab:CreateLabel("Boss: in attesa dei dati...")
    local lblMobs = DebugTab:CreateLabel("Event Mobs: in attesa dei dati...")
    local lblGround = DebugTab:CreateLabel("Pavimento: in attesa dei dati...")
    local lblRot = DebugTab:CreateLabel("Rotazione: in attesa dei dati...")
    local lblBubble = DebugTab:CreateLabel("Bolla: in attesa dei dati...")
    local lblTransform = DebugTab:CreateLabel("Trasformazione: in attesa dei dati...")

    DebugTab:CreateSection("Eventi (salti di posizione, boss e pavimento)")
    local lblEvents = DebugTab:CreateLabel("Nessun evento")

    local startTime = os.clock()
    local events = {}
    local logLines = {}

    local function vec(v)
        return string.format("%.0f, %.0f, %.0f", v.X, v.Y, v.Z)
    end

    local function whole(value)
        return type(value) == "number" and tostring(math.floor(value)) or "?"
    end

    local function valueOf(instance)
        return (instance and type(instance.Value) == "number") and whole(instance.Value) or "?"
    end

    local function pushEvent(text)
        local line = string.format("[%s] %s", fmtTime(os.clock() - startTime), text)
        table.insert(events, 1, line)
        while #events > 4 do table.remove(events) end
        table.insert(logLines, line)
    end

    local prevMe, prevBoss, prevHasBoss, prevHasGround = nil, nil, nil, nil

    task.spawn(function()
        while Alive do
            pcall(function()
                local now = os.clock()
                local char = getCharacter()
                local root = getRoot()
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                local boss = getAtomMax()
                local bossRoot = boss and boss:FindFirstChild("HumanoidRootPart")
                local bossHum = boss and boss:FindFirstChildOfClass("Humanoid")

                if root then
                    local zone = char and resolve(char, "Status", "DamageZone")
                    lblMe:Set(string.format("Io: pos (%s) | vita %s/%s | energia %s/%s | zona danno %s | slot attrezzo %s",
                        vec(root.Position),
                        hum and whole(hum.Health) or "?", hum and whole(hum.MaxHealth) or "?",
                        valueOf(char and resolve(char, "Status", "CurrentEnergy")),
                        valueOf(char and resolve(char, "Status", "MaxEnergy")),
                        zone and tostring(zone.Value) or "?",
                        tostring(MaxDmgCfg.equippedSlot)))
                else
                    lblMe:Set("Io: personaggio non trovato")
                end

                local distance = nil
                if boss then
                    local isModel = boss:IsA("Model")
                    local pivot = isModel and boss:GetPivot().Position or nil
                    local size = isModel and boss:GetExtentsSize().Magnitude or 0
                    distance = (root and bossRoot) and (root.Position - bossRoot.Position).Magnitude or nil
                    lblBoss:Set(string.format("Boss '%s': vita %s/%s | radice %s | distanza %s | radice-centro %s | grandezza %.0f | taglia radice %s",
                        boss.Name,
                        bossHum and whole(bossHum.Health) or "?", bossHum and whole(bossHum.MaxHealth) or "?",
                        bossRoot and vec(bossRoot.Position) or "NESSUNA RADICE",
                        distance and string.format("%.0f", distance) or "?",
                        (pivot and bossRoot) and string.format("%.0f", (pivot - bossRoot.Position).Magnitude) or "?",
                        size,
                        bossRoot and string.format("%.0f", bossRoot.Size.Magnitude) or "?"))
                else
                    lblBoss:Set("Boss '" .. BossCfg.Name .. "': NON TROVATO in Event Mobs")
                end

                local mobs = getEventMobs()
                if mobs then
                    local parts = {}
                    local children = mobs:GetChildren()
                    for _, mob in ipairs(children) do
                        if #parts < 6 then
                            local h = mob:FindFirstChildOfClass("Humanoid")
                            table.insert(parts, mob.Name .. (h and (" " .. whole(h.Health)) or ""))
                        end
                    end
                    lblMobs:Set("Event Mobs (" .. #children .. "): " .. (#parts > 0 and table.concat(parts, ", ") or "vuoto"))
                else
                    lblMobs:Set("Event Mobs: cartella non trovata")
                end

                local hasGround = nil
                if root then
                    local params = RaycastParams.new()
                    params.FilterType = Enum.RaycastFilterType.Exclude
                    params.FilterDescendantsInstances = buildIgnoreList()
                    local hit = workspace:Raycast(root.Position, Vector3.new(0, -500, 0), params)
                    hasGround = hit ~= nil
                    lblGround:Set("Pavimento: " .. (hit
                        and string.format("%.0f studs sotto di me (%s)", (root.Position - hit.Position).Magnitude, hit.Instance.Name)
                        or "NESSUN PAVIMENTO nei 500 studs sotto di me")
                        .. string.format(" | velocita' verticale %.0f", root.AssemblyLinearVelocity.Y))
                else
                    lblGround:Set("Pavimento: n/d")
                end

                local rotation = {}
                for _, key in ipairs(MaxDmgCfg.Order) do
                    local cfg = MaxDmgCfg.Skills[key]
                    local left = (MaxDmgCfg.next[key] or 0) - now
                    local state = (not cfg.Enabled) and "OFF" or (left > 0 and string.format("tra %.0fs", left) or "pronta")
                    table.insert(rotation, cfg.Label .. " " .. state)
                end
                local rotText = "Rotazione: " .. table.concat(rotation, " | ")
                    .. " | ultima: " .. MaxDmgCfg.lastText
                    .. (MaxDmgCfg.lastAt > 0 and string.format(" (%.0fs fa)", now - MaxDmgCfg.lastAt) or "")
                    .. " | energia " .. valueOf(char and resolve(char, "Status", "CurrentEnergy"))
                    .. "/" .. valueOf(char and resolve(char, "Status", "MaxEnergy"))
                lblRot:Set(rotText)
                pcall(function() FarmRotLabel:Set(rotText) end)

                local actionInst = char and resolve(char, "Status", "SkillAction")
                local mobList = root and getBubbleMobRoots(root.Position) or {}
                local anchorOn = bubbleAnchorPresent()
                local lockInst = char and resolve(char, "Status", "LockedOn")
                local lockName = (lockInst and lockInst.Value) and tostring(lockInst.Value) or "nessuno"
                local bubbleText = string.format("Bolla: %s (ancora %s, mob %d) | lock: %s | SkillAction: %s | occupato: %s",
                    (anchorOn or #mobList > 0) and "ATTIVA" or "no",
                    anchorOn and "si" or "no", #mobList,
                    lockName,
                    actionInst and tostring(actionInst.Value) or "?",
                    (CastState.busy or isCasting()) and "si" or "no")
                lblBubble:Set(bubbleText)
                pcall(function() FarmBubbleLabel:Set(bubbleText) end)

                local transformText = "Trasformazione: " .. (char and transformSignature(char) or "?")
                    .. " | raffica di riselezioni: " .. (now < EquipCfg.burstUntil and "in corso" or "no")
                lblTransform:Set(transformText)
                pcall(function() FarmTransformLabel:Set(transformText) end)

                local toolsLine = toolsText()
                pcall(function() FarmToolsLabel:Set(toolsLine) end)
                pcall(function() FarmStuckLabel:Set(StuckCfg.statusText) end)

                if root then
                    if prevMe and (root.Position - prevMe).Magnitude > 60 then
                        pushEvent(string.format("IO spostato di %.0f studs: da (%s) a (%s)",
                            (root.Position - prevMe).Magnitude, vec(prevMe), vec(root.Position)))
                    end
                    prevMe = root.Position
                end
                if bossRoot then
                    if prevBoss and (bossRoot.Position - prevBoss).Magnitude > 60 then
                        pushEvent(string.format("BOSS (radice) spostato di %.0f studs: da (%s) a (%s)",
                            (bossRoot.Position - prevBoss).Magnitude, vec(prevBoss), vec(bossRoot.Position)))
                    end
                    prevBoss = bossRoot.Position
                end
                local hasBoss = boss ~= nil
                if prevHasBoss ~= nil and hasBoss ~= prevHasBoss then
                    pushEvent(hasBoss and "boss ricomparso in Event Mobs" or "boss SPARITO da Event Mobs")
                end
                prevHasBoss = hasBoss
                if hasGround ~= nil then
                    if prevHasGround ~= nil and hasGround ~= prevHasGround then
                        pushEvent(hasGround and "pavimento tornato sotto di me" or "pavimento SPARITO sotto di me")
                    end
                    prevHasGround = hasGround
                end
                if distance and distance > 150 then
                    pushEvent(string.format("LONTANO dal boss: %.0f studs", distance))
                end

                lblEvents:Set(#events > 0 and table.concat(events, "\n") or "Nessun evento")

                table.insert(logLines, string.format("[%s] io=(%s) boss=(%s) dist=%s vitaBoss=%s pavimento=%s",
                    fmtTime(now - startTime),
                    root and vec(root.Position) or "-",
                    bossRoot and vec(bossRoot.Position) or "-",
                    distance and string.format("%.0f", distance) or "-",
                    bossHum and whole(bossHum.Health) or "-",
                    hasGround == nil and "-" or (hasGround and "si" or "NO")))
                while #logLines > 400 do
                    table.remove(logLines, 1)
                end
            end)
            task.wait(0.5)
        end
    end)

    DebugTab:CreateSection("Registro")
    DebugTab:CreateButton({
        Name = "Copia il registro negli appunti",
        Callback = function()
            local copied = false
            if type(setclipboard) == "function" then
                copied = pcall(setclipboard, table.concat(logLines, "\n"))
            end
            toast("Debug", copied and ("Registro copiato (" .. #logLines .. " righe)") or "Appunti non supportati.")
        end,
    })
    DebugTab:CreateButton({
        Name = "PROVA uscita dal dungeon adesso (premilo dentro un dungeon: esce davvero)",
        Callback = function()
            if StuckCfg.testLeave then
                StuckCfg.testLeave()
            else
                toast("Debug", "Strumento non pronto.")
            end
        end,
    })
    DebugTab:CreateButton({
        Name = "Cattura finestra di conferma (premilo, poi premi Leave entro 12 secondi)",
        Callback = function()
            if StuckCfg.capture then
                StuckCfg.capture()
            else
                toast("Debug", "Strumento non pronto.")
            end
        end,
    })
    DebugTab:CreateButton({
        Name = "Copia stato del boss adesso (premilo quando il boss e' sparito)",
        Callback = function()
            local report = StuckCfg.report and StuckCfg.report() or "rapporto non pronto"
            local copied = false
            if type(setclipboard) == "function" then
                copied = pcall(setclipboard, report)
            end
            print(report)
            toast("Debug", copied and "Stato del boss copiato negli appunti." or "Appunti non supportati: guarda la console (F9).")
        end,
    })
    DebugTab:CreateButton({
        Name = "Copia l'ultimo rapporto anti-blocco (cosa vedeva lo script quando e' rimasto fermo)",
        Callback = function()
            local copied = false
            if type(setclipboard) == "function" then
                copied = pcall(setclipboard, StuckCfg.snapshot .. "\n\nUltimo tentativo di uscita:\n" .. StuckCfg.leaveLog)
            end
            print(StuckCfg.snapshot .. "\n\nUltimo tentativo di uscita:\n" .. StuckCfg.leaveLog)
            toast("Debug", copied and "Rapporto copiato negli appunti." or "Appunti non supportati: guarda la console (F9).")
        end,
    })
    DebugTab:CreateButton({
        Name = "Copia lo stato degli slot e dell'orb (premilo con e senza orb)",
        Callback = function()
            local report = OrbCfg.inspect and OrbCfg.inspect() or "stato non pronto"
            local copied = false
            if type(setclipboard) == "function" then
                copied = pcall(setclipboard, report)
            end
            print(report)
            toast("Debug", copied and "Stato copiato negli appunti." or "Appunti non supportati: guarda la console (F9).")
        end,
    })
    DebugTab:CreateButton({
        Name = "Copia le ultime azioni inviate (per capire cosa causa un problema)",
        Callback = function()
            local report = Guard.buildReport and Guard.buildReport() or "registro non pronto"
            local copied = false
            if type(setclipboard) == "function" then
                copied = pcall(setclipboard, report)
            end
            print(report)
            toast("Debug", copied and "Ultime azioni copiate negli appunti." or "Appunti non supportati: guarda la console (F9).")
        end,
    })
    DebugTab:CreateButton({
        Name = "Copia l'ultimo rapporto del freno d'emergenza",
        Callback = function()
            local copied = false
            if type(setclipboard) == "function" then
                copied = pcall(setclipboard, Guard.lastReport)
            end
            print(Guard.lastReport)
            toast("Debug", copied and "Rapporto copiato negli appunti." or "Appunti non supportati: guarda la console (F9).")
        end,
    })
    DebugTab:CreateButton({
        Name = "Salva il registro su file (AutoGreatDroid_log.txt)",
        Callback = function()
            local saved = false
            if type(writefile) == "function" then
                saved = pcall(writefile, "AutoGreatDroid_log.txt", table.concat(logLines, "\n"))
            end
            toast("Debug", saved and "Registro salvato in AutoGreatDroid_log.txt." or "writefile non supportato.")
        end,
    })
end

-- ---------------------------------------------------------------------
-- ANTI-BLOCCO: se il boss sparisce e non succede piu' niente, interviene a gradini
-- ---------------------------------------------------------------------
do
    local function markProgress()
        StuckCfg.lastProgress = os.clock()
        StuckCfg.level = 0
    end
    markProgress()

    -- Conta solo i mob che si possono davvero colpire: serve il corpo (HumanoidRootPart).
    -- Un modello rimasto vuoto nel gioco (boss "sparito") NON e' un mob raggiungibile.
    local function anyReachableMob()
        local folder = getEventMobs()
        if not folder then
            return false
        end
        for _, mob in ipairs(folder:GetChildren()) do
            local humanoid = mob:FindFirstChildOfClass("Humanoid")
            local mobRoot = mob:FindFirstChild("HumanoidRootPart")
            if humanoid and mobRoot and humanoid.Health > 0 then
                return true
            end
        end
        return false
    end

    local function bossState()
        local model = getAtomMax()
        if not model then
            return "assente"
        end
        local humanoid = model:FindFirstChildOfClass("Humanoid")
        local bossRoot = model:FindFirstChild("HumanoidRootPart")
        if humanoid and bossRoot and humanoid.Health > 0 then
            return "presente"
        end
        return "modello senza corpo"
    end

    local function takeSnapshot(stuckFor)
        local now = os.clock()
        local lines = {
            string.format("Anti-blocco: fermo da %.0fs | giri %d | boss visto %s | episodio %d",
                stuckFor, Stats.laps,
                StuckCfg.lastBossSeen > 0 and string.format("%.0fs fa", now - StuckCfg.lastBossSeen) or "mai",
                StuckCfg.episodes),
        }
        local folder = getEventMobs()
        if folder then
            local children = folder:GetChildren()
            lines[#lines + 1] = "Event Mobs: " .. #children .. " oggetti"
            local myRoot = getRoot()
            for i, child in ipairs(children) do
                if i > 8 then break end
                local hum = child:FindFirstChildOfClass("Humanoid")
                local mobRoot = child:FindFirstChild("HumanoidRootPart")
                local distance = (myRoot and mobRoot) and string.format("%.0f", (myRoot.Position - mobRoot.Position).Magnitude) or "?"
                lines[#lines + 1] = string.format("  - %s (%s) vita %s | corpo %s | distanza %s",
                    child.Name, tostring(child.ClassName),
                    hum and string.format("%.0f/%.0f", hum.Health, hum.MaxHealth) or "?",
                    mobRoot and "si" or "NO", distance)
            end
        else
            lines[#lines + 1] = "Event Mobs: cartella non trovata"
        end
        lines[#lines + 1] = "Boss (" .. tostring(BossCfg.Name) .. "): " .. bossState()
        lines[#lines + 1] = "StreamingEnabled: " .. tostring(workspace.StreamingEnabled)
        local root = getRoot()
        if root then
            lines[#lines + 1] = string.format("Posizione: %.0f, %.0f, %.0f", root.Position.X, root.Position.Y, root.Position.Z)
        end
        lines[#lines + 1] = "Testi visibili nella UI:"
        local gui = UiHelpers.mainGui and UiHelpers.mainGui()
        if gui and UiHelpers.visible then
            local count = 0
            for _, inst in ipairs(gui:GetDescendants()) do
                if inst:IsA("TextLabel") and inst.Text ~= "" and UiHelpers.visible(inst) then
                    count = count + 1
                    if count > 30 then break end
                    lines[#lines + 1] = "  " .. inst.Name .. ": " .. string.sub(inst.Text, 1, 60)
                end
            end
        end
        return table.concat(lines, "\n")
    end

    local function level1()
        note("Anti-blocco 1: cerco di ritrovare il boss")
        local position = nil
        if StuckCfg.lastBossPos and os.clock() - StuckCfg.lastBossSeen < 180 then
            position = StuckCfg.lastBossPos
        end
        local model = getAtomMax()
        if model then
            local ok, pivot = pcall(function()
                return model:GetPivot().Position
            end)
            if ok and pivot then
                position = pivot
            end
        end
        if not position then
            return
        end
        pcall(function()
            LocalPlayer:RequestStreamAroundAsync(position)
        end)
        local root = getRoot()
        if root then
            root.CFrame = CFrame.new(position + Vector3.new(0, GodCfg.HEIGHT_ABOVE, 0))
            root.AssemblyLinearVelocity = Vector3.zero
        end
    end

    -- Tutti i testi/pulsanti visibili in PlayerGui e CoreGui: { [istanza] = testo }
    local function visibleItems()
        local items = {}
        local function scan(root)
            if not root then
                return
            end
            local ok, list = pcall(function()
                return root:GetDescendants()
            end)
            if not ok or type(list) ~= "table" then
                return
            end
            for _, inst in ipairs(list) do
                local isText = inst:IsA("TextLabel") or inst:IsA("TextButton")
                if isText or inst:IsA("GuiButton") then
                    local okVisible, visible = pcall(UiHelpers.visible, inst)
                    if okVisible and visible then
                        items[inst] = isText and tostring(inst.Text) or ""
                    end
                end
            end
        end
        scan(LocalPlayer:FindFirstChild("PlayerGui"))
        scan(CoreGui)
        return items
    end

    local CONFIRM_EXACT = {
        ["yes"] = true, ["y"] = true, ["confirm"] = true, ["conferma"] = true, ["ok"] = true,
        ["si"] = true, ["sì"] = true, ["leave"] = true, ["esci"] = true, ["accept"] = true,
        ["proceed"] = true, ["yes, leave"] = true, ["leave dungeon"] = true,
    }

    local function isConfirmText(text)
        local lower = string.lower(tostring(text))
        lower = string.match(lower, "^%s*(.-)%s*$") or lower
        if lower == "" then
            return false
        end
        if CONFIRM_EXACT[lower] then
            return true
        end
        return string.match(lower, "^yes[%p%s]") ~= nil
            or string.match(lower, "^confirm") ~= nil
            or string.match(lower, "^conferma") ~= nil
    end

    -- DungeonLeave esiste e si vede solo dentro un dungeon
    local function leaveInfo()
        local gui = UiHelpers.mainGui and UiHelpers.mainGui()
        local exact = resolve(gui, "Frame", "Topbar", "RightFrame", "DungeonLeave")
        local shown = false
        if exact and UiHelpers.visible then
            local ok, visible = pcall(UiHelpers.visible, exact)
            shown = ok and visible and true or false
        end
        return exact, shown
    end

    -- Tre modi di "premere" un elemento: segnale del pulsante, mouse vero, tastiera
    local function mouseClick(target)
        if not VirtualInputManager or not target:IsA("GuiObject") then
            return false
        end
        local position = target.AbsolutePosition
        local size = target.AbsoluteSize
        local screenGui = target:FindFirstAncestorWhichIsA("ScreenGui")
        local insetY = (screenGui and screenGui.IgnoreGuiInset) and 0 or GuiService:GetGuiInset().Y
        local x = position.X + size.X / 2
        local y = position.Y + size.Y / 2 + insetY
        return pcall(function()
            VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 0)
            task.wait(0.05)
            VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 0)
        end)
    end

    local function keyboardClick(target)
        local button = findClickableButton(target)
        if not button or not VirtualInputManager then
            return false
        end
        return pcall(function()
            GuiService.SelectedObject = button
            task.wait(0.1)
            VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Return, false, game)
            task.wait(0.05)
            VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Return, false, game)
            task.wait(0.1)
            GuiService.SelectedObject = nil
        end)
    end

    local CLICK_METHODS = {
        { name = "segnale", run = function(target) return UiHelpers.click(target) end },
        { name = "mouse", run = mouseClick },
        { name = "tastiera", run = keyboardClick },
    }

    -- Trasforma un percorso scritto a mano in un'istanza. Accetta:
    --   game:GetService("Players").LocalPlayer.PlayerGui.A.B["C"]   |   Players.NOME.PlayerGui.A.B
    --   CoreGui.A.B   |   PlayerGui.A.B   |   MainGui.A.B (si parte da PlayerGui)
    local function resolvePathString(path)
        if type(path) ~= "string" then
            return nil
        end
        local text = string.gsub(path, "^%s+", "")
        text = string.gsub(text, "%s+$", "")
        if text == "" then
            return nil
        end
        local root = nil
        local service = string.match(text, '^game:GetService%(%s*["\'](%w+)["\']%s*%)')
        if service then
            local ok, svc = pcall(function()
                return game:GetService(service)
            end)
            if not ok then
                return nil
            end
            root = svc
            text = string.gsub(text, '^game:GetService%(%s*["\']%w+["\']%s*%)', "")
        elseif string.sub(text, 1, 5) == "game." then
            root = game
            text = string.sub(text, 6)
        end
        text = string.gsub(text, '%[%s*"(.-)"%s*%]', ".%1")
        text = string.gsub(text, "%[%s*'(.-)'%s*%]", ".%1")
        local names = {}
        for name in string.gmatch(text, "[^%.]+") do
            names[#names + 1] = name
        end
        local function drop(count)
            for _ = 1, count do
                table.remove(names, 1)
            end
        end
        if names[1] == "Players" and (root == nil or root == game or service == "Players") then
            -- Players.NOME.PlayerGui... oppure (dopo GetService("Players")) LocalPlayer...
            if names[2] == "LocalPlayer" or names[2] ~= nil then
                root = LocalPlayer
                drop(2)
            end
        elseif names[1] == "LocalPlayer" then
            root = LocalPlayer
            drop(1)
        elseif root ~= nil and root == Players and names[1] == "LocalPlayer" then
            root = LocalPlayer
            drop(1)
        end
        if root == nil then
            if names[1] == "CoreGui" then
                local ok, svc = pcall(function()
                    return game:GetService("CoreGui")
                end)
                if not ok then
                    return nil
                end
                root = svc
                drop(1)
            elseif names[1] == "PlayerGui" then
                root = LocalPlayer
            else
                root = LocalPlayer:FindFirstChild("PlayerGui")
            end
        end
        if service == "Players" and root ~= LocalPlayer then
            -- dopo game:GetService("Players") ci si aspetta LocalPlayer.xxx
            if names[1] == "LocalPlayer" then
                root = LocalPlayer
                drop(1)
            end
        end
        local node = root
        for _, name in ipairs(names) do
            if not node then
                return nil
            end
            node = node:FindFirstChild(name)
        end
        return node
    end

    -- Conferma indicata dall'utente (percorso o testo). Ritorna l'istanza da premere, se c'e' ed e' visibile.
    local function customConfirm(items)
        local byPath = resolvePathString(StuckCfg.confirmPath)
        if byPath and byPath:IsA("GuiObject") then
            local ok, visible = pcall(UiHelpers.visible, byPath)
            if ok and visible then
                return byPath, "percorso"
            end
        end
        local wanted = string.lower(tostring(StuckCfg.confirmText or ""))
        wanted = string.match(wanted, "^%s*(.-)%s*$") or wanted
        if wanted ~= "" then
            for inst, text in pairs(items) do
                local lower = string.lower(tostring(text))
                lower = string.match(lower, "^%s*(.-)%s*$") or lower
                if lower == wanted then
                    return inst, "testo"
                end
            end
        end
        return nil
    end

    -- Esce dal dungeon. Ritorna (ok, stato): ok=false solo se ha provato e non ci e' riuscito.
    local function leaveDungeon(log)
        local function say(text)
            log[#log + 1] = text
            note(text)
        end
        local leave, shown = leaveInfo()
        if not shown then
            say("DungeonLeave non visibile: non sono in un dungeon, non esco.")
            return true, "skipped"
        end
        local startRoot = getRoot()
        local function left()
            local _, stillShown = leaveInfo()
            return (not stillShown) or getRoot() ~= startRoot
        end

        local before = visibleItems()
        local reported = {}
        for attempt, method in ipairs(CLICK_METHODS) do
            say(string.format("Tentativo %d: click su DungeonLeave (metodo %s)", attempt, method.name))
            pcall(method.run, leave)
            for _ = 1, 16 do
                task.wait(0.25)
                if left() then
                    say("Uscita riuscita.")
                    return true, "left"
                end
                local items = visibleItems()
                local custom, how = customConfirm(items)
                if custom then
                    say("Conferma indicata da te trovata (" .. how .. "): " .. tostring(custom:GetFullName()))
                    for _, confirmMethod in ipairs(CLICK_METHODS) do
                        pcall(confirmMethod.run, custom)
                        for _ = 1, 8 do
                            task.wait(0.25)
                            if left() then
                                say("Uscita riuscita dopo la conferma (metodo " .. confirmMethod.name .. ").")
                                return true, "left"
                            end
                        end
                        say("  la conferma non ha funzionato con il metodo " .. confirmMethod.name)
                    end
                    -- Se la conferma personalizzata fallisce, NON usciamo: proviamo il rilevamento automatico
                    say("  -> Conferma personalizzata fallita, provo rilevamento automatico...")
                end
                for inst, text in pairs(items) do
                    if not before[inst] then
                        if not reported[inst] then
                            reported[inst] = true
                            say(string.format("  elemento nuovo: %s | %s | testo: %s",
                                tostring(inst.ClassName), tostring(inst:GetFullName()), string.sub(tostring(text), 1, 50)))
                        end
                        if isConfirmText(text) then
                            say("Conferma trovata: \"" .. tostring(text) .. "\"")
                            for _, confirmMethod in ipairs(CLICK_METHODS) do
                                pcall(confirmMethod.run, inst)
                                for _ = 1, 8 do
                                    task.wait(0.25)
                                    if left() then
                                        say("Uscita riuscita dopo la conferma (metodo " .. confirmMethod.name .. ").")
                                        return true, "left"
                                    end
                                end
                                say("  la conferma non ha funzionato con il metodo " .. confirmMethod.name)
                            end
                            -- Se anche l'automatico fallisce, continuiamo il loop (prossimo tentativo)
                            say("  -> Conferma automatica fallita, riprovo...")
                            break
                        end
                    end
                end
            end
        end
        say("Uscita NON riuscita dopo 3 tentativi.")
        return false, "fallita"
    end

    local function level2()
        note("Anti-blocco 2: esco dal dungeon (DungeonLeave)")
        if not StuckCfg.AllowLeave then
            return true
        end
        local log = {}
        local ok, status = leaveDungeon(log)
        StuckCfg.leaveLog = table.concat(log, "\n")
        warn("[Auto Great Droid] Anti-blocco, tentativo di uscita (" .. tostring(status) .. "):\n" .. StuckCfg.leaveLog)
        if ok and status == "left" then
            toast("Anti-blocco", "Uscito dal dungeon: il farm ricomincia dal cerchio.")
            StuckCfg.lastBossPos = nil
            markProgress()
        elseif not ok then
            toast("Anti-blocco", "Uscita non riuscita: rientro nel server.")
        end
        return ok
    end

    StuckCfg.testLeave = function()
        task.spawn(function()
            local log = {}
            local ok, status = leaveDungeon(log)
            StuckCfg.leaveLog = table.concat(log, "\n")
            local report = "PROVA uscita dal dungeon: " .. tostring(status) .. "\n" .. StuckCfg.leaveLog
            local copied = false
            if type(setclipboard) == "function" then
                copied = pcall(setclipboard, report)
            end
            print(report)
            toast("Prova uscita", (ok and (status == "left" and "Uscito dal dungeon." or "Non sono in un dungeon.") or "Uscita NON riuscita.")
                .. (copied and " Rapporto copiato." or " Rapporto in console (F9)."))
        end)
    end

    -- Strumento di diagnosi: elenca cio' che compare nella UI dopo che premi Leave
    StuckCfg.capture = function()
        task.spawn(function()
            local baseline = visibleItems()
            local seen, lines = {}, {}
            toast("Cattura", "Premi Leave adesso: ascolto per 12 secondi (puoi anche annullare la conferma).")
            for _ = 1, 48 do
                task.wait(0.25)
                for inst, text in pairs(visibleItems()) do
                    if not baseline[inst] and not seen[inst] then
                        seen[inst] = true
                        lines[#lines + 1] = string.format("%s | percorso: %s | testo: %s",
                            tostring(inst.ClassName), tostring(inst:GetFullName()), string.sub(tostring(text), 1, 60))
                    end
                end
            end
            local report = "Elementi comparsi dopo Leave (12s). Incolla il percorso del pulsante di conferma in Avanzate:\n"
                .. (#lines > 0 and table.concat(lines, "\n")
                    or "(nessuno: la conferma non e' in PlayerGui/CoreGui, oppure non e' comparsa)")
            local copied = false
            if type(setclipboard) == "function" then
                copied = pcall(setclipboard, report)
            end
            print(report)
            toast("Cattura", copied and "Risultato copiato negli appunti." or "Appunti non supportati: guarda la console (F9).")
        end)
    end

    local function level3()
        note("Anti-blocco 3: rientro nel server")
        if StuckCfg.AllowRejoin and Rejoin.run then
            task.spawn(Rejoin.run)
        end
    end

    do
        local okLog, LogService = pcall(function()
            return game:GetService("LogService")
        end)
        if okLog and LogService then
            connect(LogService.MessageOut, function(message)
                if type(message) == "string" and string.find(message, "Verify Teleports", 1, true) and not Rejoin.blocked then
                    Rejoin.blocked = true
                    warn("[Auto Great Droid] Il tuo executor blocca i teleport (Verify Teleports): il rientro non puo' funzionare finche' non lo disattivi.")
                    toast("Rientro bloccato", "Disattiva 'Verify Teleports' nelle impostazioni del tuo executor e rientra nel gioco.")
                end
            end)
        end
    end

    StuckCfg.report = function()
        local ok, text = pcall(takeSnapshot, os.clock() - StuckCfg.lastProgress)
        return ok and text or ("rapporto non disponibile: " .. tostring(text))
    end

    task.spawn(function()
        while Alive do
            task.wait(1)
            pcall(function()
                if not StuckCfg.On then
                    StuckCfg.statusText = "Anti-blocco: spento"
                    markProgress()
                    return
                end
                if not FarmEnabled then
                    StuckCfg.statusText = "Anti-blocco: acceso, ma FARM COMPLETO e' spento"
                    markProgress()
                    return
                end
                local now = os.clock()
                local root = getRoot()
                if not root or root ~= StuckCfg.lastRoot then
                    StuckCfg.lastRoot = root
                    StuckCfg.lastBossPos = nil -- nuovo personaggio/mappa: la vecchia posizione non vale piu'
                    StuckCfg.statusText = "Anti-blocco: OK (personaggio appena apparso)"
                    markProgress()
                    return
                end

                local boss = getAtomMax()
                local humanoid = boss and boss:FindFirstChildOfClass("Humanoid")
                local bossRoot = boss and boss:FindFirstChild("HumanoidRootPart")
                if humanoid and bossRoot and humanoid.Health > 0 then
                    StuckCfg.lastBossPos = bossRoot.Position
                    StuckCfg.lastBossSeen = now
                    StuckCfg.statusText = "Anti-blocco: OK (boss presente)"
                    markProgress()
                    return
                end
                if anyReachableMob() then
                    StuckCfg.statusText = "Anti-blocco: OK (ci sono mob da colpire)"
                    markProgress()
                    return
                end
                if Stats.laps ~= StuckCfg.lastLaps then
                    StuckCfg.lastLaps = Stats.laps
                    StuckCfg.statusText = "Anti-blocco: OK (giro appena contato)"
                    markProgress()
                    return
                end
                local reward = UiHelpers.rewardCheck and UiHelpers.rewardCheck()
                if (reward and UiHelpers.visible(reward)) or (UiHelpers.windowOpen and UiHelpers.windowOpen()) then
                    -- un menu aperto conta come "vita" solo per 45 secondi: se resta aperto e non succede niente, e' un blocco
                    StuckCfg.uiSince = StuckCfg.uiSince or now
                    if now - StuckCfg.uiSince < 45 then
                        StuckCfg.statusText = "Anti-blocco: OK (menu dungeon o ricompense aperto)"
                        markProgress()
                        return
                    end
                else
                    StuckCfg.uiSince = nil
                end

                local stuckFor = now - StuckCfg.lastProgress
                StuckCfg.statusText = string.format("Anti-blocco: FERMO da %.0fs | livello %d | boss: %s",
                    stuckFor, StuckCfg.level, bossState())
                if StuckCfg.level < 1 and stuckFor >= StuckCfg.Level1 then
                    StuckCfg.level = 1
                    StuckCfg.episodes = StuckCfg.episodes + 1
                    local snapOk, snapText = pcall(takeSnapshot, stuckFor)
                    StuckCfg.snapshot = snapOk and snapText or ("rapporto non disponibile: " .. tostring(snapText))
                    warn("[Auto Great Droid] ANTI-BLOCCO\n" .. StuckCfg.snapshot)
                    toast("Anti-blocco", "Fermo da " .. math.floor(stuckFor) .. " secondi: controllo la situazione.")
                    task.spawn(level1)
                elseif StuckCfg.level < 2 and stuckFor >= StuckCfg.Level2 then
                    StuckCfg.level = 2
                    toast("Anti-blocco", "Ancora fermo: provo a uscire dal dungeon.")
                    task.spawn(function()
                        if not level2() and StuckCfg.level < 3 then
                            StuckCfg.level = 3
                            level3()
                        end
                    end)
                elseif StuckCfg.level < 3 and stuckFor >= StuckCfg.Level3 then
                    StuckCfg.level = 3
                    toast("Anti-blocco", "Ancora fermo: rientro nel server.")
                    task.spawn(level3)
                elseif StuckCfg.level >= 3 and stuckFor >= StuckCfg.Level3 + StuckCfg.RetryAfter then
                    -- uscita e rientro non hanno funzionato: dopo un po' si riprova da capo
                    StuckCfg.level = 1
                    StuckCfg.lastProgress = now - StuckCfg.Level2 + 5
                    toast("Anti-blocco", "Ancora fermo dopo i tentativi: riprovo da capo.")
                end
            end)
        end
    end)

    Toggles["AutoAntiStuck"] = RaidTab:CreateToggle({
        Name = "Anti-blocco (se il boss sparisce e il personaggio resta fermo)",
        CurrentValue = false,
        Flag = "AutoAntiStuck",
        Callback = function(Value)
            StuckCfg.On = Value
            markProgress()
        end,
    })

    AdvTab:CreateSection("Anti-blocco")
    local function secondsInput(label, flag, key, minimum)
        AdvTab:CreateInput({
            Name = label,
            CurrentValue = tostring(StuckCfg[key]),
            PlaceholderText = "secondi",
            RemoveTextAfterFocusLost = false,
            Flag = flag,
            Callback = function(Text)
                local n = tonumber(Text)
                if n and n >= minimum and n <= 3600 then StuckCfg[key] = n end
            end,
        })
    end
    secondsInput("Secondi fermo prima di cercare il boss", "StuckLevel1", "Level1", 5)
    secondsInput("Secondi fermo prima di uscire dal dungeon", "StuckLevel2", "Level2", 15)
    secondsInput("Secondi fermo prima di rientrare nel server", "StuckLevel3", "Level3", 30)
    AdvTab:CreateInput({
        Name = "Conferma di Leave - percorso del pulsante (opzionale)",
        CurrentValue = "",
        PlaceholderText = "es. Players.NOME.PlayerGui.MainGui.Frame....Yes",
        RemoveTextAfterFocusLost = false,
        Flag = "LeaveConfirmPath",
        Callback = function(Text)
            StuckCfg.confirmPath = tostring(Text or "")
            if StuckCfg.confirmPath ~= "" and not resolvePathString(StuckCfg.confirmPath) then
                toast("Conferma di Leave", "Percorso salvato. Per ora non trovo il pulsante: e' normale se la finestra non e' aperta.")
            end
        end,
    })
    AdvTab:CreateInput({
        Name = "Conferma di Leave - testo del pulsante (opzionale)",
        CurrentValue = "",
        PlaceholderText = "es. Yes",
        RemoveTextAfterFocusLost = false,
        Flag = "LeaveConfirmText",
        Callback = function(Text)
            StuckCfg.confirmText = tostring(Text or "")
        end,
    })
    AdvTab:CreateToggle({
        Name = "Anti-blocco: puo' uscire dal dungeon (Leave)",
        CurrentValue = true,
        Flag = "StuckAllowLeave",
        Callback = function(Value) StuckCfg.AllowLeave = Value end,
    })
    AdvTab:CreateToggle({
        Name = "Anti-blocco: puo' rientrare nel server",
        CurrentValue = true,
        Flag = "StuckAllowRejoin",
        Callback = function(Value) StuckCfg.AllowRejoin = Value end,
    })
end

-- ---------------------------------------------------------------------
-- Ferma tutte le funzioni (usato dal freno d'emergenza e dall'arresto pulito)
-- ---------------------------------------------------------------------
local function stopAllFeatures()
    FarmEnabled = false
    EquipCfg.On = false
    for key in pairs(Running) do
        Running[key] = (Running[key] or 0) + 1
    end
    for _, toggle in pairs(Toggles) do
        pcall(function()
            toggle:Set(false)
        end)
    end
    if FarmToggle then
        pcall(function()
            FarmToggle:Set(false)
        end)
    end
end

-- ---------------------------------------------------------------------
-- FRENO D'EMERGENZA: se il gioco risponde "Insufficient <valuta>" due volte in 3 secondi
-- significa che lo script sta tentando acquisti (di solito dopo un aggiornamento).
-- ---------------------------------------------------------------------
do
    local CURRENCY_WORDS = { "zenny", "gold", "gem", "coin", "cash", "money", "currency", "robux", "ticket", "token" }

    local function isCurrencyShortage(text)
        if type(text) ~= "string" or text == "" then
            return false
        end
        local lower = string.lower(text)
        if not string.find(lower, "insufficient", 1, true) and not string.find(lower, "not enough", 1, true) then
            return false
        end
        for _, word in ipairs(CURRENCY_WORDS) do
            if string.find(lower, word, 1, true) then
                return true
            end
        end
        return false
    end

    Guard.buildReport = function()
        local now = os.clock()
        local lines = { "Ultime azioni inviate (le piu' recenti in fondo):" }
        local list = Guard.recent
        for i = math.max(1, #list - 14), #list do
            lines[#lines + 1] = string.format("  %.1fs fa: %s", now - list[i].t, list[i].text)
        end
        if #list == 0 then
            lines[#lines + 1] = "  (nessuna azione registrata)"
        end
        return table.concat(lines, "\n")
    end

    local function trip(text)
        local now = os.clock()
        if now - Guard.lastTrip < 10 then
            return
        end
        Guard.lastTrip = now
        stopAllFeatures()
        Guard.lastReport = "Messaggio del gioco: " .. tostring(text) .. "\n" .. Guard.buildReport()
        warn("[Auto Great Droid] FRENO D'EMERGENZA\n" .. Guard.lastReport)
        toast("FRENO D'EMERGENZA", "Il gioco dice: " .. tostring(text) .. " - ho fermato tutto. Rapporto nella console (F9) e negli appunti.")
        if type(setclipboard) == "function" then
            pcall(setclipboard, Guard.lastReport)
        end
    end

    local function registerHit(text)
        local now = os.clock()
        local hits = Guard.hits
        hits[#hits + 1] = now
        while #hits > 0 and now - hits[1] > 3 do
            table.remove(hits, 1)
        end
        if #hits >= 2 then
            trip(text)
        end
    end

    local function inspect(inst)
        if not Alive or not inst:IsA("TextLabel") then
            return
        end
        local counted = false
        local function check()
            if counted or not Alive then
                return
            end
            if isCurrencyShortage(inst.Text) then
                counted = true
                registerHit(inst.Text)
            end
        end
        check()
        task.delay(0.05, check)
        inst:GetPropertyChangedSignal("Text"):Connect(check)
    end

    local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:FindFirstChild("PlayerGui")
    if playerGui then
        connect(playerGui.DescendantAdded, inspect)
    else
        warn("[Auto Great Droid] PlayerGui non trovato: il freno d'emergenza non e' attivo.")
    end
end

-- ---------------------------------------------------------------------
-- Arresto pulito (usato se rilanci lo script) e conferma di caricamento
-- ---------------------------------------------------------------------
GENV.__AutoGreatDroid = {
    Version = "V21",
    Stop = function()
        Alive = false
        Rejoin.Enabled = false
        stopAllFeatures()
        for _, connection in ipairs(Janitor) do
            pcall(function()
                connection:Disconnect()
            end)
        end
        pcall(function()
            Rayfield:Destroy()
        end)
    end,
}

print("[Auto Great Droid] V21 caricato correttamente.")
toast("Auto Great Droid", "V21 caricato correttamente.")
if not EquipCfg.verified then
    toast("Pacchetti ZAP bloccati", "Gioco aggiornato (versione " .. EquipCfg.version .. "): conferma il numero evento in Avanzate.")
end
]==]

local function notify(text)
    print("[Installer] " .. text)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title = "Installer Auto Great Droid",
            Text = text,
            Duration = 10,
        })
    end)
end

local function fail(message)
    warn("[Installer] " .. message)
    notify(message)
    pcall(function() if type(setclipboard) == "function" then setclipboard(message) end end)
end

-- Controlla funzioni disponibili
local hasLoadstring = type(loadstring) == "function" or type(load) == "function"
local hasWritefile = type(writefile) == "function"
local hasReadfile = type(readfile) == "function"
local hasDebug = type(debug) == "table" and type(debug.traceback) == "function"

if not hasLoadstring then
    fail("Il tuo executor non supporta loadstring: lo script non puo' partire.")
    return
end

local compile = loadstring or load

-- 1) il codice deve compilare PRIMA di essere salvato
local chunk, compileError = compile(SOURCE, "=AutoGreatDroid")
if not chunk then
    local errMsg = "ERRORE DI COMPILAZIONE: " .. tostring(compileError)
    -- Se l'errore è per script troppo grande, suggerisci workaround
    if string.find(tostring(compileError), "too large") or string.find(tostring(compileError), "size") then
        errMsg = errMsg .. "\n\nScript troppo grande per Delta. Prova:\n1. Esegui direttamente il file salvato (AutoGreatDroid.lua)\n2. Usa un executor che supporta script grandi (Solara, Codex, etc.)"
    end
    fail(errMsg)
    return
end

-- 2) salvataggio e verifica di rilettura (opzionale)
if hasWritefile and hasReadfile then
    local saved, saveError = pcall(writefile, FILE_NAME, SOURCE)
    if not saved then
        notify("Avviso: errore nel salvataggio: " .. tostring(saveError) .. " (continua comunque)")
    else
        local readOk, back = pcall(readfile, FILE_NAME)
        if readOk and type(back) == "string" and #back == #SOURCE then
            notify("Salvato " .. FILE_NAME .. " (" .. #SOURCE .. " caratteri) e verificato.")
        else
            local got = (readOk and type(back) == "string") and tostring(#back) or "?"
            notify("Salvato, ma la rilettura non coincide (attesi " .. #SOURCE .. ", letti " .. got .. ").")
        end
    end
else
    notify("Executor senza writefile/readfile: salto il salvataggio su file.")
end

-- 3) avvio
if RUN_NOW then
    local ok, err
    if hasDebug then
        ok, err = xpcall(chunk, function(e)
            return debug.traceback(tostring(e), 2)
        end)
    else
        ok, err = pcall(chunk)
        if not ok then err = tostring(err) end
    end
    if not ok then
        fail("Errore all'avvio: " .. tostring(err))
    else
        notify("Script avviato correttamente!")
    end
end
