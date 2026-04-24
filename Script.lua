-- SPADE DUELS  Ã¢â‚¬â€œ  Full Script
-- Place as a LocalScript inside StarterPlayerScripts

local Lib = Instance.new("ScreenGui")
local UIS = game:GetService("UserInputService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local player = Players.LocalPlayer

Lib.Name = "SPADEHUB_MINIMAL"
Lib.ResetOnSpawn = false
Lib.Parent = game:GetService("CoreGui")
Lib.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local CONFIG_FILE = "spade_config.json"
local function loadConfig()
    local ok, raw = pcall(readfile, CONFIG_FILE)
    if not ok or not raw or raw == "" then return nil end
    local ok2, data = pcall(HttpService.JSONDecode, HttpService, raw)
    if not ok2 then return nil end
    return data
end

-- ============================================================
-- COLORS  (white / red theme)
-- ============================================================
local C_PANEL   = Color3.fromRGB(255, 255, 255)
local C_ACTIVE  = Color3.fromRGB(200,  20,  20)
local C_BORDER  = Color3.fromRGB(200,  20,  20)
local C_TEXT    = Color3.fromRGB(160,   0,   0)
local C_SUBTEXT = Color3.fromRGB(120,   0,   0)
local C_LOCK    = Color3.fromRGB(180, 130,   0)
local C_SAVE    = Color3.fromRGB(  0, 140,  60)
local C_SLIDER  = Color3.fromRGB(200,  20,  20)
local C_DOT_OFF = Color3.fromRGB(200, 200, 200)
local C_DOT_ON  = Color3.fromRGB(200,  20,  20)

-- ============================================================
-- ADJUSTABLE VALUES
-- ============================================================
local NORMAL_SPEED     = 60
local CARRY_SPEED      = 29.4
local JUMP_POWER_VALUE = 100
local STEAL_RADIUS     = 10
local STEAL_SPD        = 0.3

-- Waypoints stored as mutable tables so editors can update them
local rightWaypointData = {
    {x=-473.04, y=-6.99, z=29.71},
    {x=-483.57, y=-5.10, z=18.74},
    {x=-475.00, y=-6.99, z=26.43},
    {x=-474.67, y=-6.94, z=105.48},
    {x=-474.67, y=-6.94, z=105.48},
}
local leftWaypointData = {
    {x=-472.49, y=-7.00, z=90.62},
    {x=-484.62, y=-5.10, z=100.37},
    {x=-475.08, y=-7.00, z=93.29},
    {x=-474.22, y=-6.96, z=16.18},
    {x=-474.22, y=-6.96, z=16.18},
}
local function buildWaypoints(data)
    local t = {}
    for _, d in ipairs(data) do t[#t+1] = Vector3.new(d.x, d.y, d.z) end
    return t
end
local rightWaypoints = buildWaypoints(rightWaypointData)
local leftWaypoints  = buildWaypoints(leftWaypointData)

-- ============================================================
-- STATE
-- ============================================================
local patrolMode = "none"
local floating   = false
local currentWaypoint = 1
local heartbeatConn
local waitingForCountdownLeft  = false
local waitingForCountdownRight = false
local AUTO_START_DELAY = 0.7

local batAimbotActive = false
local batAimbotConn   = nil
local AimbotRadius    = 300
local BatAimbotSpeed  = 57

local SlapList = {
    {1,"Bat"},{2,"Slap"},{3,"Iron Slap"},{4,"Gold Slap"},{5,"Diamond Slap"},
    {6,"Emerald Slap"},{7,"Ruby Slap"},{8,"Dark Matter Slap"},{9,"Flame Slap"},
    {10,"Nuclear Slap"},{11,"Galaxy Slap"},{12,"Glitched Slap"},
}

local spinActive=false; local spinAngle=0; local spinSpeed=25
local spinAlign,spinAttachment,spinConn=nil,nil,nil

local jumpBoostActive = false; local jumpBoostConn   = nil
local infJumpActive   = false; local infJumpConn     = nil

local stealSpeedActive = false; local stealSpeedConn  = nil
local carrySpeedToggleActive = false; local carrySpeedToggleConn = nil
local lastHitTime = 0   -- tracks when we last took a hit for grace period
local HIT_GRACE = 3     -- seconds player can still move after getting hit
local STEAL_SPEED_VALUE = 29

local antiRagdollActive = false; local antiRagdollConn = nil
local unwalkActive      = false; local unwalkConn      = nil
local antiFlingActive   = false; local antiFlingConn   = nil

local stealActive       = false
local isStealing        = false
local stealLoopRunning  = false
local stealThread       = nil

local counterHitActive       = false
local counterHitConn         = nil
local counterCooldown        = false
local wasRagdolledForCounter = false
local COUNTER_RUSH_SPEED     = 80

local stealStatusLbl, stealBarFill, stealDot, stealPercentLbl, nextValLbl

local startMovement, stopMovement

-- ============================================================
-- WAYPOINT MARKERS
-- ============================================================
local showWaypointsEnabled = false
local waypointMarkers      = {}
local waypointFields       = {}   -- [side][index] = {x,y,z} TextBox refs
local markerFolder         = nil

local rightMarkerColor = Color3.fromRGB(220, 30,  30)
local leftMarkerColor  = Color3.fromRGB(220, 80, 180)

local function ensureMarkerFolder()
    if not markerFolder or not markerFolder.Parent then
        local old = workspace:FindFirstChild("SpadeWPMarkers")
        if old then old:Destroy() end
        markerFolder = Instance.new("Folder")
        markerFolder.Name = "SpadeWPMarkers"
        markerFolder.Parent = workspace
    end
end

local function createMarker(key, pos, color, labelText)
    ensureMarkerFolder()
    if waypointMarkers[key] and waypointMarkers[key].Parent then
        waypointMarkers[key]:Destroy()
    end
    local part = Instance.new("Part")
    part.Name="WP_"..key; part.Shape=Enum.PartType.Ball
    part.Size=Vector3.new(1.6,1.6,1.6); part.CFrame=CFrame.new(pos)
    part.Anchored=true; part.CanCollide=false; part.CastShadow=false
    part.Transparency=0.25; part.Color=color; part.Material=Enum.Material.Neon
    part.Parent=markerFolder
    local bb=Instance.new("BillboardGui",part)
    bb.Size=UDim2.new(0,54,0,22); bb.StudsOffset=Vector3.new(0,1.6,0)
    bb.AlwaysOnTop=true; bb.LightInfluence=0
    local lbl=Instance.new("TextLabel",bb)
    lbl.Size=UDim2.new(1,0,1,0); lbl.BackgroundColor3=color; lbl.BackgroundTransparency=0.08
    lbl.Text=labelText; lbl.TextColor3=Color3.fromRGB(255,255,255)
    lbl.Font=Enum.Font.GothamBold; lbl.TextSize=12; lbl.TextStrokeTransparency=0.3
    Instance.new("UICorner",lbl).CornerRadius=UDim.new(0,12)
    waypointMarkers[key]=part
end

local function refreshMarker(side, index)
    if not showWaypointsEnabled then return end
    local key   = (side=="right" and "R" or "L")..index
    local data  = side=="right" and rightWaypointData[index] or leftWaypointData[index]
    local color = side=="right" and rightMarkerColor or leftMarkerColor
    if data then createMarker(key, Vector3.new(data.x,data.y,data.z), color, key) end
end

local function showAllMarkers()
    for i,d in ipairs(rightWaypointData) do createMarker("R"..i, Vector3.new(d.x,d.y,d.z), rightMarkerColor, "R"..i) end
    for i,d in ipairs(leftWaypointData)  do createMarker("L"..i, Vector3.new(d.x,d.y,d.z), leftMarkerColor,  "L"..i) end
end

local function hideAllMarkers()
    for _,m in pairs(waypointMarkers) do if m and m.Parent then m:Destroy() end end
    waypointMarkers={}
    if markerFolder and markerFolder.Parent then markerFolder:Destroy() end
    markerFolder=nil
end

-- ============================================================
-- HELPERS
-- ============================================================
local function isRagdolled(char)
    if not char then return false end
    local hum=char:FindFirstChildOfClass("Humanoid")
    if hum then
        local s=hum:GetState()
        if s==Enum.HumanoidStateType.Ragdoll or s==Enum.HumanoidStateType.Physics or s==Enum.HumanoidStateType.FallingDown then return true end
    end
    local rv=char:FindFirstChild("Ragdoll") or char:FindFirstChild("IsRagdoll")
    if rv and rv:IsA("BoolValue") and rv.Value then return true end
    return false
end

-- First tool in inventory (for counter hit)
local function getFirstTool()
    local c=player.Character; if not c then return nil end
    local bp=player:FindFirstChildOfClass("Backpack")
    local eq=c:FindFirstChildOfClass("Tool"); if eq then return eq end
    if bp then for _,ch in ipairs(bp:GetChildren()) do if ch:IsA("Tool") then return ch end end end
    return nil
end

-- Bat finder (aimbot only)
local function findBat()
    local c=player.Character; if not c then return nil end
    local bp=player:FindFirstChildOfClass("Backpack")
    for _,ch in ipairs(c:GetChildren()) do if ch:IsA("Tool") and ch.Name:lower():find("bat") then return ch end end
    if bp then for _,ch in ipairs(bp:GetChildren()) do if ch:IsA("Tool") and ch.Name:lower():find("bat") then return ch end end end
    for _,i in ipairs(SlapList) do
        local t=c:FindFirstChild(i[2]) or (bp and bp:FindFirstChild(i[2])); if t then return t end
    end
end

-- ============================================================
-- FEATURE FUNCTIONS
-- ============================================================

-- Jump Boost
-- Jump Boost Ã¢â‚¬â€ hooks JumpRequest so it only fires on actual jump press
-- Setting JumpPower in Heartbeat every frame causes the game to think
-- the character re-jumped, dropping held items. We only apply it once per press.
local function startJumpBoost()
    if jumpBoostConn then jumpBoostConn:Disconnect() end
    -- Apply once immediately so the next jump uses the new power
    local function applyPower()
        local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
        if hum then hum.UseJumpPower = true; hum.JumpPower = JUMP_POWER_VALUE end
    end
    applyPower()
    jumpBoostConn = UIS.JumpRequest:Connect(function()
        if not jumpBoostActive then return end
        applyPower()
    end)
end
local function stopJumpBoost()
    if jumpBoostConn then jumpBoostConn:Disconnect(); jumpBoostConn=nil end
    local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
    if hum then hum.UseJumpPower = true; hum.JumpPower = 50 end
end

-- Infinite Jump Ã¢â‚¬â€ uses velocity kick, NOT ChangeState (avoids reset)
local function startInfJump()
    if infJumpConn then infJumpConn:Disconnect() end
    infJumpConn=UIS.JumpRequest:Connect(function()
        if not infJumpActive then return end
        local char=player.Character; if not char then return end
        local hrp=char:FindFirstChild("HumanoidRootPart")
        local hum=char:FindFirstChildOfClass("Humanoid")
        if not hrp or not hum or hum.Health<=0 then return end
        -- Only jump again if airborne (not grounded)
        local onGround=hum.FloorMaterial~=Enum.Material.Air
        if not onGround then
            -- Kick upward using velocity Ã¢â‚¬â€ safe, no state change
            hrp.AssemblyLinearVelocity=Vector3.new(
                hrp.AssemblyLinearVelocity.X,
                math.max(hrp.AssemblyLinearVelocity.Y, 50),
                hrp.AssemblyLinearVelocity.Z
            )
        end
    end)
end
local function stopInfJump()
    if infJumpConn then infJumpConn:Disconnect(); infJumpConn=nil end
end

-- Spin Bot
local function setupSpinBot()
    local char=player.Character; if not char then return end
    local hrp=char:FindFirstChild("HumanoidRootPart"); if not hrp then return end
    if spinAlign then spinAlign:Destroy() end; if spinAttachment then spinAttachment:Destroy() end
    spinAttachment=Instance.new("Attachment"); spinAttachment.Parent=hrp
    spinAlign=Instance.new("AlignOrientation"); spinAlign.Attachment0=spinAttachment
    spinAlign.Mode=Enum.OrientationAlignmentMode.OneAttachment
    spinAlign.Responsiveness=30; spinAlign.MaxTorque=math.huge
    spinAlign.RigidityEnabled=false; spinAlign.Enabled=false; spinAlign.Parent=hrp
end
local function startSpinBot()
    setupSpinBot(); if spinAlign then spinAlign.Enabled=true end
    if spinConn then spinConn:Disconnect() end
    spinConn=RunService.Heartbeat:Connect(function(dt)
        if not spinActive then return end
        if not spinAlign or not spinAlign.Parent then setupSpinBot(); if spinAlign then spinAlign.Enabled=true end return end
        spinAngle=spinAngle+spinSpeed*dt; spinAlign.CFrame=CFrame.Angles(0,spinAngle,0)
    end)
end
local function stopSpinBot()
    spinActive=false; if spinConn then spinConn:Disconnect(); spinConn=nil end
    if spinAlign then spinAlign.Enabled=false end
end

-- Steal Speed
local function startStealSpeed()
    if stealSpeedConn then stealSpeedConn:Disconnect() end
    stealSpeedConn=RunService.Heartbeat:Connect(function()
        if not stealSpeedActive then return end
        local char=player.Character; if not char then return end
        local hum=char:FindFirstChildOfClass("Humanoid"); local root=char:FindFirstChild("HumanoidRootPart")
        if not hum or not root then return end
        if hum.MoveDirection.Magnitude>0.1 then
            local md=hum.MoveDirection.Unit
            root.AssemblyLinearVelocity=Vector3.new(md.X*STEAL_SPEED_VALUE,root.AssemblyLinearVelocity.Y,md.Z*STEAL_SPEED_VALUE)
        end
    end)
end
local function stopStealSpeed() if stealSpeedConn then stealSpeedConn:Disconnect(); stealSpeedConn=nil end end

-- Anti Ragdoll
-- Carry Speed Toggle
-- Carry Speed Toggle
-- Immediately sets WalkSpeed and keeps it via Heartbeat.
-- Also respected by auto-patrol when not using patrol velocity.
local function getDesiredWalkSpeed()
    return carrySpeedToggleActive and CARRY_SPEED or NORMAL_SPEED
end

local function startCarrySpeedToggle()
    if carrySpeedToggleConn then carrySpeedToggleConn:Disconnect() end
    -- Apply immediately
    local char = player.Character
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
    if hum then hum.WalkSpeed = CARRY_SPEED end
    -- Keep applied every frame so nothing can override it
    carrySpeedToggleConn = RunService.Heartbeat:Connect(function()
        if not carrySpeedToggleActive then return end
        local c = player.Character; if not c then return end
        local h = c:FindFirstChildOfClass("Humanoid"); if not h then return end
        if h.WalkSpeed ~= CARRY_SPEED then h.WalkSpeed = CARRY_SPEED end
    end)
end

local function stopCarrySpeedToggle()
    if carrySpeedToggleConn then carrySpeedToggleConn:Disconnect(); carrySpeedToggleConn=nil end
    local char = player.Character
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
    if hum then hum.WalkSpeed = NORMAL_SPEED end
end

local function startAntiRagdoll()
    if antiRagdollConn then antiRagdollConn:Disconnect() end
    antiRagdollConn=RunService.Heartbeat:Connect(function()
        if not antiRagdollActive then return end
        local char=player.Character; if not char then return end
        local hum=char:FindFirstChildOfClass("Humanoid")
        local root=char:FindFirstChild("HumanoidRootPart")
        if not hum then return end

        local s=hum:GetState()
        local isRagState = s==Enum.HumanoidStateType.Physics
                        or s==Enum.HumanoidStateType.Ragdoll
                        or s==Enum.HumanoidStateType.FallingDown
                        or s==Enum.HumanoidStateType.PlatformStanding

        if isRagState then
            -- Record when we first entered ragdoll so grace period starts
            if lastHitTime == 0 then lastHitTime = tick() end

            -- Only fight the ragdoll state after the 3-second grace so player
            -- can still move freely for 3 seconds even while knocked
            local sinceHit = tick() - lastHitTime
            if sinceHit >= HIT_GRACE then
                hum:ChangeState(Enum.HumanoidStateType.Running)
                if workspace.CurrentCamera then workspace.CurrentCamera.CameraSubject=hum end
                if root then
                    root.Velocity=Vector3.new(0,0,0)
                    root.RotVelocity=Vector3.new(0,0,0)
                end
            end
        else
            -- No longer in rag state Ã¢â‚¬â€ reset hit timer
            lastHitTime = 0
        end

        -- Always keep PlatformStand off and joints enabled so movement is possible
        if hum.PlatformStand then hum.PlatformStand = false end

        -- Restore WalkSpeed/JumpPower if game zeroed them on hit
        -- But only after the grace window (let physics play during grace)
        if lastHitTime == 0 then
            if hum.WalkSpeed < 1 then
                hum.WalkSpeed = carrySpeedToggleActive and CARRY_SPEED or NORMAL_SPEED
            end
            if hum.JumpPower < 1 then
                hum.UseJumpPower = true
                hum.JumpPower = jumpBoostActive and JUMP_POWER_VALUE or 50
            end
        end

        -- Re-enable disabled joints every frame
        for _,obj in ipairs(char:GetDescendants()) do
            if obj:IsA("Motor6D") and not obj.Enabled then obj.Enabled=true end
        end
    end)
end
local function stopAntiRagdoll()
    if antiRagdollConn then antiRagdollConn:Disconnect(); antiRagdollConn=nil end
    lastHitTime = 0
end

-- Unwalk
local function startUnwalk()
    if unwalkConn then unwalkConn:Disconnect() end
    unwalkConn=RunService.Heartbeat:Connect(function()
        if not unwalkActive then return end
        local char=player.Character; if not char then return end
        local hum=char:FindFirstChildOfClass("Humanoid"); if not hum then return end
        local anim=hum:FindFirstChildOfClass("Animator"); if not anim then return end
        for _,t in pairs(anim:GetPlayingAnimationTracks()) do t:Stop() end
    end)
end
local function stopUnwalk() if unwalkConn then unwalkConn:Disconnect(); unwalkConn=nil end end

-- Anti Fling
local function startAntiFling()
    if antiFlingConn then antiFlingConn:Disconnect() end
    antiFlingConn=RunService.Heartbeat:Connect(function()
        if not antiFlingActive then return end
        local char=player.Character; if not char then return end
        local root=char:FindFirstChild("HumanoidRootPart"); if not root then return end
        local vel=root.AssemblyLinearVelocity; if vel.Magnitude>100 then root.AssemblyLinearVelocity=vel.Unit*100 end
    end)
end
local function stopAntiFling() if antiFlingConn then antiFlingConn:Disconnect(); antiFlingConn=nil end end

-- Steal helpers
local function getPromptPos(p)
    local par=p.Parent
    if par:IsA("BasePart") then return par.Position
    elseif par:IsA("Model") then local pr=par.PrimaryPart or par:FindFirstChildWhichIsA("BasePart"); return pr and pr.Position
    elseif par:IsA("Attachment") then return par.WorldPosition
    else local pt=par:FindFirstChildWhichIsA("BasePart",true); return pt and pt.Position end
end
local function findNearestStealPrompt()
    local c=player.Character; local root=c and c:FindFirstChild("HumanoidRootPart"); if not root then return nil end
    local plots=workspace:FindFirstChild("Plots"); if not plots then return nil end
    local np,nd=nil,math.huge
    for _,plot in ipairs(plots:GetChildren()) do
        for _,obj in ipairs(plot:GetDescendants()) do
            if obj:IsA("ProximityPrompt") and obj.Enabled and obj.ActionText=="Steal" then
                local pos=getPromptPos(obj); if pos then local d=(root.Position-pos).Magnitude; if d<=STEAL_RADIUS and d<nd then np=obj; nd=d end end
            end
        end
    end
    return np
end
local function findClosestStealPromptAny()
    local c=player.Character; local root=c and c:FindFirstChild("HumanoidRootPart"); if not root then return nil,math.huge,STEAL_RADIUS end
    local plots=workspace:FindFirstChild("Plots"); if not plots then return nil,math.huge,STEAL_RADIUS end
    local np,nd=nil,math.huge
    for _,plot in ipairs(plots:GetChildren()) do
        for _,obj in ipairs(plot:GetDescendants()) do
            if obj:IsA("ProximityPrompt") and obj.Enabled and obj.ActionText=="Steal" then
                local pos=getPromptPos(obj); if pos then local d=(root.Position-pos).Magnitude; if d<nd then np=obj; nd=d end end
            end
        end
    end
    return np,nd,STEAL_RADIUS
end
local function resetProgressBar()
    if stealStatusLbl  then stealStatusLbl.Text="STEAL READY"; stealStatusLbl.TextColor3=C_TEXT end
    if stealPercentLbl then stealPercentLbl.Text="" end
    if stealBarFill    then stealBarFill.Size=UDim2.new(0,0,1,0) end
    if stealDot        then stealDot.BackgroundColor3=C_DOT_OFF end
end
local function firePrompt(prompt)
    task.spawn(function() pcall(function()
        fireproximityprompt(prompt,10000); prompt:InputHoldBegin(); task.wait(0.05); prompt:InputHoldEnd()
    end) end)
end
local function indicateGrab()
    if not stealBarFill then return end; isStealing=true
    if stealStatusLbl then stealStatusLbl.Text="GRAB"; stealStatusLbl.TextColor3=C_ACTIVE end
    if stealDot then stealDot.BackgroundColor3=C_DOT_ON end
    local tw=TweenService:Create(stealBarFill,TweenInfo.new(0.15,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{Size=UDim2.new(1,0,1,0)})
    tw:Play(); tw.Completed:Connect(function()
        task.wait(0.05); stealBarFill.Size=UDim2.new(0,0,1,0); isStealing=false; resetProgressBar()
    end)
end
local function stealLoop()
    while stealActive do
        local hum=player.Character and player.Character:FindFirstChildOfClass("Humanoid")
        if hum and hum.WalkSpeed>29 then
            local prompt=findNearestStealPrompt(); if prompt then task.wait(0.1); firePrompt(prompt); indicateGrab() end
        end
        task.wait(STEAL_SPD)
    end; stealLoopRunning=false
end
local function startStealLoop() if stealLoopRunning then return end; stealLoopRunning=true; stealThread=task.spawn(stealLoop) end
local function stopStealLoop()
    stealLoopRunning=false; if stealThread then task.cancel(stealThread); stealThread=nil end
    isStealing=false; resetProgressBar()
end

-- Walk Fling
local _wfConns={}; local _wfActive=false
local function startWalkFling()
    _wfActive=true
    table.insert(_wfConns,RunService.Stepped:Connect(function()
        if not _wfActive then return end
        for _,p in ipairs(Players:GetPlayers()) do
            if p~=player and p.Character then for _,part in ipairs(p.Character:GetChildren()) do if part:IsA("BasePart") then part.CanCollide=false end end end
        end
    end))
    local co=coroutine.create(function()
        while _wfActive do
            RunService.Heartbeat:Wait(); local char=player.Character; local root=char and char:FindFirstChild("HumanoidRootPart")
            if not root then RunService.Heartbeat:Wait(); continue end
            local vel=root.Velocity; root.Velocity=vel*10000+Vector3.new(0,10000,0)
            RunService.RenderStepped:Wait(); if root and root.Parent then root.Velocity=vel end
            RunService.Stepped:Wait(); if root and root.Parent then root.Velocity=vel+Vector3.new(0,0.1,0) end
        end
    end)
    coroutine.resume(co); table.insert(_wfConns,co)
end
local function stopWalkFling()
    _wfActive=false
    for _,c in ipairs(_wfConns) do
        if typeof(c)=="RBXScriptConnection" then c:Disconnect() elseif typeof(c)=="thread" then pcall(task.cancel,c) end
    end; _wfConns={}
end

-- Aimbot
local function findNearestEnemy(myHRP)
    local nearest,nd,nHead=nil,math.huge,nil
    for _,p in ipairs(Players:GetPlayers()) do
        if p~=player and p.Character then
            local eh   = p.Character:FindFirstChild("HumanoidRootPart")
            local head = p.Character:FindFirstChild("Head")
            local hum  = p.Character:FindFirstChildOfClass("Humanoid")
            if eh and hum and hum.Health>0 then
                local d=(eh.Position-myHRP.Position).Magnitude
                if d<nd and d<=AimbotRadius then nd=d; nearest=eh; nHead=head or eh end
            end
        end
    end
    return nearest,nd,nHead
end

local function startBatAimbot()
    if batAimbotConn then return end
    batAimbotConn=RunService.Heartbeat:Connect(function()
        local c=player.Character; if not c then return end
        local h=c:FindFirstChild("HumanoidRootPart")
        local hum=c:FindFirstChildOfClass("Humanoid")
        if not h or not hum then return end

        local bat=findBat(); if bat and bat.Parent~=c then hum:EquipTool(bat) end

        local target,dist,headPart=findNearestEnemy(h)
        if not target or not headPart then return end

        -- Predict target head position slightly ahead based on their velocity
        local predictedPos = headPart.Position + (target.AssemblyLinearVelocity * 0.12)

        -- Approach angle: aim slightly ABOVE the head so the swing arc
        -- clips downward through it for a better hit angle.
        -- The closer we are the less angle offset we need.
        local angleOffset = math.clamp(dist * 0.08, 0.5, 3.5)
        local aimPos = Vector3.new(predictedPos.X, predictedPos.Y + angleOffset, predictedPos.Z)

        local dir     = aimPos - h.Position
        local flatDir = Vector3.new(dir.X, 0, dir.Z)

        -- Auto-face: steer the camera toward the aim point so AutoRotate
        -- turns the character without touching HRP.CFrame (avoids resets)
        if flatDir.Magnitude > 0.5 then
            hum.AutoRotate = true
            local cam = workspace.CurrentCamera
            if cam then
                local camPos = cam.CFrame.Position
                -- Tilt camera down slightly toward the angled aim point
                -- so character leans into the swing direction
                local lookTarget = Vector3.new(aimPos.X, camPos.Y - angleOffset * 0.5, aimPos.Z)
                cam.CFrame = CFrame.new(camPos, lookTarget)
            end
        end

        -- Dash toward the angled aim position
        if dir.Magnitude > 1.5 then
            -- Scale speed: dash faster from far away, ease off up close
            -- so we don't overshoot past the target
            local speedScale = math.clamp(dist / 8, 0.6, 1.0)
            h.AssemblyLinearVelocity = dir.Unit * (BatAimbotSpeed * speedScale)
        else
            -- At point-blank: match target velocity so we stay on them
            h.AssemblyLinearVelocity = target.AssemblyLinearVelocity
        end
    end)
end

local function stopBatAimbot()
    if batAimbotConn then batAimbotConn:Disconnect(); batAimbotConn=nil end
    local c=player.Character
    if c then
        local hum=c:FindFirstChildOfClass("Humanoid")
        if hum then hum.AutoRotate=true end
    end
end

-- Counter Hit (ragdoll-based, first item only, no aimbot)
local function doCounterHit()
    if counterCooldown then return end; counterCooldown=true
    task.spawn(function()
        task.wait(0.2)
        local char=player.Character; if not char then counterCooldown=false; return end
        local hrp=char:FindFirstChild("HumanoidRootPart"); local hum=char:FindFirstChildOfClass("Humanoid")
        if not hrp or not hum then counterCooldown=false; return end
        local tool=getFirstTool()
        if tool and tool.Parent~=char then hum:EquipTool(tool); task.wait(0.08) end
        -- Find nearest enemy
        local nearest,nearestChar,nd=nil,nil,math.huge
        for _,p in ipairs(Players:GetPlayers()) do
            if p~=player and p.Character then
                local eh=p.Character:FindFirstChild("HumanoidRootPart"); local eh_hum=p.Character:FindFirstChildOfClass("Humanoid")
                if eh and eh_hum and eh_hum.Health>0 then
                    local d=(eh.Position-hrp.Position).Magnitude
                    if d<nd and d<70 then nd=d; nearest=eh; nearestChar=p.Character end
                end
            end
        end
        for _=1,3 do
            local tHum=nearestChar and nearestChar:FindFirstChildOfClass("Humanoid"); if not tHum or tHum.Health<=0 then break end
            char=player.Character; if not char then break end
            hrp=char:FindFirstChild("HumanoidRootPart"); if not hrp then break end
            if nearest then
                local dir=nearest.Position-hrp.Position
                if dir.Magnitude>0.5 then hrp.AssemblyLinearVelocity=dir.Unit*COUNTER_RUSH_SPEED end
            end
            local ct=char:FindFirstChildOfClass("Tool")
            if ct then
                local rem=ct:FindFirstChildWhichIsA("RemoteEvent",true); if rem then pcall(function() rem:FireServer() end) end
                local cd=ct:FindFirstChildWhichIsA("ClickDetector",true); if cd then pcall(function() fireclickdetector(cd) end) end
                pcall(function() ct.Activated:Fire() end)
            end
            task.wait(0.1)
        end
        task.wait(0.05)
        local cf=player.Character; if cf then local hf=cf:FindFirstChild("HumanoidRootPart"); if hf then hf.AssemblyLinearVelocity=Vector3.new(0,hf.AssemblyLinearVelocity.Y,0) end end
        task.wait(0.7); counterCooldown=false
    end)
end
local function startCounterHit()
    if counterHitConn then counterHitConn:Disconnect(); counterHitConn=nil end
    wasRagdolledForCounter=false; counterCooldown=false
    counterHitConn=RunService.Heartbeat:Connect(function()
        if not counterHitActive then return end
        local char=player.Character; if not char then return end
        local nowRag=isRagdolled(char)
        if nowRag and not wasRagdolledForCounter then wasRagdolledForCounter=true; doCounterHit()
        elseif not nowRag then wasRagdolledForCounter=false end
    end)
end
local function stopCounterHit()
    counterHitActive=false; if counterHitConn then counterHitConn:Disconnect(); counterHitConn=nil end
    wasRagdolledForCounter=false; counterCooldown=false
end

-- Ground TP
local function findGroundBelow(originPos,char)
    local params=RaycastParams.new(); params.FilterDescendantsInstances={char}; params.FilterType=Enum.RaycastFilterType.Exclude
    local down=Vector3.new(0,-5000,0)
    local res=workspace:Raycast(originPos,down,params); if res then return res.Position.Y end
    for _,off in ipairs({Vector3.new(1.5,0,0),Vector3.new(-1.5,0,0),Vector3.new(0,0,1.5),Vector3.new(0,0,-1.5),Vector3.new(3,0,0),Vector3.new(-3,0,0),Vector3.new(0,0,3),Vector3.new(0,0,-3)}) do
        res=workspace:Raycast(originPos+off,down,params); if res then return res.Position.Y end
    end
    res=workspace:Raycast(originPos+Vector3.new(0,10,0),down,params); if res then return res.Position.Y end
    return nil
end

-- Patrol
local function isCountdownNumber(text) local num=tonumber(text); if num and num>=1 and num<=5 then return true,num end; return false end
local function isTimerInCountdown(label) if not label then return false end; local ok,num=isCountdownNumber(label.Text); return ok and num>=1 and num<=5 end
local function getCurrentSpeed()
    if patrolMode ~= "none" then
        -- If carry speed toggle is on, always use carry speed during patrol
        if carrySpeedToggleActive then return CARRY_SPEED end
        -- Otherwise: normal speed for first 2 waypoints, carry speed from waypoint 3+
        return currentWaypoint >= 3 and CARRY_SPEED or NORMAL_SPEED
    end
    return 0
end
local function getCurrentWaypoints() if patrolMode=="right" then return rightWaypoints elseif patrolMode=="left" then return leftWaypoints end; return {} end

local function updateWalking()
    local char=player.Character; if not char then return end
    local root=char:FindFirstChild("HumanoidRootPart"); if not root then return end
    local cv=root.AssemblyLinearVelocity
    if floating then
        local rp=RaycastParams.new(); rp.FilterType=Enum.RaycastFilterType.Blacklist; rp.FilterDescendantsInstances={char}
        local res=workspace:Raycast(root.Position,Vector3.new(0,-50,0),rp)
        if res then
            local diff=(res.Position.Y+8)-root.Position.Y
            if math.abs(diff)>0.3 then root.AssemblyLinearVelocity=Vector3.new(cv.X,diff*15,cv.Z)
            else root.AssemblyLinearVelocity=Vector3.new(cv.X,0,cv.Z) end
        end
    end
    if patrolMode~="none" then
        local wps=getCurrentWaypoints(); local tp=wps[currentWaypoint]
        local txz=Vector3.new(tp.X,0,tp.Z); local cxz=Vector3.new(root.Position.X,0,root.Position.Z)
        if (txz-cxz).Magnitude>3 then
            local md=(txz-cxz).Unit; local spd=getCurrentSpeed()
            root.AssemblyLinearVelocity=Vector3.new(md.X*spd,root.AssemblyLinearVelocity.Y,md.Z*spd)
        else
            if currentWaypoint==#wps then currentWaypoint=1; root.AssemblyLinearVelocity=Vector3.new(0,root.AssemblyLinearVelocity.Y,0)
            else currentWaypoint=currentWaypoint+1 end
        end
    end
end

-- ============================================================
-- GUI HELPERS
-- ============================================================
local guiLocked=false; local allDraggableFrames={}

local function MakeDraggable(frame)
    local dragging,dragInput,dragStart,startPos
    table.insert(allDraggableFrames,frame)
    frame.InputBegan:Connect(function(input)
        if guiLocked then return end
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            dragging=true; dragStart=input.Position; startPos=frame.Position end
    end)
    frame.InputChanged:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch then dragInput=input end
    end)
    UIS.InputChanged:Connect(function(input)
        if guiLocked then return end
        if input==dragInput and dragging then
            local delta=input.Position-dragStart
            frame.Position=UDim2.new(startPos.X.Scale,startPos.X.Offset+delta.X,startPos.Y.Scale,startPos.Y.Offset+delta.Y)
        end
    end)
    frame.InputEnded:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then dragging=false end
    end)
end

local function ApplyStyle(obj)
    obj.BackgroundColor3=C_PANEL; obj.BackgroundTransparency=0
    Instance.new("UICorner",obj).CornerRadius=UDim.new(0,12)
    local s=Instance.new("UIStroke",obj); s.Color=C_BORDER; s.Thickness=1.5; s.Transparency=0; s.ApplyStrokeMode=Enum.ApplyStrokeMode.Border
end

local function updateButtonState(button,isActive,activeText,inactiveText)
    button.BackgroundColor3=isActive and C_ACTIVE or C_PANEL; button.BackgroundTransparency=0
    local dot=button:FindFirstChild("StatusDot"); if dot then dot.BackgroundColor3=isActive and Color3.fromRGB(255,255,255) or C_DOT_OFF end
    local lbl=button:FindFirstChild("Label"); if lbl then lbl.TextColor3=isActive and Color3.fromRGB(255,255,255) or C_TEXT; lbl.Text=isActive and activeText or inactiveText end
end

local BH=38; local BW=118; local SW=88; local GAP=6; local L_X=6; local Y_TOP=80
local Y1=Y_TOP; local Y2=Y1+BH+GAP; local Y3=Y2+BH+GAP
local RB_X=SW+L_X+6
local RY1=Y1; local RY2=RY1+BH+GAP; local RY3=RY2+BH+GAP; local RY4=RY3+BH+GAP

local function MakeSideBtnV2(labelText,xScale,xOff,yScale,yOff,w,h)
    local b=Instance.new("TextButton",Lib); b.Size=UDim2.new(0,w,0,h); b.Position=UDim2.new(xScale,xOff,yScale,yOff)
    b.Text=labelText; b.TextColor3=C_TEXT; b.Font=Enum.Font.GothamBold; b.TextSize=12; b.AutoButtonColor=false
    ApplyStyle(b); MakeDraggable(b); return b
end

local function MakeMainBtnV2(labelText,xScale,xOff,yScale,yOff,w,h)
    local b=Instance.new("TextButton",Lib); b.Size=UDim2.new(0,w,0,h); b.Position=UDim2.new(xScale,xOff,yScale,yOff)
    b.Text=""; b.AutoButtonColor=false; ApplyStyle(b); MakeDraggable(b)
    local dot=Instance.new("Frame",b); dot.Name="StatusDot"; dot.Size=UDim2.new(0,7,0,7); dot.Position=UDim2.new(0,8,0.5,-3)
    dot.BackgroundColor3=C_DOT_OFF; dot.BorderSizePixel=0; Instance.new("UICorner",dot).CornerRadius=UDim.new(1,0)
    local lbl=Instance.new("TextLabel",b); lbl.Name="Label"; lbl.Size=UDim2.new(1,-34,1,0); lbl.Position=UDim2.new(0,22,0,0)
    lbl.BackgroundTransparency=1; lbl.Text=labelText; lbl.TextColor3=C_TEXT; lbl.Font=Enum.Font.Gotham; lbl.TextSize=12; lbl.TextXAlignment=Enum.TextXAlignment.Left
    local gear=Instance.new("TextLabel",b); gear.Size=UDim2.new(0,16,0,16); gear.Position=UDim2.new(1,-20,0.5,-8)
    gear.BackgroundTransparency=1; gear.Text="Ã¢Å¡â„¢"; gear.TextColor3=C_SUBTEXT; gear.Font=Enum.Font.Gotham; gear.TextSize=13
    return b
end

local tauntButtons={}
tauntButtons["MENU"]  = MakeSideBtnV2("MENU [U]",0,L_X,0,Y1,SW,BH)
tauntButtons["TAUNT"] = MakeSideBtnV2("TAUNT",   0,L_X,0,Y2,SW,BH)
tauntButtons["DROP"]  = MakeSideBtnV2("DROP",    0,L_X,0,Y3,SW,BH)

local buttons={}
buttons["Aimbot [X]"] = MakeMainBtnV2("Aimbot [X]",   0,RB_X,0,RY1,BW,BH)
buttons["autoleft"]   = MakeMainBtnV2("Auto Left [Z]", 0,RB_X,0,RY2,BW,BH)
buttons["autoright"]  = MakeMainBtnV2("Auto Right [C]",0,RB_X,0,RY3,BW,BH)
buttons["float"]      = MakeMainBtnV2("Float [T]",     0,RB_X,0,RY4,BW,BH)

-- Ground TP float
local groundTPEnabled=false
local groundTPFloat=Instance.new("TextButton",Lib)
groundTPFloat.Size=UDim2.new(0,BW,0,BH); groundTPFloat.Position=UDim2.new(0.5,-BW/2,1,-(BH*2+GAP+8))
groundTPFloat.Text=""; groundTPFloat.AutoButtonColor=false; groundTPFloat.Visible=false; groundTPFloat.ZIndex=8
ApplyStyle(groundTPFloat); MakeDraggable(groundTPFloat)
local gtpDot=Instance.new("Frame",groundTPFloat); gtpDot.Name="StatusDot"; gtpDot.Size=UDim2.new(0,7,0,7); gtpDot.Position=UDim2.new(0,8,0.5,-3)
gtpDot.BackgroundColor3=C_DOT_ON; gtpDot.BorderSizePixel=0; Instance.new("UICorner",gtpDot).CornerRadius=UDim.new(1,0)
local gtpLabel=Instance.new("TextLabel",groundTPFloat); gtpLabel.Name="Label"; gtpLabel.Size=UDim2.new(1,-34,1,0); gtpLabel.Position=UDim2.new(0,22,0,0)
gtpLabel.BackgroundTransparency=1; gtpLabel.Text="Ã¢â€ â€œ Drop Down"; gtpLabel.TextColor3=C_TEXT; gtpLabel.Font=Enum.Font.Gotham; gtpLabel.TextSize=12; gtpLabel.TextXAlignment=Enum.TextXAlignment.Left
local gtpArrow=Instance.new("TextLabel",groundTPFloat); gtpArrow.Size=UDim2.new(0,16,0,16); gtpArrow.Position=UDim2.new(1,-20,0.5,-8)
gtpArrow.BackgroundTransparency=1; gtpArrow.Text="Ã¢Â¬â€¡"; gtpArrow.TextColor3=C_SUBTEXT; gtpArrow.Font=Enum.Font.Gotham; gtpArrow.TextSize=13

groundTPFloat.MouseButton1Click:Connect(function()
    local char=player.Character or player.CharacterAdded:Wait()
    local rp=char:FindFirstChild("HumanoidRootPart"); if not rp then return end
    local groundY=findGroundBelow(rp.Position,char)
    if not groundY then
        TweenService:Create(groundTPFloat,TweenInfo.new(0.1),{BackgroundColor3=Color3.fromRGB(255,220,220)}):Play()
        task.delay(0.4,function() TweenService:Create(groundTPFloat,TweenInfo.new(0.2),{BackgroundColor3=C_PANEL}):Play() end); return
    end
    if rp.Position.Y-groundY<3 then
        TweenService:Create(groundTPFloat,TweenInfo.new(0.1),{BackgroundColor3=Color3.fromRGB(230,230,230)}):Play()
        task.delay(0.35,function() TweenService:Create(groundTPFloat,TweenInfo.new(0.15),{BackgroundColor3=C_PANEL}):Play() end); return
    end
    rp.CFrame=CFrame.new(rp.Position.X,groundY+3,rp.Position.Z)*(rp.CFrame-rp.CFrame.Position)
    rp.AssemblyLinearVelocity=Vector3.new(0,0,0)
    TweenService:Create(groundTPFloat,TweenInfo.new(0.08),{BackgroundColor3=C_ACTIVE}):Play()
    task.delay(0.3,function() TweenService:Create(groundTPFloat,TweenInfo.new(0.2),{BackgroundColor3=C_PANEL}):Play() end)
end)

-- Title bar
local TitleBar=Instance.new("TextButton",Lib)
TitleBar.Size=UDim2.new(0,260,0,42); TitleBar.Position=UDim2.new(0.5,-130,0,8)
TitleBar.BackgroundColor3=C_ACTIVE; TitleBar.BackgroundTransparency=0
TitleBar.Text="SPADE DUELS"; TitleBar.TextColor3=Color3.fromRGB(255,255,255)
TitleBar.Font=Enum.Font.GothamBold; TitleBar.TextSize=20
TitleBar.AutoButtonColor=false; TitleBar.BorderSizePixel=0
Instance.new("UICorner",TitleBar).CornerRadius=UDim.new(0,12)
MakeDraggable(TitleBar)

startMovement=function(mode,button)
    patrolMode=mode; currentWaypoint=1
    local btn=button or ((mode=="right") and buttons["autoright"] or buttons["autoleft"])
    if mode=="right" then updateButtonState(btn,true,"Auto Right [ON]","Auto Right [C]")
    else updateButtonState(btn,true,"Auto Left [ON]","Auto Left [Z]") end
end
stopMovement=function(rb,lb)
    patrolMode="none"; currentWaypoint=1; waitingForCountdownLeft=false; waitingForCountdownRight=false
    updateButtonState(rb,false,"","Auto Right [C]"); updateButtonState(lb,false,"","Auto Left [Z]")
    local char=player.Character; if char then local root=char:FindFirstChild("HumanoidRootPart"); if root then root.AssemblyLinearVelocity=Vector3.new(0,root.AssemblyLinearVelocity.Y,0) end end
end

-- Steal bar
local SB_W,SB_H=280,38
local StealBar=Instance.new("Frame",Lib); StealBar.Size=UDim2.new(0,SB_W,0,SB_H); StealBar.Position=UDim2.new(0.5,-SB_W/2,1,-(SB_H+8))
StealBar.BackgroundColor3=C_PANEL; StealBar.BackgroundTransparency=0; Instance.new("UICorner",StealBar).CornerRadius=UDim.new(0,12)
local sbStroke=Instance.new("UIStroke",StealBar); sbStroke.Color=C_BORDER; sbStroke.Thickness=1.5; sbStroke.Transparency=0; sbStroke.ApplyStrokeMode=Enum.ApplyStrokeMode.Border
MakeDraggable(StealBar)
stealStatusLbl=Instance.new("TextLabel",StealBar); stealStatusLbl.Name="StealStatus"
stealStatusLbl.Size=UDim2.new(0.55,0,0,20); stealStatusLbl.Position=UDim2.new(0,10,0,4)
stealStatusLbl.BackgroundTransparency=1; stealStatusLbl.Text="READY"; stealStatusLbl.TextColor3=C_TEXT
stealStatusLbl.Font=Enum.Font.GothamBold; stealStatusLbl.TextSize=14; stealStatusLbl.TextXAlignment=Enum.TextXAlignment.Left
local stealTrack=Instance.new("Frame",StealBar); stealTrack.Size=UDim2.new(1,-90,0,5); stealTrack.Position=UDim2.new(0,8,1,-12)
stealTrack.BackgroundColor3=Color3.fromRGB(220,220,220); stealTrack.ZIndex=2; Instance.new("UICorner",stealTrack).CornerRadius=UDim.new(1,0)
stealBarFill=Instance.new("Frame",stealTrack); stealBarFill.Size=UDim2.new(0,0,1,0); stealBarFill.BackgroundColor3=C_DOT_ON; stealBarFill.ZIndex=3; Instance.new("UICorner",stealBarFill).CornerRadius=UDim.new(1,0)
local function makeSmallBox(parent,xOff,topLbl,initTxt)
    local box=Instance.new("Frame",parent); box.Size=UDim2.new(0,34,0,30); box.Position=UDim2.new(1,xOff,0.5,-15)
    box.BackgroundColor3=Color3.fromRGB(248,248,248); box.BorderSizePixel=0
    Instance.new("UICorner",box).CornerRadius=UDim.new(0,12); Instance.new("UIStroke",box).Color=C_BORDER
    local tl=Instance.new("TextLabel",box); tl.Size=UDim2.new(1,0,0,12); tl.Position=UDim2.new(0,0,0,2)
    tl.BackgroundTransparency=1; tl.Text=topLbl; tl.TextColor3=C_SUBTEXT; tl.Font=Enum.Font.Gotham; tl.TextSize=8; tl.TextXAlignment=Enum.TextXAlignment.Center
    local vl=Instance.new("TextLabel",box); vl.Name="Val"; vl.Size=UDim2.new(1,0,0,14); vl.Position=UDim2.new(0,0,1,-15)
    vl.BackgroundTransparency=1; vl.Text=initTxt; vl.TextColor3=C_TEXT; vl.Font=Enum.Font.GothamBold; vl.TextSize=11; vl.TextXAlignment=Enum.TextXAlignment.Center
    return vl
end
nextValLbl      = makeSmallBox(StealBar,-76,"Rad",tostring(math.floor(STEAL_RADIUS)))
stealPercentLbl = makeSmallBox(StealBar,-38,"Sec",tostring(STEAL_SPD))
stealDot=Instance.new("Frame",StealBar); stealDot.Name="StealDot"; stealDot.Size=UDim2.new(0,1,0,1); stealDot.BackgroundTransparency=1; stealDot.BorderSizePixel=0

local lastLabelUpdate=0
RunService.Heartbeat:Connect(function()
    if not StealBar or not StealBar.Parent then return end; if isStealing then return end
    local char=player.Character; local hum=char and char:FindFirstChildOfClass("Humanoid")
    local speed=hum and math.floor((hum.WalkSpeed or 0)*10)/10 or 0
    if stealActive then
        stealDot.BackgroundColor3=C_DOT_ON
        local prompt,dist,maxDist=findClosestStealPromptAny(); local now=tick()
        if nextValLbl then nextValLbl.Text=prompt and tostring(math.floor(dist)) or "?" end
        stealPercentLbl.Text=tostring(speed)
        if hum and hum.WalkSpeed>29 and prompt and dist<=maxDist then
            stealBarFill.Size=UDim2.new(math.clamp(1-(dist/maxDist),0,1),0,1,0)
            if now-lastLabelUpdate>=0.12 then lastLabelUpdate=now; stealStatusLbl.Text="STEALING"; stealStatusLbl.TextColor3=C_ACTIVE end
        else
            stealBarFill.Size=UDim2.new(0,0,1,0)
            if now-lastLabelUpdate>=0.3 then lastLabelUpdate=now; stealStatusLbl.Text="READY"; stealStatusLbl.TextColor3=C_TEXT end
        end
    else
        stealDot.BackgroundColor3=C_DOT_OFF; stealBarFill.Size=UDim2.new(0,0,1,0)
        if nextValLbl then nextValLbl.Text=tostring(math.floor(STEAL_RADIUS)) end; stealPercentLbl.Text=tostring(STEAL_SPD)
        local now=tick(); if now-lastLabelUpdate>=0.3 then lastLabelUpdate=now; stealStatusLbl.Text="READY"; stealStatusLbl.TextColor3=C_TEXT end
    end
end)

-- ============================================================
-- SETTINGS PANEL
-- ============================================================
local SettingsPanel=Instance.new("Frame",Lib)
SettingsPanel.Size=UDim2.new(0,240,0,500); SettingsPanel.Position=UDim2.new(0.5,-120,0.5,-250)
SettingsPanel.Visible=false; SettingsPanel.BackgroundColor3=C_PANEL; SettingsPanel.BackgroundTransparency=0
Instance.new("UICorner",SettingsPanel).CornerRadius=UDim.new(0,12)
local spStroke=Instance.new("UIStroke",SettingsPanel); spStroke.Color=C_BORDER; spStroke.Thickness=2; spStroke.Transparency=0
MakeDraggable(SettingsPanel)

local STitleBar=Instance.new("Frame",SettingsPanel); STitleBar.Size=UDim2.new(1,0,0,34); STitleBar.BackgroundColor3=C_ACTIVE; STitleBar.BorderSizePixel=0; Instance.new("UICorner",STitleBar).CornerRadius=UDim.new(0,12)
local STFill=Instance.new("Frame",STitleBar); STFill.Size=UDim2.new(1,0,0,12); STFill.Position=UDim2.new(0,0,1,-12); STFill.BackgroundColor3=C_ACTIVE; STFill.BorderSizePixel=0
local STLbl=Instance.new("TextLabel",STitleBar); STLbl.Size=UDim2.new(1,0,1,0); STLbl.BackgroundTransparency=1; STLbl.Text="SETTINGS"; STLbl.TextColor3=Color3.fromRGB(255,255,255); STLbl.Font=Enum.Font.GothamBold; STLbl.TextSize=13

local SContainer=Instance.new("ScrollingFrame",SettingsPanel)
SContainer.Size=UDim2.new(1,-14,1,-120); SContainer.Position=UDim2.new(0,7,0,40)
SContainer.BackgroundTransparency=1; SContainer.ScrollBarThickness=3; SContainer.CanvasSize=UDim2.new(0,0,4,0)
SContainer.ScrollBarImageColor3=C_BORDER; SContainer.ScrollBarImageTransparency=0.3; SContainer.ScrollingDirection=Enum.ScrollingDirection.Y
Instance.new("UIListLayout",SContainer).Padding=UDim.new(0,5)

local function makeSettingsItem(name,parent)
    local item=Instance.new("TextButton",parent); item.Name=name; item.Size=UDim2.new(1,0,0,30)
    item.Text=""; item.AutoButtonColor=false; item.BackgroundColor3=Color3.fromRGB(248,248,248); item.BackgroundTransparency=0
    Instance.new("UICorner",item).CornerRadius=UDim.new(0,12)
    local ist=Instance.new("UIStroke",item); ist.Color=C_BORDER; ist.Thickness=1; ist.Transparency=0.3
    local dot=Instance.new("Frame",item); dot.Name="StatusDot"; dot.Size=UDim2.new(0,7,0,7); dot.Position=UDim2.new(0,9,0.5,-3)
    dot.BackgroundColor3=C_DOT_OFF; dot.BorderSizePixel=0; Instance.new("UICorner",dot).CornerRadius=UDim.new(1,0)
    local label=Instance.new("TextLabel",item); label.Name="Label"; label.Size=UDim2.new(1,-30,1,0); label.Position=UDim2.new(0,24,0,0)
    label.BackgroundTransparency=1; label.Text=name; label.TextColor3=C_TEXT; label.Font=Enum.Font.Gotham; label.TextSize=12; label.TextXAlignment=Enum.TextXAlignment.Left
    return item
end

local function makeDivider(text,parent)
    -- Category header bar Ã¢â‚¬â€ bold white text on a solid red background
    local wrap = Instance.new("Frame",parent)
    wrap.Size = UDim2.new(1,0,0,24)
    wrap.BackgroundColor3 = C_ACTIVE
    wrap.BackgroundTransparency = 0
    Instance.new("UICorner",wrap).CornerRadius = UDim.new(0,12)
    local d = Instance.new("TextLabel",wrap)
    d.Size = UDim2.new(1,0,1,0)
    d.BackgroundTransparency = 1
    d.Text = text
    d.TextColor3 = Color3.fromRGB(255,255,255)
    d.Font = Enum.Font.GothamBold
    d.TextSize = 11
    d.TextXAlignment = Enum.TextXAlignment.Center
    return wrap
end

local slidingTarget=nil
local function makeSlider(parent,labelText,minVal,maxVal,defaultVal,isFloat,onChanged)
    local container=Instance.new("Frame",parent); container.Size=UDim2.new(1,0,0,52)
    container.BackgroundColor3=Color3.fromRGB(248,248,248); container.BackgroundTransparency=0
    Instance.new("UICorner",container).CornerRadius=UDim.new(0,12)
    local cs=Instance.new("UIStroke",container); cs.Color=C_BORDER; cs.Thickness=1; cs.Transparency=0.3
    local topRow=Instance.new("Frame",container); topRow.Size=UDim2.new(1,0,0,24); topRow.Position=UDim2.new(0,0,0,4); topRow.BackgroundTransparency=1
    local nameLabel=Instance.new("TextLabel",topRow); nameLabel.Size=UDim2.new(0.72,0,1,0); nameLabel.Position=UDim2.new(0,10,0,0); nameLabel.BackgroundTransparency=1
    nameLabel.Text=labelText; nameLabel.TextColor3=C_TEXT; nameLabel.Font=Enum.Font.GothamBold; nameLabel.TextSize=11; nameLabel.TextXAlignment=Enum.TextXAlignment.Left
    local valLabel=Instance.new("TextLabel",topRow); valLabel.Size=UDim2.new(0.28,-8,1,0); valLabel.Position=UDim2.new(0.72,0,0,0); valLabel.BackgroundTransparency=1
    valLabel.Text=tostring(defaultVal); valLabel.TextColor3=C_ACTIVE; valLabel.Font=Enum.Font.GothamBold; valLabel.TextSize=11; valLabel.TextXAlignment=Enum.TextXAlignment.Right
    local trackBg=Instance.new("Frame",container); trackBg.Size=UDim2.new(1,-20,0,6); trackBg.Position=UDim2.new(0,10,0,34)
    trackBg.BackgroundColor3=Color3.fromRGB(220,220,220); trackBg.BorderSizePixel=0; Instance.new("UICorner",trackBg).CornerRadius=UDim.new(1,0)
    local initPct=(defaultVal-minVal)/(maxVal-minVal)
    local fill=Instance.new("Frame",trackBg); fill.Size=UDim2.new(initPct,0,1,0); fill.BackgroundColor3=C_SLIDER; fill.BorderSizePixel=0; fill.ZIndex=2; Instance.new("UICorner",fill).CornerRadius=UDim.new(1,0)
    local handle=Instance.new("Frame",trackBg); handle.Size=UDim2.new(0,14,0,14); handle.Position=UDim2.new(initPct,-7,0.5,-7); handle.BackgroundColor3=C_ACTIVE; handle.BorderSizePixel=0; handle.ZIndex=3; Instance.new("UICorner",handle).CornerRadius=UDim.new(1,0)
    local currentValue=defaultVal
    local function updateSlider(mouseX)
        local pct=math.clamp((mouseX-trackBg.AbsolutePosition.X)/trackBg.AbsoluteSize.X,0,1)
        if isFloat then currentValue=math.floor((minVal+pct*(maxVal-minVal))*10+0.5)/10 else currentValue=math.floor(minVal+pct*(maxVal-minVal)) end
        fill.Size=UDim2.new(pct,0,1,0); handle.Position=UDim2.new(pct,-7,0.5,-7); valLabel.Text=tostring(currentValue)
        if onChanged then onChanged(currentValue) end
    end
    trackBg.InputBegan:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then slidingTarget=trackBg; updateSlider(i.Position.X) end end)
    handle.InputBegan:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then slidingTarget=trackBg end end)
    UIS.InputEnded:Connect(function(i) if (i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch) and slidingTarget==trackBg then slidingTarget=nil end end)
    UIS.InputChanged:Connect(function(i) if slidingTarget~=trackBg then return end; if i.UserInputType==Enum.UserInputType.MouseMovement or i.UserInputType==Enum.UserInputType.Touch then updateSlider(i.Position.X) end end)
    return container,
        function() return currentValue end,
        function(v)
            currentValue=v; local pct=math.clamp((v-minVal)/(maxVal-minVal),0,1)
            fill.Size=UDim2.new(pct,0,1,0); handle.Position=UDim2.new(pct,-7,0.5,-7); valLabel.Text=tostring(v)
            if onChanged then onChanged(v) end
        end
