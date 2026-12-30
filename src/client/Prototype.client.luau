local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Storage=game:GetService("ReplicatedStorage")
local StarterGui=game:GetService("StarterGui")
local Social=game:GetService("SocialService")
local player=Players.LocalPlayer
local gui=player:WaitForChild("PlayerGui")
local C=require(Storage:WaitForChild("PrototypeConfig"))
local state=Storage:WaitForChild("NightShift")
local action=state:WaitForChild("Action")
local map=workspace:WaitForChild("Night Station")
local enemies=workspace:WaitForChild("Zombies")
local blocks=map:WaitForChild("Blocks")
local Hud=require(script.Parent:WaitForChild("Hud"))
local Controller=require(script.Parent:WaitForChild("Controller"))
local Route=require(script.Parent:WaitForChild("Route"))
local Effects=require(script.Parent:WaitForChild("Effects"))
local h=Hud.new(gui,C)
local control=Controller.new(h,C,action)
local function include(objects)
    local param=RaycastParams.new()
    param.FilterType=Enum.RaycastFilterType.Include
    param.FilterDescendantsInstances=objects
    return param
end
local walls=include({blocks})
local pavement=map:WaitForChild("Pavement")
local obstruction=include({blocks,pavement})
local rays=include({blocks,pavement,enemies})
map:WaitForChild("Stations")
local route=Route.new(C,state,map,enemies,h,control,walls)
Effects.start(map,enemies,state)
pcall(function()
    StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health,false)
end)
h.start.Activated:Connect(function() action:FireServer("Start") end)
h.invite.Activated:Connect(function()
    local ok,available=pcall(function() return Social:CanSendGameInviteAsync(player) end)
    if ok and available then
        local sent=pcall(function() Social:PromptGameInvite(player) end)
        if sent then return end
    end
    h.summary.Text="Приглашения сейчас недоступны. Проверь доступ друзей к игре в Roblox."
end)
local function attr(key) return state:GetAttribute(key) or 0 end
local function stat(key) return player:GetAttribute(key) or 0 end
local function weaponId() return player:GetAttribute("Weapon") or "Pistol" end
local function alive()
    local character=player.Character
    if not character then return end
    local root=character:FindFirstChild("HumanoidRootPart")
    local hum=character:FindFirstChildOfClass("Humanoid")
    if root and hum and hum.Health>0 then return root,hum end
    return nil
