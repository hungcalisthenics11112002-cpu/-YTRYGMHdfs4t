--[[
    ============================================================
    HaoHao098776 v9.8.0 — LOCKCAM với DANH SÁCH ƯU TIÊN NHIỀU NGƯỜI
    ============================================================
    - Thay dropdown đơn bằng danh sách checkbox chọn nhiều người
    - LockCam ưu tiên người đầu tiên trong danh sách còn sống
    - Nút "All" xóa danh sách, quay về chế độ tự động
    - Giữ nguyên mọi tính năng khác
    ============================================================
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local Lighting = game:GetService("Lighting")

local player = Players.LocalPlayer

-- ===== COLORS =====
local NAVY        = Color3.fromRGB(0, 105, 180)
local NAVY_BRIGHT = Color3.fromRGB(0, 160, 230)
local NAVY_DARK   = Color3.fromRGB(12, 40, 70)
local NAVY_TEXT   = Color3.fromRGB(110, 200, 255)
local GRAY_OFF    = Color3.fromRGB(40, 55, 85)
local RED         = Color3.fromRGB(200, 20, 20)
local GREEN       = Color3.fromRGB(0, 200, 80)

local PLAYER_ESP_COLOR = Color3.fromRGB(0, 160, 230)
local NPC_ESP_COLOR    = Color3.fromRGB(255, 40, 40)

local FONT = Enum.Font.SourceSans
local okBold, FONT_BOLD = pcall(function() return Enum.Font.SourceSansBold end)
if not okBold or not FONT_BOLD then FONT_BOLD = FONT end

local okBt, BACKTICK_KEY = pcall(function() return Enum.KeyCode.Backquote end)
if not okBt then BACKTICK_KEY = nil end

-- ===== ANTI DOUBLE-RUN =====
_G.HaoHao098776_TOKEN = (_G.HaoHao098776_TOKEN or 0) + 1
local MY_TOKEN = _G.HaoHao098776_TOKEN
local function isMine() return _G.HaoHao098776_TOKEN == MY_TOKEN end

-- ===== STATE =====
local flyEnabled = false
local noclipEnabled = false
local immortalEnabled = false
local speedEnabled = false
local jumpEnabled = false
local espEnabled = false
local fullBrightEnabled = false
local hitboxEnabled = false
local lockCamEnabled = false
local lockAxis = "XY"
local lockTargetType = "Player"

-- ** DANH SÁCH ƯU TIÊN (chứa Player objects) **
local priorityList = {}   -- danh sách người chơi được chọn (theo thứ tự)
local priorityNames = {}  -- để hiển thị

local character = nil
local humanoid = nil
local rootPart = nil

local bodyVelocity = nil
local flySpeed = 67
local NOCLIP_INTERVAL = 0.5
local lastNoclipTime = 0
local speedValue = 15
local jumpValue = 15
local originalJumpHeight = nil
local originalJumpPower = nil
local jumpSaved = false
local originalWalkSpeed = nil
local originalWalkSpeedSaved = false
local lastSafePos = nil

local SPEED_STEP = 5
local MAX_SPEED = 1000

local guiRefs = {}
local menuVisible = true
local frameDragging = false
local dragOffset = Vector2.zero
local hhDragging = false
local hhDragged = false
local hhDragStart = nil
local hhDragOffset = Vector2.zero
local activeSlider = nil
local savedFramePos = nil
local savedHHPos = nil

local immortalHighlight = nil

-- ===== FULLBRIGHT =====
local originalLighting = {}
local function saveOriginalLighting()
    if next(originalLighting) == nil then
        originalLighting.Brightness = Lighting.Brightness
        originalLighting.Ambient = Lighting.Ambient
        originalLighting.ColorShift_Top = Lighting.ColorShift_Top
        originalLighting.ColorShift_Bottom = Lighting.ColorShift_Bottom
        originalLighting.EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale
        originalLighting.EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale
        originalLighting.OutdoorAmbient = Lighting.OutdoorAmbient
        originalLighting.ShadowSoftness = Lighting.ShadowSoftness
        originalLighting.GlobalShadows = Lighting.GlobalShadows
        originalLighting.Technology = Lighting.Technology
    end
end

local function applyFullBright(v)
    fullBrightEnabled = v
    if guiRefs.fullBrightToggle then guiRefs.fullBrightToggle.setState(v) end
    saveOriginalLighting()
    if v then
        Lighting.Brightness = 1
        Lighting.Ambient = Color3.new(1, 1, 1)
        Lighting.ColorShift_Top = Color3.new(0, 0, 0)
        Lighting.ColorShift_Bottom = Color3.new(0, 0, 0)
        Lighting.EnvironmentDiffuseScale = 1
        Lighting.EnvironmentSpecularScale = 1
        Lighting.OutdoorAmbient = Color3.new(1, 1, 1)
        Lighting.ShadowSoftness = 0
        Lighting.GlobalShadows = false
        Lighting.Technology = Enum.Technology.Legacy
    else
        Lighting.Brightness = originalLighting.Brightness or 0.5
        Lighting.Ambient = originalLighting.Ambient or Color3.new(0.5, 0.5, 0.5)
        Lighting.ColorShift_Top = originalLighting.ColorShift_Top or Color3.new(0, 0, 0)
        Lighting.ColorShift_Bottom = originalLighting.ColorShift_Bottom or Color3.new(0, 0, 0)
        Lighting.EnvironmentDiffuseScale = originalLighting.EnvironmentDiffuseScale or 1
        Lighting.EnvironmentSpecularScale = originalLighting.EnvironmentSpecularScale or 1
        Lighting.OutdoorAmbient = originalLighting.OutdoorAmbient or Color3.new(0.5, 0.5, 0.5)
        Lighting.ShadowSoftness = originalLighting.ShadowSoftness or 0.5
        Lighting.GlobalShadows = originalLighting.GlobalShadows or true
        Lighting.Technology = originalLighting.Technology or Enum.Technology.Future
    end
end

-- ============================================================
--  HÀM TỰ SÁT
-- ============================================================
local function killCharacter()
    local wasImmortal = immortalEnabled
    if wasImmortal then
        applyImmortalState(false)
        if immortalHighlight then
            pcall(function() immortalHighlight:Destroy() end)
            immortalHighlight = nil
        end
        task.wait(0.1)
    end
    pcall(function()
        if character then
            character:BreakJoints()
        elseif humanoid then
            humanoid.Health = 0
        end
    end)
    task.wait(0.2)
    if wasImmortal then
        applyImmortalState(true)
    end
    print("[HaoHao098776] Đã Reset (tự sát)!")
end

local function getSpawnPos()
    local candidates = {}
    for _, v in ipairs(workspace:GetDescendants()) do
        if v:IsA("SpawnLocation") then table.insert(candidates, v.Position) end
    end
    if #candidates > 0 then return candidates[1] end
    return Vector3.new(0, 50, 0)
end

-- ============================================================
--  REMOTE BLOCKER
-- ============================================================
local okHM,  hookMM      = pcall(function() return hookmetamethod end)
local okGNM, getNameCall = pcall(function() return getnamecallmethod end)
local okNCC, newClos     = pcall(function() return newcclosure end)
local okCC,  chkCaller   = pcall(function() return checkcaller end)
local CAN_BLOCK = okHM and okGNM and okNCC and okCC

local BLOCK_DAMAGE_REMOTES = true
local LOG_BLOCKED = true
local AUTO_HEAL = false
local HEAL_REMOTE_NAME = nil

local DAMAGE_KEYWORDS = {
    "damage", "hurt", "hit", "take", "attack", "kill", "death",
    "health", "hp", "dmg", "strike", "ouch", "wound", "injury"
}
local SAFE_KEYWORDS = {
    "move", "jump", "animation", "emote", "chat", "purchase",
    "equip", "unequip", "respawn", "spawn", "ragdoll", "tool",
    "combat", "attack"
}

local function isDangerousRemote(r)
    local n = (r.Name or ""):lower()
    if #n == 0 then return false end
    for _, s in ipairs(SAFE_KEYWORDS) do
        if n:find(s, 1, true) then return false end
    end
    for _, k in ipairs(DAMAGE_KEYWORDS) do
        if n:find(k, 1, true) then return true end
    end
    return false
end

local blockedTotal = 0
local remoteHookInstalled = false
if CAN_BLOCK and BLOCK_DAMAGE_REMOTES then
    pcall(function()
        local oldNamecall = hookMM(game, "__namecall", newClos(function(self, ...)
            if chkCaller() then return oldNamecall(self, ...) end
            local m = getNameCall()
            if type(m) ~= "string" then return oldNamecall(self, ...) end
            if m == "FireServer" or m == "InvokeServer" then
                if typeof(self) == "Instance"
                    and (self:IsA("RemoteEvent") or self:IsA("RemoteFunction"))
                    and isDangerousRemote(self) then
                    blockedTotal = blockedTotal + 1
                    if LOG_BLOCKED then
                        warn(string.format("[HaoHao098776] BLOCKED %s :%s (tong=%d)",
                            self:GetFullName(), m, blockedTotal))
                    end
                    return nil
                end
            end
            return oldNamecall(self, ...)
        end))
        remoteHookInstalled = true
    end)
end
print(string.format("[HaoHao098776] Remote blocker: %s | blocked=%d",
    remoteHookInstalled and "ON" or "OFF (executor thieu hookmetamethod)", blockedTotal))

local healRemote = nil
local function findHealRemote()
    if not AUTO_HEAL then return end
    if HEAL_REMOTE_NAME then
        for _, desc in ipairs(game:GetDescendants()) do
            if (desc:IsA("RemoteEvent") or desc:IsA("RemoteFunction"))
                and desc.Name == HEAL_REMOTE_NAME then
                healRemote = desc
                return
            end
        end
    end
end

-- ============================================================
--  IMMORTAL
-- ============================================================
local immortalHookInstalled = false

local function installImmortalHook()
    if not okHM or not okGNM or not okNCC or not okCC then return end
    if immortalHookInstalled then return end
    local ok, err = pcall(function()
        local old = hookMM(game, "__namecall", newClos(function(self, ...)
            if chkCaller() then return old(self, ...) end
            local m = getNameCall()
            if type(m) ~= "string" then return old(self, ...) end
            local hum = humanoid
            if m == "TakeDamage" and self == hum then
                return nil
            end
            if m == "BreakJoints" and self == character then
                return nil
            end
            if m == "ChangeState" and self == hum then
                local st = select(1, ...)
                if st == Enum.HumanoidStateType.Dead then return nil end
            end
            if (m == "Destroy" or m == "Remove" or m == "ClearAllChildren") and self == character then
                if hum and hum.Health <= 1 then return nil end
            end
            return old(self, ...)
        end))
        immortalHookInstalled = true
    end)
    if not ok then
        warn("[HaoHao098776] installImmortalHook ERROR: " .. tostring(err))
    end
end

local function reviveHumanoid()
    pcall(function()
        if not humanoid then return end
        humanoid.BreakJointsOnDeath = false
        if humanoid.Health <= 1 then
            humanoid.Health = humanoid.MaxHealth
        end
        pcall(function() humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false) end)
        pcall(function()
            if humanoid:GetState() == Enum.HumanoidStateType.Dead then
                humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
            end
        end)
    end)
end

local function bindImmortalHealth()
    if not humanoid then return end
    pcall(function()
        humanoid.BreakJointsOnDeath = false
    end)
end

local diedConn = nil
local function bindImmortalDeath()
    if not humanoid then return end
    if diedConn then pcall(function() diedConn:Disconnect() end) end
    diedConn = humanoid.Died:Connect(function()
        if not isMine() then return end
        if immortalEnabled then
            pcall(reviveHumanoid)
            showImmortalFeedback("GOD MODE", Color3.fromRGB(255, 220, 60))
        end
    end)
end

local function showImmortalFeedback(text, color)
    pcall(function()
        if not character or not rootPart then return end
        local bg = Instance.new("BillboardGui")
        bg.Size = UDim2.new(0, 200, 0, 36)
        bg.AlwaysOnTop = true
        bg.Adornee = rootPart
        bg.StudsOffset = Vector3.new(0, 4.5, 0)
        local lab = Instance.new("TextLabel")
        lab.Size = UDim2.new(1, 0, 1, 0)
        lab.BackgroundTransparency = 1
        lab.Font = FONT_BOLD
        lab.Text = text
        lab.TextColor3 = color
        lab.TextSize = 20
        lab.TextStrokeTransparency = 0
        lab.Parent = bg
        bg.Parent = rootPart
        task.delay(1.6, function()
            pcall(function() bg:Destroy() end)
        end)
    end)
end

local function updateImmortalHighlight()
    if immortalHighlight then
        pcall(function() immortalHighlight:Destroy() end)
        immortalHighlight = nil
    end
    if immortalEnabled and character then
        local h = Instance.new("Highlight")
        h.FillTransparency = 1
        h.OutlineTransparency = 0
        h.OutlineColor = Color3.fromRGB(0, 255, 0)
        h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        h.Parent = character
        immortalHighlight = h
    end
end

-- ============================================================
--  FLY
-- ============================================================
local function enableFly()
    if not rootPart then return end
    if bodyVelocity and bodyVelocity.Parent then return end
    pcall(function()
        bodyVelocity = Instance.new("BodyVelocity")
        bodyVelocity.MaxForce = Vector3.new(9e4, 9e4, 9e4)
        bodyVelocity.Velocity = Vector3.zero
        bodyVelocity.Parent = rootPart
    end)
end

local function disableFly()
    pcall(function()
        if bodyVelocity then bodyVelocity:Destroy() end
    end)
    bodyVelocity = nil
end

local function applyFlyState(v)
    flyEnabled = v
    if v then pcall(enableFly) else pcall(disableFly) end
    if guiRefs.flyToggle then guiRefs.flyToggle.setState(v) end
end

-- ============================================================
--  NOCLIP
-- ============================================================
local function applyNoclip()
    if not character then return end
    for _, part in ipairs(character:GetDescendants()) do
        if part:IsA("BasePart") then
            part.CanCollide = false
        end
    end
end

local function restoreCollision()
    if not character then return end
    for _, part in ipairs(character:GetDescendants()) do
        if part:IsA("BasePart") then
            part.CanCollide = true
        end
    end
end

local function applyNoclipState(v)
    noclipEnabled = v
    if not v then pcall(restoreCollision) end
    if guiRefs.noclipToggle then guiRefs.noclipToggle.setState(v) end
end

-- ============================================================
--  SPEED
-- ============================================================
local function applySpeedState(v)
    speedEnabled = v
    if v then
        if humanoid then
            if not originalWalkSpeedSaved then
                originalWalkSpeed = humanoid.WalkSpeed
                originalWalkSpeedSaved = true
            end
            pcall(function() humanoid.WalkSpeed = speedValue end)
        end
    else
        if humanoid then
            pcall(function() humanoid.WalkSpeed = originalWalkSpeed or 16 end)
        end
    end
    if guiRefs.speedToggle then guiRefs.speedToggle.setState(v) end
end

local function applySpeedValue(v)
    speedValue = v
    if speedEnabled and humanoid then
        pcall(function() humanoid.WalkSpeed = v end)
    end
end

-- ============================================================
--  JUMP
-- ============================================================
local function applyJumpState(v)
    jumpEnabled = v
    if guiRefs.jumpToggle then guiRefs.jumpToggle.setState(v) end
    if v then
        if not jumpSaved and humanoid then
            pcall(function()
                originalJumpHeight = humanoid.JumpHeight
                originalJumpPower = humanoid.JumpPower
                jumpSaved = true
            end)
        end
        pcall(applyJumpValue, jumpValue)
    else
        if humanoid then
            pcall(function()
                if originalJumpHeight ~= nil then
                    humanoid.JumpHeight = originalJumpHeight
                else
                    humanoid.JumpHeight = 7.2
                end
                if originalJumpPower ~= nil then
                    humanoid.JumpPower = originalJumpPower
                else
                    humanoid.JumpPower = 50
                end
            end)
        end
    end
end

local function applyJumpValue(v)
    if not humanoid then return end
    pcall(function()
        humanoid.JumpHeight = v * 0.144
        humanoid.JumpPower = v
    end)
end

local function jumpBoost()
    pcall(function()
        if humanoid then humanoid.Jump = true end
    end)
end

-- ============================================================
--  ESP
-- ============================================================
local ESP_CHECK_INTERVAL = 0.4
local NPC_CHECK_INTERVAL = 1.0
local lastESPCheck = 0
local lastNPCCheck = 0

local espObjects = {}
local espNPCs = {}
local espHooks = {}

local function destroyESPData(data)
    if not data then return end
    pcall(function() if data.Outline then data.Outline:Destroy() end end)
    pcall(function() if data.Tag then data.Tag:Destroy() end end)
end

local function makeESPOutline(target, color)
    local okH, hi = pcall(function()
        local h = Instance.new("Highlight")
        h.FillTransparency = 1
        h.OutlineTransparency = 0
        h.OutlineColor = color
        h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        h.Parent = target
        return h
    end)
    if okH and hi then return hi end
    local root = target:IsA("Model") and (target:FindFirstChild("HumanoidRootPart")
        or target:FindFirstChild("Torso") or target:FindFirstChild("UpperTorso")) or nil
    if root then
        local okB, box = pcall(function()
            local b = Instance.new("BoxHandleAdornment")
            b.Size = root.Size + Vector3.new(0.6, 0.6, 0.6)
            b.Adornee = root
            b.Color3 = color
            b.AlwaysOnTop = true
            b.Transparency = 0
            b.ZIndex = 5
            b.Parent = root
            return b
        end)
        if okB and box then return box end
    end
    return nil
end

local function makeESPTag(adornee, text, color)
    local ok, bg = pcall(function()
        local b = Instance.new("BillboardGui")
        b.Size = UDim2.new(0, 170, 0, 30)
        b.AlwaysOnTop = true
        b.Adornee = adornee
        b.StudsOffset = Vector3.new(0, 3.4, 0)
        local lab = Instance.new("TextLabel")
        lab.Size = UDim2.new(1, 0, 1, 0)
        lab.BackgroundTransparency = 0.55
        lab.BackgroundColor3 = Color3.fromRGB(8, 8, 16)
        lab.Font = FONT_BOLD
        lab.Text = text
        lab.TextColor3 = color
        lab.TextSize = 14
        lab.TextStrokeTransparency = 0.2
        lab.Parent = b
        return b
    end)
    if ok and bg then
        bg.Parent = adornee
        return bg
    end
    return nil
end

local function healPlayerESP(p, data)
    local char = p.Character
    if not char then
        if data then
            destroyESPData(data)
            espObjects[p] = nil
        end
        return
    end
    local root = char:FindFirstChild("HumanoidRootPart")
        or char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")
    if not root then return end
    if not data then
        data = { Outline = nil, Tag = nil }
        espObjects[p] = data
    end
    if not data.Outline or not data.Outline.Parent then
        pcall(function() if data.Outline then data.Outline:Destroy() end end)
        data.Outline = makeESPOutline(char, PLAYER_ESP_COLOR)
    end
    if not data.Tag or not data.Tag.Parent then
        pcall(function() if data.Tag then data.Tag:Destroy() end end)
        data.Tag = makeESPTag(root, p.Name, PLAYER_ESP_COLOR)
    end
end

local function refreshPlayerESP()
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= player then
            pcall(function() healPlayerESP(p, espObjects[p]) end)
        end
    end
end

local function isNPCModel(model)
    if model == character then return false end
    if not model:IsA("Model") then return false end
    if Players:GetPlayerFromCharacter(model) then return false end
    if model:FindFirstChildOfClass("Humanoid") then return true end
    return false
end

local function healNPCESP(model, data)
    if not model or not model.Parent then
        if data then
            destroyESPData(data)
            espNPCs[model] = nil
        end
        return
    end
    local hum = model:FindFirstChildOfClass("Humanoid")
    if not hum then
        if data then
            destroyESPData(data)
            espNPCs[model] = nil
        end
        return
    end
    local root = model:FindFirstChild("HumanoidRootPart")
        or model:FindFirstChild("Torso") or model:FindFirstChild("UpperTorso")
    if not root then return end
    if not data then
        data = { Outline = nil, Tag = nil }
        espNPCs[model] = data
    end
    if not data.Outline or not data.Outline.Parent then
        pcall(function() if data.Outline then data.Outline:Destroy() end end)
        data.Outline = makeESPOutline(model, NPC_ESP_COLOR)
    end
    if not data.Tag or not data.Tag.Parent then
        pcall(function() if data.Tag then data.Tag:Destroy() end end)
        data.Tag = makeESPTag(root, "[NPC] " .. model.Name, NPC_ESP_COLOR)
    end
end

local function refreshNPCESP()
    local seen = {}
    for _, desc in ipairs(workspace:GetDescendants()) do
        if desc:IsA("Model") and isNPCModel(desc) then
            seen[desc] = true
            pcall(function() healNPCESP(desc, espNPCs[desc]) end)
        end
    end
    for m, data in pairs(espNPCs) do
        if not seen[m] then
            destroyESPData(data)
            espNPCs[m] = nil
        end
    end
end

local function clearAllESP()
    for _, data in pairs(espObjects) do destroyESPData(data) end
    espObjects = {}
    for _, data in pairs(espNPCs) do destroyESPData(data) end
    espNPCs = {}
end

local function applyESPState(v)
    espEnabled = v
    if v then
        pcall(refreshPlayerESP)
        pcall(refreshNPCESP)
    else
        pcall(clearAllESP)
    end
    if guiRefs.espToggle then guiRefs.espToggle.setState(v) end
end

local function hookPlayerESP(p)
    if espHooks[p] then return end
    local added = p.CharacterAdded:Connect(function()
        if not isMine() then return end
        if espEnabled then
            task.wait(0.3)
            pcall(function() healPlayerESP(p, espObjects[p]) end)
        end
    end)
    espHooks[p] = { Added = added }
end

for _, p in ipairs(Players:GetPlayers()) do
    if p ~= player then hookPlayerESP(p) end
end
Players.PlayerAdded:Connect(function(p)
    if not isMine() then return end
    if p ~= player then hookPlayerESP(p) end
end)
Players.PlayerRemoving:Connect(function(p)
    if not isMine() then return end
    local hooks = espHooks[p]
    if hooks then
        pcall(function() hooks.Added:Disconnect() end)
        espHooks[p] = nil
    end
    destroyESPData(espObjects[p])
    espObjects[p] = nil
end)

-- ============================================================
--  HITBOX
-- ============================================================
local hitboxData = {}
local lastHitboxRefresh = 0
local HITBOX_REFRESH_INTERVAL = 1.0

local function createHitboxForModel(model, color)
    local list = {}
    if not model or not model.Parent then return list end
    for _, part in ipairs(model:GetDescendants()) do
        if part:IsA("BasePart") and (
            part.Name == "HumanoidRootPart" or part.Name == "Torso" or part.Name == "UpperTorso" or part.Name == "LowerTorso"
            or part.Name == "Head" or part.Name == "LeftArm" or part.Name == "RightArm"
            or part.Name == "LeftLeg" or part.Name == "RightLeg"
        ) then
            local adorn = Instance.new("BoxHandleAdornment")
            adorn.Size = part.Size + Vector3.new(0.2, 0.2, 0.2)
            adorn.Adornee = part
            adorn.Color3 = color
            adorn.Transparency = 0.5
            adorn.AlwaysOnTop = true
            adorn.ZIndex = 10
            adorn.Parent = part
            table.insert(list, adorn)
        end
    end
    return list
end

local function clearHitboxForModel(model)
    if hitboxData[model] then
        for _, adorn in ipairs(hitboxData[model]) do
            pcall(function() adorn:Destroy() end)
        end
        hitboxData[model] = nil
    end
end

local function clearAllHitboxes()
    for model, list in pairs(hitboxData) do
        for _, adorn in ipairs(list) do
            pcall(function() adorn:Destroy() end)
        end
    end
    hitboxData = {}
end

local function refreshHitboxes()
    if not hitboxEnabled then return end
    clearAllHitboxes()
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= player then
            local char = p.Character
            if char and char:FindFirstChildOfClass("Humanoid") and char.Parent then
                hitboxData[char] = createHitboxForModel(char, PLAYER_ESP_COLOR)
            end
        end
    end
    for _, model in ipairs(workspace:GetDescendants()) do
        if model:IsA("Model") and model ~= character and model.Parent then
            local hum = model:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health > 0 then
                if not Players:GetPlayerFromCharacter(model) then
                    hitboxData[model] = createHitboxForModel(model, NPC_ESP_COLOR)
                end
            end
        end
    end
end

local function applyHitboxState(v)
    hitboxEnabled = v
    if guiRefs.hitboxToggle then guiRefs.hitboxToggle.setState(v) end
    if v then
        pcall(refreshHitboxes)
    else
        pcall(clearAllHitboxes)
    end
end

-- ============================================================
--  LOCKCAM với DANH SÁCH ƯU TIÊN (nhiều người)
-- ============================================================
local lockTarget = nil
local lastLockScan = 0
local LOCK_SCAN_INTERVAL = 0.2

local function isNPCWithHumanoid(model)
    if not model or not model:IsA("Model") then return false end
    if model == character then return false end
    if Players:GetPlayerFromCharacter(model) then return false end
    local hum = model:FindFirstChildOfClass("Humanoid")
    if hum and hum.Health > 0 and hum:GetState() ~= Enum.HumanoidStateType.Dead then
        return true
    end
    return false
end

-- Tìm mục tiêu gần nhất (theo loại) - chỉ dùng khi priorityList rỗng
local function findNearestTarget()
    if not rootPart or not rootPart.Parent then return nil end
    local best, bestDist = nil, math.huge
    local myPos = rootPart.Position

    if lockTargetType == "Player" or lockTargetType == "Both" then
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= player then
                local char = p.Character
                if char and char.Parent then
                    local hum = char:FindFirstChildOfClass("Humanoid")
                    if hum and hum.Health > 0 then
                        local r = char:FindFirstChild("HumanoidRootPart")
                            or char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")
                        if r and r.Parent then
                            local d = (r.Position - myPos).Magnitude
                            if d < bestDist then
                                bestDist = d
                                best = r
                            end
                        end
                    end
                end
            end
        end
    end

    if lockTargetType == "NPC" or lockTargetType == "Both" then
        for _, model in ipairs(workspace:GetDescendants()) do
            if isNPCWithHumanoid(model) then
                local r = model:FindFirstChild("HumanoidRootPart")
                    or model:FindFirstChild("Torso") or model:FindFirstChild("UpperTorso")
                if r and r.Parent then
                    local d = (r.Position - myPos).Magnitude
                    if d < bestDist then
                        bestDist = d
                        best = r
                    end
                end
            end
        end
    end
    return best
end

-- Lấy mục tiêu từ danh sách ưu tiên (người đầu tiên còn sống)
local function getPriorityTarget()
    for _, p in ipairs(priorityList) do
        if p and p.Parent then
            local char = p.Character
            if char and char.Parent then
                local hum = char:FindFirstChildOfClass("Humanoid")
                if hum and hum.Health > 0 then
                    local root = char:FindFirstChild("HumanoidRootPart")
                        or char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")
                    if root and root.Parent then
                        return root
                    end
                end
            end
        end
    end
    return nil
end

-- Cập nhật hiển thị danh sách trên nút
local function updatePriorityDisplay()
    local btn = guiRefs.priorityBtn
    if not btn then return end
    if #priorityList == 0 then
        btn.Text = "Priority: All"
    else
        local names = {}
        for i = 1, math.min(#priorityList, 3) do
            table.insert(names, priorityList[i].Name)
        end
        local display = table.concat(names, ", ")
        if #priorityList > 3 then display = display .. "..." end
        btn.Text = "Priority: " .. display
    end
end

-- Thêm/xóa người chơi khỏi danh sách ưu tiên
local function togglePriorityPlayer(p)
    if not p or p == player then return end
    local found = false
    for i, v in ipairs(priorityList) do
        if v == p then
            table.remove(priorityList, i)
            found = true
            break
        end
    end
    if not found then
        table.insert(priorityList, p)
    end
    updatePriorityDisplay()
    -- Nếu cửa sổ chọn đang mở, cập nhật checkbox
    if guiRefs.priorityWindow and guiRefs.priorityWindow.Visible then
        pcall(refreshPriorityWindow)
    end
end

-- Xóa toàn bộ danh sách (chế độ All)
local function clearPriorityList()
    priorityList = {}
    updatePriorityDisplay()
    if guiRefs.priorityWindow and guiRefs.priorityWindow.Visible then
        pcall(refreshPriorityWindow)
    end
end

local function applyLockCamState(v)
    lockCamEnabled = v
    if guiRefs.lockCamToggle then guiRefs.lockCamToggle.setState(v) end
    if not v then
        lockTarget = nil
    end
    print("[HaoHao098776] LockCam: " .. (v and "ON" or "OFF"))
end

local function applyLockCamAxis(a)
    lockAxis = a
    if guiRefs.updateAxisUI then guiRefs.updateAxisUI(a) end
    print("[HaoHao098776] LockCam trục: " .. tostring(a))
end

local function applyLockTargetType(t)
    lockTargetType = t
    if guiRefs.updateTargetUI then guiRefs.updateTargetUI(t) end
    print("[HaoHao098776] LockCam mục tiêu: " .. t)
end

-- Vòng lặp LockCam (cập nhật)
RunService.RenderStepped:Connect(function()
    if not isMine() then return end
    if not lockCamEnabled then return end
    local cam = workspace.CurrentCamera
    if not cam then return end

    local targetPart = nil
    -- Ưu tiên: danh sách ưu tiên
    if #priorityList > 0 then
        targetPart = getPriorityTarget()
        -- Nếu không có ai trong danh sách còn sống, tự động quay về All
        if not targetPart then
            -- Không tự động clear, nhưng sẽ dùng All cho lần này
        end
    end

    -- Nếu không có mục tiêu từ priority, dùng chế độ All (tìm gần nhất)
    if not targetPart then
        local now = tick()
        if now - lastLockScan >= LOCK_SCAN_INTERVAL then
            lockTarget = findNearestTarget()
            lastLockScan = now
        end
        targetPart = lockTarget
    end

    if not targetPart or not targetPart.Parent then
        lockTarget = nil
        return
    end

    local ok = pcall(function()
        local camPos = cam.CFrame.Position
        local tp = targetPart.Position
        local dir = tp - camPos
        local m = dir.Magnitude
        if m < 0.01 then return end
        local toTarget = dir / m

        if lockAxis == "X" then
            local curLook = cam.CFrame.LookVector
            local pitch = math.asin(math.clamp(curLook.Y, -1, 1))
            local yaw = math.atan2(toTarget.X, -toTarget.Z)
            local cp = math.cos(pitch)
            local newLook = Vector3.new(math.sin(yaw) * cp, math.sin(pitch), -math.cos(yaw) * cp)
            cam.CFrame = CFrame.lookAt(camPos, camPos + newLook)
        elseif lockAxis == "Y" then
            local curLook = cam.CFrame.LookVector
            local yaw = math.atan2(curLook.X, -curLook.Z)
            local pitch = math.asin(math.clamp(toTarget.Y, -1, 1))
            local cp = math.cos(pitch)
            local newLook = Vector3.new(math.sin(yaw) * cp, math.sin(pitch), -math.cos(yaw) * cp)
            cam.CFrame = CFrame.lookAt(camPos, camPos + newLook)
        else
            cam.CFrame = CFrame.lookAt(camPos, tp)
        end
    end)
    if not ok then
        targetPart = nil
    end
end)

-- ============================================================
--  CHARACTER
-- ============================================================
local function getCharacter()
    character = player.Character or player.CharacterAdded:Wait()
    humanoid = character:WaitForChild("Humanoid")
    rootPart = character:WaitForChild("HumanoidRootPart")
        or character:WaitForChild("Torso") or character:WaitForChild("UpperTorso")
end
pcall(getCharacter)

-- ============================================================
--  IMMORTAL TOGGLE
-- ============================================================
local function applyImmortalState(v)
    immortalEnabled = v
    if guiRefs.immortalToggle then guiRefs.immortalToggle.setState(v) end
    if v then
        pcall(function()
            if humanoid then
                humanoid.BreakJointsOnDeath = false
                humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
                if humanoid.Health < humanoid.MaxHealth then
                    humanoid.Health = humanoid.MaxHealth
                end
            end
        end)
        pcall(bindImmortalDeath)
        pcall(installImmortalHook)
        showImmortalFeedback("IMMORTAL ON", Color3.fromRGB(0, 255, 130))
    else
        pcall(function()
            if humanoid then
                humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, true)
            end
        end)
        showImmortalFeedback("IMMORTAL OFF", Color3.fromRGB(255, 120, 120))
    end
    pcall(updateImmortalHighlight)
end

-- ============================================================
--  MENU
-- ============================================================
local function setMenuVisible(v)
    menuVisible = v
    if guiRefs.frame then guiRefs.frame.Visible = v end
    if guiRefs.hhCircle then guiRefs.hhCircle.Visible = not v end
end

local mouseFreed = false
local function toggleMouseFree()
    mouseFreed = not mouseFreed
    if mouseFreed then
        UIS.MouseBehavior = Enum.MouseBehavior.Default
        UIS.MouseIconEnabled = true
    else
        UIS.MouseBehavior = Enum.MouseBehavior.LockCenter
        UIS.MouseIconEnabled = false
    end
end

-- ============================================================
--  AUTO FARM
-- ============================================================
local FARM_HEIGHT = 6
local FARM_ATTACK_DELAY = 0.04
local autoFarmEnabled = false
local farmTarget = nil
local autoFarmBusy = false
local setFarmState = nil

local autoClickLoop = nil

local function startAutoClick()
    if autoClickLoop then return end
    autoClickLoop = task.spawn(function()
        while autoFarmEnabled do
            pcall(fastAttack)
            task.wait(0.02)
        end
        autoClickLoop = nil
    end)
end

local function stopAutoClick()
    if autoClickLoop then
        task.cancel(autoClickLoop)
        autoClickLoop = nil
    end
end

local NPC_NAME_BLACKLIST  = { "quest", "npc", "merchant", "shop", "barrel", "chest" }
local NPC_FOLDER_BLACKLIST = { "npc", "quest", "seller", "shop", "vendor" }

local function isNPCLike(model)
    local name = (model.Name or ""):lower()
    for _, w in ipairs(NPC_NAME_BLACKLIST) do
        if name:find(w, 1, true) then return true end
    end
    local parent = model.Parent
    if parent then
        local pn = (parent.Name or ""):lower()
        for _, w in ipairs(NPC_FOLDER_BLACKLIST) do
            if pn:find(w, 1, true) then return true end
        end
    end
    return false
end

local function getFarmEnemy()
    if not rootPart then return nil end
    local best, bestDist = nil, math.huge
    local enemiesFolder = workspace:FindFirstChild("Enemies")
    if enemiesFolder then
        for _, model in ipairs(enemiesFolder:GetChildren()) do
            if model:IsA("Model") and model ~= character and model.Parent then
                local hum = model:FindFirstChildOfClass("Humanoid")
                local root = model:FindFirstChild("HumanoidRootPart")
                    or model:FindFirstChild("Torso") or model:FindFirstChild("UpperTorso")
                if hum and root and hum.Health > 0
                    and hum:GetState() ~= Enum.HumanoidStateType.Dead then
                    local d = (root.Position - rootPart.Position).Magnitude
                    if d < bestDist then
                        bestDist = d
                        best = { Model = model, Hum = hum, Root = root }
                    end
                end
            end
        end
        if best then return best end
    end

    for _, desc in ipairs(workspace:GetDescendants()) do
        if desc:IsA("Humanoid") and desc.Health > 0
            and desc:GetState() ~= Enum.HumanoidStateType.Dead then
            local model = desc.Parent
            if model and model:IsA("Model") and model ~= character and model.Parent
                and not Players:GetPlayerFromCharacter(model)
                and not isNPCLike(model) then
                if desc.WalkSpeed > 0 then
                    local root = model:FindFirstChild("HumanoidRootPart")
                        or model:FindFirstChild("Torso") or model:FindFirstChild("UpperTorso")
                    if root then
                        local d = (root.Position - rootPart.Position).Magnitude
                        if d < bestDist then
                            bestDist = d
                            best = { Model = model, Hum = desc, Root = root }
                        end
                    end
                end
            end
        end
    end
    return best
end

local function equipMelee()
    local tool = character and character:FindFirstChildOfClass("Tool")
    if tool then return tool end
    local bp = player:FindFirstChild("Backpack")
    if not bp then return nil end
    local list = {}
    for _, t in ipairs(bp:GetChildren()) do
        if t:IsA("Tool") then
            local n = (t.Name or ""):lower()
            if n:find("combat", 1, true) or n:find("melee", 1, true) or n:find("sword", 1, true)
                or n:find("fighting", 1, true) or n:find("leg", 1, true) or n:find("kung", 1, true)
                or n:find("claw", 1, true) or n:find("step", 1, true) then
                table.insert(list, 1, t)
            else
                table.insert(list, t)
            end
        end
    end
    for _, t in ipairs(list) do
        pcall(function() if humanoid then humanoid:EquipTool(t) end end)
        if character then
            local eq = character:FindFirstChild(t.Name)
            if eq then return eq end
        end
    end
    return nil
end

local CombatController = nil
local CombatLoaded = false
local getUpV = getupvalues or (debug and debug.getupvalues)

local function loadCombatFramework()
    if CombatLoaded then return end
    if not player.PlayerScripts:FindFirstChild("CombatFramework") then return end
    pcall(function()
        local upvals = getUpV(require(player.PlayerScripts.CombatFramework))
        local controller = upvals and upvals[2]
        if controller and controller.activeController then
            CombatController = controller
            CombatLoaded = true
        end
    end)
end

local function fastAttack()
    loadCombatFramework()
    if CombatLoaded then
        pcall(function()
            local AC = CombatController.activeController
            if AC then
                AC.attacking = false
                AC.timeToNextAttack = 0
                AC.increment = 4
                AC.hitboxMagnitude = 180
            end
        end)
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:Button1Down(Vector2.new(1280, 672))
        end)
    else
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:Button1Down(Vector2.new(1280, 672))
            VirtualUser:Button1Up(Vector2.new(1280, 672))
        end)
    end