end

-- Waypoint editor row
local function makeWaypointEditor(parent,side,index,data)
    local row=Instance.new("Frame",parent); row.Size=UDim2.new(1,0,0,30)
    row.BackgroundColor3=Color3.fromRGB(248,248,248); row.BackgroundTransparency=0
    Instance.new("UICorner",row).CornerRadius=UDim.new(0,12)
    local ist=Instance.new("UIStroke",row); ist.Color=C_BORDER; ist.Thickness=1; ist.Transparency=0.4
    local displayKey=(side=="right" and "R" or "L")..index
    local lbl=Instance.new("TextLabel",row); lbl.Size=UDim2.new(0,28,1,0); lbl.Position=UDim2.new(0,4,0,0)
    lbl.BackgroundTransparency=1; lbl.Text=displayKey; lbl.TextColor3=C_ACTIVE; lbl.Font=Enum.Font.GothamBold; lbl.TextSize=10; lbl.TextXAlignment=Enum.TextXAlignment.Left
    local coords={"x","y","z"}; local fields={}
    for i,coord in ipairs(coords) do
        local box=Instance.new("TextBox",row)
        box.Size=UDim2.new(0,52,0,22); box.Position=UDim2.new(0,30+(i-1)*56,0.5,-11)
        box.BackgroundColor3=Color3.fromRGB(235,235,235); box.BorderSizePixel=0
        Instance.new("UICorner",box).CornerRadius=UDim.new(0,12)
        local bs=Instance.new("UIStroke",box); bs.Color=C_BORDER; bs.Thickness=1; bs.Transparency=0.5
        box.Text=tostring(data[coord]); box.TextColor3=C_TEXT; box.Font=Enum.Font.Gotham; box.TextSize=9; box.PlaceholderText=coord
        box.ClearTextOnFocus=false
        box.FocusLost:Connect(function()
            local v=tonumber(box.Text)
            if v then
                data[coord]=v
                if side=="right" then rightWaypoints=buildWaypoints(rightWaypointData)
                else leftWaypoints=buildWaypoints(leftWaypointData) end
                refreshMarker(side,index)
            else box.Text=tostring(data[coord]) end
        end)
        fields[coord]=box
    end
    if not waypointFields[side] then waypointFields[side]={} end
    waypointFields[side][index]=fields
    return row
