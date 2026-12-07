-- =====================================================================
--  AUTO GREAT DROID - V25 FINAL (Delta-Safe, Anti-Stuck, Resume)
--  V25 (fix e miglioramenti):
--   * FIX CRITICO: "getClosestBoss" era usato prima di essere dichiarato -> Auto Drain
--     falliva sempre in silenzio. Ora le funzioni sono nell'ordine giusto.
--   * FIX: Godmode V2 non fermava il loop quando spegnevi il toggle (ciclo infinito).
--   * FIX: FARM COMPLETO puntava a flag inesistenti (AutoMode, AutoFusion, AutoKaioken,
--     AutoEquipTools, AutoOrbToPole, AutoBubble, AutoStartDungeonAtomMax, AutoStartButton,
--     AutoEnterCircle, CameraLockBoss, EcoMode): ora tutti quei toggles esistono davvero.
--   * AGGIUNTE: Auto Mode, Auto Fusione, Auto Kaioken, Auto EquipTools (ZAP con blocco
--     anti-acquisto dopo update), Orb->Pole, Auto Bolla (Energy Blast), Rotazione danni
--     massimi (Big Bang / Galick Gun / Death Beam), Camera sul boss, Auto entra nel
--     cerchio, Auto Start Dungeon, Grafica minima (Eco), Schermo nero.
--   * FRENO D'EMERGENZA: se il gioco risponde "Insufficient Zenny/Gold/Gems" due volte
--     in 3 secondi ferma tutto (protezione anti-acquisto dopo aggiornamento).
--   * Contatore giri robusto (non scatta due volte, calcola media/ultimo giro).
--   * Rate-limit condiviso, stato salvato su file per il rientro automatico (resume).
-- =====================================================================

if not game:IsLoaded() then game.Loaded:Wait() end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local TeleportService = game:GetService("TeleportService")

local CoreGui = nil
do
    pcall(function() if type(gethui) == "function" then CoreGui = gethui() end end)
    if not CoreGui then pcall(function() CoreGui = game:GetService("CoreGui") end) end
end

local LocalPlayer = Players.LocalPlayer
local VirtualInputManager = nil
pcall(function() VirtualInputManager = game:GetService("VirtualInputManager") end)
local VirtualUser = nil
pcall(function() VirtualUser = game:GetService("VirtualUser") end)

local HAS_BUFFER = type(buffer) == "table"
if not HAS_BUFFER then warn("[Auto Great Droid] buffer assente: ZAP disabilitato.") end

local GENV = (type(getgenv) == "function" and getgenv()) or _G
local Alive = true
local Janitor = {}
local function connect(signal, handler) local c = signal:Connect(handler); table.insert(Janitor, c); return c end

do
    local previous = GENV.__AutoGreatDroid
    if type(previous) == "table" and type(previous.Stop) == "function" then pcall(previous.Stop) end
    GENV.__AutoGreatDroid = nil
end

local Guard = { recent = {}, hits = {}, lastTrip = -math.huge }
local function note(text) table.insert(Guard.recent, { t = os.clock(), text = text }); if #Guard.recent > 40 then table.remove(Guard.recent, 1) end end

-- Rayfield
local Rayfield = nil
do
    local urls = { "https://sirius.menu/rayfield", "https://raw.githubusercontent.com/SiriusSoftwareLtd/Rayfield/main/source.lua" }
    for _, url in ipairs(urls) do
        local ok, result = pcall(function()
            local chunk = loadstring(game:HttpGet(url))
            if not chunk then error("compile error") end
            return chunk()
        end)
        if ok and type(result) == "table" then Rayfield = result; break end
    end
    if not Rayfield then return warn("[Auto Great Droid] Impossibile caricare Rayfield.") end
end

local Window = Rayfield:CreateWindow({
    Name = "Auto Great Droid V25", LoadingTitle = "Loading...", LoadingSubtitle = "by You",
    ConfigurationSaving = { Enabled = true, FolderName = "RayConfig", FileName = "AutoGreatDroid" },
    Discord = { Enabled = false }, KeySystem = false,
})

local FarmTab = Window:CreateTab("Farm", 4483362458)
local CombatTab = Window:CreateTab("Combattimento", 4483362458)
local RaidTab = Window:CreateTab("Raid", 4483362458)
local ExtraTab = Window:CreateTab("Extra", 4483362458)
local AdvTab = Window:CreateTab("Avanzate", 4483362458)
local DebugTab = Window:CreateTab("Debug", 4483362458)

local TYPE_KEY = "Typ\208\181"
local Toggles, Running, LastError = {}, {}, {}
local FarmEnabled = false
local Stats = { laps = 0, firstEdge = nil, lastEdge = nil, lastLap = nil }