end

local function farmTick()
    if not autoFarmEnabled or autoFarmBusy then return end
    if not rootPart or not rootPart.Parent then return end
    autoFarmBusy = true
    task.spawn(function()
        local ok = pcall(function()
            if not farmTarget or not farmTarget.Hum or farmTarget.Hum.Health <= 0
                or not farmTarget.Root or not farmTarget.Root.Parent then
                farmTarget = getFarmEnemy()
            end
            if not farmTarget then return end

            pcall(function()
                local pos = farmTarget.Root.Position + Vector3.new(0, FARM_HEIGHT, 0)
                rootPart.CFrame = CFrame.lookAt(pos, farmTarget.Root.Position)
                rootPart.AssemblyLinearVelocity = Vector3.zero
            end)

            local tool = equipMelee()
            local start = tick()
            while autoFarmEnabled and farmTarget and farmTarget.Hum and farmTarget.Hum.Health > 0
                and tick() - start < 8 do
                pcall(function()
                    if farmTarget and farmTarget.Root and farmTarget.Root.Parent then
                        local pos = farmTarget.Root.Position + Vector3.new(0, FARM_HEIGHT, 0)
                        rootPart.CFrame = CFrame.lookAt(pos, farmTarget.Root.Position)
                        rootPart.AssemblyLinearVelocity = Vector3.zero
                    end
                end)
                pcall(fastAttack)
                if tool and not CombatLoaded then
                    pcall(function() tool:Activate() end)
                end
                task.wait(FARM_ATTACK_DELAY)
            end
            farmTarget = nil
        end)
        autoFarmBusy = false
    end)