end

-- ============================================================
-- TOGGLES REGISTRY
-- ============================================================
local settingsRegistry={}
local function registerToggle(name,item,onFn,offFn)
    local dot=item:FindFirstChild("StatusDot")
    settingsRegistry[name]={
        item=item,
        getState=function() return dot.BackgroundColor3==C_DOT_ON end,
        activate=function()
            item.BackgroundColor3=Color3.fromRGB(255,235,235); if dot then dot.BackgroundColor3=C_DOT_ON end
            local l=item:FindFirstChild("Label"); if l then l.TextColor3=C_ACTIVE end
            if onFn then onFn() end
        end,
        deactivate=function()
            item.BackgroundColor3=Color3.fromRGB(248,248,248); if dot then dot.BackgroundColor3=C_DOT_OFF end
            local l=item:FindFirstChild("Label"); if l then l.TextColor3=C_TEXT end
            if offFn then offFn() end
        end,
    }
    item.MouseButton1Click:Connect(function()
        if settingsRegistry[name].getState() then settingsRegistry[name].deactivate() else settingsRegistry[name].activate() end
    end)
end

-- ============================================================
-- BUILD SETTINGS CONTENT  (divider ABOVE its items each time)
-- ============================================================

-- Ã¢â€â‚¬Ã¢â€â‚¬ FEATURES Ã¢â€â‚¬Ã¢â€â‚¬
makeDivider("FEATURES",SContainer)
do
    local featureItems={"Anti Fling","Spin Bot","Anti Ragdoll","Auto Steal","Steal Speed","Unwalk"}
    for _,name in pairs(featureItems) do
        local item=makeSettingsItem(name,SContainer); local onFn,offFn
        if name=="Spin Bot" then onFn=function() spinActive=true; startSpinBot() end; offFn=function() stopSpinBot() end
        elseif name=="Anti Ragdoll" then onFn=function() antiRagdollActive=true; startAntiRagdoll() end; offFn=function() antiRagdollActive=false; stopAntiRagdoll() end
        elseif name=="Unwalk" then onFn=function() unwalkActive=true; startUnwalk() end; offFn=function() unwalkActive=false; stopUnwalk() end
        elseif name=="Steal Speed" then onFn=function() stealSpeedActive=true; startStealSpeed() end; offFn=function() stealSpeedActive=false; stopStealSpeed() end
        elseif name=="Auto Steal" then onFn=function() stealActive=true; startStealLoop() end; offFn=function() stealActive=false; stopStealLoop() end
        elseif name=="Anti Fling" then onFn=function() antiFlingActive=true; startAntiFling() end; offFn=function() antiFlingActive=false; stopAntiFling() end
        end
        registerToggle(name,item,onFn,offFn)
    end