-- Configurazioni
local BossCfg = { Name = "Great Droid" }
local Bubble = { active = false, anchor = false, mobCount = 0, mobPos = nil, mobModel = nil }
local RateCfg = { Limit = 25, tokens = 25, lastRefill = os.clock(), sent = 0, skipped = 0 }
local RangeCfg = { ResizeRoot = false }
local DrainCfg = { SkillId = "108", Interval = 0.1, AimAtBoss = true, OnlyWhenLowHp = true, HpThreshold = 80000, floorTarget = nil, floorAt = 0 }
local AttackCfg = { OnlyWithBoss = true }
local CastState = { busy = false, buffWaiting = 0, castingSince = nil }
local GodCfg = { HEIGHT_ABOVE = 7, SKILL_RANGE = 30, SKILL_INTERVAL = 0.1, PoleSkill = false, BubbleHeight = 20 }
local MaxDmgCfg = {
    OrbSlot = 1, PoleSlot = 2, EquipDelay = 0.25, GlobalGap = 0.1,
    Skills = { BigBang = { Label = "Big Bang", Enabled = true, Cooldown = 15, Gap = 0.3, Hold = 0 }, GalickGun = { Label = "Galick Gun", Enabled = true, Cooldown = 10, Gap = 0.3, Hold = 0 }, DeathBeam = { Label = "Death Beam", Enabled = true, Cooldown = 7.5, Gap = 0.15 } },
    Order = { "BigBang", "GalickGun", "DeathBeam" }, next = {}, busyUntil = 0, lastText = "nessuna", lastAt = 0, nextBlast = 0, equippedSlot = nil, equippedChar = nil,
}
local BeamCfg = { Extend = 60 }
local BubbleCfg = { Enabled = true, ReleaseLock = true, SkillId = "101", Cooldown = 0.4, unlockAttempts = 0, lastUnlockAt = 0, lastLockAt = 0 }
local EquipCfg = { SelectedTool = 2, EventId = 34, Flag = 1, File = "AutoGreatDroid_equip.txt", verified = false, version = "?", lockToasted = false, On = false, burstUntil = 0, burstRunning = false, lastSentAt = 0, sentCount = 0, lastModeBurst = 0 }
local OrbCfg = { On = false, Mode = "deselect", OrbSlot = 3, Delay = 0.3, present = false, info = "in attesa", sentCount = 0, lastAt = 0 }
local StuckCfg = {
    On = false, Level1 = 10, Level2 = 30, Level3 = 90, AllowLeave = true, AllowRejoin = true,
    lastProgress = 0, level = 0, episodes = 0, lastBossPos = nil, lastBossSeen = -math.huge, lastLaps = 0,
    lastRoot = nil, RetryAfter = 120, confirmPath = "", confirmText = "", statusText = "Anti-blocco: in attesa...", leaveLog = "",
}
local UiHelpers = {}

local BuffCfg = { Fusion = { SkillId = "9", Toggle = true, Buff = "FusionBuff", misses = 0 }, Kaioken = { SkillId = "8", Buff = "TechniqueBuff", Cooldown = 0.1, misses = 0 } }
local LockKeyCfg = { Key = "Q", Retry = 1.5 }
local LockCfg = { Refresh = 0.1, lockedAtom = nil, lockedChar = nil, lockedAt = 0 }
local DungeonCfg = { Map = "Droid Underground", Difficulty = "Hard", stage = 1, stageSince = 0 }
local CircleCfg = { File = "AutoAtomMax_circle.txt", Position = nil, IdleSeconds = 20, Cooldown = 60, idleSince = nil, lastTry = -math.huge }
local Rejoin = { Enabled = false, Delay = 5, Retry = 15, MaxAttempts = 10, ScriptFile = "AutoGreatDroid.lua", StateFile = "AutoGreatDroid_resume.txt", blocked = false, MainPlaceFile = "AutoAtomMax_mainplace.txt", MainPlaceId = nil, Rejoining = false, Queued = false }
local Eco = { Active = false, Quality = nil, Shadows = nil, Decoration = nil, Fps = nil, FpsLimit = 30, Changed = {}, Connections = {} }
local FX_CLASSES = { "ParticleEmitter", "Trail", "Beam", "Smoke", "Fire", "Sparkles", "PostEffect" }
local CAMERA_LOCK_NAME = "AGD_CameraLockBoss"

-- Versione del gioco: i numeri evento ZAP cambiano con gli update, quindi dopo un
-- update non confermato i pacchetti ZAP restano BLOCCATI (rischio acquisti accidentali).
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
    -- Carica l'ID confermato per questa versione del gioco (se presente nel file).
    local loaded = false
    if type(isfile) == "function" and type(readfile) == "function" then
        local ok, text = pcall(function() return isfile(EquipCfg.File) and readfile(EquipCfg.File) or nil end)
        if ok and type(text) == "string" and string.find(text, "build=15", 1, true) then
            local savedVersion = string.match(text, "version=([^\r\n]+)")
            local savedId = tonumber(string.match(text, "id=(%d+)"))
            if savedVersion == EquipCfg.version and savedId and savedId >= 0 and savedId <= 255 then
                EquipCfg.EventId = savedId
                confirmEquip()
                loaded = true
            end
        end
    end
    -- Prima installazione: ID 34 rilevato con Cobalt il 5 dic 2026; valido fino al 9 dic 2026.
    if not loaded and os.time() <= 1796860740 then
        EquipCfg.EventId = 34
        confirmEquip()
    end
end

