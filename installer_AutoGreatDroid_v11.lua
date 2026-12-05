-- =====================================================================
--  INSTALLER: salva lo script nella cartella "workspace" dell'executor
--  Eseguilo UNA VOLTA SOLA (non avvia il farm, scrive solo il file).
--  Crea il file AutoGreatDroid.lua, che il "Rientro automatico" rilancia da solo
--  dopo il rientro nel gioco. Se aggiorni lo script, rilancia questo installer
--  (con la versione nuova) per aggiornare anche la copia salvata.
-- =====================================================================

local FILE_NAME = "AutoGreatDroid.lua"

local SOURCE = [==[
-- =====================================================================
--  AUTO GREAT DROID - V10 (versione definitiva, derivata da Auto Atom Max V2)
--  Rayfield UI a schede + auto-farm Great Droid / Droid Underground
--  Differenze da Atom Max: boss e mappa configurabili, rotazione delle skill a danno
--  massimo (Big Bang, Galick Gun, Death Beam), fase bolla con Energy Blast sui mob, Drain solo con poca vita,
--  AutoEquipTools NON incluso in FARM COMPLETO (la rotazione equipaggia da sola orb e pole).
--
--  Schede:
--   Farm           -> FARM COMPLETO (accende/spegne tutto) + contatore giri
--   Combattimento  -> Range, Drain, attacco base, Mode, EquipTools, Godmode,
--                     Fusione, Kaioken, lock con tasto, camera sul boss
--   Raid           -> StartDungeon, spunta, Play Again, Start lobby, NextArea
--   Extra          -> Anti-AFK e modalita' risparmio
--   Avanzate       -> SkillId, intervalli, nomi dei buff, tasto di lock, lock remote
--
--  FARM COMPLETO accende: Anti-AFK, Mode, EquipTools, Fusione, Kaioken, Range,
--  Lock (tasto), Godmode, Drain, attacco base, StartDungeon, spunta, Play Again,
--  Start lobby, ingresso nel cerchio, NextArea, camera sul boss e grafica minima.
--  NON accende: lock remote (si esclude col lock a tasto) e schermo nero.
-- =====================================================================

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")

local LocalPlayer = Players.LocalPlayer

local okVim, VirtualInputManager = pcall(function()
    return game:GetService("VirtualInputManager")
end)
if not okVim then
    VirtualInputManager = nil
end

-- ---------------------------------------------------------------------
-- Rayfield
-- ---------------------------------------------------------------------
local loaded, Rayfield = pcall(function()
    return loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
end)

if not loaded or not Rayfield then
    warn("[Auto Atom Max] Impossibile caricare Rayfield: " .. tostring(Rayfield))
    return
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
-- Helper: ricerca oggetti e remote (mai WaitForChild: niente blocchi infiniti)
-- ---------------------------------------------------------------------

-- Il nome del campo nel payload delle skill contiene una "e" cirillica:
-- e' scritto con gli escape decimali per non perderla copiando il file.
local TYPE_KEY = "Typ\208\181"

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

local remoteCache = {}
local missUntil = {}
local announced = {}

local function logOnce(key, message)
    if not announced[key] then
        announced[key] = true
        warn("[Auto Atom Max] " .. message)
    end
end

-- Ultima risorsa: cerca per nome in tutto ReplicatedStorage, preferendo i
-- remote che stanno sotto una cartella con il nome del servizio.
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

-- 1) ReplicatedStorage.Network.<Service>.<RE|RF>.<Nome>
-- 2) vecchio percorso Knit (Packages._Index...)
-- 3) ricerca per nome in tutto ReplicatedStorage (ripetuta al massimo ogni 5 secondi)
-- Se non lo trova, lo scrive una volta in console.
local function getRemote(service, folder, name)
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

local BossCfg = { Name = "Great Droid" }   -- nome del boss dentro workspace.World Mobs.Event Mobs

-- (nome storico) restituisce il boss configurato
local function getAtomMax()
    return resolve(workspace, "World Mobs", "Event Mobs", BossCfg.Name)
end