end

local groundTPItem=makeSettingsItem("Ground TP",SContainer)
registerToggle("Ground TP",groundTPItem, function() groundTPEnabled=true; groundTPFloat.Visible=true end, function() groundTPEnabled=false; groundTPFloat.Visible=false end)

local counterItem=makeSettingsItem("Ã¢Å¡Â¡ Counter Hit",SContainer)
registerToggle("Counter Hit",counterItem, function() counterHitActive=true; startCounterHit() end, function() stopCounterHit() end)

local carrySpeedItem=makeSettingsItem("Ã°Å¸ÂÂ¢ Carry Speed Mode",SContainer)
registerToggle("Carry Speed Mode",carrySpeedItem,
    function() carrySpeedToggleActive=true; startCarrySpeedToggle() end,
    function() carrySpeedToggleActive=false; stopCarrySpeedToggle() end)

local showWPItem=makeSettingsItem("Ã°Å¸â€˜Â Show Waypoints",SContainer)
registerToggle("Show Waypoints",showWPItem, function() showWaypointsEnabled=true; showAllMarkers() end, function() showWaypointsEnabled=false; hideAllMarkers() end)

-- Ã¢â€â‚¬Ã¢â€â‚¬ SPEED BOOST Ã¢â€â‚¬Ã¢â€â‚¬
makeDivider("SPEED BOOST",SContainer)
local _,normalSGV,normalSSV=makeSlider(SContainer,"Ã¢Å¡Â¡ Normal Speed",10,150,NORMAL_SPEED,false,function(v) NORMAL_SPEED=v end)
local _,carrySGV,carrySSV   =makeSlider(SContainer,"Ã°Å¸Å½â€™ Carry Speed", 5, 80,CARRY_SPEED, false,function(v) CARRY_SPEED=v end)