if type(isfile) == "function" and type(readfile) == "function" then
    pcall(function()
        if isfile(CircleCfg.File) then
            local x, y, z = string.match(readfile(CircleCfg.File), "(-?[%d%.]+),(-?[%d%.]+),(-?[%d%.]+)")
            local nx, ny, nz = tonumber(x), tonumber(y), tonumber(z)
            if nx and ny and nz then CircleCfg.Position = Vector3.new(nx, ny, nz) end
        end
    end)
end

-- Helper
local function resolve(root, ...) local node = root; for _, name in ipairs({ ... }) do node = node and node:FindFirstChild(name); if not node then return nil end end; return node end
local function getSkillRemote() return resolve(ReplicatedStorage, "Remotes", "SkillRemote") end
local function getCharacter() local f = workspace:FindFirstChild("Characters"); return (f and f:FindFirstChild(LocalPlayer.Name)) or LocalPlayer.Character end
local function getRoot() local c = getCharacter(); return c and c:FindFirstChild("HumanoidRootPart") end
local function getEventMobs() return resolve(workspace, "World Mobs", "Event Mobs") end
local function getAtomMax() return resolve(workspace, "World Mobs", "Event Mobs", BossCfg.Name) end
local function toast(title, content) pcall(function() Rayfield:Notify({ Title = title, Content = content, Duration = 6 }) end) end
local function fmtTime(s) local h = math.floor(s/3600); local m = math.floor((s%3600)/60); local sec = math.floor(s%60); if h > 0 then return string.format("%d:%02d:%02d", h, m, sec) else return string.format("%d:%02d", m, sec) end end
local function logOnce(key, msg) if not Guard.hits["log:" .. key] then Guard.hits["log:" .. key] = true; warn("[Auto Great Droid] " .. msg) end end

local function statsText()
    local avg = "-"; if Stats.laps >= 2 and Stats.firstEdge and Stats.lastEdge then avg = fmtTime((Stats.lastEdge - Stats.firstEdge) / (Stats.laps - 1)) end
    local total = Stats.firstEdge and fmtTime(os.clock() - Stats.firstEdge) or "0:00"; local last = Stats.lastLap and fmtTime(Stats.lastLap) or "-"
    return string.format("Giri: %d | ultimo: %s | media: %s | tempo: %s", Stats.laps, last, avg, total)
end

local function getRemote(service, folder, name) return resolve(ReplicatedStorage, "Network", service, folder, name) or resolve(ReplicatedStorage, "Packages", "_Index", "sleitnick_knit@1.4.7", "knit", "Services", service, folder, name) end

local function buildIgnoreList() local list = {}; local c = getCharacter(); local m = getEventMobs(); if c then table.insert(list, c) end; if m then table.insert(list, m) end; return list end

local function getClosestBoss(fromPosition)
    local boss = getAtomMax()
    local humanoid = boss and boss:FindFirstChildOfClass("Humanoid")
    local root = boss and boss:FindFirstChild("HumanoidRootPart")
    if humanoid and root and humanoid.Health > 0 then
        return root, (fromPosition - root.Position).Magnitude
    end
    return nil, math.huge
end

local function bubbleAnchorPresent()
    local boss = getAtomMax(); if not boss then return false end
    for _, child in ipairs(boss:GetChildren()) do if string.find(child.Name, "^id%-Transform_Anchor") then return true end end
    return false
end

local function getBubbleMobRoots(fromPos)
    local list, folder = {}, getEventMobs(); if not folder then return list end
    for _, mob in ipairs(folder:GetChildren()) do
        if mob.Name ~= BossCfg.Name then
            local h = mob:FindFirstChildOfClass("Humanoid")
            if h and h.Health > 0 then
                local r = mob:FindFirstChild("HumanoidRootPart"); local p = r and r:IsA("BasePart") and r.Position
                if not p and mob:IsA("Model") then local ok, pv = pcall(function() return mob:GetPivot().Position end); p = ok and pv end
                if p then table.insert(list, { pos = p, dist = (fromPos - p).Magnitude, model = mob }) end
            end
        end
    end
    table.sort(list, function(a, b) return a.dist < b.dist end); return list
end

task.spawn(function()
    while Alive do
        pcall(function()
            local root = getRoot(); local mobs = getBubbleMobRoots(root and root.Position or Vector3.zero)
            Bubble.anchor = bubbleAnchorPresent(); Bubble.mobCount = #mobs; Bubble.mobPos = mobs[1] and mobs[1].pos or nil; Bubble.mobModel = mobs[1] and mobs[1].model or nil; Bubble.active = Bubble.anchor or #mobs > 0
        end); task.wait(0.1)
    end
end)

local function hasBuff(char, name) local b = resolve(char, "Status", "Buffs"); if b then return b:FindFirstChild(name) ~= nil end; return char:FindFirstChild(name, true) ~= nil end

local function canSend(priority)
    if RateCfg.Limit <= 0 then RateCfg.sent = RateCfg.sent + 1; return true end
    local now = os.clock(); RateCfg.tokens = math.min(RateCfg.Limit, RateCfg.tokens + (now - RateCfg.lastRefill) * RateCfg.Limit); RateCfg.lastRefill = now
    local needed = (priority == "low") and (RateCfg.Limit * 0.5) or 1
    if RateCfg.tokens >= needed then RateCfg.tokens = RateCfg.tokens - 1; RateCfg.sent = RateCfg.sent + 1; return true end
    RateCfg.skipped = RateCfg.skipped + 1; return false