end
local phaseNames={
    Ready="СТАРТ",Break="ПЕРЕДЫШКА",Escape="ЭВАКУАЦИЯ",
    Defend="ОБОРОНА ПРИЧАЛА",Board="ПОСАДКА",
}
local function briefing(phase,root)
    local queued=player:GetAttribute("Queued")
    local showStart=phase=="Lobby" and not queued
    h.panel.Visible=true
    h.start.Visible=showStart
    h.invite.Visible=showStart
    h.wait.Visible=not showStart
    h.overline.Text="НОЧНАЯ СМЕНА    /    ОТРЯД  "..attr("Team").." ИЗ "..C.Capacity
    if queued then
        h.title.Text="МАТЧ ИДЁТ"
        h.summary.Text="Ты в очереди на следующую ночь. В одном отряде до пяти игроков."
        h.wait.Text="Волна "..attr("Wave").." / "..#C.Waves
    elseif showStart then
        h.title.Text="НОЧНАЯ СТАНЦИЯ"
        h.start.Text=root and "НАЧАТЬ НОЧЬ" or "ЗАГРУЗКА…"
        h.start.Active=root~=nil
        if not h.summary.Text:match("^Приглашения") then
            h.summary.Text="Выдержи шесть волн и вызови катер.\n"..(control.touch and
                "Слева ходьба, справа поворот камеры. Наведи на зомби — оружие выстрелит само." or control.pad and
                "Стики • поворот и ходьба. RT • огонь, Y • взять. Нажми A для старта." or
                "WASD • ходьба     Мышь • обзор\nЛКМ • огонь     ПКМ • прицел     E • взять")
        end
    elseif phase=="End" then
        local won=state:GetAttribute("Survived")
        local duration=attr("Duration")
        h.title.Text=player:GetAttribute("Escaped") and "ТЫ СПАСЁН" or won and "ОТРЯД СПАСЁН" or "НОЧЬ ПРОИГРАНА"
        h.summary.Text=string.format("Волна %d / %d     •     %d:%02d\nПобеждено зомби   %d     •     Лом   %d",
            attr("Wave"),#C.Waves,math.floor(duration/60),duration%60,stat("Kills"),stat("Scrap"))
        h.wait.Text="Возврат на станцию через "..attr("Timer").." с"
    elseif player:GetAttribute("Escaped") then
        h.title.Text="ТЫ НА КАТЕРЕ"
        h.summary.Text="Ждём остальных участников отряда"
        h.wait.Text="Отправление через "..attr("Timer").." с"
    elseif player:GetAttribute("Down") then
        h.title.Text="ТЫ РАНЕН"
        h.summary.Text=attr("Team")==1 and "Если осталось самоспасение, ты вернёшься через три секунды." or
            "Союзник может подойти и спасти тебя. После победы в волне ты вернёшься автоматически."
        h.wait.Text="Волна "..attr("Wave").."   •   Осталось "..attr("Remaining")
    else
        h.title.Text="НОЧНАЯ СТАНЦИЯ"
        h.summary.Text="Подготовка персонажа"
        h.wait.Text="Загрузка…"
    end
end

local lastHealth,firstHint=nil,false
local function refresh(phase,root,hum,playing)
    h.hud.Visible=playing
    h.sight.Visible=playing
    h.panel.Visible=not playing
    if not playing then
        route.clear()
        briefing(phase,root)
        lastHealth=nil
        if phase=="Lobby" then
            firstHint=false
            control.pin=nil
        end
        return
    end
    if lastHealth and hum.Health<lastHealth then h.damage() end
    lastHealth=hum.Health
    local fraction=math.clamp(hum.Health/hum.MaxHealth,0,1)
    h.hp.Text=math.ceil(hum.Health).." / "..hum.MaxHealth
    h.hpBar.Size=UDim2.fromScale(fraction,1)
    h.hpBar.BackgroundColor3=fraction<.35 and h.red or h.mint
    h.zone.Text=C.zone(root.Position.X,root.Position.Z).."  •  "..stat("Kills").." поб."
    h.scrap.Text=stat("Scrap").." лома"
    local count=attr("Remaining")
    local timer=attr("Timer")
    local boss=attr("BossHP")
    h.boss.Visible=boss>0
    if boss>0 then
        local max=C.Waves[6].hp*C.Enemies.Captain.health*(1+.62*(attr("Team")-1))
        h.bossFill.Size=UDim2.fromScale(math.clamp(boss/max,0,1),1)
    end
    if phase=="Wave" then
        h.wave.Text="ВОЛНА "..attr("Wave").." / "..#C.Waves.."    •    "..(boss>0 and "КАПИТАН  "..boss or "ЗОМБИ  "..count)
    else
        h.wave.Text=(phaseNames[phase] or "")..(timer>0 and "   •   "..timer.." с" or "")
    end
    local name=weaponId()
    local gun=C.Weapons[name]
    local color=Color3.fromHex(C.Rarity[gun.tier].color)
    h.gunName.Text=gun.name
    h.gunName.TextColor3=color
    local reload=player:GetAttribute("Reloading")
    local ammo=stat("Ammo")
    h.ammo.TextColor3=(ammo<=4 or reload) and h.yellow or h.white
    h.ammo.Text=reload and "Перезарядка…" or (ammo.." / "..gun.ammo.."     "..(control.touch and "Зарядить" or control.pad and "X" or "R"))
    h.fire.Visible=control.touch
    h.aim.Visible=control.touch
    h.aim.Text=control.zoom and "1×" or "ЗУМ"
    h.toggle.Text=(control.touch and "" or control.pad and "B  " or "T  ")..(control.auto and "АВТО" or "РУЧНОЙ")
    h.toggle.TextColor3=control.auto and h.mint or h.white
    h.offer.Visible=stat("Choices")>0 and (phase=="Break" or phase=="Escape")
    for i,key in C.PerkOrder do
        local prefix=control.touch and "" or control.pad and ({"← ","↑ ","→ "})[i] or i.."  "
        h.perks[key].Text=prefix..C.Perks[key].label
    end
    h.help.Visible=phase=="Ready"
    if phase=="Ready" then
        h.help.Text=control.touch and "Веди пальцем справа • огонь по цели автоматический" or
            control.pad and "RT  Огонь   •   LT  Зум   •   X  Зарядить   •   Y  Взять" or
            "ЛКМ  Огонь   •   ПКМ  Зум   •   T  Автоогонь   •   E  Взять"
    elseif phase=="Wave" and not firstHint then
        h.toast(control.auto and "Держи зомби у центра экрана" or "Наведи на зомби и удерживай огонь")
        firstHint=true
    end
    route.update(phase,root,hum,name)
end

local nextUI,nextShot,nextAim=0,0,0
local locked,aimPoint,previousPhase,previousPlay
local kick=0
action.OnClientEvent:Connect(function(event,a,b,c,d,e,f)
    if event=="Note" then
        h.toast(a)
        return
    end
    if event~="Shot" then return end
    Effects.shot(C,b,c,f)
    if a==player then
        Effects.feedback(C.Weapons[weaponId()],e)
        kick=math.min(kick+.68,1.5)
        if d>0 then h.confirm(d,e) end
    end
end)

local hidden=false
local function characterAlpha(character,hide)
    if hidden==hide then return end
    hidden=hide
    for _,part in character:GetDescendants() do
        if part:IsA("BasePart") then part.LocalTransparencyModifier=hide and 1 or 0 end
    end
end
player.CharacterAdded:Connect(function()
    hidden=false
    nextUI=0
    locked=nil
end)
Run:BindToRenderStep("NightShoulder",Enum.RenderPriority.Camera.Value+1,function(dt)
    local now=os.clock()
    local camera=workspace.CurrentCamera
    if not camera then return end
    local phase=state:GetAttribute("Phase") or "Lobby"
    local root,hum=alive()
    local playing=root~=nil and phase~="Lobby" and phase~="End" and
        not player:GetAttribute("Queued") and not player:GetAttribute("Down") and not player:GetAttribute("Escaped")
    if phase~=previousPhase or previousPlay~=playing then
        if phase=="Lobby" or (not previousPlay and playing) then control.reset() end
        nextUI,nextAim=0,0
        previousPhase,previousPlay=phase,playing
        locked=nil
    end
    control.frame(playing,dt)
    camera.CameraType=Enum.CameraType.Scriptable
    if now>=nextUI then
        nextUI=now+.09
        refresh(phase,root,hum,playing)
    end
    h.update(now)
    if not playing then
        if hum then hum.AutoRotate=true end
        local angle=now*.07
        local focus=Vector3.new(0,7,-5)
        local view=Vector3.new(107*math.cos(angle),54,112*math.sin(angle))
        camera.CFrame=CFrame.lookAt(view,focus)
        camera.Focus=CFrame.new(focus)
        camera.FieldOfView=64
        return
    end
    hum.AutoRotate=false
    if hum:GetStateEnabled(Enum.HumanoidStateType.Jumping) then hum:SetStateEnabled(Enum.HumanoidStateType.Jumping,false) end
    root.CFrame=CFrame.new(root.Position)*control.horizontal
    local head=player.Character:FindFirstChild("Head")
    local origin=head and head.Position or root.Position+Vector3.yAxis*1.5
    local pivot=root.Position+Vector3.yAxis*1.66
    local rotation=control.rotation
    local offset=rotation:VectorToWorldSpace(control.zoom and Vector3.new(2.1,.32,5.8) or Vector3.new(2.65,.75,11))
    local collide=workspace:Raycast(pivot,offset,obstruction)
    local desired=collide and pivot+offset.Unit*math.max(0,collide.Distance-.58) or pivot+offset
    characterAlpha(player.Character,(desired-pivot).Magnitude<3.2)
    kick*=math.exp(-dt*14)
    camera.CFrame=CFrame.new(desired)*rotation
    camera.Focus=CFrame.new(pivot+rotation.LookVector*9)
    camera.FieldOfView+=((control.zoom and 48 or 72)+kick-camera.FieldOfView)*math.min(1,dt*14)
    route.project(camera,root.Position)
    local canFire=control.running and now>=nextShot and stat("Ammo")>0 and not player:GetAttribute("Reloading")
    if now>=nextAim or (canFire and control.shooting) or (locked and not locked.Parent) then
        nextAim=now+.034
        locked,aimPoint=Controller.acquire(camera,origin,locked,control.touch or control.pad,enemies,walls,rays,C.Range)
        h.lock.Visible=locked~=nil
        if locked then
            local p=camera:WorldToViewportPoint(aimPoint)
            h.lock.Position=UDim2.fromOffset(p.X,p.Y)
            h.fill.Size=UDim2.fromScale(math.clamp((locked:GetAttribute("Health") or 1)/math.max(1,locked:GetAttribute("MaxHealth") or 1),0,1),1)
        end
        if canFire and (control.shooting or (control.auto and locked)) then
            action:FireServer("Fire",aimPoint)
            nextShot=now+C.Weapons[weaponId()].delay
        end
    end
end)