-- HumanoidRootPart del boss configurato (solo quello, per nome) se e' vivo, e la distanza.
-- (nome storico: ora non cerca piu' "il piu' vicino", per non mirare ai mob della fase bolla)
local function getClosestBoss(fromPosition)
    local boss = getAtomMax()
    local humanoid = boss and boss:FindFirstChildOfClass("Humanoid")
    local root = boss and boss:FindFirstChild("HumanoidRootPart")
    if humanoid and root and humanoid.Health > 0 then
        return root, (fromPosition - root.Position).Magnitude
    end
    return nil, math.huge
end

-- Fase "bolla" (circa a meta' vita): il boss e' invulnerabile e compaiono due mob da uccidere.
-- Si riconosce da un figlio del boss il cui nome inizia con "id-Transform_Anchor" (il codice dopo
-- il trattino cambia a ogni partita) oppure da mob vivi in Event Mobs diversi dal boss.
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

-- mob vivi dell'evento che non sono il boss, dal piu' vicino: { pos = posizione, dist = distanza }.
-- La posizione e' quella di HumanoidRootPart se esiste, altrimenti il centro del modello: cosi' un mob
-- senza HumanoidRootPart non viene ignorato (la rotazione resterebbe ferma senza sparargli).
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

-- Stato della fase bolla, aggiornato 10 volte al secondo e letto da Godmode, lock, camera e attacco base.
--   active: bolla in corso   anchor: c'e' "id-Transform_Anchor"   mobCount: mob vivi   mobPos: il piu' vicino
local Bubble = { active = false, anchor = false, mobCount = 0, mobPos = nil, mobModel = nil }

task.spawn(function()
    while true do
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

-- I buff stanno in Status > Buffs > <nome>: controllo diretto (veloce, serve ai cicli da 0.1 s).
-- Solo se la cartella Buffs non esiste ricade sulla ricerca ricorsiva nel personaggio.
local function hasBuff(char, name)
    local buffs = resolve(char, "Status", "Buffs")
    if buffs then
        return buffs:FindFirstChild(name) ~= nil
    end
    return char:FindFirstChild(name, true) ~= nil
end

-- ---------------------------------------------------------------------
-- Limite di chiamate al secondo verso il server
-- ---------------------------------------------------------------------
-- Secchio di "gettoni" che si ricarica a RateCfg.Limit al secondo. Le chiamate importanti
-- ("high": Drain, Godmode, Fusione, Kaioken, lock) passano finche' c'e' almeno un gettone;
-- quelle poco urgenti ("low": attacco base, Mode, EquipTools) solo se il secchio e' almeno
-- mezzo pieno, quindi cedono il posto alle altre quando la linea e' carica.
-- Finche' si resta sotto il limite non rallenta nulla. 0 = nessun limite.
local RateCfg = { Limit = 25 }
local rateTokens = RateCfg.Limit
local rateLastRefill = os.clock()
local rateSent = 0
local rateSkipped = 0

local function canSend(priority)
    local limit = RateCfg.Limit
    if limit <= 0 then
        rateSent = rateSent + 1
        return true
    end

    local now = os.clock()
    rateTokens = math.min(limit, rateTokens + (now - rateLastRefill) * limit)
    rateLastRefill = now

    local needed = (priority == "low") and (limit * 0.5) or 1
    if rateTokens >= needed then
        rateTokens = rateTokens - 1
        rateSent = rateSent + 1
        return true
    end

    rateSkipped = rateSkipped + 1
    return false
end

-- Lancia una skill con camera, posizione e mira presi in tempo reale.
-- Se targetPosition e' indicata, CFrame e mira sono orientati verso quel punto
-- (la mira resta a 50 unita' dal personaggio, come nelle chiamate registrate da Cobalt).
local function fireSkill(skillId, sendToggle, targetPosition, priority)
    local remote = getSkillRemote()
    local root = getRoot()
    if not remote or not root then
        return false
    end
    if not canSend(priority) then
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

    remote:FireServer(payload)
    return true
end

-- ---------------------------------------------------------------------
-- Motore dei cicli: un solo ciclo per funzione, anche se attivi/disattivi in fretta
-- ---------------------------------------------------------------------
local Running = {}
local LastError = {}
local Toggles = {}   -- flag -> toggle di Rayfield (serve a FARM COMPLETO)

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
                    warn("[Auto Atom Max] " .. key .. ": " .. message)
                end
            end
            task.wait(type(interval) == "function" and interval() or interval)
        end
    end)
end

-- onEnable (facoltativo): funzione chiamata appena il toggle viene acceso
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
    return toggle
end

-- ---------------------------------------------------------------------
-- Contatore giri (stato e funzioni; il rilevamento parte piu' sotto)
-- ---------------------------------------------------------------------
local Stats = { laps = 0, firstEdge = nil, lastEdge = nil, lastLap = nil }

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

local function statsText()
    local avg = "-"
    if Stats.laps >= 2 and Stats.firstEdge and Stats.lastEdge then
        avg = fmtTime((Stats.lastEdge - Stats.firstEdge) / (Stats.laps - 1))
    end
    local total = Stats.firstEdge and fmtTime(os.clock() - Stats.firstEdge) or "0:00"
    local last = Stats.lastLap and fmtTime(Stats.lastLap) or "-"
    return string.format("Giri: %d  |  ultimo: %s  |  media: %s  |  tempo: %s", Stats.laps, last, avg, total)
end

local function resetStats()
    Stats.laps = 0
    Stats.firstEdge = nil
    Stats.lastEdge = nil
    Stats.lastLap = nil
end

-- =====================================================================
--  SCHEDA FARM
-- =====================================================================
-- Ordine con cui FARM COMPLETO accende i toggle
local FARM_FLAGS = {
    "AutoAntiAFK",
    "AutoMode",
    "AutoFusion",
    "AutoKaioken",
    "AutoRangeAtom",
    "AutoLockKey",
    "AutoGodmodeV2",
    "AutoEquipTools",
    "AutoBubble",
    "AutoDrain",
    "AutoDanhThuong",
    "AutoStartDungeonAtomMax",
    "AutoRewardCheck",
    "AutoPlayAgain",
    "AutoStartButton",
    "AutoEnterCircle",
    "AutoNextArea",
    "CameraLockBoss",
    "EcoMode",
}

FarmTab:CreateSection("Farm")

local FarmEnabled = false

local FarmToggle = FarmTab:CreateToggle({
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
                    task.wait(0.05)
                end
            end
        end)
    end,
})

FarmTab:CreateSection("Contatore giri")

local StatsLabel = FarmTab:CreateLabel(statsText())

FarmTab:CreateButton({
    Name = "Azzera contatore giri",
    Callback = function()
        resetStats()
        pcall(function()
            StatsLabel:Set(statsText())
        end)
    end,
})

FarmTab:CreateSection("Rete")

local NetLabel = FarmTab:CreateLabel("Rete: in attesa dei dati...")

FarmTab:CreateSection("Rotazione e fase bolla")

local FarmRotLabel = FarmTab:CreateLabel("Rotazione: in attesa dei dati...")
local FarmBubbleLabel = FarmTab:CreateLabel("Bolla: in attesa dei dati...")

FarmTab:CreateSection("Trasformazione e arma")

local FarmTransformLabel = FarmTab:CreateLabel("Trasformazione: in attesa dei dati...")
local FarmToolsLabel = FarmTab:CreateLabel("Attrezzi: in attesa dei dati...")

-- =====================================================================
--  SCHEDA COMBATTIMENTO
-- =====================================================================
CombatTab:CreateSection("Attacco")

-- ==================== AUTO RANGE ATOM ====================
-- Di default allarga solo una parte chiamata "Hitbox". Allargare la radice (HumanoidRootPart)
-- di un boss con Humanoid puo' alterarne la fisica (per esempio sollevarlo in aria): per questo
-- la radice si allarga solo se lo attivi dalla scheda Avanzate.
local RangeCfg = { ResizeRoot = false }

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

-- ==================== AUTO DRAIN (skill 108, sempre a cooldown) ====================
-- La chiamata registrata da Cobalt usa SkillId "108" e manda anche un campo Target:
-- una parte del pavimento dell'arena sotto il boss. Qui la parte si trova con un
-- raycast verso il basso sotto il boss, ignorando boss e personaggio.
-- CFrame e Aim sono orientati sul boss.
local DrainCfg = {
    SkillId = "108",
    Interval = 0.1,    -- secondi tra un tentativo e l'altro
    AimAtBoss = true,  -- mira sul boss vivo piu' vicino e manda il Target
    OnlyWhenLowHp = true,   -- parte solo se la vita scende sotto la soglia
    HpThreshold = 80000,    -- soglia di vita (Humanoid.Health)
}

-- Drain e attacco base partono solo se c'e' un boss vivo: fuori dai combattimenti
-- (schermata ricompense, caricamento, main world) non mandano chiamate inutili.
local AttackCfg = { OnlyWithBoss = true }

-- parte del pavimento sotto una posizione, ignorando le cose in "ignoreList"
local function findFloorUnder(position, ignoreList)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = ignoreList

    local result = workspace:Raycast(position, Vector3.new(0, -400, 0), params)
    return result and result.Instance or nil
end

local drainFloorTarget = nil
local drainFloorAt = 0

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

            -- il pavimento sotto il boss cambia di rado: il raycast si ripete al massimo ogni 2 secondi
            local now = os.clock()
            if now - drainFloorAt > 2 or (drainFloorTarget and not drainFloorTarget.Parent) then
                local ignore = {}
                local char = getCharacter()
                local mobs = getEventMobs()
                if char then table.insert(ignore, char) end
                if mobs then table.insert(ignore, mobs) end

                drainFloorTarget = findFloorUnder(aim, ignore)
                drainFloorAt = now
            end
            target = drainFloorTarget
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

-- ---------------------------------------------------------------------
-- Stato delle skill in corso
-- ---------------------------------------------------------------------
-- Status.SkillAction vale "None" quando non stai lanciando niente; mentre lanci contiene il nome
-- della skill. Se resta occupato per piu' di 4 secondi lo si ignora (valore rimasto bloccato).
-- castBusy: una skill e' in lancio dallo script. buffWaiting: Fusione/Kaioken aspettano il loro turno
-- (hanno la precedenza sulla rotazione).
local castBusy = false
local buffWaiting = 0
local castingSince = nil

local function isCasting()
    local char = getCharacter()
    local action = char and resolve(char, "Status", "SkillAction")
    local value = action and action.Value
    if type(value) == "string" and value ~= "" and value ~= "None" then
        local now = os.clock()
        castingSince = castingSince or now
        return now - castingSince < 4
    end
    castingSince = nil
    return false
end

-- ==================== AUTO DANH THUONG (attacco base) ====================
-- L'attacco base (melee) e' l'attacco principale: parte di continuo e non viene mai saltato dal
-- limite di chiamate. Si ferma solo per il breve istante in cui lo script sta lanciando una skill.
loopToggle(CombatTab, "Auto đánh thường", "AutoDanhThuong", 0.2, function()
    if castBusy then
        return
    end
    if AttackCfg.OnlyWithBoss then
        local root = getRoot()
        if not root or not getClosestBoss(root.Position) then
            return
        end
    end
    -- durante la bolla l'attacco base mira al mob piu' vicino invece che al boss invulnerabile
    local target = Bubble.active and Bubble.mobPos or nil
    fireSkill("1", false, target, "high")
end)

-- ==================== AUTO SKILL + GODMODE V2 ====================
local HEIGHT_ABOVE = 7         -- altezza sopra il boss
local SKILL_RANGE = 30         -- distanza massima per lanciare la skill
local SKILL_INTERVAL = 0.1     -- secondi tra una skill e l'altra

-- PoleSkill: lancia anche "Weapons_20_3" (skill della pole) mentre sei sopra il boss.
-- Spenta di default: la rotazione a danno massimo usa solo le skill migliori.
-- BubbleHeight: durante la fase bolla (compaiono i due mob) sale a questa altezza e, appena
-- la bolla finisce, torna subito a HEIGHT_ABOVE.
local GodCfg = { PoleSkill = false, BubbleHeight = 20 }

local godConnection = nil
local lastSkillTime = 0

Toggles["AutoGodmodeV2"] = CombatTab:CreateToggle({
    Name = "Auto Skill + Godmode V2 (Chạy Liên Tục)",
    CurrentValue = false,
    Flag = "AutoGodmodeV2",
    Callback = function(Value)
        if godConnection then
            godConnection:Disconnect()
            godConnection = nil
        end

        if not Value then
            return
        end

        godConnection = RunService.Heartbeat:Connect(function()
            local hrp = getRoot()
            if not hrp then
                return
            end

            -- segue SOLO il boss configurato (non i mob della fase bolla)
            local boss = getAtomMax()
            local bossHum = boss and boss:FindFirstChildOfClass("Humanoid")
            local closestRoot = boss and boss:FindFirstChild("HumanoidRootPart")
            if not closestRoot or not bossHum or bossHum.Health <= 0 then
                return
            end
            local closestDist = (hrp.Position - closestRoot.Position).Magnitude

            -- altezza: BubbleHeight durante la bolla, poi di nuovo HEIGHT_ABOVE (cambio immediato).
            -- Durante la bolla resta sopra il boss ma guarda il mob piu' vicino, cosi' anche l'attacco
            -- base e le skill puntano ai mob.
            local height = Bubble.active and GodCfg.BubbleHeight or HEIGHT_ABOVE
            local lookTarget = (Bubble.active and Bubble.mobPos) or closestRoot.Position

            -- resta sopra il boss, senza cadere e senza scatti
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
            hrp.CFrame = CFrame.new(
                closestRoot.Position + Vector3.new(0, height, 0),
                lookTarget
            )

            -- skill solo quando e' vicino, con intervallo minimo
            local now = os.clock()
            if closestDist <= SKILL_RANGE and now - lastSkillTime >= SKILL_INTERVAL then
                lastSkillTime = now

                local remote = getRemote("SkillManagerV2", "RE", "ExecuteSkill")
                if GodCfg.PoleSkill and remote and canSend("high") then
                    pcall(function()
                        remote:FireServer("Weapons_20_3", { TargetPos = closestRoot.Position }, 18)
                    end)
                end
            end
        end)
    end,
})

-- ==================== ROTAZIONE DANNI MASSIMI ====================
-- Lancia in rotazione le skill che fanno piu' danni al boss, ognuna solo quando e' di nuovo pronta:
--   1) Ultimate Big Bang Attack (orb, slot 1)   2) Super Galick Gun (orb, slot 1)
--   3) Death Beam (SkillId 106)
-- Sono tutte a tocco singolo: pressione e rilascio partono subito (tempo di pressione 0).
-- Le skill dell'orb vogliono l'orb equipaggiato: lo script lo equipaggia prima di lanciarle
-- e rimette la pole (slot 2) quando non c'e' niente da lanciare, per l'attacco base.
-- Una skill parte solo quando il personaggio e' libero (Status.SkillAction = "None").
-- Fusione e Kaioken passano dallo stesso gestore (castWithPriority) e hanno la precedenza.
--
-- FASE BOLLA (circa a meta' vita del boss): il boss e' invulnerabile e compaiono due mob da
-- uccidere. Durante la bolla la rotazione sul boss si ferma e lo script manda Energy Blast
-- (SkillId 101, cooldown 0.4 s) sul mob piu' vicino; finita la bolla la rotazione riparte.
-- Le chiamate sono quelle registrate con Cobalt; le animazioni si prendono da
-- ReplicatedStorage.Assets.SkillsV2.UniqueSets["Seijin Ego"].Animations.
local MaxDmgCfg = {
    OrbSlot = 1,
    PoleSlot = 2,
    EquipDelay = 0.25,   -- attesa dopo aver cambiato attrezzo
    GlobalGap = 0.1,     -- pausa minima tra due skill diverse
    Skills = {
        BigBang   = { Label = "Big Bang Attack",  Enabled = true, Cooldown = 15,  Gap = 0.3,  Hold = 0 },
        GalickGun = { Label = "Super Galick Gun", Enabled = true, Cooldown = 10,  Gap = 0.3,  Hold = 0 },
        DeathBeam = { Label = "Death Beam",       Enabled = true, Cooldown = 7.5, Gap = 0.15 },
    },
}
local MD_ORDER = { "BigBang", "GalickGun", "DeathBeam" }

local BubbleCfg = {
    Enabled = true,      -- durante la bolla manda Energy Blast sui mob
    ReleaseLock = true,  -- durante la bolla toglie il lock (e la camera) dal boss, poi li rimette
    SkillId = "101",     -- Energy Blast
    Cooldown = 0.4,
}

local function buildIgnoreList()
    local list = {}
    local char = getCharacter()
    local mobs = getEventMobs()
    if char then table.insert(list, char) end
    if mobs then table.insert(list, mobs) end
    return list
end

-- skill di SkillRemote con mira e (se serve) Target scelti da noi
local function fireSkillAt(skillId, aimPosition, target)
    local remote = getSkillRemote()
    local root = getRoot()
    if not remote or not root then
        return false
    end
    if not canSend("high") then
        return false
    end

    -- la camera nel payload guarda verso il punto mirato (come nelle registrazioni di Cobalt):
    -- con "Camera sul boss" accesa la camera vera guarda il boss, e un Energy Blast sui mob
    -- avrebbe camera e mira in direzioni diverse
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

    remote:FireServer(payload)
    return true
end

local equippedSlot = nil
local equippedChar = nil

local function equipSlot(slot, force)
    local char = getCharacter()
    if char ~= equippedChar then
        equippedChar = char
        equippedSlot = nil
    end
    if equippedSlot == slot and not force then
        return
    end

    local remote = getRemote("ToolService", "RE", "UpdatePlayerToolbarSelection")
    if not remote then
        return
    end

    remote:FireServer(slot)
    equippedSlot = slot
    task.wait(MaxDmgCfg.EquipDelay)
end

-- Big Bang e Galick Gun: ExecuteSkill con pressione (true) e rilascio (false).
-- Il rilascio parte sempre, anche se il limite di chiamate e' raggiunto, per non lasciare la skill "premuta".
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
        logOnce("anim:" .. animationName, "animazione " .. animationName .. " non trovata in ReplicatedStorage.Assets.SkillsV2")
        return false
    end

    equipSlot(MaxDmgCfg.OrbSlot, true)
    if not getRoot() then
        return false
    end

    -- Big Bang: prima la chiamata "Special" sul personaggio
    if key == "BigBang" then
        local special = getRemote("SkillManagerV2", "RE", "ExecuteSkill_Special")
        local char = LocalPlayer.Character or getCharacter()
        if special and char then
            if not canSend("high") then
                return false
            end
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
    remote:FireServer(setName, payload(), index, true)
    task.wait(cfg.Hold)
    remote:FireServer(setName, payload(), index, false)
    return true
end

-- Death Beam. Nella registrazione fatta sopra il boss la mira (Aim) era un punto sul PAVIMENTO,
-- circa 56 studs sotto il personaggio, sulla linea che parte dalla camera e passa per il boss.
-- Qui la mira e' il punto in cui il raggio che parte da te e passa per il boss tocca il pavimento
-- (ignorando te e i mob). Se non trova il pavimento usa il boss spostato oltre di BeamCfg.Extend studs.
local BeamCfg = { Extend = 60 }

local function castBeam(key, bossRoot)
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
    return castBeam(key, bossRoot)
end

local mdNext = {}        -- skill -> momento in cui torna disponibile
local mdBusyUntil = 0
local mdLastText = "nessuna"   -- ultima skill tentata (per la scheda Debug)
local mdLastAt = 0
local mdNextBlast = 0

-- Esegue fn (che lancia una skill) appena il personaggio e' libero. La usano Fusione e Kaioken: il
-- gioco rifiuta la skill ("gia' occupato") se ne stai gia' lanciando un'altra, quindi aspettano un
-- momento libero (al massimo 1 secondo, poi la lanciano comunque). NON bloccano la rotazione mentre
-- aspettano: se lo facessero, un Kaioken in cooldown le toglierebbe il turno a ripetizione.
local function castWithPriority(fn)
    buffWaiting = buffWaiting + 1
    pcall(function()
        local deadline = os.clock() + 1
        while os.clock() < deadline and (castBusy or isCasting()) do
            task.wait(0.05)
        end
    end)
    buffWaiting = buffWaiting - 1

    castBusy = true
    local ok, result = pcall(fn)
    task.wait(MaxDmgCfg.GlobalGap)
    castBusy = false
    return ok and result or false
end

-- lancio della rotazione: segna il personaggio come occupato finche' la skill e' in corso
local function runCast(fn)
    castBusy = true
    local ok, result = pcall(fn)
    castBusy = false
    return ok and result or false
end

-- true se la fase bolla e' attiva: in quel caso la rotazione sul boss resta ferma
local function bubbleStep(root)
    local anchor = bubbleAnchorPresent()
    local mobs = getBubbleMobRoots(root.Position)
    if not anchor and #mobs == 0 then
        return false
    end

    if BubbleCfg.Enabled and #mobs > 0 then
        local now = os.clock()
        -- Energy Blast non passa dal controllo di SkillAction: a volte il valore non compare
        if now >= mdNextBlast and not castBusy then
            mdNextBlast = now + BubbleCfg.Cooldown
            local ok = fireSkillAt(BubbleCfg.SkillId, mobs[1].pos, nil)
            mdLastText = "Energy Blast sui mob " .. (ok and "inviata" or "NON inviata")
            mdLastAt = os.clock()
        end
    end

    return true
end

local function maxDamageStep()
    local root = getRoot()
    if not root then
        return
    end

    -- fase bolla: la rotazione sul boss resta ferma (se ne occupa "Auto Bolla")
    if Bubble.active then
        return
    end

    local bossRoot = getClosestBoss(root.Position)
    if not bossRoot then
        return
    end

    local now = os.clock()
    if now < mdBusyUntil or castBusy then
        return
    end

    for _, key in ipairs(MD_ORDER) do
        local cfg = MaxDmgCfg.Skills[key]
        if cfg.Enabled and now >= (mdNext[key] or 0) then
            local ok = runCast(function()
                return castSkill(key, bossRoot)
            end)
            local after = os.clock()
            mdLastText = cfg.Label .. (ok and " inviata" or " NON inviata")
            mdLastAt = after
            mdNext[key] = after + (ok and cfg.Cooldown or 1)
            mdBusyUntil = after + math.max(ok and cfg.Gap or 0, MaxDmgCfg.GlobalGap)
            return
        end
    end

    -- niente da lanciare: rimette la pole per l'attacco base
    if equippedSlot ~= MaxDmgCfg.PoleSlot then
        equipSlot(MaxDmgCfg.PoleSlot, false)
    end
end

-- SPENTA di default e fuori da FARM COMPLETO: nel farm normale si usano solo melee e Drain a poca vita.
loopToggle(CombatTab, "Rotazione skill (spenta di default)", "AutoMaxDamage", 0.1, maxDamageStep)

CombatTab:CreateSection("Buff e strumenti")

-- ==================== AUTO MODE (skill 10, solo se il Mode non e' attivo) ====================
-- Unisce i vecchi "Auto Phê Pha V2" e "Auto Mode": facevano la stessa cosa.
-- Dopo la trasformazione compare un orb nello slot 3 e il gioco lo seleziona al posto della pole:
-- equipBurstUntil fa riselezionare l'arma principale molto piu' spesso (vedi Auto EquipTools).
local equipBurstUntil = 0
local lastModeBurst = 0

loopToggle(CombatTab, "Auto Mode", "AutoMode", 1, function()
    local char = getCharacter()
    if char and not char:FindFirstChild("Mode") then
        if fireSkill("10", false, nil, "high") and os.clock() - lastModeBurst > 10 then
            lastModeBurst = os.clock()
            equipBurstUntil = os.clock() + 6
        end
    end
end)

-- ==================== AUTO EQUIPTOOLS ====================
local SelectedTool = 2

CombatTab:CreateDropdown({
    Name = "Slot dell'arma principale (con cui fai danno)",
    Options = { "1", "2", "3", "4", "5", "6" },
    CurrentOption = { "2" },
    MultipleOptions = false,
    Flag = "EquipToolDropdown",
    Callback = function(Options)
        local value = type(Options) == "table" and Options[1] or Options
        SelectedTool = tonumber(value) or SelectedTool
    end,
})

-- Arma principale: riseleziona lo slot scelto nel menu (di default 2, la pole).
-- Il vecchio remote ToolService.RE.UpdatePlayerToolbarSelection non esiste piu': il gioco ora usa ZAP.
-- Chiamata registrata con Cobalt toccando la pole: ReplicatedStorage.ZAP.ZAP_RELIABLE:FireServer(buffer, {})
-- con un buffer di 3 byte { numero dell'evento, 1, slot } = { 27, 1, 2 }.
-- Il numero dell'evento (27) puo' cambiare con gli aggiornamenti del gioco: in quel caso si corregge
-- dalla scheda Avanzate (lo si legge con Cobalt toccando uno slot).
-- In piu' rileva la TRASFORMAZIONE: quando compare l'orb nello slot 3 e il gioco lo seleziona al posto della
-- pole, riseleziona subito lo slot scelto e lo ripete ogni 0.12 secondi per 5 secondi; il resto del tempo lo
-- riconferma ogni secondo. La trasformazione si riconosce da due oggetti del personaggio:
--   CustomizationData.Mods.Eyes.Transformation   e   CustomizationData.Mods.Hair.Transformation
-- (prima della trasformazione non esistono, dopo si'): basta che uno compaia, sparisca o cambi.
local EquipCfg = { EventId = 27, Flag = 1 }
local EquipOn = false
local equipBurstRunning = false
local equipLastSentAt = 0
local equipSentCount = 0

local function getZapRemote()
    return resolve(ReplicatedStorage, "ZAP", "ZAP_RELIABLE")
end

local function fireEquip()
    if type(buffer) ~= "table" then
        logOnce("nobuffer", "libreria buffer non disponibile: impossibile selezionare l'arma")
        return
    end

    local zap = getZapRemote()
    if not zap then
        logOnce("nozap", "ReplicatedStorage.ZAP.ZAP_RELIABLE NON trovato: impossibile selezionare l'arma")
        return
    end

    if not canSend("high") then
        return
    end

    local data = buffer.create(3)
    buffer.writeu8(data, 0, EquipCfg.EventId)
    buffer.writeu8(data, 1, EquipCfg.Flag)
    buffer.writeu8(data, 2, SelectedTool)
    zap:FireServer(data, {})

    equipLastSentAt = os.clock()
    equipSentCount = equipSentCount + 1
end

-- testo per le etichette: stato della selezione dell'arma
local function toolsText()
    return string.format("Arma principale: slot %s | selezioni inviate %d | ultima %s | canale ZAP %s",
        tostring(SelectedTool), equipSentCount,
        equipLastSentAt > 0 and string.format("%.0fs fa", os.clock() - equipLastSentAt) or "mai",
        getZapRemote() and "trovato" or "NON TROVATO")
end

-- raffica di riselezioni per "seconds" secondi (se l'Auto EquipTools e' acceso)
local function startEquipBurst(seconds)
    equipBurstUntil = os.clock() + seconds
    if equipBurstRunning or not EquipOn then
        return
    end
    equipBurstRunning = true
    task.spawn(function()
        while EquipOn and os.clock() < equipBurstUntil do
            pcall(fireEquip)
            task.wait(0.12)
        end
        equipBurstRunning = false
    end)
end

-- "firma" della trasformazione: cambia quando uno dei due oggetti compare, sparisce o cambia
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

task.spawn(function()
    local lastSignature = nil
    while true do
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

Toggles["AutoEquipTools"] = CombatTab:CreateToggle({
    Name = "Auto EquipTools (arma principale)",
    CurrentValue = false,
    Flag = "AutoEquipTools",
    Callback = function(Value)
        EquipOn = Value
        if Value then
            startLoop("AutoEquipTools", function()
                return (os.clock() < equipBurstUntil) and 0.15 or 1
            end, fireEquip)
        else
            stopLoop("AutoEquipTools")
        end
    end,
})

-- ==================== AUTO FUSIONE (sempre attiva) + KAIOKEN (click) ====================
-- SkillId e nomi dei buff si cambiano dalla scheda Avanzate.
local Cfg = {
    Fusion = {
        SkillId = "9",              -- SkillId della Fusione (dal remote spy)
        Toggle = true,              -- la fusione manda anche il campo Toggle = true
        Buff = "FusionBuff",        -- Status > Buffs > FusionBuff
    },
    Kaioken = {
        SkillId = "8",              -- SkillId del Kaioken (nessun campo Toggle)
        Buff = "TechniqueBuff",     -- Status > Buffs > TechniqueBuff ("" = solo cooldown)
        Cooldown = 0.1,             -- secondi di attesa dopo ogni click
    },
}

-- ---------- FUSIONE ----------
-- E' un interruttore on/off: viene lanciata SOLO quando il buff non c'e'
-- (anche dopo morte/respawn e a fine raid).
-- Sicurezza: se da quando hai acceso il toggle il buff non e' MAI comparso e per 3
-- volte in combattimento la skill non lo fa apparire, SkillId o nome buff sono
-- sbagliati e il toggle si spegne (altrimenti accenderebbe/spegnerebbe la fusione
-- a ripetizione). Appena il buff e' stato visto una volta, il toggle NON si spegne
-- piu': se la fusione manca (fine raid, schermata ricompense, respawn) riprova con
-- pause sempre piu' lunghe, fino a 10 secondi.
local FusionToggle = nil
local fusionMisses = 0          -- tentativi consecutivi senza buff (decide la pausa)
local fusionCombatMisses = 0    -- tentativi falliti in combattimento prima della prima conferma
local fusionConfirmed = false   -- il buff e' comparso almeno una volta dopo l'accensione

local function stopFusion(title, content)
    stopLoop("AutoFusion")
    pcall(function()
        Rayfield:Notify({ Title = title, Content = content, Duration = 6 })
    end)
    if FusionToggle then
        FusionToggle:Set(false)
    end
end

local function fusionStep()
    if Cfg.Fusion.Buff == "" then
        stopFusion("Auto Fusione", "Inserisci il nome del buff (scheda Avanzate): serve per sapere se la fusione è già attiva.")
        return
    end

    local char = getCharacter()
    if not char then
        return
    end

    if hasBuff(char, Cfg.Fusion.Buff) then
        fusionMisses = 0
        return
    end

    -- il gioco rifiuta la fusione se stai gia' lanciando un'altra skill: aspetta il suo turno
    -- (con la precedenza sulla rotazione) e poi la lancia. Il toggle non si spegne mai da solo:
    -- se il buff non compare riprova con pause sempre piu' lunghe, fino a 10 secondi.
    castWithPriority(function()
        return fireSkill(Cfg.Fusion.SkillId, Cfg.Fusion.Toggle, nil, "high")
    end)
    fusionMisses = fusionMisses + 1
    task.wait(math.min(2 * fusionMisses, 10))
end

FusionToggle = CombatTab:CreateToggle({
    Name = "Auto Fusione (sempre attiva)",
    CurrentValue = false,
    Flag = "AutoFusion",
    Callback = function(Value)
        if Value then
            fusionMisses = 0
            fusionCombatMisses = 0
            fusionConfirmed = false
            startLoop("AutoFusion", 0.5, fusionStep)
        else
            stopLoop("AutoFusion")
        end
    end,
})
Toggles["AutoFusion"] = FusionToggle

-- ---------- KAIOKEN ----------
-- Dopo un click aspetta "Cooldown" secondi; se il buff non compare (tecnica ancora in
-- cooldown nel gioco) raddoppia l'attesa a ogni tentativo, fino a 1 secondo, cosi' non
-- manda 10 click al secondo a vuoto. Appena il buff compare riparte dall'attesa breve.
-- Con il nome del buff vuoto usa sempre e solo il cooldown.
local kaiokenMisses = 0

local function kaiokenStep()
    local char = getCharacter()
    if not char then
        return
    end

    local buff = Cfg.Kaioken.Buff
    if buff ~= "" and hasBuff(char, buff) then
        kaiokenMisses = 0
        return
    end

    -- passa dallo stesso gestore delle altre skill: aspetta che il personaggio sia libero
    castWithPriority(function()
        return fireSkill(Cfg.Kaioken.SkillId, false, nil, "high")
    end)

    if buff == "" then
        task.wait(Cfg.Kaioken.Cooldown)
        return
    end

    kaiokenMisses = kaiokenMisses + 1
    task.wait(math.min(Cfg.Kaioken.Cooldown * 2 ^ (kaiokenMisses - 1), 1))
end

loopToggle(CombatTab, "Auto Kaioken (click)", "AutoKaioken", 0.1, kaiokenStep)

CombatTab:CreateSection("Lock sul boss")

-- ==================== AUTO LOCK ATOM ====================
-- Due modi, NON usarli insieme (accendendone uno l'altro si spegne da solo):
--  1) TASTO DEL GIOCO: preme il tasto di lock (default Q) al posto tuo.
--  2) REMOTE (scheda Avanzate): dice solo al server che sei agganciato
--     (Status.LockedOn diventa Atom Max) ma non fa comparire il lock visivo.
local LockToggleRemote = nil
local LockToggleKey = nil

-- ---------- 1) tasto del gioco ----------
local LockKeyCfg = {
    Key = "Q",         -- tasto di lock del gioco (si cambia dalla scheda Avanzate)
    Retry = 1.5,       -- secondi tra un tentativo e l'altro
}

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
        pcall(function()
            Rayfield:Notify({
                Title = "Auto Lock (tasto)",
                Content = "Scrivi nella scheda Avanzate il tasto che usi per agganciare.",
                Duration = 6,
            })
        end)
        if LockToggleKey then
            LockToggleKey:Set(false)
        end
        return
    end

    local atom = getAtomMax()
    local hum = atom and atom:FindFirstChildOfClass("Humanoid")
    if not atom or (hum and hum.Health <= 0) then
        return
    end

    local char = getCharacter()
    local lockedOn = char and resolve(char, "Status", "LockedOn")
    local lockedOnBoss = false
    if lockedOn then
        local value = lockedOn.Value
        lockedOnBoss = (value == atom or value == atom.Name)
    end

    -- FASE BOLLA: il lock sul boss va tolto e messo sui mob; se ne occupa "Auto Bolla". Qui durante la
    -- bolla non si fa niente. Appena i mob sono morti la bolla finisce e il lock sul boss torna da solo.
    if Bubble.active and BubbleCfg.ReleaseLock then
        return
    end

    -- gia' agganciato al boss: non premere (il tasto potrebbe togliere il lock)
    if lockedOnBoss then
        return
    end

    pressLockKey()
    task.wait(LockKeyCfg.Retry)
end, function()
    if LockToggleRemote then
        LockToggleRemote:Set(false)
    end
end)

-- ---------- 2) remote ----------
-- Lancia LockedOnChanged solo quando serve: Atom Max e' un'istanza nuova, il personaggio
-- e' rinato, oppure e' passato il tempo di rinnovo.
local LockCfg = {
    Refresh = 0.1, -- secondi tra un rinnovo e l'altro (0 = solo quando cambia il bersaglio)
}

local lockedAtom = nil
local lockedChar = nil
local lockedAt = 0

AdvTab:CreateSection("Lock remote (solo server)")

LockToggleRemote = loopToggle(AdvTab, "Auto Lock Boss (remote, solo server)", "AutoLockAtom", 0.1, function()
    local atom = getAtomMax()
    local hum = atom and atom:FindFirstChildOfClass("Humanoid")

    -- niente Atom Max (o gia' morto): azzera lo stato, cosi' al prossimo si riaggancia
    if not atom or (hum and hum.Health <= 0) then
        lockedAtom = nil
        return
    end

    local char = getCharacter()
    if not char then
        return
    end

    local now = os.clock()
    local changed = atom ~= lockedAtom or char ~= lockedChar
    if not changed and (LockCfg.Refresh <= 0 or now - lockedAt < LockCfg.Refresh) then
        return
    end

    local remote = getRemote("SkillManager", "RE", "LockedOnChanged")
    if not remote then
        return
    end

    if not canSend("high") then
        return
    end

    remote:FireServer(atom)
    lockedAtom = atom
    lockedChar = char
    lockedAt = now
end, function()
    if LockToggleKey then
        LockToggleKey:Set(false)
    end
end)

-- ==================== CAMERA SUL BOSS (lock visivo di ripiego) ====================
-- Finche' e' acceso e Atom Max e' vivo, la camera guarda il boss a ogni frame
-- (la posizione della camera resta quella normale, cambia solo la direzione).
-- Non manda nessun remote. Mentre e' acceso non puoi girare la camera a mano.
local CAMERA_LOCK_NAME = "AutoAtomMaxCameraLock"

Toggles["CameraLockBoss"] = CombatTab:CreateToggle({
    Name = "Camera sul boss (lock visivo)",
    CurrentValue = false,
    Flag = "CameraLockBoss",
    Callback = function(Value)
        -- toglie un eventuale collegamento precedente (l'errore se non esiste e' normale)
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

            -- durante la bolla la camera guarda il mob piu' vicino invece del boss
            local lookPoint = root.Position
            if Bubble.active and BubbleCfg.ReleaseLock then
                if not Bubble.mobPos then
                    return
                end
                lookPoint = Bubble.mobPos
            end

            camera.CFrame = CFrame.new(camera.CFrame.Position, lookPoint)
        end)
    end,
})

-- ==================== AUTO BOLLA (lock e Energy Blast sui mob) ====================
-- Quando compare la fase bolla (circa a meta' vita il boss e' invulnerabile e spawnano due mob):
--   1) se sei agganciato al boss, toglie il lock premendo il tasto di lock (al massimo 3 tentativi);
--   2) aggancia il mob piu' vicino (remote LockedOnChanged, lo stesso che usa il gioco) e, quando
--      muore, il successivo;
--   3) manda Energy Blast sul mob piu' vicino ogni 0.4 secondi (li uccide in un colpo).
-- Finita la bolla il lock sul boss lo rimette "Auto Lock Boss (tasto del gioco)".
local bubbleUnlockAttempts = 0
local bubbleLastUnlockAt = 0
local bubbleLastLockAt = 0