end

task.spawn(function()
    while true do
        task.wait(0.4)
        if not isMine() then return end
        if autoFarmEnabled then pcall(farmTick) end
    end
end)

-- ============================================================
--  GUI (cập nhật để hỗ trợ danh sách ưu tiên)
-- ============================================================
local function buildGUI()
    pcall(function()
        local pg = player:FindFirstChild("PlayerGui")
        if pg then
            local old = pg:FindFirstChild("HaoHao098776")
            if old then old:Destroy() end
        end
    end)

    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "HaoHao098776"
    screenGui.ResetOnSpawn = false
    screenGui.IgnoreGuiInset = true
    screenGui.DisplayOrder = 999
    screenGui.Parent = player:WaitForChild("PlayerGui")

    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(0, 240, 0, 690)  -- thêm chiều cao cho nút priority
    frame.Position = UDim2.new(0.5, -120, 0.05, 0)
    frame.BackgroundColor3 = NAVY_DARK
    frame.BorderSizePixel = 0
    frame.Active = true
    frame.Parent = screenGui

    local frameCorner = Instance.new("UICorner")
    frameCorner.CornerRadius = UDim.new(0, 8)
    frameCorner.Parent = frame

    local title = Instance.new("TextButton")
    title.Size = UDim2.new(1, 0, 0, 28)
    title.BackgroundColor3 = NAVY
    title.Font = FONT_BOLD
    title.Text = "HaoHao098776 v9.8.0"
    title.TextColor3 = Color3.new(1, 1, 1)
    title.TextSize = 15
    title.AutoButtonColor = false
    title.BorderSizePixel = 0
    title.Parent = frame

    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.new(0, 26, 0, 22)
    closeBtn.Position = UDim2.new(1, -30, 0, 3)
    closeBtn.BackgroundColor3 = NAVY_BRIGHT
    closeBtn.Font = FONT_BOLD
    closeBtn.Text = "X"
    closeBtn.TextColor3 = Color3.new(1, 1, 1)
    closeBtn.TextSize = 13
    closeBtn.AutoButtonColor = false
    closeBtn.BorderSizePixel = 0
    closeBtn.Parent = frame

    local closeCorner = Instance.new("UICorner")
    closeCorner.CornerRadius = UDim.new(0, 5)
    closeCorner.Parent = closeBtn

    local tabBar = Instance.new("Frame")
    tabBar.Size = UDim2.new(1, -20, 0, 24)
    tabBar.Position = UDim2.new(0, 10, 0, 32)
    tabBar.BackgroundTransparency = 1
    tabBar.Parent = frame

    local homeTab = Instance.new("TextButton")
    homeTab.Size = UDim2.new(0.5, -3, 1, 0)
    homeTab.BackgroundColor3 = NAVY_BRIGHT
    homeTab.Font = FONT_BOLD
    homeTab.Text = "Home"
    homeTab.TextColor3 = Color3.new(1, 1, 1)
    homeTab.TextSize = 13
    homeTab.AutoButtonColor = false
    homeTab.BorderSizePixel = 0
    homeTab.Parent = tabBar

    local bfTab = Instance.new("TextButton")
    bfTab.Size = UDim2.new(0.5, -3, 1, 0)
    bfTab.Position = UDim2.new(0.5, 3, 0, 0)
    bfTab.BackgroundColor3 = NAVY
    bfTab.Font = FONT_BOLD
    bfTab.Text = "Blox Fruits"
    bfTab.TextColor3 = Color3.new(1, 1, 1)
    bfTab.TextSize = 13
    bfTab.AutoButtonColor = false
    bfTab.BorderSizePixel = 0
    bfTab.Parent = tabBar

    local pageHome = Instance.new("Frame")
    pageHome.Size = UDim2.new(1, 0, 1, -58)
    pageHome.Position = UDim2.new(0, 0, 0, 58)
    pageHome.BackgroundTransparency = 1
    pageHome.Parent = frame

    local pageBF = Instance.new("Frame")
    pageBF.Size = UDim2.new(1, 0, 1, -58)
    pageBF.Position = UDim2.new(0, 0, 0, 58)
    pageBF.BackgroundTransparency = 1
    pageBF.Visible = false
    pageBF.Parent = frame

    -- ===== HÀM TẠO TOGGLE =====
    local function createToggle(labelText, yPos, onChange, hotkey)
        local displayText = labelText
        if hotkey and hotkey ~= "" then
            displayText = labelText .. " (" .. hotkey .. ")"
        end

        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, -20, 0, 30)
        row.Position = UDim2.new(0, 10, 0, yPos)
        row.BackgroundTransparency = 1
        row.Parent = pageHome

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -70, 1, 0)
        lbl.BackgroundTransparency = 1
        lbl.Font = FONT
        lbl.Text = displayText
        lbl.TextColor3 = NAVY_TEXT
        lbl.TextSize = 14
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.TextYAlignment = Enum.TextYAlignment.Center
        lbl.Parent = row

        local track = Instance.new("TextButton")
        track.Size = UDim2.new(0, 44, 0, 22)
        track.Position = UDim2.new(1, -44, 0.5, -11)
        track.BackgroundColor3 = GRAY_OFF
        track.AutoButtonColor = false
        track.BorderSizePixel = 0
        track.Parent = row

        local trackCorner = Instance.new("UICorner")
        trackCorner.CornerRadius = UDim.new(1, 0)
        trackCorner.Parent = track

        local knob = Instance.new("TextButton")
        knob.Size = UDim2.new(0, 18, 0, 18)
        knob.Position = UDim2.new(0, 2, 0.5, -9)
        knob.BackgroundColor3 = NAVY_TEXT
        knob.Text = ""
        knob.BorderSizePixel = 0
        knob.AutoButtonColor = false
        knob.Parent = track

        local knobCorner = Instance.new("UICorner")
        knobCorner.CornerRadius = UDim.new(1, 0)
        knobCorner.Parent = knob

        local state = false

        local function setState(v)
            state = v
            if state then
                track.BackgroundColor3 = NAVY_BRIGHT
                knob.Position = UDim2.new(1, -20, 0.5, -9)
            else
                track.BackgroundColor3 = GRAY_OFF
                knob.Position = UDim2.new(0, 2, 0.5, -9)
            end
        end

        local function toggle()
            setState(not state)
            if onChange then onChange(state) end
        end

        track.Activated:Connect(toggle)
        knob.Activated:Connect(toggle)
        setState(false)

        return { setState = setState, toggle = toggle }
    end

    local function createSlider(yPos, labelText, defaultValue, minVal, maxVal, onChange)
        local label = Instance.new("TextLabel")
        label.Size = UDim2.new(1, -90, 0, 16)
        label.Position = UDim2.new(0, 10, 0, yPos)
        label.BackgroundTransparency = 1
        label.Font = FONT
        label.Text = labelText
        label.TextColor3 = NAVY_TEXT
        label.TextSize = 13
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.TextYAlignment = Enum.TextYAlignment.Center
        label.Parent = pageHome

        local valueBox = Instance.new("TextBox")
        valueBox.Size = UDim2.new(0, 70, 0, 18)
        valueBox.Position = UDim2.new(1, -80, 0, yPos - 1)
        valueBox.BackgroundColor3 = Color3.fromRGB(20, 40, 70)
        valueBox.Font = FONT
        valueBox.TextColor3 = NAVY_TEXT
        valueBox.TextSize = 12
        valueBox.Text = tostring(defaultValue)
        valueBox.ClearTextOnFocus = true
        valueBox.BorderSizePixel = 0
        valueBox.Parent = pageHome

        local valueCorner = Instance.new("UICorner")
        valueCorner.CornerRadius = UDim.new(0, 4)
        valueCorner.Parent = valueBox

        local bar = Instance.new("Frame")
        bar.Size = UDim2.new(1, -20, 0, 12)
        bar.Position = UDim2.new(0, 10, 0, yPos + 18)
        bar.BackgroundColor3 = Color3.fromRGB(30, 45, 70)
        bar.BorderSizePixel = 0
        bar.Parent = pageHome

        local fill = Instance.new("Frame")
        fill.Size = UDim2.new(0, 0, 1, 0)
        fill.BackgroundColor3 = NAVY_BRIGHT
        fill.BorderSizePixel = 0
        fill.Parent = bar

        local knob = Instance.new("TextButton")
        knob.Size = UDim2.new(0, 18, 0, 18)
        knob.Position = UDim2.new(0, -9, 0, -3)
        knob.BackgroundColor3 = NAVY_TEXT
        knob.Text = ""
        knob.BorderSizePixel = 0
        knob.Parent = bar

        local value = defaultValue

        local function setValue(v)
            value = math.clamp(math.floor(v), minVal, maxVal)
            local rel = (value - minVal) / (maxVal - minVal)
            fill.Size = UDim2.new(rel, 0, 1, 0)
            knob.Position = UDim2.new(rel, -9, 0, -3)
            if not valueBox:IsFocused() then
                valueBox.Text = tostring(value)
            end
            if onChange then onChange(value) end
        end

        local sliderObj = { bar = bar, setValue = setValue, valueBox = valueBox }
        sliderObj.min = minVal
        sliderObj.max = maxVal

        bar.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                activeSlider = sliderObj
                local barPos = bar.AbsolutePosition
                local barSize = bar.AbsoluteSize
                if barSize.X > 0 then
                    setValue((input.Position.X - barPos.X) / barSize.X * (maxVal - minVal) + minVal)
                end
            end
        end)

        valueBox.FocusLost:Connect(function(enterPressed)
            local num = tonumber(valueBox.Text)
            if num then
                setValue(num)
            else
                setValue(value)
            end
        end)

        setValue(defaultValue)
        return sliderObj
    end

    -- ===== TOGGLES =====
    local flyToggle      = createToggle("Fly",      6,   applyFlyState, "U")
    local noclipToggle   = createToggle("Noclip",   40,  applyNoclipState, "R")
    local immortalToggle = createToggle("Immortal [chưa hoàn thiện]", 74, applyImmortalState, "Y")
    local speedToggle    = createToggle("Speed",    108, applySpeedState, "")
    local jumpToggle     = createToggle("Jumphack", 142, applyJumpState, "J")
    local espToggle      = createToggle("ESP",      176, applyESPState, "K")
    local fullBrightToggle = createToggle("FullBright", 210, applyFullBright, "L")
    local hitboxToggle   = createToggle("Hitbox (cả NPC)", 244, applyHitboxState, "G")
    local lockCamToggle  = createToggle("LockCam Player", 278, applyLockCamState, "E")

    -- ===== LOCK TARGET TYPE =====
    local targetRow = Instance.new("Frame")
    targetRow.Size = UDim2.new(1, -20, 0, 30)
    targetRow.Position = UDim2.new(0, 10, 0, 312)
    targetRow.BackgroundTransparency = 1
    targetRow.Parent = pageHome

    local targetLbl = Instance.new("TextLabel")
    targetLbl.Size = UDim2.new(1, -130, 1, 0)
    targetLbl.BackgroundTransparency = 1
    targetLbl.Font = FONT
    targetLbl.Text = "Lock Target"
    targetLbl.TextColor3 = NAVY_TEXT
    targetLbl.TextSize = 14
    targetLbl.TextXAlignment = Enum.TextXAlignment.Left
    targetLbl.TextYAlignment = Enum.TextYAlignment.Center
    targetLbl.Parent = targetRow

    local targetButtons = {}
    local function setTargetUI(t)
        for k, btn in pairs(targetButtons) do
            btn.BackgroundColor3 = (k == t) and NAVY_BRIGHT or NAVY
        end
    end

    local function makeTargetBtn(text, xOffset)
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(0, 38, 0, 22)
        btn.Position = UDim2.new(1, xOffset, 0.5, -11)
        btn.BackgroundColor3 = NAVY
        btn.Font = FONT_BOLD
        btn.Text = text
        btn.TextColor3 = Color3.new(1, 1, 1)
        btn.TextSize = 12
        btn.AutoButtonColor = false
        btn.BorderSizePixel = 0
        btn.Parent = targetRow
        local c = Instance.new("UICorner")
        c.CornerRadius = UDim.new(0, 4)
        c.Parent = btn
        btn.Activated:Connect(function()
            applyLockTargetType(text)
        end)
        return btn
    end
    targetButtons.Player = makeTargetBtn("Player", -125)
    targetButtons.NPC    = makeTargetBtn("NPC",    -82)
    targetButtons.Both   = makeTargetBtn("Both",   -39)

    -- ===== LOCKCAM AXIS =====
    local axisRow = Instance.new("Frame")
    axisRow.Size = UDim2.new(1, -20, 0, 30)
    axisRow.Position = UDim2.new(0, 10, 0, 346)
    axisRow.BackgroundTransparency = 1
    axisRow.Parent = pageHome

    local axisLbl = Instance.new("TextLabel")
    axisLbl.Size = UDim2.new(1, -120, 1, 0)
    axisLbl.BackgroundTransparency = 1
    axisLbl.Font = FONT
    axisLbl.Text = "LockCam Axis (M)"
    axisLbl.TextColor3 = NAVY_TEXT
    axisLbl.TextSize = 14
    axisLbl.TextXAlignment = Enum.TextXAlignment.Left
    axisLbl.TextYAlignment = Enum.TextYAlignment.Center
    axisLbl.Parent = axisRow

    local axisButtons = {}
    local function setAxisUI(a)
        for k, btn in pairs(axisButtons) do
            btn.BackgroundColor3 = (k == a) and NAVY_BRIGHT or NAVY
        end
    end

    local function makeAxisBtn(text, xOffset)
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(0, 34, 0, 22)
        btn.Position = UDim2.new(1, xOffset, 0.5, -11)
        btn.BackgroundColor3 = NAVY
        btn.Font = FONT_BOLD
        btn.Text = text
        btn.TextColor3 = Color3.new(1, 1, 1)
        btn.TextSize = 12
        btn.AutoButtonColor = false
        btn.BorderSizePixel = 0
        btn.Parent = axisRow
        local c = Instance.new("UICorner")
        c.CornerRadius = UDim.new(0, 4)
        c.Parent = btn
        btn.Activated:Connect(function()
            applyLockCamAxis(text)
        end)
        return btn
    end
    axisButtons.X  = makeAxisBtn("X",  -116)
    axisButtons.Y  = makeAxisBtn("Y",  -78)
    axisButtons.XY = makeAxisBtn("XY", -40)

    -- ===== PRIORITY LIST (chọn nhiều người) =====
    local priorityRow = Instance.new("Frame")
    priorityRow.Size = UDim2.new(1, -20, 0, 30)
    priorityRow.Position = UDim2.new(0, 10, 0, 382)
    priorityRow.BackgroundTransparency = 1
    priorityRow.Parent = pageHome

    local priorityLbl = Instance.new("TextLabel")
    priorityLbl.Size = UDim2.new(1, -100, 1, 0)
    priorityLbl.BackgroundTransparency = 1
    priorityLbl.Font = FONT
    priorityLbl.Text = "Priority List:"
    priorityLbl.TextColor3 = NAVY_TEXT
    priorityLbl.TextSize = 14
    priorityLbl.TextXAlignment = Enum.TextXAlignment.Left
    priorityLbl.TextYAlignment = Enum.TextYAlignment.Center
    priorityLbl.Parent = priorityRow

    -- Nút hiển thị danh sách và mở cửa sổ chọn
    local priorityBtn = Instance.new("TextButton")
    priorityBtn.Size = UDim2.new(0, 110, 0, 24)
    priorityBtn.Position = UDim2.new(1, -110, 0.5, -12)
    priorityBtn.BackgroundColor3 = NAVY
    priorityBtn.Font = FONT
    priorityBtn.Text = "Priority: All"
    priorityBtn.TextColor3 = Color3.new(1, 1, 1)
    priorityBtn.TextSize = 11
    priorityBtn.AutoButtonColor = false
    priorityBtn.BorderSizePixel = 0
    priorityBtn.Parent = priorityRow
    local pBtnCorner = Instance.new("UICorner")
    pBtnCorner.CornerRadius = UDim.new(0, 4)
    pBtnCorner.Parent = priorityBtn

    -- Cửa sổ danh sách (popup)
    local priorityWindow = Instance.new("Frame")
    priorityWindow.Size = UDim2.new(0, 160, 0, 150)
    priorityWindow.Position = UDim2.new(1, -160, 0, 30)
    priorityWindow.BackgroundColor3 = NAVY_DARK
    priorityWindow.BorderSizePixel = 1
    priorityWindow.BorderColor3 = NAVY_BRIGHT
    priorityWindow.Visible = false
    priorityWindow.ZIndex = 20
    priorityWindow.Parent = priorityRow

    local pWinCorner = Instance.new("UICorner")
    pWinCorner.CornerRadius = UDim.new(0, 6)
    pWinCorner.Parent = priorityWindow

    -- Scrolling frame cho danh sách
    local scrollFrame = Instance.new("ScrollingFrame")
    scrollFrame.Size = UDim2.new(1, -8, 1, -40)
    scrollFrame.Position = UDim2.new(0, 4, 0, 4)
    scrollFrame.BackgroundTransparency = 1
    scrollFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
    scrollFrame.ScrollBarThickness = 4
    scrollFrame.ZIndex = 20
    scrollFrame.Parent = priorityWindow

    local scrollLayout = Instance.new("UIListLayout")
    scrollLayout.SortOrder = Enum.SortOrder.LayoutOrder
    scrollLayout.Parent = scrollFrame

    -- Nút All (xóa hết)
    local allBtn2 = Instance.new("TextButton")
    allBtn2.Size = UDim2.new(1, -8, 0, 24)
    allBtn2.Position = UDim2.new(0, 4, 0, 4)
    allBtn2.BackgroundColor3 = NAVY_BRIGHT
    allBtn2.Font = FONT_BOLD
    allBtn2.Text = "All (clear list)"
    allBtn2.TextColor3 = Color3.new(1, 1, 1)
    allBtn2.TextSize = 12
    allBtn2.AutoButtonColor = false
    allBtn2.BorderSizePixel = 0
    allBtn2.ZIndex = 20
    allBtn2.Parent = priorityWindow

    allBtn2.Activated:Connect(function()
        clearPriorityList()
        priorityWindow.Visible = false
    end)

    -- Hàm refresh nội dung cửa sổ
    local function refreshPriorityWindow()
        -- Xóa các con trong scrollFrame (trừ UIListLayout và các button khác)
        for _, child in ipairs(scrollFrame:GetChildren()) do
            if child:IsA("TextButton") then
                child:Destroy()
            end
        end

        local y = 0
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= player then
                local btn = Instance.new("TextButton")
                btn.Size = UDim2.new(1, 0, 0, 22)
                btn.BackgroundColor3 = NAVY
                btn.Font = FONT
                btn.Text = p.Name
                btn.TextColor3 = Color3.new(1, 1, 1)
                btn.TextSize = 12
                btn.AutoButtonColor = false
                btn.BorderSizePixel = 0
                btn.ZIndex = 20
                -- Kiểm tra xem đã có trong priorityList chưa để đổi màu
                local selected = false
                for _, v in ipairs(priorityList) do
                    if v == p then selected = true break end
                end
                if selected then
                    btn.BackgroundColor3 = GREEN
                    btn.Text = "[✔] " .. p.Name
                else
                    btn.Text = "[ ] " .. p.Name
                end
                btn.Parent = scrollFrame
                btn.Activated:Connect(function()
                    togglePriorityPlayer(p)
                    pcall(refreshPriorityWindow) -- cập nhật lại
                end)
                y = y + 24
            end
        end
        scrollFrame.CanvasSize = UDim2.new(0, 0, 0, y)
    end

    priorityBtn.Activated:Connect(function()
        if priorityWindow.Visible then
            priorityWindow.Visible = false
        else
            refreshPriorityWindow()
            priorityWindow.Visible = true
        end
    end)

    -- Ẩn khi click ra ngoài
    local function closePriorityOnOutside(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            if priorityWindow.Visible then
                local mouse = player:GetMouse()
                if mouse then
                    local pos = mouse.Position
                    local absPos = priorityWindow.AbsolutePosition
                    local size = priorityWindow.AbsoluteSize
                    if not (pos.X >= absPos.X and pos.X <= absPos.X + size.X and pos.Y >= absPos.Y and pos.Y <= absPos.Y + size.Y) then
                        priorityWindow.Visible = false
                    end
                end
            end
        end
    end
    UIS.InputBegan:Connect(closePriorityOnOutside)

    guiRefs.priorityBtn = priorityBtn
    guiRefs.priorityWindow = priorityWindow
    guiRefs.refreshPriority = refreshPriorityWindow
    updatePriorityDisplay()

    -- ===== SLIDERS =====
    local flySlider   = createSlider(416, "Fly Speed", flySpeed, 0, 1000, function(v) flySpeed = v end)
    local speedSlider = createSlider(464, "Speed", speedValue, 0, 1000, function(v) applySpeedValue(v) end)
    local jumpSlider  = createSlider(512, "Jump Height", jumpValue, 0, 500, function(v)
        jumpValue = v
        if jumpEnabled then pcall(applyJumpValue, v) end
    end)

    -- ===== RESET =====
    local resetBtn = Instance.new("TextButton")
    resetBtn.Size = UDim2.new(0, 140, 0, 32)
    resetBtn.Position = UDim2.new(0.5, -70, 0, 562)
    resetBtn.BackgroundColor3 = RED
    resetBtn.Font = FONT_BOLD
    resetBtn.Text = "Reset (P)"
    resetBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    resetBtn.TextSize = 15
    resetBtn.AutoButtonColor = false
    resetBtn.BorderSizePixel = 2
    resetBtn.BorderColor3 = Color3.fromRGB(255, 200, 200)
    resetBtn.Parent = pageHome

    local resetCorner = Instance.new("UICorner")
    resetCorner.CornerRadius = UDim.new(0, 6)
    resetCorner.Parent = resetBtn

    resetBtn.Activated:Connect(function()
        killCharacter()
    end)

    local resetNote = Instance.new("TextLabel")
    resetNote.Size = UDim2.new(1, -20, 0, 20)
    resetNote.Position = UDim2.new(0, 10, 0, 600)
    resetNote.BackgroundTransparency = 1
    resetNote.Font = FONT
    resetNote.Text = "nếu bạn đang bật 'Immortal' thì vui lòng tắt đi mới Reset được!"
    resetNote.TextColor3 = Color3.fromRGB(255, 200, 100)
    resetNote.TextSize = 10
    resetNote.TextXAlignment = Enum.TextXAlignment.Left
    resetNote.TextYAlignment = Enum.TextYAlignment.Top
    resetNote.TextWrapped = true
    resetNote.Parent = pageHome

    -- ===== TAB BLOX FRUITS =====
    local bfRow = Instance.new("Frame")
    bfRow.Size = UDim2.new(1, -20, 0, 30)
    bfRow.Position = UDim2.new(0, 10, 0, 10)
    bfRow.BackgroundTransparency = 1
    bfRow.Parent = pageBF

    local bfLbl = Instance.new("TextLabel")
    bfLbl.Size = UDim2.new(1, -70, 1, 0)
    bfLbl.BackgroundTransparency = 1
    bfLbl.Font = FONT
    bfLbl.Text = "Auto Farm [chưa hoàn thiện]"
    bfLbl.TextColor3 = NAVY_TEXT
    bfLbl.TextSize = 14
    bfLbl.TextXAlignment = Enum.TextXAlignment.Left
    bfLbl.TextYAlignment = Enum.TextYAlignment.Center
    bfLbl.Parent = bfRow

    local bfTrack = Instance.new("TextButton")
    bfTrack.Size = UDim2.new(0, 44, 0, 22)
    bfTrack.Position = UDim2.new(1, -44, 0.5, -11)
    bfTrack.BackgroundColor3 = GRAY_OFF
    bfTrack.AutoButtonColor = false
    bfTrack.BorderSizePixel = 0
    bfTrack.Parent = bfRow

    local bfTrackCorner = Instance.new("UICorner")
    bfTrackCorner.CornerRadius = UDim.new(1, 0)
    bfTrackCorner.Parent = bfTrack

    local bfKnob = Instance.new("TextButton")
    bfKnob.Size = UDim2.new(0, 18, 0, 18)
    bfKnob.Position = UDim2.new(0, 2, 0.5, -9)
    bfKnob.BackgroundColor3 = NAVY_TEXT
    bfKnob.Text = ""
    bfKnob.BorderSizePixel = 0
    bfKnob.AutoButtonColor = false
    bfKnob.Parent = bfTrack

    local bfKnobCorner = Instance.new("UICorner")
    bfKnobCorner.CornerRadius = UDim.new(1, 0)
    bfKnobCorner.Parent = bfKnob

    setFarmState = function(v)
        autoFarmEnabled = v
        farmTarget = nil
        if v then
            if flyEnabled then pcall(applyFlyState, false) end
            startAutoClick()
        else
            stopAutoClick()
        end
        if v then
            bfTrack.BackgroundColor3 = NAVY_BRIGHT
            bfKnob.Position = UDim2.new(1, -20, 0.5, -9)
        else
            bfTrack.BackgroundColor3 = GRAY_OFF
            bfKnob.Position = UDim2.new(0, 2, 0.5, -9)
        end
    end

    bfTrack.Activated:Connect(function() setFarmState(not autoFarmEnabled) end)
    bfKnob.Activated:Connect(function() setFarmState(not autoFarmEnabled) end)

    local bfNotice = Instance.new("TextLabel")
    bfNotice.Size = UDim2.new(1, -20, 0, 60)
    bfNotice.Position = UDim2.new(0, 10, 0, 50)
    bfNotice.BackgroundTransparency = 1
    bfNotice.Font = FONT
    bfNotice.Text = "Chưa hoàn thiện, xin lỗi các bạn nhưng hack Blox Fruits thực sự rất khó, mong các bạn hiểu và chờ thêm thời gian để tôi tiếp tục làm thêm tính năng mới, nếu không chờ được có thể sử dụng bản Script khác."
    bfNotice.TextColor3 = Color3.fromRGB(255, 200, 100)
    bfNotice.TextSize = 11
    bfNotice.TextXAlignment = Enum.TextXAlignment.Left
    bfNotice.TextYAlignment = Enum.TextYAlignment.Top
    bfNotice.TextWrapped = true
    bfNotice.Parent = pageBF

    -- Tab switch
    local function showPage(p)
        pageHome.Visible = (p == pageHome)
        pageBF.Visible = (p == pageBF)
        homeTab.BackgroundColor3 = (p == pageHome) and NAVY_BRIGHT or NAVY
        bfTab.BackgroundColor3 = (p == pageBF) and NAVY_BRIGHT or NAVY
    end
    homeTab.MouseButton1Click:Connect(function() showPage(pageHome) end)
    bfTab.MouseButton1Click:Connect(function() showPage(pageBF) end)
    showPage(pageHome)

    -- HH Circle
    local hhCircle = Instance.new("TextButton")
    hhCircle.Size = UDim2.new(0, 56, 0, 56)
    hhCircle.Position = UDim2.new(0.5, -28, 0.3, 0)
    hhCircle.BackgroundColor3 = NAVY
    hhCircle.Font = FONT_BOLD
    hhCircle.Text = "HH"
    hhCircle.TextColor3 = NAVY_TEXT
    hhCircle.TextSize = 18
    hhCircle.BorderSizePixel = 0
    hhCircle.AutoButtonColor = false
    hhCircle.Visible = false
    hhCircle.Parent = screenGui

    local hhCorner = Instance.new("UICorner")
    hhCorner.CornerRadius = UDim.new(1, 0)
    hhCorner.Parent = hhCircle

    local hhStroke = Instance.new("UIStroke")
    hhStroke.Color = NAVY_BRIGHT
    hhStroke.Thickness = 2
    hhStroke.Parent = hhCircle

    -- Drag
    title.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            frameDragging = true
            dragOffset = input.Position - frame.AbsolutePosition
        end
    end)

    closeBtn.Activated:Connect(function() setMenuVisible(false) end)

    hhCircle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            hhDragging = true
            hhDragged = false
            hhDragStart = input.Position
            hhDragOffset = input.Position - hhCircle.AbsolutePosition
        end
    end)

    hhCircle.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            hhDragging = false
            if not hhDragged and hhDragStart and (input.Position - hhDragStart).Magnitude < 12 then
                setMenuVisible(true)
            end
            hhDragged = false
            hhDragStart = nil
        end
    end)

    if savedFramePos then frame.Position = savedFramePos end
    if savedHHPos then hhCircle.Position = savedHHPos end

    -- Lưu refs
    guiRefs.screenGui      = screenGui
    guiRefs.frame          = frame
    guiRefs.hhCircle       = hhCircle
    guiRefs.flyToggle      = flyToggle
    guiRefs.noclipToggle   = noclipToggle
    guiRefs.immortalToggle = immortalToggle
    guiRefs.speedToggle    = speedToggle
    guiRefs.jumpToggle     = jumpToggle
    guiRefs.espToggle      = espToggle
    guiRefs.fullBrightToggle = fullBrightToggle
    guiRefs.hitboxToggle   = hitboxToggle
    guiRefs.lockCamToggle  = lockCamToggle
    guiRefs.flySlider      = flySlider
    guiRefs.speedSlider    = speedSlider
    guiRefs.jumpSlider     = jumpSlider
    guiRefs.resetBtn       = resetBtn
    guiRefs.updateAxisUI   = setAxisUI
    guiRefs.updateTargetUI = setTargetUI

    -- Init states
    flyToggle.setState(flyEnabled)
    noclipToggle.setState(noclipEnabled)
    immortalToggle.setState(immortalEnabled)
    speedToggle.setState(speedEnabled)
    jumpToggle.setState(jumpEnabled)
    espToggle.setState(espEnabled)
    fullBrightToggle.setState(fullBrightEnabled)
    hitboxToggle.setState(hitboxEnabled)
    lockCamToggle.setState(lockCamEnabled)
    setAxisUI(lockAxis)
    setTargetUI(lockTargetType)
    flySlider.setValue(flySpeed)
    speedSlider.setValue(speedValue)
    jumpSlider.setValue(jumpValue)
    frame.Visible = menuVisible
    hhCircle.Visible = not menuVisible
    updatePriorityDisplay()

    print("[HaoHao098776] GUI OK (v9.8.0 - Priority List)")
