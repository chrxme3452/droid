-- =====================================================================
--  AUTO GREAT DROID - V23 (Delta-Safe)
--  Integrato: anti-blocco, salvataggio stato, resume cross-server,
--  CoreGui via gethui(), HAS_BUFFER per Delta.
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

-- =====================================================================
--  DELTA-SAFE: CoreGui via gethui() con fallback e validazione
-- =====================================================================
local CoreGui = nil
do
    pcall(function()
        if type(gethui) == "function" then
            CoreGui = gethui()
        end
    end)
    if not CoreGui then
        pcall(function()
            CoreGui = game:GetService("CoreGui")
        end)
    end
    if CoreGui then
        local ok = pcall(function()
            return CoreGui:FindFirstChild("PlayerGui") or CoreGui:GetChildren()
        end)
        if not ok then
            warn("[Auto Great Droid] CoreGui non accessibile, continuo senza.")
            CoreGui = nil
        end
    end
end

local LocalPlayer = Players.LocalPlayer

local VirtualInputManager = nil
pcall(function()
    VirtualInputManager = game:GetService("VirtualInputManager")
end)

local VirtualUser = nil
pcall(function()
    VirtualUser = game:GetService("VirtualUser")
end)

-- =====================================================================
--  DELTA-SAFE: buffer non è garantito su tutte le build
-- =====================================================================
local HAS_BUFFER = type(buffer) == "table"
if not HAS_BUFFER then
    warn("[Auto Great Droid] buffer non disponibile in questo executor: pacchetti ZAP (arma principale) NON funzioneranno.")
end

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

local Guard = { recent = {}, hits = {}, lastTrip = -math.huge, lastReport = "nessun intervento finora" }

local function note(text)
    local list = Guard.recent
    list[#list + 1] = { t = os.clock(), text = text }
    if #list > 40 then
        table.remove(list, 1)
    end
end

-- =====================================================================
--  Rayfield con fallback
-- =====================================================================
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
        warn("[Auto Great Droid] Verifica che Delta inietti e che game:HttpGet funzioni.")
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

-- =====================================================================
--  Configurazioni
-- =====================================================================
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
    SkillId = "108", Interval = 0.1, AimAtBoss = true,
    OnlyWhenLowHp = true, HpThreshold = 80000,
    floorTarget = nil, floorAt = 0,
}
local AttackCfg = { OnlyWithBoss = true }
local CastState = { busy = false, buffWaiting = 0, castingSince = nil }
local GodCfg = { HEIGHT_ABOVE = 7, SKILL_RANGE = 30, SKILL_INTERVAL = 0.1, PoleSkill = false, BubbleHeight = 20 }

local MaxDmgCfg = {
    OrbSlot = 1, PoleSlot = 2, EquipDelay = 0.25, GlobalGap = 0.1,
    Skills = {
        BigBang   = { Label = "Big Bang Attack",  Enabled = true, Cooldown = 15,  Gap = 0.3,  Hold = 0 },
        GalickGun = { Label = "Super Galick Gun", Enabled = true, Cooldown = 10,  Gap = 0.3,  Hold = 0 },
        DeathBeam = { Label = "Death Beam",       Enabled = true, Cooldown = 7.5, Gap = 0.15 },
    },
    Order = { "BigBang", "GalickGun", "DeathBeam" },
    next = {}, busyUntil = 0, lastText = "nessuna", lastAt = 0,
    nextBlast = 0, equippedSlot = nil, equippedChar = nil,
}
local BeamCfg = { Extend = 60 }

local BubbleCfg = {
    Enabled = true, ReleaseLock = true, SkillId = "101",
    Cooldown = 0.4, unlockAttempts = 0, lastUnlockAt = 0, lastLockAt = 0,
}

local EquipCfg = {
    SelectedTool = 2, EventId = 34, Flag = 1,
    File = "AutoGreatDroid_equip.txt", verified = false, version = "?",
    lockToasted = false, On = false, burstUntil = 0, burstRunning = false,
    lastSentAt = 0, sentCount = 0, lastModeBurst = 0,
}

local OrbCfg = {
    On = false, Mode = "deselect", OrbSlot = 3, Delay = 0.3,
    present = false, info = "in attesa", sentCount = 0, lastAt = 0,
}

local StuckCfg = {
    On = false, Level1 = 10, Level2 = 30, Level3 = 90,
    AllowLeave = true, AllowRejoin = true,
    lastProgress = 0, level = 0, episodes = 0,
    lastBossPos = nil, lastBossSeen = -math.huge, lastLaps = 0,
    lastRoot = nil, RetryAfter = 120,
    confirmPath = "", confirmText = "",
    snapshot = "nessun blocco rilevato finora",
    statusText = "Anti-blocco: in attesa dei dati...",
    uiSince = nil, leaveLog = "nessun tentativo di uscita finora",
}
local UiHelpers = {}
-- Funzione per trovare il pulsante Leave (dinamica)
local function findLeaveButton()
    local roots = {}
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if pg then table.insert(roots, pg) end
    if CoreGui then table.insert(roots, CoreGui) end

    for _, root in ipairs(roots) do
        for _, obj in ipairs(root:GetDescendants()) do
            if obj:IsA("GuiButton") and obj.Visible then
                local text = ""
                if obj:IsA("TextButton") then
                    text = obj.Text
                else
                    local lbl = obj:FindFirstChildWhichIsA("TextLabel", true)
                    if lbl then text = lbl.Text end
                end
                local lowerText = string.lower(text)
                local lowerName = string.lower(obj.Name)

                if string.find(lowerText, "leave", 1, true) or string.find(lowerName, "leave", 1, true)
                or string.find(lowerText, "exit", 1, true) or string.find(lowerName, "exit", 1, true) then
                    return obj
                end
            end
        end
    end
    return nil
end

-- Funzione tryLeave con click fisico alle coordinate del Confirm
local function tryLeave()
    local leaveButton = findLeaveButton()
    if not leaveButton then
        StuckCfg.leaveLog = "Leave NON trovato"
        warn("[Auto Great Droid] " .. StuckCfg.leaveLog)
        return false
    end

    -- 1. Clicca il pulsante Leave
    local clicked = false
    if type(firesignal) == "function" then
        pcall(function() firesignal(leaveButton.MouseButton1Click) end)
        clicked = true
    end
    if not clicked and VirtualInputManager then
        pcall(function()
            local p = leaveButton.AbsolutePosition
            local s = leaveButton.AbsoluteSize
            local sg = leaveButton:FindFirstAncestorWhichIsA("ScreenGui")
            local inset = (sg and sg.IgnoreGuiInset) and 0 or GuiService:GetGuiInset().Y
            local x, y = p.X + s.X / 2, p.Y + s.Y / 2 + inset
            VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 0)
            task.wait(0.05)
            VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 0)
        end)
    end

    -- 2. Aspetta che il popup si apra
    task.wait(1.5)
    StuckCfg.leaveLog = "Popup aperto. Simulo il click sul Confirm..."
    
    -- 3. Calcola la posizione del pulsante verde "Confirm" (in basso a sinistra rispetto al centro)
    local camera = workspace.CurrentCamera
    local size = camera and camera.ViewportSize or Vector2.new(1000, 600)
    local confirmX = size.X / 2 - 90
    local confirmY = size.Y / 2 + 120

    -- 4. Clicca fisicamente
    if VirtualUser then
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton1(Vector2.new(confirmX, confirmY))
            task.wait(0.1)
            VirtualUser:ClickButton1(Vector2.new(confirmX, confirmY))
        end)
    elseif VirtualInputManager then
        pcall(function()
            VirtualInputManager:SendMouseButtonEvent(confirmX, confirmY, 0, true, game, 0)
            task.wait(0.1)
            VirtualInputManager:SendMouseButtonEvent(confirmX, confirmY, 0, false, game, 0)
        end)
    end

    -- 5. Verifica uscita
    for _ = 1, 10 do
        task.wait(0.5)
        if UiHelpers.windowOpen and UiHelpers.windowOpen() then
            StuckCfg.leaveLog = "Uscita confermata!"
            warn("[Auto Great Droid] " .. StuckCfg.leaveLog)
            return true
        end
    end
    
    StuckCfg.leaveLog = "Click inviato, ma l'uscita non è stata rilevata."
    return false
end
do
    local ok, version = pcall(function() return tostring(game.PlaceVersion) end)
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
    File = "AutoAtomMax_circle.txt", Position = nil,
    IdleSeconds = 20, Cooldown = 60, idleSince = nil, lastTry = -math.huge,
}

local Rejoin = {
    Enabled = false, Delay = 5, Retry = 15, MaxAttempts = 10,
    ScriptFile = "AutoGreatDroid.lua", StateFile = "AutoGreatDroid_resume.txt",
    blocked = false, MainPlaceFile = "AutoAtomMax_mainplace.txt",
    MainPlaceId = nil, Rejoining = false, Queued = false,
}

-- =====================================================================
--  Helper
-- =====================================================================
local function resolve(root, ...)
    local node = root
    for _, name in ipairs({ ... }) do
        node = node and node:FindFirstChild(name)
        if not node then return nil end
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
        if cached and cached.Parent then return cached end
        if (missUntil[key] or 0) > os.clock() then return nil end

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
            logOnce("miss:" .. key, "remote " .. name .. " NON trovato")
        end
        return remote
    end
end

local function getSkillRemote() return resolve(ReplicatedStorage, "Remotes", "SkillRemote") end
local function getCharacter()
    local folder = workspace:FindFirstChild("Characters")
    return (folder and folder:FindFirstChild(LocalPlayer.Name)) or LocalPlayer.Character
end
local function getRoot()
    local char = getCharacter()
    return char and char:FindFirstChild("HumanoidRootPart")
end
local function getEventMobs() return resolve(workspace, "World Mobs", "Event Mobs") end
local function getAtomMax() return resolve(workspace, "World Mobs", "Event Mobs", BossCfg.Name) end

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
    if h > 0 then return string.format("%d:%02d:%02d", h, m, s) end
    return string.format("%d:%02d", m, s)
end

local function bubbleAnchorPresent()
    local boss = getAtomMax()
    if not boss then return false end
    for _, child in ipairs(boss:GetChildren()) do
        if string.find(child.Name, "^id%-Transform_Anchor") then return true end
    end
    return false
