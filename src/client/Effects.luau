local Run = game:GetService("RunService")
local Debris = game:GetService("Debris")
local Tween = game:GetService("TweenService")
local Players = game:GetService("Players")
local Effects = {}
local soundService=game:GetService("SoundService")
local cues={}
local function cue(key,filename,volume)
    local sound=Instance.new("Sound")
    sound.Name=key
    sound.SoundId="rbxasset://sounds/"..filename
    sound.Volume=volume
    sound.Parent=soundService
    cues[key]=sound
end
cue("Shot","impact_explosion_03.mp3",.12)
cue("Reload","action_get_up.mp3",.2)
cue("Hit","volume_slider.ogg",.18)
local burst=0
function Effects.feedback(gun,killed)
    burst+=1
    local token=burst
    local shot=cues.Shot
    shot.PlaybackSpeed=gun.pellets and 1.7 or (gun.blast or gun.pierce) and 1.4 or 2.65
    shot.TimePosition=0
    shot:Play()
    task.delay(math.min(gun.delay,.19),function()
        if token==burst then shot:Stop() end
    end)
    if killed>0 then
        cues.Hit.PlaybackSpeed=1.65
        cues.Hit:Play()
    end
end

local function light(name,color,alpha)
    local part=Instance.new("Part")
    part.Name=name
    part.Anchored=true
    part.Material=Enum.Material.Neon
    part.Color=color
    part.Transparency=alpha
    part.CanCollide=false
    part.CanTouch=false
    part.CanQuery=false
    part.CastShadow=false
    return part
end

function Effects.shot(C,from,ends,tier)
    local tint=Color3.fromHex(C.Rarity[tier].color)
    local camera=workspace.CurrentCamera
    if not camera or (camera.CFrame.Position-from).Magnitude>170 then return end
    for _,to in ends do
        local gap=(to-from).Magnitude
        if gap<.01 then continue end
        local line=light("Tracer",tint,.24)
        line.Size=Vector3.new(.045,.045,gap)
        line.CFrame=CFrame.lookAt((from+to)*.5,to)
        line.Parent=workspace
        Debris:AddItem(line,.065)
    end
    local flare=light("Flash",tint,0)
    flare.Shape=Enum.PartType.Ball
    flare.Size=Vector3.one*.51
    flare.Position=from
    flare.Parent=workspace
    Debris:AddItem(flare,.055)
    if tier==5 and (from-ends[1]).Magnitude<225 then
        local pulse=light("Pulse",tint,.55)
        pulse.Shape=Enum.PartType.Ball
        pulse.Position=ends[1]
        pulse.Parent=workspace
        Tween:Create(pulse,TweenInfo.new(.22),{Size=Vector3.one*18,Transparency=1}):Play()
        Debris:AddItem(pulse,.25)
    end
end

function Effects.start(map,enemies,state)
    Players.LocalPlayer:GetAttributeChangedSignal("Reloading"):Connect(function()
        if Players.LocalPlayer:GetAttribute("Reloading") then cues.Reload:Play() end
    end)
    local discs={}
    local boat={}
    for _,piece in map:WaitForChild("Cutter"):GetChildren() do boat[piece]=piece.CFrame end
    local function refresh()
        local stage=state:GetAttribute("Stage") or 0
        for _,part in discs do part:Destroy() end
        table.clear(discs)
        local board=stage==6
        for p,cf in boat do
            local destination=board and cf or cf+Vector3.new(0,0,270)
            if board then
                Tween:Create(p,TweenInfo.new(3,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{CFrame=destination}):Play()
            else
                p.CFrame=destination
            end
        end
        if stage~=3 and stage~=5 and not board then return end
        local center=board and Vector3.new(98,0,122) or map.Stations[stage==3 and "Relay" or "Pier"].Position
        local tint=Color3.fromHex(board and "7AFFCA" or "FFCC66")
        local radius=board and 10 or 14
        local disk=light("Rescue",tint,.8)
        disk.Shape=Enum.PartType.Cylinder
        disk.Size=Vector3.new(.05,2*radius,2*radius)
        disk.CFrame=CFrame.new(center.X,.41,center.Z)*CFrame.Angles(0,0,math.pi/2)
        disk.Parent=workspace
        table.insert(discs,disk)
        for i=1,28 do
            local segment=light("Boundary",tint,.12)
            segment.Size=Vector3.new(radius*.18,.19,.25)
            segment.CFrame=CFrame.new(center.X,.46,center.Z)*CFrame.Angles(0,i*math.pi/14,0)*CFrame.new(0,0,-radius)
            segment.Parent=workspace
            table.insert(discs,segment)
        end
    end
    state:GetAttributeChangedSignal("Stage"):Connect(refresh)
    refresh()
    -- Motor transforms are cosmetic. The server keeps ownership of movement and damage.
    Run.PreSimulation:Connect(function()
        local camera=workspace.CurrentCamera
        if not camera then return end
        local time=os.clock()
        for _,model in enemies:GetChildren() do
            local b=model:FindFirstChild("Body")
            if not b or (b.Position-camera.CFrame.Position).Magnitude>150 then continue end
            local strike=model:GetAttribute("Winding")
            local phase=time*(model.Name=="Runner" and 14 or 8)
            local swing=strike and 0 or math.cos(phase)*.58
            local arms=strike and 2.35 or 1.19
            if b:FindFirstChild("ArmR") and b:FindFirstChild("ArmL") and b:FindFirstChild("LegR") and b:FindFirstChild("LegL") then
                b.ArmR.Transform=CFrame.Angles(arms-swing*.49,0,.09)
                b.ArmL.Transform=CFrame.Angles(arms+swing*.49,0,-.09)
                b.LegR.Transform=CFrame.Angles(swing,0,0)
                b.LegL.Transform=CFrame.Angles(-swing,0,0)
            end
        end
        for _,p in Players:GetPlayers() do
            local char=p.Character
            if not char or not char:FindFirstChild("FieldKit") or p:GetAttribute("Down") then continue end
            local upper=char:FindFirstChild("RightUpperArm")
            local motor=upper and upper:FindFirstChild("RightShoulder")
            local pitch=p:GetAttribute("Reloading") and .65 or 1.36
            if motor then
                motor.Transform=CFrame.Angles(pitch,0,0)
            elseif char:FindFirstChild("Torso") then
                local r6=char.Torso:FindFirstChild("Right Shoulder")
                if r6 then r6.Transform=CFrame.Angles(0,0,pitch) end
            end
        end
    end)
end
return Effects