local function bubbleLockStep()
    local boss = getAtomMax()
    local char = getCharacter()
    local lockedOn = char and resolve(char, "Status", "LockedOn")
    local value = lockedOn and lockedOn.Value
    local now = os.clock()

    -- 1) lock ancora sul boss: toglilo con il tasto (tentativi a distanza di 1.2 secondi)
    if boss and value == boss and bubbleUnlockAttempts < 3 then
        if now - bubbleLastUnlockAt >= 1.2 then
            bubbleLastUnlockAt = now
            bubbleUnlockAttempts = bubbleUnlockAttempts + 1
            pressLockKey()
        end
        return
    end

    -- 2) aggancia il mob piu' vicino (e il successivo quando il primo muore)
    local mob = Bubble.mobModel
    if mob and value ~= mob and now - bubbleLastLockAt >= 0.4 then
        local remote = getRemote("SkillManager", "RE", "LockedOnChanged")
        if remote and canSend("high") then
            bubbleLastLockAt = now
            remote:FireServer(mob)
        end
    end
end

loopToggle(CombatTab, "Auto Bolla (lock e Energy Blast sui mob)", "AutoBubble", 0.1, function()
    if not Bubble.active then
        bubbleUnlockAttempts = 0
        return
    end

    local root = getRoot()
    if not root then
        return
    end

    if BubbleCfg.ReleaseLock then
        bubbleLockStep()
    end
    bubbleStep(root)
end)