end

pcall(buildGUI)

-- ============================================================
--  HOTKEYS
-- ============================================================
UIS.InputBegan:Connect(function(input)
    if not isMine() then return end
    if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
    if UIS:GetFocusedTextBox() then return end
    local key = input.KeyCode
    if key == Enum.KeyCode.U then
        applyFlyState(not flyEnabled)
    elseif key == Enum.KeyCode.R then
        applyNoclipState(not noclipEnabled)
    elseif key == Enum.KeyCode.Y then
        applyImmortalState(not immortalEnabled)
    elseif key == Enum.KeyCode.H then
        setMenuVisible(not menuVisible)
    elseif key == Enum.KeyCode.Space then
        if jumpEnabled then jumpBoost() end
    elseif key == Enum.KeyCode.Comma then
        if guiRefs.flySlider then guiRefs.flySlider.setValue(flySpeed - SPEED_STEP) end
    elseif key == Enum.KeyCode.Period then
        if guiRefs.flySlider then guiRefs.flySlider.setValue(flySpeed + SPEED_STEP) end
    elseif key == Enum.KeyCode.P then
        killCharacter()
    elseif key == Enum.KeyCode.K then
        applyESPState(not espEnabled)
    elseif key == Enum.KeyCode.L then
        applyFullBright(not fullBrightEnabled)
    elseif key == Enum.KeyCode.J then
        applyJumpState(not jumpEnabled)
    elseif key == Enum.KeyCode.G then
        applyHitboxState(not hitboxEnabled)
    elseif key == Enum.KeyCode.E then
        applyLockCamState(not lockCamEnabled)
    elseif key == Enum.KeyCode.M then
        local nextAxis = (lockAxis == "X") and "Y" or ((lockAxis == "Y") and "XY" or "X")
        applyLockCamAxis(nextAxis)
    elseif key == Enum.KeyCode.GraveAccent or (okBt and key == BACKTICK_KEY) then
        toggleMouseFree()
    end
end)