end

local function getBubbleMobRoots(fromPosition)
    local list = {}
    local folder = getEventMobs()
    if not folder then return list end
    for _, mob in ipairs(folder:GetChildren()) do
        if mob.Name ~= BossCfg.Name then
            local humanoid = mob:FindFirstChildOfClass("Humanoid")
            if humanoid and humanoid.Health > 0 then
                local root = mob:FindFirstChild("HumanoidRootPart")
                local position = root and root:IsA("BasePart") and root.Position or nil
                if not position and mob:IsA("Model") then
                    local ok, pivot = pcall(function() return mob:GetPivot().Position end)
                    position = ok and pivot or nil
                end
                if position then
                    table.insert(list, { pos = position, dist = (fromPosition - position).Magnitude, model = mob })
                end
            end
        end
    end
    table.sort(list, function(a, b) return a.dist < b.dist end)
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
    if buffs then return buffs:FindFirstChild(name) ~= nil end
    return char:FindFirstChild(name, true) ~= nil
end

local function canSend(priority)
    local limit = RateCfg.Limit
    if limit <= 0 then RateCfg.sent = RateCfg.sent + 1; return true end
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
    if not remote or not root or not canSend(priority) then return false end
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
        SkillId = skillId, Began = true, CFrame = rootCFrame, Aim = aim,
    }
    payload[TYPE_KEY] = 1
    if sendToggle then payload.Toggle = true end
    note("Skill " .. tostring(skillId))
    remote:FireServer(payload)
    return true
end

local function stopLoop(key) Running[key] = (Running[key] or 0) + 1 end

local function startLoop(key, interval, step)
    local id = (Running[key] or 0) + 1
    Running[key] = id
    local function isActive() return Running[key] == id end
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