-- =====================================================================
--  SCHEDA RAID
-- =====================================================================
RaidTab:CreateSection("Avvio e fine raid")

-- ==================== AUTO STARTDUNGEON ATOM MAX ====================
-- Parte quando Atom Max e' a vita piena, aspetta che muoia, poi dopo 2.8s avvia il dungeon.
loopToggle(RaidTab, "Auto StartDungeon (boss)", "AutoStartDungeonAtomMax", 0.2, function(isActive)
    local atom = getAtomMax()
    local hum = atom and atom:FindFirstChildOfClass("Humanoid")

    if not hum or hum.MaxHealth <= 0 or hum.Health < hum.MaxHealth then
        return
    end

    while isActive() and hum.Parent and hum.Health > 0 do
        task.wait(0.2)
    end

    if not isActive() then
        return
    end

    task.wait(2.8)

    if not isActive() then
        return
    end

    local remote = getRemote("DungeonLobbyService", "RF", "StartDungeon")
    if remote then
        remote:InvokeServer()
    end
end)

-- ==================== PULSANTI DELL'INTERFACCIA (spunta / Play Again / Start) ====================
-- Percorsi a partire da LocalPlayer.PlayerGui.MainGui. Si clicca solo se il
-- pulsante e' davvero visibile (tutti i genitori visibili), cosi' non parte
-- nulla mentre la schermata e' chiusa.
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