-- Ã¢â€â‚¬Ã¢â€â‚¬ JUMP BOOST Ã¢â€â‚¬Ã¢â€â‚¬
makeDivider("JUMP BOOST",SContainer)
do
    local jbItem=makeSettingsItem("Jump Boost",SContainer)
    registerToggle("Jump Boost",jbItem, function() jumpBoostActive=true; startJumpBoost() end, function() jumpBoostActive=false; stopJumpBoost() end)
    local ijItem=makeSettingsItem("Infinite Jump",SContainer)
    registerToggle("Infinite Jump",ijItem, function() infJumpActive=true; startInfJump() end, function() infJumpActive=false; stopInfJump() end)
end
local _,jumpSGV,jumpSSV=makeSlider(SContainer,"Ã°Å¸â€Â¼ Jump Power",10,500,JUMP_POWER_VALUE,false,function(v) JUMP_POWER_VALUE=v end)

-- Ã¢â€â‚¬Ã¢â€â‚¬ STEAL Ã¢â€â‚¬Ã¢â€â‚¬
makeDivider("STEAL",SContainer)
local _,stealRadGV,stealRadSV=makeSlider(SContainer,"Ã°Å¸â€œÂ¡ Steal Radius",  3,  50,STEAL_RADIUS,false,function(v) STEAL_RADIUS=v end)
local _,stealSpdGV,stealSpdSV=makeSlider(SContainer,"Ã¢ÂÂ± Steal Interval",0.1,2.0,STEAL_SPD,   true, function(v) STEAL_SPD=v end)