local function loopToggle(tab, name, flag, interval, step, onEnable)
    local toggle = tab:CreateToggle({
        Name = name, CurrentValue = false, Flag = flag,
        Callback = function(Value)
            if Value then
                if onEnable then pcall(onEnable) end
                startLoop(flag, interval, step)
            else
                stopLoop(flag)
            end
        end,
    })
    Toggles[flag] = toggle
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
        "AutoAntiAFK", "AutoMode", "AutoFusion", "AutoKaioken", "AutoRangeAtom",
        "AutoLockKey", "AutoGodmodeV2", "AutoEquipTools", "AutoOrbToPole",
        "AutoBubble", "AutoDrain", "AutoDanhThuong", "AutoStartDungeonAtomMax",
        "AutoRewardCheck", "AutoPlayAgain", "AutoStartButton", "AutoEnterCircle",
        "AutoNextArea", "AutoAntiStuck", "CameraLockBoss", "EcoMode",
    }

    FarmTab:CreateSection("Farm")

    FarmToggle = FarmTab:CreateToggle({
        Name = "FARM COMPLETO", CurrentValue = false, Flag = "FarmCompleto",
        Callback = function(Value)
            FarmEnabled = Value
            if GENV.__AutoGreatDroid_saveState then pcall(GENV.__AutoGreatDroid_saveState) end
            task.spawn(function()
                for _, flag in ipairs(FARM_FLAGS) do
                    local toggle = Toggles[flag]
                    if toggle then
                        pcall(function() toggle:Set(Value) end)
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
            Stats.laps = 0; Stats.firstEdge = nil; Stats.lastEdge = nil; Stats.lastLap = nil
            pcall(function() StatsLabel:Set(statsText()) end)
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
        while os.clock() < deadline and (CastState.busy or isCasting()) do task.wait(0.05) end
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
    return string.format("Arma: slot %s | selezioni %d | ultima %s | ZAP %s | ID %d %s | Orb: %s (%d)",
        tostring(EquipCfg.SelectedTool), EquipCfg.sentCount,
        EquipCfg.lastSentAt > 0 and string.format("%.0fs fa", os.clock() - EquipCfg.lastSentAt) or "mai",
        zap and "ok" or "NON TROVATO",
        EquipCfg.EventId, EquipCfg.verified and "confermato" or "BLOCCATO",
        OrbCfg.present and "PRESENTE" or "assente", OrbCfg.sentCount)
end

do
    CombatTab:CreateSection("Attacco")

    loopToggle(CombatTab, "Auto Range Boss", "AutoRangeAtom", 0.2, function()
        local atom = getAtomMax()
        if not atom then return end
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
        if not remote or not root then return false end
        local camera = workspace.CurrentCamera
        local rootPosition = root.Position
        local aim = rootPosition + root.CFrame.LookVector * 50
        local rootCFrame = root.CFrame
        local target = nil
        if DrainCfg.AimAtBoss then
            local bossRoot = getClosestBoss(rootPosition)
            if not bossRoot and AttackCfg.OnlyWithBoss then return false end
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
            SkillId = DrainCfg.SkillId, Began = true, CFrame = rootCFrame, Aim = aim,
        }
        payload[TYPE_KEY] = 1
        if target then payload.Target = target end
        if not canSend("high") then return false end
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
            if not humanoid or humanoid.Health >= DrainCfg.HpThreshold then return end
        end
        fireDrain()
    end)

    loopToggle(CombatTab, "Auto đánh thường", "AutoDanhThuong", 0.2, function()
        if CastState.busy then return end
        if AttackCfg.OnlyWithBoss then
            local root = getRoot()
            if not root or not getClosestBoss(root.Position) then return end
        end
        local target = Bubble.active and Bubble.mobPos or nil
        fireSkill("1", false, target, "high")
    end)

    local godConnection = nil
    local lastSkillTime = 0

    Toggles["AutoGodmodeV2"] = CombatTab:CreateToggle({
        Name = "Auto Skill + Godmode V2", CurrentValue = false, Flag = "AutoGodmodeV2",
        Callback = function(Value)
            if godConnection then godConnection:Disconnect(); godConnection = nil end
            if not Value then return end
            godConnection = RunService.Heartbeat:Connect(function()
                local hrp = getRoot()
                if not hrp then return end
                local boss = getAtomMax()
                local bossHum = boss and boss:FindFirstChildOfClass("Humanoid")
                local closestRoot = boss and boss:FindFirstChild("HumanoidRootPart")
                if not closestRoot or not bossHum or bossHum.Health <= 0 then return end
                local closestDist = (hrp.Position - closestRoot.Position).Magnitude
                local height = Bubble.active and GodCfg.BubbleHeight or GodCfg.HEIGHT_ABOVE
                local lookTarget = (Bubble.active and Bubble.mobPos) or closestRoot.Position
                hrp.AssemblyLinearVelocity = Vector3.zero
                hrp.AssemblyAngularVelocity = Vector3.zero
                hrp.CFrame = CFrame.new(closestRoot.Position + Vector3.new(0, height, 0), lookTarget)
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
        end,
    })

    local function fireSkillAt(skillId, aimPosition, target)
        local remote = getSkillRemote()
        local root = getRoot()
        if not remote or not root or not canSend("high") then return false end
        local camera = workspace.CurrentCamera
        local cameraPosition = camera and camera.CFrame.Position or root.Position
        local rootCFrame = CFrame.new(root.Position, aimPosition)
        local cameraCFrame = (cameraPosition - aimPosition).Magnitude > 0.1
            and CFrame.new(cameraPosition, aimPosition) or rootCFrame
        local payload = {
            Camera = cameraCFrame, SkillId = skillId, Began = true,
            CFrame = rootCFrame, Aim = aimPosition,
        }
        payload[TYPE_KEY] = 1
        if target then payload.Target = target end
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
        if MaxDmgCfg.equippedSlot == slot and not force then return end
        local remote = getRemote("ToolService", "RE", "UpdatePlayerToolbarSelection")
        if not remote then return end
        note("Toolbar slot " .. tostring(slot))
        remote:FireServer(slot)
        MaxDmgCfg.equippedSlot = slot
        task.wait(MaxDmgCfg.EquipDelay)
    end

    local function castOrb(key, bossRoot)
        local remote = getRemote("SkillManagerV2", "RE", "ExecuteSkill")
        if not remote then return false end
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
        if not getRoot() then return false end
        if key == "BigBang" then
            local special = getRemote("SkillManagerV2", "RE", "ExecuteSkill_Special")
            local char = LocalPlayer.Character or getCharacter()
            if special and char then
                if not canSend("high") then return false end
                note("ExecuteSkill_Special " .. setName)
                special:FireServer(char, setName)
            end
        end
        local function payload()
            local root = getRoot()
            local from = root and root.Position or bossRoot.Position
            local to = bossRoot.Position
            return {
                targetPos = to, PauseTimeFrame = pauseFrame,
                animationInstance = animation, animationSpeed = 1,
                ResumeOnTimePassed = resumeTime, HumCFrame = CFrame.new(from, to),
            }
        end
        if not canSend("high") then return false end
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
                if hit then aim = hit.Position
                else aim = aim + direction.Unit * BeamCfg.Extend end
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

    loopToggle(CombatTab, "Rotazione skill", "AutoMaxDamage", 0.1, function()
        local root = getRoot()
        if not root or Bubble.active then return end
        local bossRoot = getClosestBoss(root.Position)
        if not bossRoot then return end
        local now = os.clock()
        if now < MaxDmgCfg.busyUntil or CastState.busy then return end
        for _, key in ipairs(MaxDmgCfg.Order) do
            local cfg = MaxDmgCfg.Skills[key]
            if cfg.Enabled and now >= (MaxDmgCfg.next[key] or 0) then
                local ok = runCast(function() return castSkill(key, bossRoot) end)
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

    loopToggle(CombatTab, "Auto Mode", "AutoMode", 1, function()
        local char = getCharacter()
        if char and not char:FindFirstChild("Mode") then
            if fireSkill("10", false, nil, "high") and os.clock() - EquipCfg.lastModeBurst > 10 then
                EquipCfg.lastModeBurst = os.clock()
                EquipCfg.burstUntil = os.clock() + 6
            end
        end
    end)

    CombatTab:CreateDropdown({
        Name = "Slot dell'arma principale", Options = { "1", "2", "3", "4", "5", "6" },
        CurrentOption = { "2" }, MultipleOptions = false, Flag = "EquipToolDropdown",
        Callback = function(Options)
            local value = type(Options) == "table" and Options[1] or Options
            EquipCfg.SelectedTool = tonumber(value) or EquipCfg.SelectedTool
        end,
    })

    local function sendZap(label, bytes)
        if not HAS_BUFFER then
            logOnce("nobuffer", "libreria buffer non disponibile (Delta)")
            return false
        end
        local zap = resolve(ReplicatedStorage, "ZAP", "ZAP_RELIABLE")
        if not zap then
            logOnce("nozap", "ZAP_RELIABLE NON trovato")
            return false
        end
        if not EquipCfg.verified then
            logOnce("equiplock:" .. EquipCfg.version, "Pacchetti ZAP BLOCCATI: versione " .. EquipCfg.version .. " non confermata")
            if not EquipCfg.lockToasted then
                EquipCfg.lockToasted = true
                toast("ZAP bloccati", "Conferma il numero evento in Avanzate.")
            end
            return false
        end
        if not canSend("high") then return false end
        local parts = {}
        for i, value in ipairs(bytes) do parts[i] = tostring(value) end
        note(label .. " [" .. table.concat(parts, ",") .. "]")
        local data = buffer.create(#bytes)
        for i, value in ipairs(bytes) do buffer.writeu8(data, i - 1, value) end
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
        if EquipCfg.burstRunning or not EquipCfg.On then return end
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
                if not char then lastSignature = nil; return end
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
        Name = "Auto EquipTools (arma principale)", CurrentValue = false, Flag = "AutoEquipTools",
        Callback = function(Value)
            EquipCfg.On = Value
            if Value then
                startLoop("AutoEquipTools", function()
                    return (os.clock() < EquipCfg.burstUntil) and 0.15 or 1
                end, fireEquip)
            else
                stopLoop("AutoEquipTools")
            end
        end,
    })

    local function getToolbarSlot(slot)
        local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
        local mainGui = playerGui and playerGui:FindFirstChild("MainGui")
        return resolve(mainGui, "Frame", "Stats", "Stack", "Rows", "TopSlide", "Top", "Toolbar", "Slots", tostring(slot))
    end

    local function slotShown(slot)
        local gui = getToolbarSlot(slot)
        if not gui then return false, "slot " .. tostring(slot) .. " non trovato" end
        if not gui:IsA("GuiObject") then return false, "slot " .. tostring(slot) .. " è un " .. gui.ClassName end
        local size = gui.AbsoluteSize
        local shown = gui.Visible and size.X > 1 and size.Y > 1
        return shown, string.format("slot %s: Visible=%s %dx%d", tostring(slot), tostring(gui.Visible), size.X, size.Y)
    end

    local function returnFromOrb()
        task.wait(OrbCfg.Delay)
        if not OrbCfg.On or not Alive then return end
        local sent
        if OrbCfg.Mode == "select" then
            sent = sendZap("Orb -> pole", { EquipCfg.EventId, 1, EquipCfg.SelectedTool })
        else
            sent = sendZap("Orb -> deseleziona", { EquipCfg.EventId, 0 })
        end
        if sent then
            OrbCfg.sentCount = OrbCfg.sentCount + 1
            OrbCfg.lastAt = os.clock()
        end
        if OrbCfg.Mode ~= "select" then
            task.wait(0.4)
            if OrbCfg.On and Alive then
                sendZap("Pole dopo l'orb", { EquipCfg.EventId, EquipCfg.Flag, EquipCfg.SelectedTool })
            end
        end
    end

    task.spawn(function()
        local wasPresent = false
        while Alive do
            pcall(function()
                local shown = slotShown(OrbCfg.OrbSlot)
                OrbCfg.present = shown
                if not OrbCfg.On then wasPresent = shown; return end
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

    Toggles["AutoOrbToPole"] = CombatTab:CreateToggle({
        Name = "Orb della trasformazione: torna alla pole",
        CurrentValue = false, Flag = "AutoOrbToPole",
        Callback = function(Value) OrbCfg.On = Value end,
    })

    local FusionToggle = nil
    FusionToggle = CombatTab:CreateToggle({
        Name = "Auto Fusione", CurrentValue = false, Flag = "AutoFusion",
        Callback = function(Value)
            if Value then
                BuffCfg.Fusion.misses = 0
                startLoop("AutoFusion", 0.5, function()
                    if BuffCfg.Fusion.Buff == "" then
                        stopLoop("AutoFusion")
                        toast("Auto Fusione", "Inserisci il nome del buff in Avanzate.")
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
            else
                stopLoop("AutoFusion")
            end
        end,
    })
    Toggles["AutoFusion"] = FusionToggle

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
        if buff == "" then task.wait(BuffCfg.Kaioken.Cooldown); return end
        BuffCfg.Kaioken.misses = BuffCfg.Kaioken.misses + 1
        task.wait(math.min(BuffCfg.Kaioken.Cooldown * 2 ^ (BuffCfg.Kaioken.misses - 1), 1))
    end)

    CombatTab:CreateSection("Lock sul boss")

    local LockToggleRemote = nil
    local LockToggleKey = nil
    local MOUSE_BUTTONS = { MouseLeft = 0, MouseRight = 1, MouseMiddle = 2 }

    local function pressLockKey()
        if not VirtualInputManager or LockKeyCfg.Key == "" then return false end
        local mouseButton = MOUSE_BUTTONS[LockKeyCfg.Key]
        if mouseButton then
            local camera = workspace.CurrentCamera
            local size = camera and camera.ViewportSize or Vector2.new(800, 600)
            VirtualInputManager:SendMouseButtonEvent(size.X / 2, size.Y / 2, mouseButton, true, game, 0)
            task.wait(0.05)
            VirtualInputManager:SendMouseButtonEvent(size.X / 2, size.Y / 2, mouseButton, false, game, 0)
            return true
        end
        local found, code = pcall(function() return Enum.KeyCode[LockKeyCfg.Key] end)
        if not found or not code then return false end
        VirtualInputManager:SendKeyEvent(true, code, false, game)
        task.wait(0.05)
        VirtualInputManager:SendKeyEvent(false, code, false, game)
        return true
    end

    LockToggleKey = loopToggle(CombatTab, "Auto Lock Boss (tasto)", "AutoLockKey", 0.3, function()
        if LockKeyCfg.Key == "" then
            toast("Auto Lock", "Scrivi il tasto in Avanzate.")
            if LockToggleKey then LockToggleKey:Set(false) end
            return
        end
        local atom = getAtomMax()
        local hum = atom and atom:FindFirstChildOfClass("Humanoid")
        if not atom or (hum and hum.Health <= 0) then return end
        if not atom:FindFirstChild("HumanoidRootPart") then return end
        if Bubble.active and BubbleCfg.ReleaseLock then return end
        local char = getCharacter()
        local lockedOn = char and resolve(char, "Status", "LockedOn")
        if lockedOn and (lockedOn.Value == atom or lockedOn.Value == atom.Name) then return end
        pressLockKey()
        task.wait(LockKeyCfg.Retry)
    end, function()
        if LockToggleRemote then LockToggleRemote:Set(false) end
    end)

    AdvTab:CreateSection("Lock remote")
    LockToggleRemote = loopToggle(AdvTab, "Auto Lock Boss (remote)", "AutoLockAtom", 0.1, function()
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
        if not changed and (LockCfg.Refresh <= 0 or now - LockCfg.lockedAt < LockCfg.Refresh) then return end
        local remote = getRemote("SkillManager", "RE", "LockedOnChanged")
        if not remote or not canSend("high") then return end
        note("Lock sul boss")
        remote:FireServer(atom)
        LockCfg.lockedAtom = atom
        LockCfg.lockedChar = char
        LockCfg.lockedAt = now
    end, function()
        if LockToggleKey then LockToggleKey:Set(false) end
    end)

    local CAMERA_LOCK_NAME = "AutoAtomMaxCameraLock"
    Toggles["CameraLockBoss"] = CombatTab:CreateToggle({
        Name = "Camera sul boss", CurrentValue = false, Flag = "CameraLockBoss",
        Callback = function(Value)
            pcall(function() RunService:UnbindFromRenderStep(CAMERA_LOCK_NAME) end)
            if not Value then return end
            RunService:BindToRenderStep(CAMERA_LOCK_NAME, Enum.RenderPriority.Camera.Value + 1, function()
                local camera = workspace.CurrentCamera
                local atom = getAtomMax()
                local root = atom and atom:FindFirstChild("HumanoidRootPart")
                local hum = atom and atom:FindFirstChildOfClass("Humanoid")
                if not camera or not root or (hum and hum.Health <= 0) then return end
                local lookPoint = root.Position
                if Bubble.active and BubbleCfg.ReleaseLock then
                    if not Bubble.mobPos then return end
                    lookPoint = Bubble.mobPos
                end
                camera.CFrame = CFrame.new(camera.CFrame.Position, lookPoint)
            end)
        end,
    })

    loopToggle(CombatTab, "Auto Bolla", "AutoBubble", 0.1, function()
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
        if not hum or hum.MaxHealth <= 0 or hum.Health < hum.MaxHealth then return end
        while isActive() and hum.Parent and hum.Health > 0 do task.wait(0.2) end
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
            if node:IsA("GuiObject") and not node.Visible then return false end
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
        if not target or not target:IsA("GuiObject") then return nil end
        if target:IsA("GuiButton") then return target end
        local descendant = target:FindFirstChildWhichIsA("GuiButton", true)
        if descendant then return descendant end
        local ancestor = target.Parent
        while ancestor and ancestor:IsA("GuiObject") do
            if ancestor:IsA("GuiButton") then return ancestor end
            ancestor = ancestor.Parent
        end
        return nil
    end

    local function clickGui(target)
        if not target:IsA("GuiObject") then return false end
        note("Click UI " .. tostring(target:GetFullName()))
        local button = findClickableButton(target)
        if not button then return false end
        if type(firesignal) == "function" then
            if type(getconnections) == "function" then
                for _, signalName in ipairs(CLICK_SIGNALS) do
                    local ok, connections = pcall(getconnections, button[signalName])
                    if ok and connections and #connections > 0 then
                        if pcall(firesignal, button[signalName]) then return true end
                    end
                end
            else
                local fired = pcall(firesignal, button.Activated)
                fired = pcall(firesignal, button.MouseButton1Click) or fired
                if fired then return true end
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
                    if string.find(text, "play again", 1, true) then return child end
                end
            end
        end
        if not anyText then return buttons[2] end
        return nil
    end

    loopToggle(RaidTab, "Auto Spunta ricompense", "AutoRewardCheck", 0.5, function()
        local target = findRewardCheck()
        if target and isGuiVisible(target) then clickGui(target) end
    end)

    loopToggle(RaidTab, "Auto Play Again", "AutoPlayAgain", 1, function()
        local target = findPlayAgain()
        if target and isGuiVisible(target) then clickGui(target) end
    end)

    loopToggle(RaidTab, "Auto Start (dungeon + difficoltà)", "AutoStartButton", 0.7, function()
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

    if type(isfile) == "function" and type(readfile) == "function" then
        pcall(function()
            if isfile(CircleCfg.File) then
                local text = readfile(CircleCfg.File)
                local x, y, z = string.match(text, "(-?[%d%.]+),(-?[%d%.]+),(-?[%d%.]+)")
                local nx, ny, nz = tonumber(x), tonumber(y), tonumber(z)
                if nx and ny and nz then CircleCfg.Position = Vector3.new(nx, ny, nz) end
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
                if dungeonWindowOpen() then return true end
            end
        end
        return false
    end

    RaidTab:CreateButton({
        Name = "Salva posizione del cerchio",
        Callback = function()
            local root = getRoot()
            if not root then toast("Cerchio", "Personaggio non trovato."); return end
            local p = root.Position
            CircleCfg.Position = p
            local saved = false
            if type(writefile) == "function" then
                saved = pcall(writefile, CircleCfg.File, string.format("%.3f,%.3f,%.3f", p.X, p.Y, p.Z))
            end
            toast("Cerchio", saved and "Salvata su file." or "Salvata in memoria.")
        end,
    })

    RaidTab:CreateButton({
        Name = "Vai al cerchio adesso",
        Callback = function()
            if not CircleCfg.Position then toast("Cerchio", "Prima salva la posizione."); return end
            task.spawn(function()
                local opened = enterCircle()
                toast("Cerchio", opened and "Finestra aperta." or "Finestra non aperta.")
            end)
        end,
    })

    loopToggle(RaidTab, "Auto entra nel cerchio", "AutoEnterCircle", 1, function()
        local check = findRewardCheck()
        local busy = getAtomMax() ~= nil or (check and isGuiVisible(check)) or dungeonWindowOpen()
        if not CircleCfg.Position or not getRoot() or busy then
            CircleCfg.idleSince = nil
            return
        end
        local now = os.clock()
        CircleCfg.idleSince = CircleCfg.idleSince or now
        if now - CircleCfg.idleSince < CircleCfg.IdleSeconds or now - CircleCfg.lastTry < CircleCfg.Cooldown then return end
        CircleCfg.lastTry = now
        enterCircle()
    end, function()
        CircleCfg.idleSince = nil
        if not CircleCfg.Position then toast("Cerchio", "Manca la posizione.") end
    end)

    loopToggle(RaidTab, "Auto NextArea", "AutoNextArea", 0.2, function()
        if type(fireproximityprompt) ~= "function" then return end
        local nextArea = resolve(workspace, "Dungeon", "Stages", "0", "NextArea")
        local container = nextArea and nextArea:FindFirstChild("Container")
        if not container or not container:GetChildren()[4] then return end
        local prompt = resolve(nextArea, "Part", "Attachment", "ProximityPrompt")
        if prompt then
            note("ProximityPrompt")
            fireproximityprompt(prompt)
        end
    end)

    local lapWasVisible = false
    local lapLastCount = -math.huge
    local lapWatched = nil
    local lapConnections = {}
    local lapNextResolve = 0

    local function countLap()
        local now = os.clock()
        if now - lapLastCount < 3 then return end
        if Stats.lastEdge then Stats.lastLap = now - Stats.lastEdge end
        Stats.laps = Stats.laps + 1
        Stats.firstEdge = Stats.firstEdge or now
        Stats.lastEdge = now
        lapLastCount = now
    end

    local function lapCheckVisibility()
        local visible = lapWatched ~= nil and lapWatched.Parent ~= nil and isGuiVisible(lapWatched)
        if visible and not lapWasVisible then countLap() end
        lapWasVisible = visible
    end

    local function lapWatch(button)
        for _, conn in ipairs(lapConnections) do conn:Disconnect() end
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
                    if button ~= lapWatched then lapWatch(button) end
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
                if text ~= lastText then lastText = text; StatsLabel:Set(text) end
                local sent, skipped = RateCfg.sent - prevSent, RateCfg.skipped - prevSkipped
                prevSent, prevSkipped = RateCfg.sent, RateCfg.skipped
                local limit = RateCfg.Limit > 0 and tostring(RateCfg.Limit) or "nessuno"
                local netText = string.format("Rete: %d/s | %d saltate | limite %s", sent, skipped, limit)
                if netText ~= lastNetText then lastNetText = netText; NetLabel:Set(netText) end
            end)
            task.wait(1)
        end
    end)
end

-- =====================================================================
--  ANTI-BLOCCO + SALVATAGGIO STATO
-- =====================================================================

local function saveState()
    if type(writefile) ~= "function" then return end
    local text = string.format("time=%d\nfarm=%d\nrejoin=%d",
        os.time(), FarmEnabled and 1 or 0, Rejoin.Enabled and 1 or 0)
    pcall(writefile, Rejoin.StateFile, text)
end
GENV.__AutoGreatDroid_saveState = saveState

local function findConfirmButton(hintText)
    local roots = {}
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if pg then table.insert(roots, pg) end
    if CoreGui then table.insert(roots, CoreGui) end
    local hint = hintText and string.lower(hintText) or nil
    for _, root in ipairs(roots) do
        for _, obj in ipairs(root:GetDescendants()) do
            if obj:IsA("GuiButton") and obj.Visible then
                local text = ""
                if obj:IsA("TextButton") then text = obj.Text
                else
                    local lbl = obj:FindFirstChildWhichIsA("TextLabel", true)
                    if lbl then text = lbl.Text end
                end
                local lower = string.lower(text)
                local match
                if hint and hint ~= "" then
                    match = string.find(lower, hint, 1, true) ~= nil
                else
                    match = string.find(lower, "confirm", 1, true)
                        or string.find(lower, "yes", 1, true)
                        or string.find(lower, "ok", 1, true)
                        or string.find(lower, "accept", 1, true)
                        or string.find(lower, "leave", 1, true)
                end
                if match then return obj end
            end
        end
    end
    return nil
end

local function findLeaveButton()
    local roots = {}
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if pg then table.insert(roots, pg) end
    if CoreGui then table.insert(roots, CoreGui) end

    for _, root in ipairs(roots) do
        for _, obj in ipairs(root:GetDescendants()) do
            if obj:IsA("GuiButton") and obj.Visible then
                local text = ""
                if obj:IsA("TextButton") then
                    text = obj.Text
                else
                    local lbl = obj:FindFirstChildWhichIsA("TextLabel", true)
                    if lbl then text = lbl.Text end
                end
                local name = obj.Name
                local lowerText = string.lower(text)
                local lowerName = string.lower(name)

                if string.find(lowerText, "leave", 1, true) or string.find(lowerName, "leave", 1, true)
                or string.find(lowerText, "exit", 1, true) or string.find(lowerName, "exit", 1, true) then
                    return obj
                end
            end
        end
    end
    return nil
end

local function tryLeave()
    local leaveButton = findLeaveButton()
    if not leaveButton then
        StuckCfg.leaveLog = "Leave NON trovato"
        warn("[Auto Great Droid] " .. StuckCfg.leaveLog)
        return false
    end

    -- 1. Clicca il pulsante Leave in alto a destra
    local clicked = false
    if type(firesignal) == "function" then
        pcall(function() firesignal(leaveButton.MouseButton1Click) end)
        clicked = true
    end
    if not clicked and VirtualInputManager then
        pcall(function()
            local p = leaveButton.AbsolutePosition
            local s = leaveButton.AbsoluteSize
            local sg = leaveButton:FindFirstAncestorWhichIsA("ScreenGui")
            local inset = (sg and sg.IgnoreGuiInset) and 0 or GuiService:GetGuiInset().Y
            local x, y = p.X + s.X / 2, p.Y + s.Y / 2 + inset
            VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 0)
            task.wait(0.05)
            VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 0)
        end)
    end

    -- 2. Aspetta che il popup (Leave Dungeon) si apra
    task.wait(1.5)
    StuckCfg.leaveLog = "Popup aperto. Simulo il click sul Confirm..."
    
    -- 3. Calcola la posizione esatta del pulsante verde "Confirm"
    local camera = workspace.CurrentCamera
    local size = camera and camera.ViewportSize or Vector2.new(1000, 600)
    
    -- Basato sullo screenshot: il pulsante verde è in basso a sinistra rispetto al centro
    local confirmX = size.X / 2 - 90
    local confirmY = size.Y / 2 + 120

    -- 4. Clicca alla cieca alle coordinate calcolate
    if VirtualUser then
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton1(Vector2.new(confirmX, confirmY))
            task.wait(0.1)
            VirtualUser:ClickButton1(Vector2.new(confirmX, confirmY))
        end)
    elseif VirtualInputManager then
        pcall(function()
            VirtualInputManager:SendMouseButtonEvent(confirmX, confirmY, 0, true, game, 0)
            task.wait(0.1)
            VirtualInputManager:SendMouseButtonEvent(confirmX, confirmY, 0, false, game, 0)
        end)
    end

    -- 5. Aspetta di essere effettivamente uscito
    for _ = 1, 10 do
        task.wait(0.5)
        if UiHelpers.windowOpen and UiHelpers.windowOpen() then
            StuckCfg.leaveLog = "Uscita confermata!"
            warn("[Auto Great Droid] " .. StuckCfg.leaveLog)
            return true
        end
    end
    
    StuckCfg.leaveLog = "Click inviato, ma l'uscita non è stata rilevata."
    return false
end
-- Watchdog Anti-Blocco
task.spawn(function()
    while Alive do
        pcall(function()
            if not StuckCfg.On then return end
            
            local now = os.clock()
            local boss = getAtomMax()
            local bossRoot = boss and boss:FindFirstChild("HumanoidRootPart")
            local bossHum = boss and boss:FindFirstChildOfClass("Humanoid")
            local aliveBoss = bossHum and bossHum.Health > 0
            local progress = false

            if boss and bossRoot and aliveBoss then
                if not StuckCfg.lastBossPos then
                    StuckCfg.lastBossPos = bossRoot.Position
                    StuckCfg.lastBossSeen = now
                    progress = true
                elseif (bossRoot.Position - StuckCfg.lastBossPos).Magnitude > 5 then
                    StuckCfg.lastBossPos = bossRoot.Position
                    StuckCfg.lastBossSeen = now
                    progress = true
                end
            end
            
            if Stats.laps > (StuckCfg.lastLaps or 0) then
                StuckCfg.lastLaps = Stats.laps
                progress = true
            end
            
            if Bubble.active and Bubble.mobCount > 0 then progress = true end

            local inDungeon = (workspace:FindFirstChild("Dungeon") ~= nil)
            local leaveBtn = findLeaveButton()
            if leaveBtn then inDungeon = true end

            if progress or not inDungeon then
                StuckCfg.lastProgress = now
                if StuckCfg.level > 0 then
                    StuckCfg.level = 0
                    StuckCfg.statusText = inDungeon and "Anti-blocco: progresso ripreso" or "Anti-blocco: in hub"
                end
            else
                local idle = now - StuckCfg.lastProgress
                if StuckCfg.level < 1 and idle >= StuckCfg.Level1 then
                    StuckCfg.level = 1
                    StuckCfg.statusText = string.format("Livello 1 (%ds): cerco il boss", math.floor(idle))
                end
                if StuckCfg.level < 2 and idle >= StuckCfg.Level2 and StuckCfg.AllowLeave then
                    StuckCfg.level = 2
                    StuckCfg.statusText = string.format("Livello 2 (%ds): provo Leave", math.floor(idle))
                    task.spawn(function() pcall(tryLeave) end)
                end
                if StuckCfg.level < 3 and idle >= StuckCfg.Level3 and StuckCfg.AllowRejoin then
                    StuckCfg.level = 3
                    StuckCfg.episodes = StuckCfg.episodes + 1
                    StuckCfg.statusText = string.format("Livello 3 (%ds): rientro", math.floor(idle))
                    -- Salva stato e rientra (se hai il sistema di rejoin)
                    if GENV.__AutoGreatDroid_saveState then pcall(GENV.__AutoGreatDroid_saveState) end
                    -- Opzionale: TeleportService:Teleport(game.PlaceId, LocalPlayer)
                end
            end
            
            if FarmStuckLabel then FarmStuckLabel:Set(StuckCfg.statusText) end
        end)
        task.wait(1)
    end
end)
FarmTab:CreateToggle({
    Name = "Anti-blocco automatico",
    CurrentValue = false,
    Flag = "AutoAntiStuck",
    Callback = function(Value)
        StuckCfg.On = Value
        if Value then
            StuckCfg.lastProgress = os.clock()
            StuckCfg.level = 0
            StuckCfg.statusText = "Anti-blocco: attivo"
        else
            StuckCfg.statusText = "Anti-blocco: spento"
        end
    end,
})
do
    FarmTab:CreateSection("Anti-blocco")

    Toggles["AutoAntiStuck"] = FarmTab:CreateToggle({
        Name = "Anti-blocco automatico", CurrentValue = false, Flag = "AutoAntiStuck",
        Callback = function(Value)
            StuckCfg.On = Value
            if not Value then StuckCfg.statusText = "Anti-blocco: spento"; return end
            StuckCfg.lastProgress = os.clock()
            StuckCfg.level = 0
            StuckCfg.statusText = "Anti-blocco: attivo"
            task.spawn(function()
                while Alive and StuckCfg.On do
                    pcall(function()
                        local now = os.clock()
                        local boss = getAtomMax()
                        local bossRoot = boss and boss:FindFirstChild("HumanoidRootPart")
                        local bossHum = boss and boss:FindFirstChildOfClass("Humanoid")
                        local aliveBoss = bossHum and bossHum.Health > 0
                        local progress = false

                        if boss and bossRoot and aliveBoss then
                            if not StuckCfg.lastBossPos then
                                StuckCfg.lastBossPos = bossRoot.Position
                                StuckCfg.lastBossSeen = now
                                progress = true
                            elseif (bossRoot.Position - StuckCfg.lastBossPos).Magnitude > 5 then
                                StuckCfg.lastBossPos = bossRoot.Position
                                StuckCfg.lastBossSeen = now
                                progress = true
                            end
                        end
                        if Stats.laps > (StuckCfg.lastLaps or 0) then
                            StuckCfg.lastLaps = Stats.laps
                            progress = true
                        end
                        if Bubble.active and Bubble.mobCount > 0 then progress = true end

                                                local leaveBtn = findLeaveButton()
                        local inDungeon = (workspace:FindFirstChild("Dungeon") ~= nil) or (leaveBtn ~= nil)

                        if progress or not inDungeon then
                            StuckCfg.lastProgress = now
                            if StuckCfg.level > 0 then
                                StuckCfg.level = 0
                                StuckCfg.statusText = inDungeon and "Anti-blocco: progresso ripreso" or "Anti-blocco: in hub"
                            end
                        else
                            local idle = now - StuckCfg.lastProgress
                            if StuckCfg.level < 1 and idle >= StuckCfg.Level1 then
                                StuckCfg.level = 1
                                StuckCfg.statusText = string.format("Livello 1 (%ds): cerco il boss", math.floor(idle))
                            end
                            if StuckCfg.level < 2 and idle >= StuckCfg.Level2 and StuckCfg.AllowLeave then
                                StuckCfg.level = 2
                                StuckCfg.statusText = string.format("Livello 2 (%ds): provo Leave", math.floor(idle))
                                task.spawn(function() pcall(tryLeave) end)
                            end
                            if StuckCfg.level < 3 and idle >= StuckCfg.Level3 and StuckCfg.AllowRejoin then
                                StuckCfg.level = 3
                                StuckCfg.episodes = StuckCfg.episodes + 1
                                StuckCfg.statusText = string.format("Livello 3 (%ds): rientro", math.floor(idle))
                                saveState()
                                task.spawn(function()
                                    Rejoin.Enabled = true
                                    if Rejoin.run then pcall(Rejoin.run) end
                                end)
                            end
                            if StuckCfg.level >= 3 and idle >= (StuckCfg.Level3 + StuckCfg.RetryAfter) then
                                StuckCfg.lastProgress = now
                                StuckCfg.level = 0
                                StuckCfg.statusText = "Anti-blocco: retry"
                            end
                        end
                        if FarmStuckLabel then FarmStuckLabel:Set(StuckCfg.statusText) end
                    end)
                    task.wait(1)
                end
            end)
        end,
    })

    FarmTab:CreateButton({
        Name = "Anti-blocco: prova uscita ADESSO",
        Callback = function()
            task.spawn(function()
                local ok = tryLeave()
                toast("Anti-blocco", ok and "Uscita OK." or ("Fallito: " .. StuckCfg.leaveLog))
            end)
        end,
    })

    FarmTab:CreateButton({
        Name = "Anti-blocco: azzera timer",
        Callback = function()
            StuckCfg.lastProgress = os.clock()
            StuckCfg.level = 0
            StuckCfg.statusText = "Anti-blocco: timer azzerato"
        end,
    })

    FarmTab:CreateInput({
        Name = "Anti-blocco: path conferma Leave (opzionale)",
        CurrentValue = StuckCfg.confirmPath,
        PlaceholderText = "es. Confirm oppure Players.NOME.PlayerGui.Popup.Ok",
        RemoveTextAfterFocusLost = false, Flag = "StuckConfirmPath",
        Callback = function(Text)
            StuckCfg.confirmPath = Text or ""
            StuckCfg.confirmText = Text or ""
        end,
    })

    task.spawn(function()
        while Alive do
            task.wait(15)
            if FarmEnabled or Rejoin.Enabled then saveState() end
        end
    end)

    pcall(function() game:BindToClose(saveState) end)
    pcall(function()
        LocalPlayer.OnTeleport:Connect(function(state)
            if state == Enum.TeleportState.Started or state == Enum.TeleportState.InProgress then
                saveState()
            end
        end)
    end)
end

-- =====================================================================
--  SCHEDA EXTRA
-- =====================================================================
do
    ExtraTab:CreateSection("Anti-AFK")
    local afkConnection = nil

    Toggles["AutoAntiAFK"] = ExtraTab:CreateToggle({
        Name = "Anti-AFK", CurrentValue = false, Flag = "AutoAntiAFK",
        Callback = function(Value)
            if afkConnection then afkConnection:Disconnect(); afkConnection = nil end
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
    local Eco = { Active = false, Quality = nil, Shadows = nil, Decoration = nil, Fps = nil, FpsLimit = 30, Changed = {}, Connections = {} }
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
        Name = "Grafica minima", CurrentValue = false, Flag = "EcoMode",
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
                task.spawn(function() scanEffects(Lighting); scanEffects(workspace) end)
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
        Name = "Limite FPS", CurrentValue = tostring(Eco.FpsLimit),
        PlaceholderText = "es. 30", RemoveTextAfterFocusLost = false, Flag = "EcoFpsLimit",
        Callback = function(Text)
            local n = tonumber(Text)
            if n and n >= 5 then
                Eco.FpsLimit = n
                if Eco.Active and type(setfpscap) == "function" then pcall(setfpscap, n) end
            end
        end,
    })

    ExtraTab:CreateToggle({
        Name = "Schermo nero", CurrentValue = false, Flag = "BlackScreen",
        Callback = function(Value)
            local ok = pcall(function() RunService:Set3dRenderingEnabled(not Value) end)
            if not ok then toast("Schermo nero", "Non supportato su questo executor.") end
        end,
    })

    ExtraTab:CreateSection("Rientro automatico")

    local function canUseFiles()
        return type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
    end

    local function queueScript()
        if Rejoin.Queued then return true end
        local queue = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
        if type(queue) ~= "function" then return false, "queue_on_teleport non supportato" end
        if not canUseFiles() then return false, "readfile/writefile/isfile non supportati" end
        if not isfile(Rejoin.ScriptFile) then return false, Rejoin.ScriptFile .. " non trovato" end
        local ok = pcall(queue, string.format("local f, e = loadstring(readfile(%q)) if f then f() else warn('[Auto Great Droid] ' .. tostring(e)) end", Rejoin.ScriptFile))
        if ok then Rejoin.Queued = true; return true end
        return false, "queue_on_teleport errore"
    end

    if canUseFiles() and isfile(Rejoin.MainPlaceFile) then
        pcall(function()
            local text = readfile(Rejoin.MainPlaceFile)
            local id = tonumber(string.match(text, "%d+"))
            if id and id > 0 then Rejoin.MainPlaceId = id end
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
            pcall(function() TeleportService:Teleport(targetPlace, LocalPlayer) end)
            task.wait(Rejoin.Retry)
            if Rejoin.blocked or not Alive then break end
        end
        Rejoin.Rejoining = false
    end
    Rejoin.run = doRejoin

    local function onDisconnected(reason)
        if not Rejoin.Enabled then return end
        warn("[Auto Great Droid] Disconnessione: " .. tostring(reason))
        task.spawn(doRejoin)
    end

    connect(GuiService.ErrorMessageChanged, function()
        local message = GuiService:GetErrorMessage()
        if message and message ~= "" then onDisconnected(message) end
    end)

    task.spawn(function()
        pcall(function()
            if not CoreGui then return end
            local promptGui = CoreGui:WaitForChild("RobloxPromptGui", 30)
            local overlay = promptGui and promptGui:WaitForChild("promptOverlay", 30)
            if overlay then
                connect(overlay.ChildAdded, function(child)
                    if child.Name == "ErrorPrompt" then onDisconnected("ErrorPrompt") end
                end)
            end
        end)
    end)

    local RejoinToggle = ExtraTab:CreateToggle({
        Name = "Rientro automatico (disconnessione)", CurrentValue = false, Flag = "AutoRejoin",
        Callback = function(Value)
            Rejoin.Enabled = Value
            if Value then
                local queued, reason = queueScript()
                if not queued then toast("Rientro", "Non riparte da solo: " .. tostring(reason)) end
                if not Rejoin.MainPlaceId then toast("Rientro", "Salva il main world prima.") end
            end
        end,
    })
    Toggles["AutoRejoin"] = RejoinToggle

    ExtraTab:CreateInput({
        Name = "Rientro - nome file script", CurrentValue = Rejoin.ScriptFile,
        PlaceholderText = "es. AutoGreatDroid.lua", RemoveTextAfterFocusLost = false, Flag = "RejoinScriptFile",
        Callback = function(Text)
            if Text ~= "" then Rejoin.ScriptFile = Text; Rejoin.Queued = false end
        end,
    })

    ExtraTab:CreateButton({
        Name = "Salva questo posto come main world",
        Callback = function()
            Rejoin.MainPlaceId = game.PlaceId
            local saved = canUseFiles() and pcall(writefile, Rejoin.MainPlaceFile, tostring(game.PlaceId))
            toast("Rientro", saved and ("Main salvato: " .. game.PlaceId) or ("PlaceId " .. game.PlaceId .. " in memoria."))
        end,
    })

    ExtraTab:CreateInput({
        Name = "Rientro - PlaceId main world",
        CurrentValue = Rejoin.MainPlaceId and tostring(Rejoin.MainPlaceId) or "",
        PlaceholderText = "auto dal pulsante sopra", RemoveTextAfterFocusLost = false, Flag = "RejoinMainPlaceId",
        Callback = function(Text)
            local id = tonumber(Text)
            if id and id > 0 then Rejoin.MainPlaceId = id end
        end,
    })

    ExtraTab:CreateButton({
        Name = "TEST: rientra adesso",
        Callback = function()
            Rejoin.Enabled = true
            task.spawn(doRejoin)
        end,
    })

    -- RESUME ROBUSTO dopo rientro
    task.spawn(function()
        if not canUseFiles() or not isfile(Rejoin.StateFile) then return end
        local ok, text = pcall(readfile, Rejoin.StateFile)
        if not ok or type(text) ~= "string" then return end
        local savedAt = tonumber(string.match(text, "time=(%d+)"))
        if not savedAt or os.time() - savedAt > 600 then
            warn("[Auto Great Droid] resume: file troppo vecchio")
            if type(delfile) == "function" then pcall(delfile, Rejoin.StateFile) end
            return
        end
        local resumeFarm   = string.match(text, "farm=(%d)") == "1"
        local resumeRejoin = string.match(text, "rejoin=(%d)") == "1"
        if not resumeFarm and not resumeRejoin then
            if type(delfile) == "function" then pcall(delfile, Rejoin.StateFile) end
            return
        end
        for _ = 1, 40 do
            if getCharacter() then break end
            task.wait(1)
        end
        task.wait(5)
        if resumeRejoin and Toggles["AutoRejoin"] then
            pcall(function() Toggles["AutoRejoin"]:Set(true) end)
        end
        if resumeFarm and Toggles["FarmCompleto"] then
            warn("[Auto Great Droid] resume: riaccendo FARM COMPLETO")
            pcall(function() Toggles["FarmCompleto"]:Set(true) end)
        end
        if type(delfile) == "function" then pcall(delfile, Rejoin.StateFile) end
    end)
end

-- =====================================================================
--  SCHEDA AVANZATE
-- =====================================================================
do
    AdvTab:CreateSection("Drain")
    AdvTab:CreateToggle({ Name = "Drain - mira sul boss", CurrentValue = true, Flag = "DrainAimAtBoss",
        Callback = function(Value) DrainCfg.AimAtBoss = Value end })
    AdvTab:CreateInput({ Name = "Drain - intervallo", CurrentValue = tostring(DrainCfg.Interval),
        PlaceholderText = "es. 0.1", RemoveTextAfterFocusLost = false, Flag = "DrainInterval",
        Callback = function(Text)
            local n = tonumber(Text); if n and n >= 0.05 then DrainCfg.Interval = n end
        end })

    AdvTab:CreateSection("Fusione")
    AdvTab:CreateInput({ Name = "Fusione - SkillId", CurrentValue = BuffCfg.Fusion.SkillId,
        PlaceholderText = "es. 9", RemoveTextAfterFocusLost = false, Flag = "FusionSkillId",
        Callback = function(Text) if Text ~= "" then BuffCfg.Fusion.SkillId = Text end end })
    AdvTab:CreateInput({ Name = "Fusione - nome buff", CurrentValue = BuffCfg.Fusion.Buff,
        PlaceholderText = "nome oggetto", RemoveTextAfterFocusLost = false, Flag = "FusionBuffName",
        Callback = function(Text) BuffCfg.Fusion.Buff = Text end })

    AdvTab:CreateSection("Kaioken")
    AdvTab:CreateInput({ Name = "Kaioken - SkillId", CurrentValue = BuffCfg.Kaioken.SkillId,
        PlaceholderText = "es. 8", RemoveTextAfterFocusLost = false, Flag = "KaiokenSkillId",
        Callback = function(Text) if Text ~= "" then BuffCfg.Kaioken.SkillId = Text end end })
    AdvTab:CreateInput({ Name = "Kaioken - nome buff", CurrentValue = BuffCfg.Kaioken.Buff,
        PlaceholderText = "nome oggetto", RemoveTextAfterFocusLost = false, Flag = "KaiokenBuffName",
        Callback = function(Text) BuffCfg.Kaioken.Buff = Text end })
    AdvTab:CreateInput({ Name = "Kaioken - cooldown", CurrentValue = tostring(BuffCfg.Kaioken.Cooldown),
        PlaceholderText = "es. 0.1", RemoveTextAfterFocusLost = false, Flag = "KaiokenCooldown",
        Callback = function(Text)
            local n = tonumber(Text); if n and n >= 0.05 then BuffCfg.Kaioken.Cooldown = n end
        end })

    AdvTab:CreateSection("Lock")
    AdvTab:CreateInput({ Name = "Lock - tasto", CurrentValue = LockKeyCfg.Key,
        PlaceholderText = "es. Q, Tab, MouseMiddle", RemoveTextAfterFocusLost = false, Flag = "LockGameKey",
        Callback = function(Text) LockKeyCfg.Key = (Text or ""):gsub("%s", "") end })
    AdvTab:CreateInput({ Name = "Lock remote - rinnovo", CurrentValue = tostring(LockCfg.Refresh),
        PlaceholderText = "es. 0.1", RemoveTextAfterFocusLost = false, Flag = "LockRefresh",
        Callback = function(Text)
            local n = tonumber(Text); if n and n >= 0 then LockCfg.Refresh = n end
        end })

    AdvTab:CreateSection("Dungeon")
    AdvTab:CreateInput({ Name = "Dungeon - nome mappa", CurrentValue = DungeonCfg.Map,
        PlaceholderText = "es. Droid Underground", RemoveTextAfterFocusLost = false, Flag = "DungeonMapName",
        Callback = function(Text) if Text ~= "" then DungeonCfg.Map = Text end end })
    AdvTab:CreateInput({ Name = "Dungeon - difficoltà", CurrentValue = DungeonCfg.Difficulty,
        PlaceholderText = "es. Hard", RemoveTextAfterFocusLost = false, Flag = "DungeonDifficulty",
        Callback = function(Text) if Text ~= "" then DungeonCfg.Difficulty = Text end end })
    AdvTab:CreateInput({ Name = "Cerchio - attesa prima di entrare", CurrentValue = tostring(CircleCfg.IdleSeconds),
        PlaceholderText = "es. 20", RemoveTextAfterFocusLost = false, Flag = "CircleIdleSeconds",
        Callback = function(Text)
            local n = tonumber(Text); if n and n >= 5 then CircleCfg.IdleSeconds = n end
        end })

    AdvTab:CreateSection("Rete")
    AdvTab:CreateInput({ Name = "Limite chiamate/s (0 = nessuno)", CurrentValue = tostring(RateCfg.Limit),
        PlaceholderText = "es. 25", RemoveTextAfterFocusLost = false, Flag = "RateLimit",
        Callback = function(Text)
            local n = tonumber(Text)
            if n and n >= 0 then RateCfg.Limit = n; RateCfg.tokens = math.min(RateCfg.tokens, n) end
        end })
    AdvTab:CreateToggle({ Name = "Attacchi solo con boss presente", CurrentValue = true, Flag = "AttackOnlyWithBoss",
        Callback = function(Value) AttackCfg.OnlyWithBoss = Value end })

    AdvTab:CreateSection("Boss")
    AdvTab:CreateInput({ Name = "Boss - nome", CurrentValue = BossCfg.Name,
        PlaceholderText = "es. Great Droid", RemoveTextAfterFocusLost = false, Flag = "BossName",
        Callback = function(Text) if Text ~= "" then BossCfg.Name = Text end end })
    AdvTab:CreateInput({ Name = "Godmode - altezza sopra boss", CurrentValue = tostring(GodCfg.HEIGHT_ABOVE),
        PlaceholderText = "es. 14", RemoveTextAfterFocusLost = false, Flag = "GodHeight",
        Callback = function(Text)
            local n = tonumber(Text); if n and n >= 0 then GodCfg.HEIGHT_ABOVE = n end
        end })
    AdvTab:CreateToggle({ Name = "Godmode - lancia anche skill pole", CurrentValue = GodCfg.PoleSkill, Flag = "GodPoleSkill",
        Callback = function(Value) GodCfg.PoleSkill = Value end })

    AdvTab:CreateSection("Drain soglia")
    AdvTab:CreateToggle({ Name = "Drain solo se vita bassa", CurrentValue = DrainCfg.OnlyWhenLowHp, Flag = "DrainOnlyLowHp",
        Callback = function(Value) DrainCfg.OnlyWhenLowHp = Value end })
    AdvTab:CreateInput({ Name = "Drain - soglia vita", CurrentValue = tostring(DrainCfg.HpThreshold),
        PlaceholderText = "es. 80000", RemoveTextAfterFocusLost = false, Flag = "DrainHpThreshold",
        Callback = function(Text)
            local n = tonumber(Text); if n and n > 0 then DrainCfg.HpThreshold = n end
        end })

    AdvTab:CreateSection("Rotazione danni")
    AdvTab:CreateInput({ Name = "Slot orb", CurrentValue = tostring(MaxDmgCfg.OrbSlot),
        PlaceholderText = "es. 1", RemoveTextAfterFocusLost = false, Flag = "MDOrbSlot",
        Callback = function(Text)
            local n = tonumber(Text); if n and n >= 1 then MaxDmgCfg.OrbSlot = math.floor(n) end
        end })
    AdvTab:CreateInput({ Name = "Slot pole", CurrentValue = tostring(MaxDmgCfg.PoleSlot),
        PlaceholderText = "es. 2", RemoveTextAfterFocusLost = false, Flag = "MDPoleSlot",
        Callback = function(Text)
            local n = tonumber(Text); if n and n >= 1 then MaxDmgCfg.PoleSlot = math.floor(n) end
        end })
    AdvTab:CreateInput({ Name = "Pausa minima tra skill", CurrentValue = tostring(MaxDmgCfg.GlobalGap),
        PlaceholderText = "es. 0.3", RemoveTextAfterFocusLost = false, Flag = "MDGlobalGap",
        Callback = function(Text)
            local n = tonumber(Text); if n and n >= 0 then MaxDmgCfg.GlobalGap = n end
        end })

    for _, key in ipairs(MaxDmgCfg.Order) do
        local cfg = MaxDmgCfg.Skills[key]
        AdvTab:CreateSection(cfg.Label)
        AdvTab:CreateToggle({ Name = cfg.Label .. " - attiva", CurrentValue = cfg.Enabled, Flag = "MD_" .. key .. "_On",
            Callback = function(Value) cfg.Enabled = Value end })
        AdvTab:CreateInput({ Name = cfg.Label .. " - cooldown", CurrentValue = tostring(cfg.Cooldown),
            PlaceholderText = "secondi", RemoveTextAfterFocusLost = false, Flag = "MD_" .. key .. "_Cooldown",
            Callback = function(Text)
                local n = tonumber(Text); if n and n >= 0.5 then cfg.Cooldown = n end
            end })
        AdvTab:CreateInput({ Name = cfg.Label .. " - pausa dopo lancio", CurrentValue = tostring(cfg.Gap),
            PlaceholderText = "secondi", RemoveTextAfterFocusLost = false, Flag = "MD_" .. key .. "_Gap",
            Callback = function(Text)
                local n = tonumber(Text); if n and n >= 0 then cfg.Gap = n end
            end })
        if cfg.Hold then
            AdvTab:CreateInput({ Name = cfg.Label .. " - pressione", CurrentValue = tostring(cfg.Hold),
                PlaceholderText = "secondi", RemoveTextAfterFocusLost = false, Flag = "MD_" .. key .. "_Hold",
                Callback = function(Text)
                    local n = tonumber(Text); if n and n >= 0 then cfg.Hold = n end
                end })
        end
    end

    AdvTab:CreateSection("Range")
    AdvTab:CreateToggle({ Name = "Range - allarga anche radice boss", CurrentValue = RangeCfg.ResizeRoot,
        Flag = "RangeResizeRoot", Callback = function(Value) RangeCfg.ResizeRoot = Value end })

    AdvTab:CreateSection("Bolla")
    AdvTab:CreateToggle({ Name = "Bolla - manda Energy Blast", CurrentValue = BubbleCfg.Enabled, Flag = "BubbleEnabled",
        Callback = function(Value) BubbleCfg.Enabled = Value end })
    AdvTab:CreateInput({ Name = "Bolla - SkillId", CurrentValue = BubbleCfg.SkillId,
        PlaceholderText = "es. 101", RemoveTextAfterFocusLost = false, Flag = "BubbleSkillId",
        Callback = function(Text) if Text ~= "" then BubbleCfg.SkillId = Text end end })
    AdvTab:CreateInput({ Name = "Bolla - cooldown", CurrentValue = tostring(BubbleCfg.Cooldown),
        PlaceholderText = "es. 0.4", RemoveTextAfterFocusLost = false, Flag = "BubbleCooldown",
        Callback = function(Text)
            local n = tonumber(Text); if n and n >= 0.1 then BubbleCfg.Cooldown = n end
        end })
    AdvTab:CreateInput({ Name = "Death Beam - estensione", CurrentValue = tostring(BeamCfg.Extend),
        PlaceholderText = "es. 60", RemoveTextAfterFocusLost = false, Flag = "BeamExtend",
        Callback = function(Text)
            local n = tonumber(Text); if n and n >= 0 then BeamCfg.Extend = n end
        end })
    AdvTab:CreateInput({ Name = "Godmode - altezza durante bolla", CurrentValue = tostring(GodCfg.BubbleHeight),
        PlaceholderText = "es. 20", RemoveTextAfterFocusLost = false, Flag = "GodBubbleHeight",
        Callback = function(Text)
            local n = tonumber(Text); if n and n >= 0 then GodCfg.BubbleHeight = n end
        end })
    AdvTab:CreateToggle({ Name = "Bolla - togli lock boss", CurrentValue = BubbleCfg.ReleaseLock, Flag = "BubbleReleaseLock",
        Callback = function(Value) BubbleCfg.ReleaseLock = Value end })

    AdvTab:CreateSection("Arma principale")
    AdvTab:CreateInput({ Name = "Evento - numero (da Cobalt)", CurrentValue = tostring(EquipCfg.EventId),
        PlaceholderText = "es. 34", RemoveTextAfterFocusLost = false, Flag = "EquipEventId",
        Callback = function(Text)
            local n = tonumber(Text)
            if n and n >= 0 and n <= 255 then
                EquipCfg.EventId = math.floor(n)
                confirmEquip()
                toast("Arma", "Evento " .. EquipCfg.EventId .. " confermato.")
            end
        end })
    AdvTab:CreateButton({
        Name = "Conferma numero evento attuale",
        Callback = function()
            confirmEquip()
            toast("Arma", "Evento " .. EquipCfg.EventId .. " confermato.")
        end,
    })
    AdvTab:CreateInput({ Name = "Evento - byte dopo il numero", CurrentValue = tostring(EquipCfg.Flag),
        PlaceholderText = "es. 1", RemoveTextAfterFocusLost = false, Flag = "EquipFlag",
        Callback = function(Text)
            local n = tonumber(Text)
            if n and n >= 0 and n <= 255 then EquipCfg.Flag = math.floor(n) end
        end })

    AdvTab:CreateSection("Ritorno orb")
    AdvTab:CreateDropdown({
        Name = "Come tornare alla pole",
        Options = { "Deseleziona orb", "Seleziona pole" },
        CurrentOption = { "Deseleziona orb" }, MultipleOptions = false, Flag = "OrbReturnMode",
        Callback = function(Options)
            local value = type(Options) == "table" and Options[1] or Options
            OrbCfg.Mode = string.find(tostring(value), "Seleziona", 1, true) and "select" or "deselect"
        end,
    })
    AdvTab:CreateInput({ Name = "Slot orb", CurrentValue = tostring(OrbCfg.OrbSlot),
        PlaceholderText = "es. 3", RemoveTextAfterFocusLost = false, Flag = "OrbSlot",
        Callback = function(Text)
            local n = tonumber(Text); if n and n >= 1 and n <= 9 then OrbCfg.OrbSlot = math.floor(n) end
        end })
    AdvTab:CreateInput({ Name = "Attesa ritorno orb", CurrentValue = tostring(OrbCfg.Delay),
        PlaceholderText = "es. 0.3", RemoveTextAfterFocusLost = false, Flag = "OrbDelay",
        Callback = function(Text)
            local n = tonumber(Text); if n and n >= 0 and n <= 5 then OrbCfg.Delay = n end
        end })
end

-- =====================================================================
--  SCHEDA DEBUG (completa)
-- =====================================================================
do
    local DebugTab = Window:CreateTab("Debug", 4483362458)

    DebugTab:CreateSection("Stato in tempo reale")
    local lblMe = DebugTab:CreateLabel("Io: in attesa...")
    local lblBoss = DebugTab:CreateLabel("Boss: in attesa...")
    local lblMobs = DebugTab:CreateLabel("Event Mobs: in attesa...")
    local lblGround = DebugTab:CreateLabel("Pavimento: in attesa...")
    local lblRot = DebugTab:CreateLabel("Rotazione: in attesa...")
    local lblBubble = DebugTab:CreateLabel("Bolla: in attesa...")
    local lblTransform = DebugTab:CreateLabel("Trasformazione: in attesa...")

    DebugTab:CreateSection("Eventi")
    local lblEvents = DebugTab:CreateLabel("Nessun evento")

    local startTime = os.clock()
    local events = {}
    local logLines = {}

    local function vec(v) return string.format("%.0f,%.0f,%.0f", v.X, v.Y, v.Z) end
    local function whole(v) return type(v) == "number" and tostring(math.floor(v)) or "?" end
    local function valueOf(i) return (i and type(i.Value) == "number") and whole(i.Value) or "?" end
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
                    lblMe:Set(string.format("Io: pos %s | vita %s/%s | zona %s | slot %s",
                        vec(root.Position),
                        hum and whole(hum.Health) or "?", hum and whole(hum.MaxHealth) or "?",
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
                    lblBoss:Set(string.format("Boss '%s': vita %s/%s | radice %s | dist %s | taglia %.0f",
                        boss.Name,
                        bossHum and whole(bossHum.Health) or "?", bossHum and whole(bossHum.MaxHealth) or "?",
                        bossRoot and vec(bossRoot.Position) or "NESSUNA",
                        distance and string.format("%.0f", distance) or "?", size))
                else
                    lblBoss:Set("Boss '" .. BossCfg.Name .. "': NON TROVATO")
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
                        and string.format("%.0f studs (%s)", (root.Position - hit.Position).Magnitude, hit.Instance.Name)
                        or "NESSUNO nei 500 studs") .. string.format(" | vy %.0f", root.AssemblyLinearVelocity.Y))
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
                lblRot:Set(rotText)
                pcall(function() FarmRotLabel:Set(rotText) end)

                local anchorOn = bubbleAnchorPresent()
                local mobList = root and getBubbleMobRoots(root.Position) or {}
                local lockInst = char and resolve(char, "Status", "LockedOn")
                local lockName = (lockInst and lockInst.Value) and tostring(lockInst.Value) or "nessuno"
                local bubbleText = string.format("Bolla: %s (ancora %s, mob %d) | lock: %s | busy: %s",
                    (anchorOn or #mobList > 0) and "ATTIVA" or "no",
                    anchorOn and "si" or "no", #mobList, lockName,
                    (CastState.busy or isCasting()) and "si" or "no")
                lblBubble:Set(bubbleText)
                pcall(function() FarmBubbleLabel:Set(bubbleText) end)

                local transformText = "Trasformazione: " .. (char and transformSignature(char) or "?")
                lblTransform:Set(transformText)
                pcall(function() FarmTransformLabel:Set(transformText) end)

                local toolsLine = toolsText()
                pcall(function() FarmToolsLabel:Set(toolsLine) end)
                pcall(function() FarmStuckLabel:Set(StuckCfg.statusText) end)

                if root then
                    if prevMe and (root.Position - prevMe).Magnitude > 60 then
                        pushEvent(string.format("IO spostato di %.0f studs", (root.Position - prevMe).Magnitude))
                    end
                    prevMe = root.Position
                end
                if bossRoot then
                    if prevBoss and (bossRoot.Position - prevBoss).Magnitude > 60 then
                        pushEvent(string.format("BOSS spostato di %.0f studs", (bossRoot.Position - prevBoss).Magnitude))
                    end
                    prevBoss = bossRoot.Position
                end
                local hasBoss = boss ~= nil
                if prevHasBoss ~= nil and hasBoss ~= prevHasBoss then
                    pushEvent(hasBoss and "boss ricomparso" or "boss SPARITO")
                end
                prevHasBoss = hasBoss
                if hasGround ~= nil then
                    if prevHasGround ~= nil and hasGround ~= prevHasGround then
                        pushEvent(hasGround and "pavimento tornato" or "pavimento SPARITO")
                    end
                    prevHasGround = hasGround
                end

                lblEvents:Set(#events > 0 and table.concat(events, "\n") or "Nessun evento")
                table.insert(logLines, string.format("[%s] io=%s boss=%s dist=%s pavimento=%s",
                    fmtTime(now - startTime),
                    root and vec(root.Position) or "-",
                    bossRoot and vec(bossRoot.Position) or "-",
                    distance and string.format("%.0f", distance) or "?",
                    tostring(hasGround)))
                while #logLines > 200 do table.remove(logLines, 1) end
            end)
            task.wait(0.5)
        end
    end)

    DebugTab:CreateSection("Azioni rapide")

    DebugTab:CreateButton({
        Name = "Copia stato del boss adesso",
        Callback = function()
            local lines = { "=== Boss ===" }
            local boss = getAtomMax()
            if not boss then
                table.insert(lines, "NON TROVATO in Event Mobs")
            else
                local hum = boss:FindFirstChildOfClass("Humanoid")
                local root = boss:FindFirstChild("HumanoidRootPart")
                table.insert(lines, "Nome: " .. boss.Name .. " (" .. boss.ClassName .. ")")
                table.insert(lines, "Vita: " .. (hum and (math.floor(hum.Health) .. "/" .. math.floor(hum.MaxHealth)) or "n/d"))
                table.insert(lines, "HRP: " .. (root and vec(root.Position) or "ASSENTE"))
                table.insert(lines, "Figli: " .. #boss:GetChildren())
                for i, c in ipairs(boss:GetChildren()) do
                    if i > 30 then break end
                    table.insert(lines, "  - " .. c.ClassName .. " " .. c.Name)
                end
            end
            table.insert(lines, "=== Anti-blocco ===")
            table.insert(lines, "Livello: " .. StuckCfg.level .. " | Episodi: " .. StuckCfg.episodes)
            table.insert(lines, "Idle: " .. string.format("%.1fs", os.clock() - StuckCfg.lastProgress))
            table.insert(lines, "Stato: " .. StuckCfg.statusText)
            table.insert(lines, "Uscita: " .. StuckCfg.leaveLog)
            local out = table.concat(lines, "\n")
            print(out)
            if type(setclipboard) == "function" then pcall(setclipboard, out); toast("Debug", "Copiato negli appunti") end
        end,
    })

    DebugTab:CreateButton({
        Name = "Copia le ultime azioni",
        Callback = function()
            local lines = { "=== Ultime azioni (" .. #Guard.recent .. ") ===" }
            for _, item in ipairs(Guard.recent) do
                table.insert(lines, string.format("[%.1fs fa] %s", os.clock() - item.t, item.text))
            end
            local out = table.concat(lines, "\n")
            print(out)
            if type(setclipboard) == "function" then pcall(setclipboard, out); toast("Debug", "Log copiato") end
        end,
    })

    DebugTab:CreateButton({
        Name = "Cattura finestra di conferma",
        Callback = function()
            task.spawn(function()
                local found = {}
                local roots = {}
                local pg = LocalPlayer:FindFirstChild("PlayerGui")
                if pg then table.insert(roots, pg) end
                if CoreGui then table.insert(roots, CoreGui) end
                for _, root in ipairs(roots) do
                    for _, obj in ipairs(root:GetDescendants()) do
                        if obj:IsA("GuiButton") and obj.Visible then
                            local txt = ""
                            if obj:IsA("TextButton") then txt = obj.Text
                            else
                                local lbl = obj:FindFirstChildWhichIsA("TextLabel", true)
                                if lbl then txt = lbl.Text end
                            end
                            local l = string.lower(txt)
                            if l ~= "" and (string.find(l, "confirm", 1, true)
                                or string.find(l, "yes", 1, true)
                                or string.find(l, "ok", 1, true)
                                or string.find(l, "accept", 1, true)
                                or string.find(l, "leave", 1, true)) then
                                table.insert(found, obj)
                            end
                        end
                    end
                end
                if #found == 0 then
                    toast("Debug", "Nessun pulsante conferma visibile. Apri il popup e riprova.")
                    return
                end
                local lines = { "Pulsanti trovati:" }
                for i, b in ipairs(found) do
                    table.insert(lines, string.format("%d. [%s] %s",
                        i, (b:IsA("TextButton") and b.Text or "?"), b:GetFullName()))
                end
                local out = table.concat(lines, "\n")
                print(out)
                if type(setclipboard) == "function" then pcall(setclipboard, out) end
                if found[1] then
                    StuckCfg.confirmPath = found[1]:GetFullName()
                    StuckCfg.confirmText = found[1]:IsA("TextButton") and found[1].Text or ""
                    toast("Debug", "Path salvato: " .. StuckCfg.confirmPath)
                end
            end)
        end,
    })

    DebugTab:CreateButton({
        Name = "Copia log Debug",
        Callback = function()
            local out = table.concat(logLines, "\n")
            print(out)
            if type(setclipboard) == "function" then pcall(setclipboard, out); toast("Debug", "Log completo copiato") end
        end,
    })

    DebugTab:CreateButton({
        Name = "Prova uscita ADESSO (Leave + conferma)",
        Callback = function()
            task.spawn(function()
                local ok = tryLeave()
                toast("Debug", ok and "Uscita riuscita." or ("Fallita: " .. StuckCfg.leaveLog))
            end)
        end,
    })
end

-- =====================================================================
--  CLEANUP
-- =====================================================================
GENV.__AutoGreatDroid = {
    Stop = function()
        Alive = false
        for _, conn in ipairs(Janitor) do pcall(function() conn:Disconnect() end) end
        Janitor = {}
        for _, key in pairs(Running) do
            Running[key] = (Running[key] or 0) + 1
        end
        pcall(function() Rayfield:Destroy() end)
    end,
}

warn("[Auto Great Droid V23] Script caricato. GUI creata.")