-- ============================================================
--  GLOBAL DRAG / SLIDER
-- ============================================================
UIS.InputChanged:Connect(function(input)
    if not isMine() then return end
    local mt = input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch
    if not mt then return end
    if frameDragging and guiRefs.frame then
        guiRefs.frame.Position = UDim2.fromOffset(input.Position.X - dragOffset.X, input.Position.Y - dragOffset.Y)
    end
    if activeSlider then
        local barPos = activeSlider.bar.AbsolutePosition
        local barSize = activeSlider.bar.AbsoluteSize
        if barSize.X > 0 then
            local min = activeSlider.min or 0
            local max = activeSlider.max or 1000
            activeSlider.setValue((input.Position.X - barPos.X) / barSize.X * (max - min) + min)
        end
    end
    if hhDragging and guiRefs.hhCircle then
        guiRefs.hhCircle.Position = UDim2.fromOffset(input.Position.X - hhDragOffset.X, input.Position.Y - hhDragOffset.Y)
        if hhDragStart and (input.Position - hhDragStart).Magnitude > 8 then
            hhDragged = true
        end
    end
end)

UIS.InputEnded:Connect(function(input)
    if not isMine() then return end
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        frameDragging = false
        activeSlider = nil
    end
end)

-- ============================================================
--  FLY LOOP
-- ============================================================
RunService.RenderStepped:Connect(function()
    if not isMine() then return end
    if not flyEnabled or not bodyVelocity or not bodyVelocity.Parent then return end
    local cam = workspace.CurrentCamera
    local dir = Vector3.zero
    if UIS:IsKeyDown(Enum.KeyCode.W) then dir = dir + cam.CFrame.LookVector end
    if UIS:IsKeyDown(Enum.KeyCode.S) then dir = dir - cam.CFrame.LookVector end
    if UIS:IsKeyDown(Enum.KeyCode.A) then dir = dir - cam.CFrame.RightVector end
    if UIS:IsKeyDown(Enum.KeyCode.D) then dir = dir + cam.CFrame.RightVector end
    if UIS:IsKeyDown(Enum.KeyCode.Space) then dir = dir + Vector3.new(0, 1, 0) end
    if UIS:IsKeyDown(Enum.KeyCode.LeftShift) then dir = dir - Vector3.new(0, 1, 0) end
    if dir.Magnitude > 0.001 then
        bodyVelocity.Velocity = dir.Unit * flySpeed
    else
        bodyVelocity.Velocity = Vector3.zero
    end
end)