-- Ã¢â€â‚¬Ã¢â€â‚¬ WAYPOINTS Ã¢â€â‚¬Ã¢â€â‚¬
makeDivider("RIGHT WAYPOINTS",SContainer)
for i,data in ipairs(rightWaypointData) do makeWaypointEditor(SContainer,"right",i,data) end
makeDivider("LEFT WAYPOINTS",SContainer)
for i,data in ipairs(leftWaypointData)  do makeWaypointEditor(SContainer,"left",i,data)  end

-- Ã¢â€â‚¬Ã¢â€â‚¬ GUI Ã¢â€â‚¬Ã¢â€â‚¬
makeDivider("GUI",SContainer)
local lockItem=makeSettingsItem("Ã°Å¸â€â€œ Lock GUI",SContainer)
local lockDot=lockItem:FindFirstChild("StatusDot"); local lockLabel=lockItem:FindFirstChild("Label")
lockItem.MouseButton1Click:Connect(function()
    guiLocked=not guiLocked
    lockItem.BackgroundColor3=guiLocked and Color3.fromRGB(255,248,220) or Color3.fromRGB(248,248,248)
    lockDot.BackgroundColor3=guiLocked and C_LOCK or C_DOT_OFF
    lockLabel.Text=guiLocked and "Ã°Å¸â€â€™ Locked" or "Ã°Å¸â€â€œ Lock GUI"
    for _,f in ipairs(allDraggableFrames) do local stroke=f:FindFirstChildWhichIsA("UIStroke"); if stroke then stroke.Color=guiLocked and C_LOCK or C_BORDER end end
end)