-- Clicca un pulsante: prima i suoi segnali (firesignal), poi, come ripiego,
-- un click reale al centro dell'elemento.
local function clickGui(target)
    if not target:IsA("GuiObject") then
        return false
    end

    local button = target:IsA("GuiButton") and target or target:FindFirstChildWhichIsA("GuiButton", true)

    if button and type(firesignal) == "function" then
        if type(getconnections) == "function" then
            -- scatta il primo segnale che ha davvero un collegamento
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
        local position = target.AbsolutePosition
        local size = target.AbsoluteSize
        local screenGui = target:FindFirstAncestorWhichIsA("ScreenGui")
        local insetY = 0
        if not (screenGui and screenGui.IgnoreGuiInset) then
            insetY = GuiService:GetGuiInset().Y
        end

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

-- Spunta delle ricompense (Rewards Collected)
local function findRewardCheck()
    return resolve(getMainGui(), "Frame", "Dungeon", "CenterFrame", "RewardFrame", "Frame", "ImageButton")
end

-- Play Again: dentro Dungeon.Frame ci sono due TextButton con lo stesso nome,
-- quindi lo riconosce dal testo ("Play Again").
local function findPlayAgain()
    local frame = resolve(getMainGui(), "Frame", "Dungeon", "Frame")
    if not frame then
        return nil
    end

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

    -- se nessun pulsante ha un testo leggibile, usa il secondo (come in Explorer)
    if not anyText then
        return buttons[2]
    end

    return nil
end

-- Start della lobby del dungeon
local function findStart()
    return resolve(
        getMainGui(),
        "Frame", "Windows", "DungeonTeleporter", "Body", "DungeonPreview", "MapPanel", "Footer", "Start"
    )
end

local function buttonToggle(name, flag, interval, finder)
    loopToggle(RaidTab, name, flag, interval, function()
        local target = finder()
        if target and isGuiVisible(target) then
            clickGui(target)
        end
    end)
end

buttonToggle("Auto Spunta ricompense", "AutoRewardCheck", 0.5, findRewardCheck)
buttonToggle("Auto Play Again", "AutoPlayAgain", 1, findPlayAgain)
-- ==================== AUTO START DEL DUNGEON (sceglie mappa e difficolta') ====================
-- Quando la finestra DungeonTeleporter e' aperta clicca in ordine:
--   1) scheda "Dungeons"   2) la mappa   3) la difficolta'   4) Start ("Play Solo")
-- Ogni passo parte solo se il suo pulsante e' visibile. Mappa e difficolta' si cambiano
-- dalla scheda Avanzate (default: Unstable Grounds ed Easy).
-- NON apre la finestra: quella va aperta dal cerchio nel main world.
local DungeonCfg = {
    Map = "Droid Underground",
    Difficulty = "Hard",
}

local DUNGEON_STAGES = 4
local dungeonStage = 1
local dungeonStageSince = 0

local function getDungeonTargets()
    local window = resolve(getMainGui(), "Frame", "Windows", "DungeonTeleporter")
    local body = window and window:FindFirstChild("Body")
    if not window or not body then
        return nil, nil
    end

    return window, {
        resolve(body, "Lobbies", "TabPanel", "Tabs", "Dungeons"),
        resolve(body, "Lobbies", "TabPanel", "Container", "Dungeons", "Container", "Frame", "Frame", "ScrollingFrame", DungeonCfg.Map),
        resolve(body, "DungeonPreview", "MapPanel", "ScrollingFrame", "Difficulty", "Frame", DungeonCfg.Difficulty),
        resolve(body, "DungeonPreview", "MapPanel", "Footer", "Start"),
    }
end

loopToggle(RaidTab, "Auto Start (sceglie dungeon e difficoltà)", "AutoStartButton", 0.7, function()
    local window, targets = getDungeonTargets()
    if not window or not isGuiVisible(window) then
        dungeonStage = 1
        return
    end

    local target = targets[dungeonStage]
    if target and isGuiVisible(target) then
        clickGui(target)
        dungeonStageSince = os.clock()

        if dungeonStage >= DUNGEON_STAGES then
            -- Start premuto: ricomincia dall'inizio solo se la finestra resta aperta
            dungeonStage = 1
            task.wait(3)
        else
            dungeonStage = dungeonStage + 1
        end
    elseif dungeonStage > 1 and os.clock() - dungeonStageSince > 5 then
        -- il pulsante del passo non compare: riparte dalla scheda Dungeons
        dungeonStage = 1
    end
end)

-- ==================== AUTO ENTRA NEL CERCHIO (apre la finestra del dungeon) ====================
-- Nel main world la finestra DungeonTeleporter si apre da sola quando entri al centro della
-- piattaforma circolare. Il mondo e' fisso (cambia solo il punto in cui spawni), quindi basta
-- salvare UNA volta la posizione del centro:
--   1) vai al centro della piattaforma
--   2) premi "Salva posizione del cerchio" (la salva anche in un file, se l'executor lo permette)
-- Poi il toggle, se per 20 secondi di fila non c'e' un boss, non c'e' la schermata delle
-- ricompense e la finestra e' chiusa, ti porta al centro del cerchio (esce dall'alto e rientra,
-- cosi' l'ingresso nella piattaforma scatta davvero) e "Auto Start (sceglie dungeon e difficolta')"
-- fa il resto. Riprova al massimo una volta al minuto.
local CircleCfg = {
    File = "AutoAtomMax_circle.txt",
    Position = nil,       -- Vector3 del centro della piattaforma
    IdleSeconds = 20,     -- secondi di "inattivita'" prima di agire
    Cooldown = 60,        -- secondi minimi tra un tentativo e l'altro
}

local function toast(title, content)
    pcall(function()
        Rayfield:Notify({ Title = title, Content = content, Duration = 6 })
    end)
end

local function loadCirclePosition()
    if type(isfile) ~= "function" or type(readfile) ~= "function" then
        return
    end

    local ok, text = pcall(function()
        if isfile(CircleCfg.File) then
            return readfile(CircleCfg.File)
        end
    end)
    if not ok or type(text) ~= "string" then
        return
    end

    local x, y, z = string.match(text, "(-?[%d%.]+),(-?[%d%.]+),(-?[%d%.]+)")
    local nx, ny, nz = tonumber(x), tonumber(y), tonumber(z)
    if nx and ny and nz then
        CircleCfg.Position = Vector3.new(nx, ny, nz)
    end
end

loadCirclePosition()

local function dungeonWindowOpen()
    local window = resolve(getMainGui(), "Frame", "Windows", "DungeonTeleporter")
    return window ~= nil and isGuiVisible(window)
end

-- porta il personaggio al centro del cerchio e aspetta che si apra la finestra (fino a 3 tentativi)
local function enterCircle()
    local position = CircleCfg.Position
    if not position then
        return false
    end

    for _ = 1, 3 do
        local root = getRoot()
        if not root then
            return false
        end

        root.CFrame = CFrame.new(position + Vector3.new(0, 30, 0))
        root.AssemblyLinearVelocity = Vector3.zero
        task.wait(0.6)

        root = getRoot()
        if not root then
            return false
        end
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

-- true se NON bisogna intervenire: boss presente, schermata ricompense visibile o finestra gia' aperta
local function circleBusy()
    if getAtomMax() then
        return true
    end

    local check = findRewardCheck()
    if check and isGuiVisible(check) then
        return true
    end

    return dungeonWindowOpen()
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

        toast("Cerchio", saved and "Posizione salvata (anche su file)."
            or "Posizione salvata solo finché lo script resta aperto: l'executor non permette di scrivere file.")
    end,
})