-- ============================================================
--  MAINTENANCE LOOP
-- ============================================================
RunService.Heartbeat:Connect(function()
    if not isMine() then return end
    local now = tick()

    if character and character.Parent then
        if flyEnabled then
            if not bodyVelocity or not bodyVelocity.Parent then pcall(enableFly) end
        end
        if noclipEnabled and (now - lastNoclipTime) >= NOCLIP_INTERVAL then
            pcall(applyNoclip)
            lastNoclipTime = now
        end
        if immortalEnabled and humanoid then
            pcall(function()
                humanoid.BreakJointsOnDeath = false
                if humanoid.Health < humanoid.MaxHealth then
                    humanoid.Health = humanoid.MaxHealth
                end
            end)
        end
        if immortalEnabled and rootPart then
            local grounded = false
            pcall(function()
                if humanoid and humanoid.FloorMaterial ~= Enum.Material.Air then grounded = true end
            end)
            if grounded and rootPart.Position.Y > -50 then
                lastSafePos = rootPart.Position
            end
            local destroyY = -500
            pcall(function() destroyY = workspace.FallenPartsDestroyHeight or -500 end)
            if rootPart.Position.Y < destroyY + 8 then
                local target = lastSafePos or getSpawnPos()
                pcall(function() rootPart.CFrame = CFrame.new(target + Vector3.new(0, 5, 0)) end)
                pcall(function() rootPart.AssemblyLinearVelocity = Vector3.zero end)
                pcall(function() if humanoid then humanoid.Health = humanoid.MaxHealth end end)
                showImmortalFeedback("VOID SAVE", Color3.fromRGB(255, 200, 0))
            end
        end
        if speedEnabled and humanoid then
            pcall(function() humanoid.WalkSpeed = speedValue end)
        end
        if jumpEnabled then
            pcall(applyJumpValue, jumpValue)
        end
        if espEnabled then
            if now - lastESPCheck >= ESP_CHECK_INTERVAL then
                pcall(refreshPlayerESP)
                lastESPCheck = now
            end
            if now - lastNPCCheck >= NPC_CHECK_INTERVAL then
                pcall(refreshNPCESP)
                lastNPCCheck = now
            end
        end
        if hitboxEnabled and (now - lastHitboxRefresh) >= HITBOX_REFRESH_INTERVAL then
            pcall(refreshHitboxes)
            lastHitboxRefresh = now
        end
    end

    if guiRefs.frame and guiRefs.frame.Parent then savedFramePos = guiRefs.frame.Position end
    if guiRefs.hhCircle and guiRefs.hhCircle.Parent then savedHHPos = guiRefs.hhCircle.Position end

    local pg = player:FindFirstChild("PlayerGui")
    if pg and (not guiRefs.screenGui or guiRefs.screenGui.Parent ~= pg) then
        pcall(buildGUI)
    end
end)