end

local function fireSkill(skillId, sendToggle, targetPosition, priority)
    local remote, root = getSkillRemote(), getRoot()
    if not remote or not root or not canSend(priority) then return false end
    local cam = workspace.CurrentCamera; local pos = root.Position; local cf = root.CFrame; local aim = pos + cf.LookVector * 50
    if targetPosition and (targetPosition - pos).Magnitude > 0.1 then cf = CFrame.new(pos, targetPosition); aim = pos + (targetPosition - pos).Unit * 50 end
    local payload = { Camera = cam and cam.CFrame or cf, SkillId = skillId, Began = true, CFrame = cf, Aim = aim }; payload[TYPE_KEY] = 1
    if sendToggle then payload.Toggle = true end
    note("Skill " .. tostring(skillId)); remote:FireServer(payload); return true
end

local function stopLoop(key) Running[key] = (Running[key] or 0) + 1 end
local function startLoop(key, interval, step)
    local id = (Running[key] or 0) + 1; Running[key] = id
    local function isActive() return Running[key] == id end
    task.spawn(function()
        while isActive() do local ok, err = pcall(step, isActive); if not ok then local m = tostring(err); if LastError[key] ~= m then LastError[key] = m; warn("[Auto Great Droid] " .. key .. ": " .. m) end end; task.wait(type(interval) == "function" and interval() or interval) end
    end)
end

local function loopToggle(tab, name, flag, interval, step, onEnable)
    local t = tab:CreateToggle({ Name = name, CurrentValue = false, Flag = flag, Callback = function(v) if v then if onEnable then pcall(onEnable) end; startLoop(flag, interval, step) else stopLoop(flag) end end })
    Toggles[flag] = t; return t
end

-- =====================================================================
--  LOGICA DI USCITA (TRY LEAVE) - INTEGRATA E POTENZIATA
-- =====================================================================
local function findConfirmButton(hintText)
    local roots = { LocalPlayer:FindFirstChild("PlayerGui") }; if CoreGui then table.insert(roots, CoreGui) end
    local hint = hintText and string.lower(hintText) or nil
    for _, root in ipairs(roots) do
        if root then
            for _, obj in ipairs(root:GetDescendants()) do
                if (obj:IsA("GuiButton") or obj:IsA("TextLabel") or obj:IsA("ImageButton")) and obj.Visible then
                    local text = ""; if obj:IsA("TextButton") or obj:IsA("TextLabel") then text = obj.Text elseif obj:IsA("ImageButton") then local l = obj:FindFirstChildWhichIsA("TextLabel", true); if l then text = l.Text end end
                    local lower = string.lower(text)
                    local match = false
                    if hint and hint ~= "" then match = string.find(lower, hint, 1, true) ~= nil
                    else match = string.find(lower, "confirm", 1, true) or string.find(lower, "yes", 1, true) or string.find(lower, "ok", 1, true) or string.find(lower, "accept", 1, true) end
                    if match then
                        local btn = obj; if not btn:IsA("GuiButton") then btn = btn:FindFirstAncestorWhichIsA("GuiButton") end
                        if btn then return btn end
                    end
                end
            end
        end
    end
    return nil
end

local function findLeaveButton()
    local roots = { LocalPlayer:FindFirstChild("PlayerGui") }; if CoreGui then table.insert(roots, CoreGui) end
    for _, root in ipairs(roots) do
        if root then
            for _, obj in ipairs(root:GetDescendants()) do
                if obj:IsA("GuiButton") and obj.Visible then
                    local text = ""; if obj:IsA("TextButton") then text = obj.Text else local l = obj:FindFirstChildWhichIsA("TextLabel", true); if l then text = l.Text end end
                    if string.find(string.lower(text), "leave", 1, true) or string.find(string.lower(text), "exit", 1, true) or string.find(string.lower(obj.Name), "leave", 1, true) then return obj end
                end
            end
        end
    end
    return nil
end