-- Bottom buttons
local bottomArea=Instance.new("Frame",SettingsPanel); bottomArea.Size=UDim2.new(1,-14,0,72); bottomArea.Position=UDim2.new(0,7,1,-78); bottomArea.BackgroundTransparency=1

local SaveBtn=Instance.new("TextButton",bottomArea); SaveBtn.Size=UDim2.new(1,0,0,32); SaveBtn.Position=UDim2.new(0,0,0,0)
SaveBtn.Text="Ã°Å¸â€™Â¾  SAVE CONFIG"; SaveBtn.TextColor3=Color3.fromRGB(255,255,255); SaveBtn.Font=Enum.Font.GothamBold; SaveBtn.TextSize=12; SaveBtn.AutoButtonColor=false
SaveBtn.BackgroundColor3=C_SAVE; SaveBtn.BackgroundTransparency=0; Instance.new("UICorner",SaveBtn).CornerRadius=UDim.new(0,12); Instance.new("UIStroke",SaveBtn).Color=Color3.fromRGB(0,180,80)

local ResetBtn=Instance.new("TextButton",bottomArea); ResetBtn.Size=UDim2.new(1,0,0,26); ResetBtn.Position=UDim2.new(0,0,0,36)
ResetBtn.Text="RESET POSITIONS"; ResetBtn.TextColor3=C_TEXT; ResetBtn.Font=Enum.Font.GothamBold; ResetBtn.TextSize=11; ResetBtn.AutoButtonColor=false
ResetBtn.BackgroundColor3=Color3.fromRGB(248,248,248); ResetBtn.BackgroundTransparency=0; Instance.new("UICorner",ResetBtn).CornerRadius=UDim.new(0,12); Instance.new("UIStroke",ResetBtn).Color=C_BORDER

-- ============================================================
-- SAVE / LOAD
-- ============================================================
local positionFrames={
    ["MENU"]=tauntButtons["MENU"],["TAUNT"]=tauntButtons["TAUNT"],["DROP"]=tauntButtons["DROP"],
    ["AimbotBtn"]=buttons["Aimbot [X]"],["autoleft"]=buttons["autoleft"],["autoright"]=buttons["autoright"],
    ["float"]=buttons["float"],["GroundTPFloat"]=groundTPFloat,["StealBar"]=StealBar,["TitleBar"]=TitleBar,
}
local DEFAULT_POSITIONS={
    ["MENU"]=UDim2.new(0,L_X,0,Y1),["TAUNT"]=UDim2.new(0,L_X,0,Y2),["DROP"]=UDim2.new(0,L_X,0,Y3),
    ["AimbotBtn"]=UDim2.new(0,RB_X,0,RY1),["autoleft"]=UDim2.new(0,RB_X,0,RY2),
    ["autoright"]=UDim2.new(0,RB_X,0,RY3),["float"]=UDim2.new(0,RB_X,0,RY4),
    ["GroundTPFloat"]=UDim2.new(0.5,-BW/2,1,-(BH*2+GAP+8)),
    ["StealBar"]=UDim2.new(0.5,-SB_W/2,1,-(SB_H+8)),["TitleBar"]=UDim2.new(0.5,-130,0,8),
}
local function su(u) return {xS=u.X.Scale,xO=u.X.Offset,yS=u.Y.Scale,yO=u.Y.Offset} end
local function du(t) return UDim2.new(t.xS,t.xO,t.yS,t.yO) end

local function doSaveConfig()
    local data={toggles={},positions={},speeds={},waypoints={}}
    for name,reg in pairs(settingsRegistry) do data.toggles[name]=reg.getState() end
    data.toggles["GroundTPVisible"]=groundTPFloat.Visible
    for name,frame in pairs(positionFrames) do data.positions[name]=su(frame.Position) end
    data.speeds={normalSpeed=normalSGV(),carrySpeed=carrySGV(),jumpPower=jumpSGV(),stealRadius=stealRadGV(),stealInterval=stealSpdGV()}
    data.waypoints={right=rightWaypointData,left=leftWaypointData}
    local ok=pcall(writefile,CONFIG_FILE,HttpService:JSONEncode(data))
    if ok then
        TweenService:Create(SaveBtn,TweenInfo.new(0.1),{BackgroundColor3=Color3.fromRGB(0,200,80)}):Play(); SaveBtn.Text="Ã¢Å“â€  SAVED!"
        task.delay(1.2,function() TweenService:Create(SaveBtn,TweenInfo.new(0.2),{BackgroundColor3=C_SAVE}):Play(); SaveBtn.Text="Ã°Å¸â€™Â¾  SAVE CONFIG" end)
    else SaveBtn.Text="Ã¢Å“Ëœ  FAILED"; task.delay(1.5,function() SaveBtn.Text="Ã°Å¸â€™Â¾  SAVE CONFIG" end) end
end