RaidTab:CreateButton({
    Name = "Vai al cerchio adesso (test)",
    Callback = function()
        if not CircleCfg.Position then
            toast("Cerchio", "Prima salva la posizione: vai al centro e premi 'Salva posizione del cerchio'.")
            return
        end
        task.spawn(function()
            local opened = enterCircle()
            toast("Cerchio", opened and "Finestra del dungeon aperta." or "La finestra non si è aperta: posizione sbagliata?")
        end)
    end,
})

local circleIdleSince = nil
local circleLastTry = -math.huge

loopToggle(RaidTab, "Auto entra nel cerchio (apre la finestra dungeon)", "AutoEnterCircle", 1, function()
    if not CircleCfg.Position or not getRoot() or circleBusy() then
        circleIdleSince = nil
        return
    end

    local now = os.clock()
    circleIdleSince = circleIdleSince or now

    if now - circleIdleSince < CircleCfg.IdleSeconds then
        return
    end
    if now - circleLastTry < CircleCfg.Cooldown then
        return
    end

    circleLastTry = now
    enterCircle()
end, function()
    circleIdleSince = nil
    if not CircleCfg.Position then
        toast("Cerchio", "Manca la posizione: vai al centro della piattaforma e premi 'Salva posizione del cerchio'.")
    end
end)

-- ==================== AUTO NEXTAREA ====================
loopToggle(RaidTab, "Auto NextArea", "AutoNextArea", 0.2, function()
    if type(fireproximityprompt) ~= "function" then
        return
    end

    local nextArea = resolve(workspace, "Dungeon", "Stages", "0", "NextArea")
    local container = nextArea and nextArea:FindFirstChild("Container")
    if not container or not container:GetChildren()[4] then
        return
    end

    local prompt = resolve(nextArea, "Part", "Attachment", "ProximityPrompt")
    if prompt then
        fireproximityprompt(prompt)
    end
end)

-- ==================== CONTATORE GIRI: rilevamento ====================
-- Un giro viene contato quando la spunta delle ricompense compare a schermo
-- (funziona anche con "Auto Spunta ricompense" spento).
-- La spunta puo' restare visibile solo per un istante (Auto Spunta la clicca subito),
-- quindi non basta controllarla a intervalli: si ascoltano i cambi di visibilita' del
-- pulsante e di tutti i suoi genitori e in piu' si controlla a ogni frame.
-- Due conteggi a meno di 3 secondi di distanza valgono come lo stesso giro.
local LAP_DEBOUNCE = 3

local lapWasVisible = false
local lapLastCount = -math.huge
local lapWatched = nil
local lapConnections = {}

local function countLap()
    local now = os.clock()
    if now - lapLastCount < LAP_DEBOUNCE then
        return
    end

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

local function lapUnwatch()
    for _, connection in ipairs(lapConnections) do
        connection:Disconnect()
    end
    lapConnections = {}
    lapWatched = nil
end

local function lapWatch(button)
    lapUnwatch()
    lapWatched = button
    lapWasVisible = false

    if not button then
        return
    end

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

local lapNextResolve = 0