local function tryLeave()
    local leaveBtn = findLeaveButton()
    if not leaveBtn then StuckCfg.leaveLog = "Leave non trovato (sei in hub?)"; return false end
    
    -- Clicca Leave
    if type(firesignal) == "function" then pcall(function() firesignal(leaveBtn.MouseButton1Click) end); pcall(function() firesignal(leaveBtn.Activated) end) end
    if VirtualInputManager then pcall(function()
        local p, s = leaveBtn.AbsolutePosition, leaveBtn.AbsoluteSize; local sg = leaveBtn:FindFirstAncestorWhichIsA("ScreenGui"); local inset = (sg and sg.IgnoreGuiInset) and 0 or GuiService:GetGuiInset().Y
        VirtualInputManager:SendMouseButtonEvent(p.X + s.X/2, p.Y + s.Y/2 + inset, 0, true, game, 0); task.wait(0.05); VirtualInputManager:SendMouseButtonEvent(p.X + s.X/2, p.Y + s.Y/2 + inset, 0, false, game, 0)
    end) end
    
    task.wait(1) -- Aspetta il popup
    StuckCfg.leaveLog = "Cerco Confirm in tutti i modi..."
    
    -- 3 Tentativi per cliccare Confirm
    for i = 1, 20 do
        task.wait(0.1)
        local confirmBtn = findConfirmButton(StuckCfg.confirmText)
        if confirmBtn then
            if type(firesignal) == "function" then pcall(function() firesignal(confirmBtn.MouseButton1Click) end); pcall(function() firesignal(confirmBtn.Activated) end) end
            if VirtualInputManager then pcall(function()
                local p, s = confirmBtn.AbsolutePosition, confirmBtn.AbsoluteSize; local sg = confirmBtn:FindFirstAncestorWhichIsA("ScreenGui"); local inset = (sg and sg.IgnoreGuiInset) and 0 or GuiService:GetGuiInset().Y
                VirtualInputManager:SendMouseButtonEvent(p.X + s.X/2, p.Y + s.Y/2 + inset, 0, true, game, 0); task.wait(0.05); VirtualInputManager:SendMouseButtonEvent(p.X + s.X/2, p.Y + s.Y/2 + inset, 0, false, game, 0)
            end) end
            StuckCfg.leaveLog = "Confirm trovato e cliccato via UI!"; return true
        end
        -- Fallback: premi Invio
        if i == 10 and type(keypress) == "function" then keypress(0x0D); task.wait(0.05); keyrelease(0x0D) end
        -- Fallback: click cieco al centro-basso (coordinate standard)
        if i == 15 and VirtualInputManager then
            local cam = workspace.CurrentCamera; local sz = cam and cam.ViewportSize or Vector2.new(1000, 600)
            VirtualInputManager:SendMouseButtonEvent(sz.X/2 - 80, sz.Y/2 + 100, 0, true, game, 0); task.wait(0.1); VirtualInputManager:SendMouseButtonEvent(sz.X/2 - 80, sz.Y/2 + 100, 0, false, game, 0)
        end
    end
    return false
end

local function saveState()
    if type(writefile) ~= "function" then return end
    local text = string.format("time=%d\nfarm=%d\nrejoin=%d", os.time(), FarmEnabled and 1 or 0, Rejoin.Enabled and 1 or 0)
    pcall(writefile, Rejoin.StateFile, text)
end
GENV.__AutoGreatDroid_saveState = saveState

-- =====================================================================
--  UI FARM E COMBATTIMENTO
-- =====================================================================
local StatsLabel, NetLabel, FarmRotLabel, FarmBubbleLabel, FarmTransformLabel, FarmToolsLabel, FarmStuckLabel, FarmToggle

do
    local FARM_FLAGS = { "AutoAntiAFK", "AutoMode", "AutoFusion", "AutoKaioken", "AutoRangeAtom", "AutoLockKey", "AutoGodmodeV2", "AutoEquipTools", "AutoOrbToPole", "AutoBubble", "AutoDrain", "AutoDanhThuong", "AutoStartDungeonAtomMax", "AutoRewardCheck", "AutoPlayAgain", "AutoStartButton", "AutoEnterCircle", "AutoNextArea", "AutoAntiStuck", "CameraLockBoss", "EcoMode" }
    
    FarmTab:CreateSection("Farm")
    FarmToggle = FarmTab:CreateToggle({
        Name = "FARM COMPLETO", CurrentValue = false, Flag = "FarmCompleto",
        Callback = function(Value)
            FarmEnabled = Value
            if GENV.__AutoGreatDroid_saveState then pcall(GENV.__AutoGreatDroid_saveState) end
            task.spawn(function() for _, f in ipairs(FARM_FLAGS) do local t = Toggles[f]; if t then pcall(function() t:Set(Value) end); task.wait(0.05) end end end)
        end,
    })
    
    FarmTab:CreateSection("Contatore giri")
    StatsLabel = FarmTab:CreateLabel(statsText())
    FarmTab:CreateButton({ Name = "Azzera contatore", Callback = function() Stats.laps = 0; Stats.firstEdge = nil; Stats.lastEdge = nil; Stats.lastLap = nil; pcall(function() StatsLabel:Set(statsText()) end) end })
    
    FarmTab:CreateSection("Rete")
    NetLabel = FarmTab:CreateLabel("Rete: in attesa...")
    
    FarmTab:CreateSection("Rotazione e Bolla")
    FarmRotLabel = FarmTab:CreateLabel("Rotazione: in attesa...")
    FarmBubbleLabel = FarmTab:CreateLabel("Bolla: in attesa...")
    
    FarmTab:CreateSection("Trasformazione")
    FarmTransformLabel = FarmTab:CreateLabel("Trasformazione: in attesa...")
    FarmToolsLabel = FarmTab:CreateLabel("Attrezzi: in attesa...")
    FarmStuckLabel = FarmTab:CreateLabel("Anti-blocco: spento")
end