local function doLoadConfig()
    local data=loadConfig(); if not data then return end
    if data.toggles then
        for name,state in pairs(data.toggles) do
            if name=="GroundTPVisible" then
                groundTPFloat.Visible=state; groundTPEnabled=state
                local reg=settingsRegistry["Ground TP"]; if reg then if state then reg.activate() else reg.deactivate() end end
            elseif settingsRegistry[name] then
                if state then settingsRegistry[name].activate() else settingsRegistry[name].deactivate() end
            end
        end
    end
    if data.positions then for name,pd in pairs(data.positions) do local frame=positionFrames[name]; if frame then local ok,u=pcall(du,pd); if ok then frame.Position=u end end end end
    if data.speeds then
        if data.speeds.normalSpeed   then normalSSV(data.speeds.normalSpeed) end
        if data.speeds.carrySpeed    then carrySSV(data.speeds.carrySpeed)   end
        if data.speeds.jumpPower     then jumpSSV(data.speeds.jumpPower)     end
        if data.speeds.stealRadius   then stealRadSV(data.speeds.stealRadius) end
        if data.speeds.stealInterval then stealSpdSV(data.speeds.stealInterval) end
    end
    if data.waypoints then
        local function restoreWP(wpData,targetData,side)
            if not wpData then return end
            for i,d in ipairs(wpData) do
                if targetData[i] then
                    targetData[i].x=d.x; targetData[i].y=d.y; targetData[i].z=d.z
                    local wf=waypointFields[side] and waypointFields[side][i]
                    if wf then wf["x"].Text=tostring(d.x); wf["y"].Text=tostring(d.y); wf["z"].Text=tostring(d.z) end
                end
            end
            if side=="right" then rightWaypoints=buildWaypoints(rightWaypointData)
            else leftWaypoints=buildWaypoints(leftWaypointData) end
        end
        restoreWP(data.waypoints.right,rightWaypointData,"right")
        restoreWP(data.waypoints.left, leftWaypointData, "left")
        if showWaypointsEnabled then showAllMarkers() end
    end
end

SaveBtn.MouseButton1Click:Connect(doSaveConfig)
ResetBtn.MouseButton1Click:Connect(function()
    for name,frame in pairs(positionFrames) do if DEFAULT_POSITIONS[name] then frame.Position=DEFAULT_POSITIONS[name] end end
end)

-- ============================================================
-- MAIN BUTTON CONNECTIONS
-- ============================================================
buttons["float"].MouseButton1Click:Connect(function()
    floating=not floating
    if floating then updateButtonState(buttons["float"],true,"Float [ON]","Float [T]")
    else updateButtonState(buttons["float"],false,"","Float [T]")
        local char=player.Character; if char then local root=char:FindFirstChild("HumanoidRootPart"); if root then root.AssemblyLinearVelocity=Vector3.new(root.AssemblyLinearVelocity.X,0,root.AssemblyLinearVelocity.Z) end end
    end
end)

buttons["autoright"].MouseButton1Click:Connect(function()
    if patrolMode=="right" or waitingForCountdownRight then
        stopMovement(buttons["autoright"],buttons["autoleft"])
    else
        -- Turn off aimbot if it's running
        if batAimbotActive then
            batAimbotActive=false
            updateButtonState(buttons["Aimbot [X]"],false,"","Aimbot [X]")
            stopBatAimbot()
        end
        local ok,label=pcall(function() return player.PlayerGui:FindFirstChild("DuelsMachineTopFrame") and player.PlayerGui.DuelsMachineTopFrame:FindFirstChild("DuelsMachineTopFrame") and player.PlayerGui.DuelsMachineTopFrame.DuelsMachineTopFrame:FindFirstChild("Timer") and player.PlayerGui.DuelsMachineTopFrame.DuelsMachineTopFrame.Timer:FindFirstChild("Label") end)
        if ok and label and isTimerInCountdown(label) then
            waitingForCountdownRight=true
            buttons["autoright"]:FindFirstChild("Label").Text="Waiting..."
            buttons["autoright"]:FindFirstChild("StatusDot").BackgroundColor3=Color3.fromRGB(200,160,0)
        else startMovement("right",buttons["autoright"]) end
    end
end)

buttons["autoleft"].MouseButton1Click:Connect(function()
    if patrolMode=="left" or waitingForCountdownLeft then
        stopMovement(buttons["autoright"],buttons["autoleft"])
    else
        -- Turn off aimbot if it's running
        if batAimbotActive then
            batAimbotActive=false
            updateButtonState(buttons["Aimbot [X]"],false,"","Aimbot [X]")
            stopBatAimbot()
        end
        local ok,label=pcall(function() return player.PlayerGui:FindFirstChild("DuelsMachineTopFrame") and player.PlayerGui.DuelsMachineTopFrame:FindFirstChild("DuelsMachineTopFrame") and player.PlayerGui.DuelsMachineTopFrame.DuelsMachineTopFrame:FindFirstChild("Timer") and player.PlayerGui.DuelsMachineTopFrame.DuelsMachineTopFrame.Timer:FindFirstChild("Label") end)
        if ok and label and isTimerInCountdown(label) then
            waitingForCountdownLeft=true
            buttons["autoleft"]:FindFirstChild("Label").Text="Waiting..."
            buttons["autoleft"]:FindFirstChild("StatusDot").BackgroundColor3=Color3.fromRGB(200,160,0)
        else startMovement("left",buttons["autoleft"]) end
    end
end)

buttons["Aimbot [X]"].MouseButton1Click:Connect(function()
    batAimbotActive=not batAimbotActive
    if batAimbotActive then
        -- Turn off auto patrol if running
        if patrolMode~="none" or waitingForCountdownLeft or waitingForCountdownRight then
            stopMovement(buttons["autoright"],buttons["autoleft"])
        end
        updateButtonState(buttons["Aimbot [X]"],true,"Aimbot [ON]","Aimbot [X]")
        startBatAimbot()
    else
        updateButtonState(buttons["Aimbot [X]"],false,"","Aimbot [X]")
        stopBatAimbot()
    end
end)

tauntButtons["DROP"].MouseButton1Click:Connect(function() startWalkFling(); task.delay(0.4,stopWalkFling) end)

local tauntActive=false; local tauntLoop=nil
tauntButtons["MENU"].MouseButton1Click:Connect(function()
    SettingsPanel.Visible=not SettingsPanel.Visible
    tauntButtons["MENU"].BackgroundColor3=SettingsPanel.Visible and C_ACTIVE or C_PANEL
    tauntButtons["MENU"].TextColor3=SettingsPanel.Visible and Color3.fromRGB(255,255,255) or C_TEXT
end)

tauntButtons["TAUNT"].MouseButton1Click:Connect(function()
    tauntActive=not tauntActive
    tauntButtons["TAUNT"].BackgroundColor3=tauntActive and C_ACTIVE or C_PANEL
    tauntButtons["TAUNT"].TextColor3=tauntActive and Color3.fromRGB(255,255,255) or C_TEXT
    if tauntActive then
        tauntLoop=task.spawn(function()
            while tauntActive do
                pcall(function() local TCS=game:GetService("TextChatService"); local ch=TCS.TextChannels:FindFirstChild("RBXGeneral"); if ch then ch:SendAsync("/spade duels") end end)
                task.wait(0.5)
            end
        end)
    else if tauntLoop then task.cancel(tauntLoop); tauntLoop=nil end end
end)

heartbeatConn=RunService.Heartbeat:Connect(updateWalking)

player.CharacterAdded:Connect(function()
    task.wait(1)
    patrolMode="none"; currentWaypoint=1; waitingForCountdownLeft=false; waitingForCountdownRight=false
    floating=false; batAimbotActive=false
    updateButtonState(buttons["autoright"],false,"","Auto Right [C]"); updateButtonState(buttons["autoleft"],false,"","Auto Left [Z]")
    updateButtonState(buttons["float"],false,"","Float [T]"); updateButtonState(buttons["Aimbot [X]"],false,"","Aimbot [X]")
    stopBatAimbot()
    if antiRagdollActive then startAntiRagdoll() end; if unwalkActive then startUnwalk() end
    if stealSpeedActive  then startStealSpeed()   end; if spinActive  then startSpinBot()  end
    if antiFlingActive   then startAntiFling()     end; if stealActive then startStealLoop() end
    if jumpBoostActive   then startJumpBoost()     end; if infJumpActive then startInfJump() end
    if counterHitActive       then startCounterHit()          end
    if carrySpeedToggleActive then startCarrySpeedToggle()    end
end)

local function onTextChanged(label)
    local ok,number=isCountdownNumber(label.Text)
    if ok and number==1 then
        if waitingForCountdownLeft  then task.wait(AUTO_START_DELAY); waitingForCountdownLeft=false;  startMovement("left",buttons["autoleft"]) end
        if waitingForCountdownRight then task.wait(AUTO_START_DELAY); waitingForCountdownRight=false; startMovement("right",buttons["autoright"]) end
    end
end

spawn(function()
    local ok,label=pcall(function()
        return player.PlayerGui:FindFirstChild("DuelsMachineTopFrame")
            and player.PlayerGui.DuelsMachineTopFrame:FindFirstChild("DuelsMachineTopFrame")
            and player.PlayerGui.DuelsMachineTopFrame.DuelsMachineTopFrame:FindFirstChild("Timer")
            and player.PlayerGui.DuelsMachineTopFrame.DuelsMachineTopFrame.Timer:FindFirstChild("Label")
    end)
    if ok and label then onTextChanged(label); label:GetPropertyChangedSignal("Text"):Connect(function() onTextChanged(label) end) end
end)

Lib.Destroying:Connect(function()
    if heartbeatConn then heartbeatConn:Disconnect() end
    if jumpBoostConn  then jumpBoostConn:Disconnect() end
    if infJumpConn    then infJumpConn:Disconnect()   end
    hideAllMarkers()
end)

task.defer(function()
    doLoadConfig()
    -- Apply Normal Speed immediately on load so player is already fast
    local function applyStartSpeed()
        local char = player.Character or player.CharacterAdded:Wait()
        local hum  = char:WaitForChild("Humanoid", 5)
        if hum then
            hum.WalkSpeed = NORMAL_SPEED
        end
    end
    task.spawn(applyStartSpeed)
    -- Also re-apply on every future respawn
    player.CharacterAdded:Connect(function(char)
        local hum = char:WaitForChild("Humanoid", 5)
        if hum then
            task.wait(0.1)   -- tiny wait for character to settle
            if not carrySpeedToggleActive then
                hum.WalkSpeed = NORMAL_SPEED
            end
        end
    end)
end)

-- Configuration
local NORMAL_SPEED = 60
local CARRY_SPEED = 30
local FOV_VALUE = 70
local UI_SCALE = 1.0