RunService.Heartbeat:Connect(function()
    pcall(function()
        -- finche' il pulsante e' agganciato non serve cercarlo di nuovo a ogni frame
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

-- aggiorna il testo del contatore ogni secondo
task.spawn(function()
    local lastText = ""
    local lastNetText = ""
    local prevSent, prevSkipped = rateSent, rateSkipped

    while true do
        pcall(function()
            local text = statsText()
            if text ~= lastText then
                lastText = text
                StatsLabel:Set(text)
            end

            -- chiamate delle skill al secondo: inviate e saltate dal limite
            local sent, skipped = rateSent - prevSent, rateSkipped - prevSkipped
            prevSent, prevSkipped = rateSent, rateSkipped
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

-- =====================================================================
--  SCHEDA EXTRA: ANTI-AFK E MODALITA' RISPARMIO
-- =====================================================================
ExtraTab:CreateSection("Anti-AFK")

-- Quando Roblox segnala che sei inattivo (evento Idled), simula un piccolo input
-- cosi' non vieni buttato fuori per inattivita'.
local okVirtualUser, VirtualUser = pcall(function()
    return game:GetService("VirtualUser")
end)
if not okVirtualUser then
    VirtualUser = nil
end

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

        if not Value then
            return
        end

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

-- Grafica minima: qualita' al livello piu' basso, niente ombre, effetti post-process,
-- particelle, scie e raggi spenti (anche quelli che compaiono dopo), limite agli FPS.
-- Quando lo spegni rimette tutto com'era.
local Eco = {
    Active = false,
    Quality = nil,
    Shadows = nil,
    Decoration = nil,
    Fps = nil,
    FpsLimit = 30,
    Changed = {},      -- effetti che erano accesi e che ho spento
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
        if not Eco.Active then
            return
        end
        pcall(dimEffect, inst)
        count = count + 1
        if count % 400 == 0 then
            task.wait()
        end
    end
end

local function ecoOn()
    if Eco.Active then
        return
    end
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
        if Eco.Active then
            pcall(dimEffect, inst)
        end
    end))
    table.insert(Eco.Connections, Lighting.DescendantAdded:Connect(function(inst)
        if Eco.Active then
            pcall(dimEffect, inst)
        end
    end))

    task.spawn(function()
        scanEffects(Lighting)
        scanEffects(workspace)
    end)
end

local function ecoOff()
    if not Eco.Active then
        return
    end
    Eco.Active = false

    for _, connection in ipairs(Eco.Connections) do
        connection:Disconnect()
    end
    Eco.Connections = {}

    for _, inst in ipairs(Eco.Changed) do
        if inst.Parent then
            pcall(function()
                inst.Enabled = true
            end)
        end
    end
    Eco.Changed = {}

    pcall(function()
        if Eco.Quality ~= nil then
            settings().Rendering.QualityLevel = Eco.Quality
        end
    end)
    pcall(function()
        if Eco.Shadows ~= nil then
            Lighting.GlobalShadows = Eco.Shadows
        end
    end)
    pcall(function()
        if Eco.Decoration ~= nil then
            workspace.Terrain.Decoration = Eco.Decoration
        end
    end)
    pcall(function()
        if type(setfpscap) == "function" and Eco.Fps then
            setfpscap(Eco.Fps)
        end
    end)
end

Toggles["EcoMode"] = ExtraTab:CreateToggle({
    Name = "Grafica minima (effetti, ombre, FPS)",
    CurrentValue = false,
    Flag = "EcoMode",
    Callback = function(Value)
        if Value then
            ecoOn()
        else
            ecoOff()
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
            if Eco.Active and type(setfpscap) == "function" then
                pcall(setfpscap, n)
            end
        end
    end,
})

-- Spegne del tutto il rendering 3D: lo schermo del gioco diventa nero ma lo script
-- e questa finestra continuano a funzionare. Consuma molto meno.
ExtraTab:CreateToggle({
    Name = "Schermo nero (rendering 3D spento)",
    CurrentValue = false,
    Flag = "BlackScreen",
    Callback = function(Value)
        local ok = pcall(function()
            RunService:Set3dRenderingEnabled(not Value)
        end)
        if not ok then
            pcall(function()
                Rayfield:Notify({
                    Title = "Schermo nero",
                    Content = "Il tuo executor non permette di spegnere il rendering 3D.",
                    Duration = 6,
                })
            end)
        end
    end,
})

ExtraTab:CreateSection("Rientro automatico")

-- Se la connessione si interrompe (disconnessione, kick, errore di rete) rientra da solo
-- nel gioco. Per far ripartire anche lo script dopo il rientro servono DUE cose:
--   * un executor che supporta queue_on_teleport, readfile, writefile e isfile
--   * una copia dello script salvata con il nome indicato qui sotto (default
--     AutoAtomMax.lua) nella cartella "workspace" dell'executor
-- Se manca una delle due il rientro funziona lo stesso, ma lo script va rilanciato a mano
-- (oppure mettilo nella cartella "autoexec" dell'executor, se ce l'ha).
-- Prima di rientrare salva un file con lo stato di FARM COMPLETO: al riavvio, se e' stato
-- scritto da meno di 10 minuti, riaccende da solo FARM COMPLETO e il rientro automatico.
-- Il rientro porta SEMPRE nel main world (un server qualsiasi), mai nel server del dungeon
-- in cui eri: serve il PlaceId del main world, che si salva UNA volta con il pulsante
-- "Salva questo posto come main world" premuto mentre sei nel main world.
local TeleportService = game:GetService("TeleportService")
local CoreGui = game:GetService("CoreGui")

local Rejoin = {
    Enabled = false,
    Delay = 5,                        -- secondi di attesa dopo la disconnessione
    Retry = 15,                       -- secondi tra un tentativo di rientro e l'altro
    MaxAttempts = 10,
    ScriptFile = "AutoGreatDroid.lua", -- copia dello script nella cartella workspace dell'executor
    StateFile = "AutoGreatDroid_resume.txt",
    MainPlaceFile = "AutoAtomMax_mainplace.txt",
    MainPlaceId = nil,                -- PlaceId del main world (si salva con il pulsante nella scheda Extra)
    Rejoining = false,
    Queued = false,
}

local function canUseFiles()
    return type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
end

local function getQueueFunction()
    return queue_on_teleport
        or (syn and syn.queue_on_teleport)
        or (fluxus and fluxus.queue_on_teleport)
end

-- mette in coda lo script da rilanciare dopo il teletrasporto (una volta sola)
local function queueScript()
    if Rejoin.Queued then
        return true
    end

    local queue = getQueueFunction()
    if type(queue) ~= "function" then
        return false, "queue_on_teleport non supportato dall'executor"
    end
    if not canUseFiles() then
        return false, "readfile/writefile/isfile non supportati dall'executor"
    end
    if not isfile(Rejoin.ScriptFile) then
        return false, "file " .. Rejoin.ScriptFile .. " non trovato nella cartella workspace"
    end

    local ok = pcall(queue, string.format("loadstring(readfile(%q))()", Rejoin.ScriptFile))
    if ok then
        Rejoin.Queued = true
        return true
    end
    return false, "queue_on_teleport ha dato errore"
end

local function saveResume()
    if not canUseFiles() then
        return
    end
    pcall(function()
        writefile(Rejoin.StateFile, string.format("time=%d\nfarm=%d\nrejoin=1", os.time(), FarmEnabled and 1 or 0))
    end)
end

local function loadResume()
    if not canUseFiles() or not isfile(Rejoin.StateFile) then
        return nil
    end

    local ok, text = pcall(readfile, Rejoin.StateFile)
    if type(delfile) == "function" then
        pcall(delfile, Rejoin.StateFile)
    end
    if not ok or type(text) ~= "string" then
        return nil
    end

    local savedAt = tonumber(string.match(text, "time=(%d+)"))
    if not savedAt or os.time() - savedAt > 600 then
        return nil
    end

    return {
        farm = string.match(text, "farm=(%d)") == "1",
        rejoin = string.match(text, "rejoin=(%d)") == "1",
    }
end

local function loadMainPlace()
    if not canUseFiles() or not isfile(Rejoin.MainPlaceFile) then
        return
    end

    local ok, text = pcall(readfile, Rejoin.MainPlaceFile)
    local id = ok and type(text) == "string" and tonumber(string.match(text, "%d+"))
    if id and id > 0 then
        Rejoin.MainPlaceId = id
    end
end

loadMainPlace()

local function doRejoin()
    if Rejoin.Rejoining then
        return
    end
    Rejoin.Rejoining = true

    saveResume()
    task.wait(Rejoin.Delay)

    local queued, reason = queueScript()
    if not queued then
        warn("[Auto Atom Max] Rientro: lo script non ripartira' da solo dopo il rientro (" .. tostring(reason) .. ")")
    end

    -- rientra SEMPRE nel main world (un server qualsiasi del posto salvato), mai nel server del dungeon.
    -- Se il PlaceId del main world non e' stato salvato usa quello del posto in cui sei adesso.
    local targetPlace = Rejoin.MainPlaceId or game.PlaceId
    for _ = 1, Rejoin.MaxAttempts do
        pcall(function()
            TeleportService:Teleport(targetPlace, LocalPlayer)
        end)
        task.wait(Rejoin.Retry)
    end

    Rejoin.Rejoining = false
end

local function onDisconnected(reason)
    if not Rejoin.Enabled then
        return
    end
    warn("[Auto Atom Max] Disconnessione rilevata: " .. tostring(reason))
    task.spawn(doRejoin)
end

-- 1) messaggio di errore di Roblox (disconnessione, kick, errore di rete)
GuiService.ErrorMessageChanged:Connect(function()
    local message = GuiService:GetErrorMessage()
    if message and message ~= "" then
        onDisconnected(message)
    end
end)

-- 2) finestra di errore (ErrorPrompt) che compare nell'interfaccia di Roblox
task.spawn(function()
    pcall(function()
        local promptGui = CoreGui:WaitForChild("RobloxPromptGui", 30)
        local overlay = promptGui and promptGui:WaitForChild("promptOverlay", 30)
        if overlay then
            overlay.ChildAdded:Connect(function(child)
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
                pcall(function()
                    Rayfield:Notify({
                        Title = "Rientro automatico",
                        Content = "Il rientro funziona, ma lo script non ripartirà da solo: " .. tostring(reason),
                        Duration = 10,
                    })
                end)
            end

            if not Rejoin.MainPlaceId then
                toast("Rientro automatico", "Per rientrare nel main world, vai nel main world e premi 'Salva questo posto come main world'.")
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

        local saved = false
        if canUseFiles() then
            saved = pcall(writefile, Rejoin.MainPlaceFile, tostring(game.PlaceId))
        end

        toast("Rientro automatico", saved and ("Main world salvato: PlaceId " .. game.PlaceId .. " (anche su file).")
            or ("Main world impostato (PlaceId " .. game.PlaceId .. ") solo finché lo script resta aperto."))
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

-- Dopo un rientro: se il file di stato e' recente, riaccende il rientro automatico e FARM COMPLETO
task.spawn(function()
    local resume = loadResume()
    if not resume then
        return
    end

    for _ = 1, 30 do
        if getCharacter() then
            break
        end
        task.wait(1)
    end
    task.wait(5)

    if resume.rejoin then
        pcall(function()
            RejoinToggle:Set(true)
        end)
    end
    if resume.farm then
        pcall(function()
            FarmToggle:Set(true)
        end)
    end
end)

-- =====================================================================
--  SCHEDA AVANZATE: SkillId, intervalli, buff, tasto di lock
-- =====================================================================
AdvTab:CreateSection("Drain")

AdvTab:CreateToggle({
    Name = "Drain - mira sul boss",
    CurrentValue = true,
    Flag = "DrainAimAtBoss",
    Callback = function(Value)
        DrainCfg.AimAtBoss = Value
    end,
})

AdvTab:CreateInput({
    Name = "Drain - intervallo (secondi)",
    CurrentValue = tostring(DrainCfg.Interval),
    PlaceholderText = "es. 0.1",
    RemoveTextAfterFocusLost = false,
    Flag = "DrainInterval",
    Callback = function(Text)
        local n = tonumber(Text)
        if n and n >= 0.05 then
            DrainCfg.Interval = n
        end
    end,
})

AdvTab:CreateSection("Fusione")

AdvTab:CreateInput({
    Name = "Fusione - SkillId",
    CurrentValue = Cfg.Fusion.SkillId,
    PlaceholderText = "es. 9",
    RemoveTextAfterFocusLost = false,
    Flag = "FusionSkillId",
    Callback = function(Text)
        if Text ~= "" then
            Cfg.Fusion.SkillId = Text
        end
    end,
})

AdvTab:CreateInput({
    Name = "Fusione - nome buff",
    CurrentValue = Cfg.Fusion.Buff,
    PlaceholderText = "nome oggetto nel personaggio",
    RemoveTextAfterFocusLost = false,
    Flag = "FusionBuffName",
    Callback = function(Text)
        Cfg.Fusion.Buff = Text
    end,
})

AdvTab:CreateSection("Kaioken")

AdvTab:CreateInput({
    Name = "Kaioken - SkillId",
    CurrentValue = Cfg.Kaioken.SkillId,
    PlaceholderText = "es. 8",
    RemoveTextAfterFocusLost = false,
    Flag = "KaiokenSkillId",
    Callback = function(Text)
        if Text ~= "" then
            Cfg.Kaioken.SkillId = Text
        end
    end,
})

AdvTab:CreateInput({
    Name = "Kaioken - nome buff (vuoto = solo cooldown)",
    CurrentValue = Cfg.Kaioken.Buff,
    PlaceholderText = "nome oggetto nel personaggio",
    RemoveTextAfterFocusLost = false,
    Flag = "KaiokenBuffName",
    Callback = function(Text)
        Cfg.Kaioken.Buff = Text
    end,
})

AdvTab:CreateInput({
    Name = "Kaioken - cooldown click (secondi)",
    CurrentValue = tostring(Cfg.Kaioken.Cooldown),
    PlaceholderText = "es. 0.1",
    RemoveTextAfterFocusLost = false,
    Flag = "KaiokenCooldown",
    Callback = function(Text)
        local n = tonumber(Text)
        if n and n >= 0.05 then
            Cfg.Kaioken.Cooldown = n
        end
    end,
})

AdvTab:CreateSection("Lock")

AdvTab:CreateInput({
    Name = "Lock - tasto del gioco",
    CurrentValue = LockKeyCfg.Key,
    PlaceholderText = "es. Q, Tab, MouseMiddle",
    RemoveTextAfterFocusLost = false,
    Flag = "LockGameKey",
    Callback = function(Text)
        LockKeyCfg.Key = (Text or ""):gsub("%s", "")
    end,
})

AdvTab:CreateInput({
    Name = "Lock remote - rinnovo (secondi, 0 = solo al cambio bersaglio)",
    CurrentValue = tostring(LockCfg.Refresh),
    PlaceholderText = "es. 0.1",
    RemoveTextAfterFocusLost = false,
    Flag = "LockRefresh",
    Callback = function(Text)
        local n = tonumber(Text)
        if n and n >= 0 then
            LockCfg.Refresh = n
        end
    end,
})

AdvTab:CreateSection("Dungeon (scelta automatica)")

AdvTab:CreateInput({
    Name = "Dungeon - nome della mappa",
    CurrentValue = DungeonCfg.Map,
    PlaceholderText = "es. Droid Underground",
    RemoveTextAfterFocusLost = false,
    Flag = "DungeonMapName",
    Callback = function(Text)
        if Text ~= "" then
            DungeonCfg.Map = Text
        end
    end,
})

AdvTab:CreateInput({
    Name = "Dungeon - difficoltà (Easy, Normal, Hard, Hell)",
    CurrentValue = DungeonCfg.Difficulty,
    PlaceholderText = "es. Hard",
    RemoveTextAfterFocusLost = false,
    Flag = "DungeonDifficulty",
    Callback = function(Text)
        if Text ~= "" then
            DungeonCfg.Difficulty = Text
        end
    end,
})

AdvTab:CreateInput({
    Name = "Cerchio - secondi di attesa prima di entrare",
    CurrentValue = tostring(CircleCfg.IdleSeconds),
    PlaceholderText = "es. 20",
    RemoveTextAfterFocusLost = false,
    Flag = "CircleIdleSeconds",
    Callback = function(Text)
        local n = tonumber(Text)
        if n and n >= 5 then
            CircleCfg.IdleSeconds = n
        end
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
            rateTokens = math.min(rateTokens, n)
        end
    end,
})

AdvTab:CreateToggle({
    Name = "Attacchi solo con boss presente",
    CurrentValue = true,
    Flag = "AttackOnlyWithBoss",
    Callback = function(Value)
        AttackCfg.OnlyWithBoss = Value
    end,
})

AdvTab:CreateSection("Boss")

AdvTab:CreateInput({
    Name = "Boss - nome (dentro World Mobs > Event Mobs)",
    CurrentValue = BossCfg.Name,
    PlaceholderText = "es. Great Droid",
    RemoveTextAfterFocusLost = false,
    Flag = "BossName",
    Callback = function(Text)
        if Text ~= "" then
            BossCfg.Name = Text
        end
    end,
})

AdvTab:CreateInput({
    Name = "Godmode - altezza sopra il boss",
    CurrentValue = tostring(HEIGHT_ABOVE),
    PlaceholderText = "es. 14",
    RemoveTextAfterFocusLost = false,
    Flag = "GodHeight",
    Callback = function(Text)
        local n = tonumber(Text)
        if n and n >= 0 then
            HEIGHT_ABOVE = n
        end
    end,
})

AdvTab:CreateToggle({
    Name = "Godmode - lancia anche la skill della pole",
    CurrentValue = GodCfg.PoleSkill,
    Flag = "GodPoleSkill",
    Callback = function(Value)
        GodCfg.PoleSkill = Value
    end,
})

AdvTab:CreateSection("Drain (solo con poca vita)")

AdvTab:CreateToggle({
    Name = "Drain - solo se la vita scende sotto la soglia",
    CurrentValue = DrainCfg.OnlyWhenLowHp,
    Flag = "DrainOnlyLowHp",
    Callback = function(Value)
        DrainCfg.OnlyWhenLowHp = Value
    end,
})

AdvTab:CreateInput({
    Name = "Drain - soglia di vita",
    CurrentValue = tostring(DrainCfg.HpThreshold),
    PlaceholderText = "es. 80000",
    RemoveTextAfterFocusLost = false,
    Flag = "DrainHpThreshold",
    Callback = function(Text)
        local n = tonumber(Text)
        if n and n > 0 then
            DrainCfg.HpThreshold = n
        end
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
        if n and n >= 1 then
            MaxDmgCfg.OrbSlot = math.floor(n)
        end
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
        if n and n >= 1 then
            MaxDmgCfg.PoleSlot = math.floor(n)
        end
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
        if n and n >= 0 then
            MaxDmgCfg.GlobalGap = n
        end
    end,
})

for _, key in ipairs(MD_ORDER) do
    local cfg = MaxDmgCfg.Skills[key]

    AdvTab:CreateSection(cfg.Label)

    AdvTab:CreateToggle({
        Name = cfg.Label .. " - attiva",
        CurrentValue = cfg.Enabled,
        Flag = "MD_" .. key .. "_On",
        Callback = function(Value)
            cfg.Enabled = Value
        end,
    })

    AdvTab:CreateInput({
        Name = cfg.Label .. " - cooldown (secondi)",
        CurrentValue = tostring(cfg.Cooldown),
        PlaceholderText = "secondi",
        RemoveTextAfterFocusLost = false,
        Flag = "MD_" .. key .. "_Cooldown",
        Callback = function(Text)
            local n = tonumber(Text)
            if n and n >= 0.5 then
                cfg.Cooldown = n
            end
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
            if n and n >= 0 then
                cfg.Gap = n
            end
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
                if n and n >= 0 then
                    cfg.Hold = n
                end
            end,
        })
    end
end

-- =====================================================================
--  SCHEDA DEBUG: stato in tempo reale e registro degli eventi
-- =====================================================================
-- Serve a capire cosa succede quando qualcosa va storto (per esempio il personaggio che
-- finisce lontano dal boss). Aggiorna le etichette ogni 0.5 secondi, segnala i "salti" di
-- posizione (tuoi o del boss) e tiene un registro degli ultimi minuti, che si puo' copiare
-- negli appunti o salvare su file dai pulsanti in fondo alla scheda.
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
        if type(value) == "number" then
            return tostring(math.floor(value))
        end
        return "?"
    end

    local function valueOf(instance)
        if instance and type(instance.Value) == "number" then
            return whole(instance.Value)
        end
        return "?"
    end

    local function pushEvent(text)
        local line = string.format("[%s] %s", fmtTime(os.clock() - startTime), text)
        table.insert(events, 1, line)
        while #events > 4 do
            table.remove(events)
        end
        table.insert(logLines, line)
    end

    local prevMe, prevBoss = nil, nil
    local prevHasBoss, prevHasGround = nil, nil

    task.spawn(function()
        while true do
            pcall(function()
                local now = os.clock()
                local char = getCharacter()
                local root = getRoot()
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                local boss = getAtomMax()
                local bossRoot = boss and boss:FindFirstChild("HumanoidRootPart")
                local bossHum = boss and boss:FindFirstChildOfClass("Humanoid")

                -- io
                if root then
                    local zone = char and resolve(char, "Status", "DamageZone")
                    lblMe:Set(string.format("Io: pos (%s) | vita %s/%s | energia %s/%s | zona danno %s | slot attrezzo %s",
                        vec(root.Position),
                        hum and whole(hum.Health) or "?", hum and whole(hum.MaxHealth) or "?",
                        valueOf(char and resolve(char, "Status", "CurrentEnergy")),
                        valueOf(char and resolve(char, "Status", "MaxEnergy")),
                        zone and tostring(zone.Value) or "?",
                        tostring(equippedSlot)))
                else
                    lblMe:Set("Io: personaggio non trovato")
                end

                -- boss
                local distance = nil
                if boss then
                    local isModel = boss:IsA("Model")
                    local pivot = isModel and boss:GetPivot().Position or nil
                    local size = isModel and boss:GetExtentsSize().Magnitude or 0
                    distance = (root and bossRoot) and (root.Position - bossRoot.Position).Magnitude or nil
                    lblBoss:Set(string.format("Boss '%s': vita %s/%s | radice %s | distanza da me %s | radice-centro %s | grandezza %.0f | taglia radice %s",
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

                -- tutti i mob dell'evento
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

                -- pavimento sotto di me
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

                -- rotazione
                local rotation = {}
                for _, key in ipairs(MD_ORDER) do
                    local cfg = MaxDmgCfg.Skills[key]
                    local left = (mdNext[key] or 0) - now
                    local state = (not cfg.Enabled) and "OFF" or (left > 0 and string.format("tra %.0fs", left) or "pronta")
                    table.insert(rotation, cfg.Label .. " " .. state)
                end
                local rotText = "Rotazione: " .. table.concat(rotation, " | ")
                    .. " | ultima: " .. mdLastText
                    .. (mdLastAt > 0 and string.format(" (%.0fs fa)", now - mdLastAt) or "")
                    .. " | energia " .. valueOf(char and resolve(char, "Status", "CurrentEnergy"))
                    .. "/" .. valueOf(char and resolve(char, "Status", "MaxEnergy"))
                lblRot:Set(rotText)
                pcall(function()
                    FarmRotLabel:Set(rotText)
                end)

                -- fase bolla e stato delle skill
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
                    (castBusy or isCasting()) and "si" or "no")
                lblBubble:Set(bubbleText)
                pcall(function()
                    FarmBubbleLabel:Set(bubbleText)
                end)

                -- trasformazione e arma principale (anche nella scheda Farm)
                local transformText = "Trasformazione: " .. (char and transformSignature(char) or "?")
                    .. " | raffica di riselezioni: " .. (now < equipBurstUntil and "in corso" or "no")
                lblTransform:Set(transformText)
                pcall(function()
                    FarmTransformLabel:Set(transformText)
                end)

                local toolsLine = toolsText()
                pcall(function()
                    FarmToolsLabel:Set(toolsLine)
                end)

                -- eventi: salti di posizione, boss sparito/ricomparso, pavimento sparito/tornato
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

                -- una riga di registro a ogni campione (circa gli ultimi 3 minuti)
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
            toast("Debug", copied and ("Registro copiato (" .. #logLines .. " righe)") or "Appunti non supportati: usa il pulsante per salvare su file.")
        end,
    })

    DebugTab:CreateButton({
        Name = "Salva il registro su file (AutoGreatDroid_log.txt)",
        Callback = function()
            local saved = false
            if type(writefile) == "function" then
                saved = pcall(writefile, "AutoGreatDroid_log.txt", table.concat(logLines, "\n"))
            end
            toast("Debug", saved and "Registro salvato in AutoGreatDroid_log.txt (cartella workspace)." or "writefile non supportato dall'executor.")
        end,
    })
end

AdvTab:CreateSection("Range")

AdvTab:CreateToggle({
    Name = "Range - allarga anche la radice del boss (puo' causare bug)",
    CurrentValue = RangeCfg.ResizeRoot,
    Flag = "RangeResizeRoot",
    Callback = function(Value)
        RangeCfg.ResizeRoot = Value
    end,
})

AdvTab:CreateSection("Fase bolla (Energy Blast sui mob)")

AdvTab:CreateToggle({
    Name = "Bolla - manda Energy Blast sui mob",
    CurrentValue = BubbleCfg.Enabled,
    Flag = "BubbleEnabled",
    Callback = function(Value)
        BubbleCfg.Enabled = Value
    end,
})

AdvTab:CreateInput({
    Name = "Bolla - SkillId di Energy Blast",
    CurrentValue = BubbleCfg.SkillId,
    PlaceholderText = "es. 101",
    RemoveTextAfterFocusLost = false,
    Flag = "BubbleSkillId",
    Callback = function(Text)
        if Text ~= "" then
            BubbleCfg.SkillId = Text
        end
    end,
})

AdvTab:CreateInput({
    Name = "Bolla - cooldown di Energy Blast (secondi)",
    CurrentValue = tostring(BubbleCfg.Cooldown),
    PlaceholderText = "es. 0.4",
    RemoveTextAfterFocusLost = false,
    Flag = "BubbleCooldown",
    Callback = function(Text)
        local n = tonumber(Text)
        if n and n >= 0.1 then
            BubbleCfg.Cooldown = n
        end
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
        if n and n >= 0 then
            BeamCfg.Extend = n
        end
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
        if n and n >= 0 then
            GodCfg.BubbleHeight = n
        end
    end,
})

AdvTab:CreateToggle({
    Name = "Bolla - togli il lock e la camera dal boss, poi rimettili",
    CurrentValue = BubbleCfg.ReleaseLock,
    Flag = "BubbleReleaseLock",
    Callback = function(Value)
        BubbleCfg.ReleaseLock = Value
    end,
})

AdvTab:CreateSection("Arma principale (selezione dello slot)")

AdvTab:CreateInput({
    Name = "Selezione arma - numero dell'evento (da Cobalt)",
    CurrentValue = tostring(EquipCfg.EventId),
    PlaceholderText = "es. 27",
    RemoveTextAfterFocusLost = false,
    Flag = "EquipEventId",
    Callback = function(Text)
        local n = tonumber(Text)
        if n and n >= 0 and n <= 255 then
            EquipCfg.EventId = math.floor(n)
        end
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
        if n and n >= 0 and n <= 255 then
            EquipCfg.Flag = math.floor(n)
        end
    end,
})
]==]

local function notify(text)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title = "Installer Auto Great Droid",
            Text = text,
            Duration = 10,
        })
    end)
    print("[Installer] " .. text)
end

if type(writefile) ~= "function" or type(isfile) ~= "function" then
    notify("Il tuo executor non supporta writefile/isfile: impossibile salvare il file.")
else
    local ok, err = pcall(writefile, FILE_NAME, SOURCE)
    if ok and isfile(FILE_NAME) then
        notify("Fatto: salvato " .. FILE_NAME .. " (" .. #SOURCE .. " caratteri) nella cartella workspace.")
    else
        notify("Errore nel salvataggio: " .. tostring(err))
    end
end