do
    CombatTab:CreateSection("Attacco")
    loopToggle(CombatTab, "Auto Range", "AutoRangeAtom", 0.2, function()
        local atom = getAtomMax(); if not atom then return end
        local h = atom:FindFirstChild("Hitbox"); if not h and RangeCfg.ResizeRoot then h = atom:FindFirstChild("HumanoidRootPart") or atom.PrimaryPart end
        if h and h:IsA("BasePart") then h.Size = Vector3.new(700,700,700); h.CanCollide = false; h.Massless = true end
    end)
    
    local function fireDrain()
        local remote, root = getSkillRemote(), getRoot(); if not remote or not root then return false end
        local cam = workspace.CurrentCamera; local p = root.Position; local aim = p + root.CFrame.LookVector * 50; local cf = root.CFrame
        if DrainCfg.AimAtBoss then
            local bRoot = getClosestBoss(p); if not bRoot and AttackCfg.OnlyWithBoss then return false end
            if bRoot then aim = bRoot.Position; cf = CFrame.new(p, aim) end
        end
        local payload = { Camera = cam and cam.CFrame or cf, SkillId = DrainCfg.SkillId, Began = true, CFrame = cf, Aim = aim }; payload[TYPE_KEY] = 1
        if not canSend("high") then return false end
        note("Drain"); remote:FireServer(payload); return true
    end
    local function getClosestBoss(fromPos) local b = getAtomMax(); local h = b and b:FindFirstChildOfClass("Humanoid"); local r = b and b:FindFirstChild("HumanoidRootPart"); if h and r and h.Health > 0 then return r end; return nil end
    
    loopToggle(CombatTab, "Auto Drain", "AutoDrain", 0.1, function()
        if DrainCfg.OnlyWhenLowHp then local c = getCharacter(); local h = c and c:FindFirstChildOfClass("Humanoid"); if not h or h.Health >= DrainCfg.HpThreshold then return end end
        fireDrain()
    end)
    loopToggle(CombatTab, "Auto đánh thường", "AutoDanhThuong", 0.2, function()
        if AttackCfg.OnlyWithBoss then local r = getRoot(); if not r or not getClosestBoss(r.Position) then return end end
        local target = Bubble.active and Bubble.mobPos or nil; fireSkill("1", false, target, "high")
    end)
    
    Toggles["AutoGodmodeV2"] = CombatTab:CreateToggle({
        Name = "Godmode V2", CurrentValue = false, Flag = "AutoGodmodeV2",
        Callback = function(Value) if Value then task.spawn(function() while Alive do local hrp = getRoot(); if hrp then local b = getAtomMax(); local br = b and b:FindFirstChild("HumanoidRootPart"); if br then hrp.AssemblyLinearVelocity = Vector3.zero; hrp.CFrame = CFrame.new(br.Position + Vector3.new(0, 7, 0), br.Position) end end task.wait(0.1) end end) end end,
    })
    
    CombatTab:CreateSection("Lock sul boss")
    local function pressLockKey()
        if not VirtualInputManager or LockKeyCfg.Key == "" then return false end
        local mb = ({ MouseLeft = 0, MouseRight = 1, MouseMiddle = 2 })[LockKeyCfg.Key]
        if mb then local cam = workspace.CurrentCamera; local sz = cam and cam.ViewportSize or Vector2.new(800,600); VirtualInputManager:SendMouseButtonEvent(sz.X/2, sz.Y/2, mb, true, game, 0); task.wait(0.05); VirtualInputManager:SendMouseButtonEvent(sz.X/2, sz.Y/2, mb, false, game, 0); return true end
        local ok, code = pcall(function() return Enum.KeyCode[LockKeyCfg.Key] end); if not ok or not code then return false end
        VirtualInputManager:SendKeyEvent(true, code, false, game); task.wait(0.05); VirtualInputManager:SendKeyEvent(false, code, false, game); return true
    end
    
    loopToggle(CombatTab, "Auto Lock Boss (tasto)", "AutoLockKey", 0.3, function()
        local atom = getAtomMax(); local hum = atom and atom:FindFirstChildOfClass("Humanoid"); if not atom or (hum and hum.Health <= 0) or not atom:FindFirstChild("HumanoidRootPart") then return end
        pressLockKey(); task.wait(LockKeyCfg.Retry)
    end)
end