-- ============================================================
--  ANTI-HIDE
-- ============================================================
task.spawn(function()
    while true do
        task.wait(1)
        if not isMine() then return end
        local sg = guiRefs.screenGui
        if sg and sg.Parent then
            for _, obj in ipairs(sg:GetDescendants()) do
                if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
                    obj.TextTransparency = 0
                end
            end
        end
    end
end)

-- ============================================================
--  AUTO HEAL
-- ============================================================
task.spawn(function()
    findHealRemote()
    while true do
        task.wait(1.5)
        if not isMine() then return end
        if immortalEnabled and AUTO_HEAL and healRemote then
            pcall(function()
                if healRemote:IsA("RemoteEvent") then healRemote:FireServer() end
            end)
        end
    end
end)

-- ============================================================
--  RESPAWN
-- ============================================================
player.CharacterAdded:Connect(function(newChar)
    if not isMine() then return end
    character = newChar
    farmTarget = nil
    task.wait(0.2)
    pcall(function()
        humanoid = newChar:WaitForChild("Humanoid")
        rootPart = newChar:WaitForChild("HumanoidRootPart")
            or newChar:WaitForChild("Torso") or newChar:WaitForChild("UpperTorso")
    end)
    originalWalkSpeedSaved = false
    originalWalkSpeed = nil
    jumpSaved = false
    originalJumpHeight = nil
    originalJumpPower = nil
    lastSafePos = nil

    pcall(bindImmortalHealth)
    pcall(bindImmortalDeath)

    if flyEnabled then
        task.wait(0.3)
        pcall(enableFly)
    end
    if noclipEnabled then pcall(applyNoclip) end
    if speedEnabled then pcall(applySpeedState, true) end
    if jumpEnabled then
        pcall(applyJumpState, true)
    end
    if immortalEnabled then
        pcall(function()
            humanoid.BreakJointsOnDeath = false
            humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
            humanoid.Health = humanoid.MaxHealth
        end)
        pcall(installImmortalHook)
    end
    if espEnabled then
        task.wait(0.5)
        pcall(refreshPlayerESP)
        pcall(refreshNPCESP)
    end
    if hitboxEnabled then
        task.wait(0.5)
        pcall(refreshHitboxes)
    end
    pcall(updateImmortalHighlight)
    if fullBrightEnabled then
        pcall(applyFullBright, true)
    end
end)

-- Cập nhật priority window khi có người chơi mới
Players.PlayerAdded:Connect(function(p)
    if not isMine() then return end
    if guiRefs.priorityWindow and guiRefs.priorityWindow.Visible then
        pcall(guiRefs.refreshPriority)
    end
end)
Players.PlayerRemoving:Connect(function(p)
    if not isMine() then return end
    -- Xóa khỏi priorityList nếu có
    for i, v in ipairs(priorityList) do
        if v == p then
            table.remove(priorityList, i)
            break
        end
    end
    updatePriorityDisplay()
    if guiRefs.priorityWindow and guiRefs.priorityWindow.Visible then
        pcall(guiRefs.refreshPriority)
    end
end)

pcall(bindImmortalHealth)
print("[HaoHao098776] v9.8.0 — HOÀN CHỈNH LockCam với DANH SÁCH ƯU TIÊN NHIỀU NGƯỜI")
print("[HaoHao098776] Phím U: Fly | R: Noclip | Y: Immortal | J: Jumphack | K: ESP | L: FullBright | G: Hitbox | E: LockCam | M: Đổi trục | P: Reset")
print("[HaoHao098776] LockCam: bấm 'Priority List' để chọn nhiều người, ưu tiên khóa người đầu tiên còn sống.")