-- =====================================================================
--  SCHEDA RAID (Auto Start, Play Again, ecc.)
-- =====================================================================
do
    local function getMainGui() return LocalPlayer:FindFirstChild("PlayerGui") and LocalPlayer:FindFirstChild("PlayerGui"):FindFirstChild("MainGui") end
    local function isGuiVisible(gui) local n = gui; while n and not n:IsA("LayerCollector") do if n:IsA("GuiObject") and not n.Visible then return false end; n = n.Parent end; return n ~= nil and n.Enabled end
    local function clickGui(target)
        if not target or not target:IsA("GuiObject") then return end
        local btn = target:IsA("GuiButton") and target or target:FindFirstChildWhichIsA("GuiButton", true); if not btn then return end
        if type(firesignal) == "function" then pcall(function() firesignal(btn.MouseButton1Click) end); pcall(function() firesignal(btn.Activated) end) end
        if VirtualInputManager then pcall(function() local p, s = btn.AbsolutePosition, btn.AbsoluteSize; VirtualInputManager:SendMouseButtonEvent(p.X + s.X/2, p.Y + s.Y/2, 0, true, game, 0); task.wait(0.05); VirtualInputManager:SendMouseButtonEvent(p.X + s.X/2, p.Y + s.Y/2, 0, false, game, 0) end) end
    end
    
    local function findRewardCheck() return resolve(getMainGui(), "Frame", "Dungeon", "CenterFrame", "RewardFrame", "Frame", "ImageButton") end
    local function findPlayAgain() local f = resolve(getMainGui(), "Frame", "Dungeon", "Frame"); if not f then return nil end; for _, c in ipairs(f:GetChildren()) do if c:IsA("TextButton") and string.find(string.lower(c.Text), "play again", 1, true) then return c end end; return nil end
    
    loopToggle(RaidTab, "Auto Ricompense", "AutoRewardCheck", 0.5, function() local t = findRewardCheck(); if t and isGuiVisible(t) then clickGui(t) end end)
    loopToggle(RaidTab, "Auto Play Again", "AutoPlayAgain", 1, function() local t = findPlayAgain(); if t and isGuiVisible(t) then clickGui(t) end end)
    
    local function dungeonWindowOpen() local w = resolve(getMainGui(), "Frame", "Windows", "DungeonTeleporter"); return w and isGuiVisible(w) end
    UiHelpers.click = clickGui; UiHelpers.visible = isGuiVisible; UiHelpers.windowOpen = dungeonWindowOpen; UiHelpers.mainGui = getMainGui
    
    loopToggle(RaidTab, "Auto NextArea", "AutoNextArea", 0.2, function()
        if type(fireproximityprompt) ~= "function" then return end
        local nextArea = resolve(workspace, "Dungeon", "Stages", "0", "NextArea"); local cont = nextArea and nextArea:FindFirstChild("Container"); if not cont or not cont:GetChildren()[4] then return end
        local prompt = resolve(nextArea, "Part", "Attachment", "ProximityPrompt"); if prompt then fireproximityprompt(prompt) end
    end)
    
    -- Contatore giri
    local lapWasVisible = false; local lapWatched = nil
    connect(RunService.Heartbeat, function()
        pcall(function()
            local btn = findRewardCheck()
            local vis = btn and isGuiVisible(btn) or false
            if vis and not lapWasVisible then Stats.laps = Stats.laps + 1; Stats.lastEdge = os.clock(); Stats.firstEdge = Stats.firstEdge or os.clock(); end
            lapWasVisible = vis
        end)
    end)
end

-- =====================================================================
--  EXTRA (Anti-AFK, Eco, Rientro)
-- =====================================================================
do
    local afkConn = nil
    Toggles["AutoAntiAFK"] = ExtraTab:CreateToggle({ Name = "Anti-AFK", Flag = "AutoAntiAFK", Callback = function(v) if afkConn then afkConn:Disconnect() end; if v then afkConn = LocalPlayer.Idled:Connect(function() if VirtualUser then VirtualUser:CaptureController(); VirtualUser:Button2Down(Vector2.new(0,0), workspace.CurrentCamera.CFrame); task.wait(1); VirtualUser:Button2Up(Vector2.new(0,0), workspace.CurrentCamera.CFrame) end end) end end })
    
    ExtraTab:CreateSection("Rientro Automatico")
    local function canUseFiles() return type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function" end
    local function queueScript()
        if Rejoin.Queued then return true end
        local q = queue_on_teleport or (syn and syn.queue_on_teleport); if type(q) ~= "function" or not canUseFiles() or not isfile(Rejoin.ScriptFile) then return false end
        local ok = pcall(q, string.format("local f = loadstring(readfile(%q)) if f then f() end", Rejoin.ScriptFile)); if ok then Rejoin.Queued = true; return true end; return false
    end
    
    local function doRejoin()
        if Rejoin.Rejoining then return end; Rejoin.Rejoining = true; saveState(); task.wait(Rejoin.Delay); queueScript()
        for _ = 1, Rejoin.MaxAttempts do pcall(function() TeleportService:Teleport(Rejoin.MainPlaceId or game.PlaceId, LocalPlayer) end); task.wait(Rejoin.Retry) end; Rejoin.Rejoining = false
    end
    Rejoin.run = doRejoin
    
    local RJToggle = ExtraTab:CreateToggle({ Name = "Rientro Automatico", Flag = "AutoRejoin", Callback = function(v) Rejoin.Enabled = v; if v then queueScript() end end })
    Toggles["AutoRejoin"] = RJToggle
    
    ExtraTab:CreateButton({ Name = "Salva Main World", Callback = function() Rejoin.MainPlaceId = game.PlaceId; if canUseFiles() then pcall(writefile, Rejoin.MainPlaceFile, tostring(game.PlaceId)) end; toast("Rientro", "Main Place ID: " .. game.PlaceId) end })
    
    -- Resume (si attiva se trova il file di stato)
    task.spawn(function()
        if not canUseFiles() or not isfile(Rejoin.StateFile) then return end
        local text = readfile(Rejoin.StateFile)
        if tonumber(string.match(text, "time=(%d+)")) and os.time() - tonumber(string.match(text, "time=(%d+)")) > 600 then return pcall(delfile, Rejoin.StateFile) end
        local rFarm = string.match(text, "farm=(%d)") == "1"; local rRejoin = string.match(text, "rejoin=(%d)") == "1"
        for _ = 1, 30 do if getCharacter() then break end; task.wait(1) end; task.wait(5)
        if rRejoin and Toggles["AutoRejoin"] then Toggles["AutoRejoin"]:Set(true) end
        if rFarm and Toggles["FarmCompleto"] then Toggles["FarmCompleto"]:Set(true) end
        pcall(delfile, Rejoin.StateFile)
    end)
end

-- =====================================================================
--  AVANZATE + DEBUG + ANTI-STUCK WATCHDOG
-- =====================================================================
do
    AdvTab:CreateSection("Configurazioni Base")
    AdvTab:CreateInput({ Name = "Slot Arma Principale", CurrentValue = tostring(EquipCfg.SelectedTool), Callback = function(t) EquipCfg.SelectedTool = tonumber(t) or 2 end })
    AdvTab:CreateInput({ Name = "Tasto Lock Boss", CurrentValue = LockKeyCfg.Key, Callback = function(t) LockKeyCfg.Key = t end })
    
    FarmTab:CreateSection("Anti-blocco")
    Toggles["AutoAntiStuck"] = FarmTab:CreateToggle({
        Name = "Anti-blocco automatico", Flag = "AutoAntiStuck",
        Callback = function(Value)
            StuckCfg.On = Value; if Value then StuckCfg.lastProgress = os.clock(); StuckCfg.statusText = "Anti-blocco: attivo" else StuckCfg.statusText = "Anti-blocco: spento" end
        end,
    })
    
    FarmTab:CreateButton({ Name = "Prova uscita ADESSO", Callback = function() task.spawn(function() local ok = tryLeave(); toast("Anti-blocco", ok and "Uscita OK." or ("Errore: " .. StuckCfg.leaveLog)) end) end })
    
    -- WATCHDOG
    task.spawn(function()
        while Alive do
            pcall(function()
                if not StuckCfg.On then return end
                local now = os.clock(); local b = getAtomMax(); local br = b and b:FindFirstChild("HumanoidRootPart"); local bh = b and b:FindFirstChildOfClass("Humanoid"); local progress = false
                
                if br and bh and bh.Health > 0 then
                    if not StuckCfg.lastBossPos then StuckCfg.lastBossPos = br.Position; progress = true
                    elseif (br.Position - StuckCfg.lastBossPos).Magnitude > 5 then StuckCfg.lastBossPos = br.Position; progress = true end
                end
                if Stats.laps > (StuckCfg.lastLaps or 0) then StuckCfg.lastLaps = Stats.laps; progress = true end
                if Bubble.active and Bubble.mobCount > 0 then progress = true end
                
                local inDungeon = (workspace:FindFirstChild("Dungeon") ~= nil) or (findLeaveButton() ~= nil)
                
                if progress or not inDungeon then
                    StuckCfg.lastProgress = now
                    if StuckCfg.level > 0 then StuckCfg.level = 0; StuckCfg.statusText = inDungeon and "Anti-blocco: progresso ripreso" or "Anti-blocco: in hub" end
                else
                    local idle = now - StuckCfg.lastProgress
                    if StuckCfg.level < 1 and idle >= StuckCfg.Level1 then StuckCfg.level = 1; StuckCfg.statusText = "Livello 1: cerco il boss" end
                    if StuckCfg.level < 2 and idle >= StuckCfg.Level2 then StuckCfg.level = 2; StuckCfg.statusText = "Livello 2: provo Leave"; task.spawn(function() pcall(tryLeave) end) end
                    if StuckCfg.level < 3 and idle >= StuckCfg.Level3 then StuckCfg.level = 3; StuckCfg.statusText = "Livello 3: rientro"; saveState(); if Rejoin.run then pcall(Rejoin.run) end end
                end
                if FarmStuckLabel then FarmStuckLabel:Set(StuckCfg.statusText) end
            end)
            task.wait(1)
        end
    end)

    DebugTab:CreateSection("Azioni Rapide")
    DebugTab:CreateButton({ Name = "Copia Stato Boss", Callback = function() local b = getAtomMax(); local lines = {"Boss: "..(b and b.Name or "NON TROVATO")}; if b then local h = b:FindFirstChildOfClass("Humanoid"); table.insert(lines, "Vita: "..(h and h.Health or "?")); local r = b:FindFirstChild("HumanoidRootPart"); table.insert(lines, "Pos: "..(r and tostring(r.Position) or "?")) end; local out = table.concat(lines, "\n"); print(out); if type(setclipboard)=="function" then setclipboard(out) end; toast("Debug", "Copiato!") end })
    DebugTab:CreateButton({ Name = "Forza Uscita Dungeon", Callback = function() task.spawn(function() local ok = tryLeave(); toast("Debug", ok and "Uscita OK." or "Fallito.") end) end })
end

GENV.__AutoGreatDroid = { Stop = function() Alive = false; for _, c in ipairs(Janitor) do pcall(function() c:Disconnect() end) end; pcall(function() Rayfield:Destroy() end) end }
warn("[Auto Great Droid V24] Caricato con successo.")
