local Players = game:GetService("Players")
local Replicated = game:GetService("ReplicatedStorage")
local C = require(Replicated.PrototypeConfig)
local Combat = require(Replicated.Combat)
local Mission = require(script.Parent.Mission)
local Weapons = require(script.Parent.Weapons)
local Zombie = require(script.Parent.Zombie)
local Navigation = require(script.Parent.Navigation)

Players.CharacterAutoLoads = false
local map = workspace:WaitForChild("Night Station")
local blocks = map:WaitForChild("Blocks")
local nav = Navigation.build(blocks:GetChildren())
local walls = RaycastParams.new()
walls.FilterType = Enum.RaycastFilterType.Include
walls.FilterDescendantsInstances = {blocks}

local enemies = Instance.new("Folder")
enemies.Name = "Zombies"
enemies.Parent = workspace
local state = Instance.new("Folder")
state.Name = "NightShift"
local action = Instance.new("RemoteEvent")
action.Name = "Action"
action.Parent = state
local function publish(key,value)
    if state:GetAttribute(key) ~= value then state:SetAttribute(key,value) end
end

local points = {}
for _, point in C.Points do points[point.id] = point end
local function pointPosition(point)
    return Vector3.new(point.x,3,point.z)
end
local roster, queue, active = {}, {}, {}
local mission = Mission.new()
local phase, wave, deadline = "Lobby",0,0
local toSpawn, sequence, nextSpawn, interval, cap = 0,0,0,0,0
local teamSize, roundStart = 0,0
local function setPhase(name,duration)
    phase = name
    publish("Phase",name)
    deadline = os.clock() + (duration or 0)
    publish("Timer",duration or 0)
end
local function syncMission()
    publish("Stage",mission.stage)
    publish("Carrier",mission.carrier and mission.carrier.DisplayName or "")
    publish("Progress",math.floor(mission.progress))
end
setPhase("Lobby")
syncMission()
publish("Wave",0)
publish("Remaining",0)
publish("Team",0)
state.Parent = Replicated

local function message(player,text)
    action:FireClient(player,"Note",text)
end
local function broadcast(text)
    action:FireAllClients("Note",text)
end

local function refill(player,data)
    data.ammo = C.Weapons[data.weapon].ammo
    data.reloadEnd = 0
    player:SetAttribute("Weapon",data.weapon)
    player:SetAttribute("Ammo",data.ammo)
    player:SetAttribute("Reloading",false)
end
local function sync(player,data)
    player:SetAttribute("Scrap",data.scrap)
    player:SetAttribute("Kills",data.kills)
    player:SetAttribute("Choices",data.choices)
    player:SetAttribute("Down",data.down)
    player:SetAttribute("Escaped",data.escaped)
    for _,k in C.PerkOrder do player:SetAttribute(k,data[k]) end
end

local function drop(player)
    if Mission.drop(mission,player) then
        syncMission()
        broadcast("Передатчик вернулся на склад")
    end
end

local function alive(player)
    local data = roster[player]
    if not data or data.down or data.escaped or data.loading then return end
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if not root or not humanoid or humanoid.Health <= 0 then return end
    return root,humanoid
end

local function countPlayers()
    local n = 0
    for _ in roster do n += 1 end
    return n
end

local function respawn(player,data,position)
    if data.loading then return end
    data.loading = true
    data.down = nil
    sync(player,data)
    task.spawn(function()
        local success = pcall(function() player:LoadCharacterAsync() end)
        if roster[player] ~= data then return end
        local character = player.Character
        local hum = success and character and character:WaitForChild("Humanoid",8)
        local root = hum and character:WaitForChild("HumanoidRootPart",8)
        if roster[player] ~= data then return end
        data.loading = false
        if not root or hum.Health <= 0 then
            data.retryAt = os.clock()+3
            message(player,"Повторяем загрузку персонажа")
            return
        end
        data.retryAt = nil
        if position then character:PivotTo(CFrame.new(position + Vector3.new(0,1,0))) end
        hum.MaxHealth = 100 + 25*data.Vitality
        hum.Health = hum.MaxHealth
        hum.WalkSpeed = C.RunSpeed
        hum.UseJumpPower = true
        hum.JumpPower = 0
        hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
        data.safeUntil = os.clock()+4
        refill(player,data)
        Weapons.equip(character,data.weapon)
        hum.Died:Once(function()
            if roster[player] ~= data or data.escaped or player.Character ~= character then return end
            drop(player)
            data.down = root.Position
            sync(player,data)
            if countPlayers() == 1 and data.rescue and (phase=="Wave" or phase=="Defend" or phase=="Board") then
                data.rescue = false
                data.retryAt = os.clock()+3
                message(player,"Самоспасение • возвращение через 3 с")
            end
        end)
    end)
end

local function admit(player)
    local data = {
        weapon="Pistol", ammo=C.Weapons.Pistol.ammo, nextShot=0, reloadEnd=0, safeUntil=0,
        Power=0, Vitality=0, Haste=0, scrap=0, choices=0, kills=0, escaped=false,
        rescue=true, nextUse=0, nextRequest=0, nextFireRequest=0,
    }
    roster[player] = data
    player:SetAttribute("Queued",false)
    sync(player,data)
    refill(player,data)
    respawn(player,data)
end

local function fill()
    while #queue>0 and countPlayers()<C.Capacity and (phase=="Lobby" or phase=="Ready") do
        local p = table.remove(queue,1)
        if p.Parent==Players then admit(p) end
    end
    publish("Team",countPlayers())
end
local function join(player)
    if roster[player] or table.find(queue,player) then return end
    player:SetAttribute("Queued",true)
    table.insert(queue,player)
    fill()
end
Players.PlayerAdded:Connect(join)
Players.PlayerRemoving:Connect(function(player)
    drop(player)
    roster[player] = nil
    local index = table.find(queue,player)
    if index then table.remove(queue,index) end
    fill()
end)
for _,p in Players:GetPlayers() do join(p) end

local function payout(amount)
    for p,data in roster do
        data.scrap += amount
        p:SetAttribute("Scrap",data.scrap)
    end
end

local function use(player,data,root,humanoid,id)
    local point = points[id]
    if not point then return end
    local delta = pointPosition(point)-root.Position
    if delta.Magnitude > C.UseDistance or workspace:Raycast(root.Position,delta,walls) then return end
    if point.item or point.heal then
        local balance,problem = C.purchase(point,mission.stage,data.scrap,data.weapon,humanoid.Health>=humanoid.MaxHealth)
        if not balance then
            message(player,problem)
            return
        end
        data.scrap = balance
        if point.item then
            data.weapon = point.item
            refill(player,data)
            Weapons.equip(player.Character,data.weapon)
            message(player,C.Weapons[point.item].name)
        else
            humanoid.Health = math.min(humanoid.MaxHealth,humanoid.Health + point.heal)
            message(player,"Здоровье восстановлено")
        end
        sync(player,data)
        return
    end
    local ok,problem = Mission.interact(mission,point,player,wave,phase=="Escape")
    if not ok then
        message(player,problem)
        return
    end
    if point.id=="Key" then
        broadcast("Ключ найден • эпические ящики открыты")
        payout(15)
    elseif point.id=="Part" then
        broadcast(player.DisplayName.." несёт передатчик")
    elseif point.id=="Relay" then
        broadcast("Держись у вышки • легендарное оружие доступно")
        payout(25)
    elseif point.id=="Pier" then
        setPhase("Defend")
        nextSpawn = os.clock()
        broadcast("Сигнал принят • удерживай круг у причала")
    end
    syncMission()
end

action.OnServerEvent:Connect(function(player,request,arg)
    local data = roster[player]
    local now = os.clock()
    if not data or phase=="End" then return end
    local key = request=="Fire" and "nextFireRequest" or "nextRequest"
    if now<data[key] then return end
    data[key] = now+.025
    local root,humanoid = alive(player)
    if not root then return end
    if request=="Start" and phase=="Lobby" then
        setPhase("Ready",8)
    elseif request=="Fire" and phase~="Lobby" then
        local head = player.Character:FindFirstChild("Head")
        if not head then return end
        local kills = Weapons.fire(player,data,head.Position,arg,active,walls,action,now)
        if kills and kills>0 then
            data.kills += kills
            player:SetAttribute("Kills",data.kills)
            payout(kills)
        end
    elseif request=="Reload" then
        Weapons.reload(player,data,now)
    elseif request=="Perk" and typeof(arg)=="string" and Combat.upgrade(C,data,arg) then
        if arg=="Vitality" then
            humanoid.MaxHealth += 25
            humanoid.Health += 25
        end
        sync(player,data)
        message(player,C.Perks[arg].label)
    elseif request=="Use" and typeof(arg)=="string" and now>=data.nextUse then
        data.nextUse = now+.4
        use(player,data,root,humanoid,arg)
    elseif request=="Revive" and typeof(arg)=="Instance" then
        local other = roster[arg]
        if not other or not other.down or other.loading then return end
        local delta = other.down-root.Position
        if delta.Magnitude<=10 and not workspace:Raycast(root.Position,delta,walls) then
            respawn(arg,other,root.Position)
            message(player,"Союзник спасён")
        end
    end
end)

local function reset()
    table.clear(active)
    enemies:ClearAllChildren()
    mission = Mission.new()
    wave,teamSize,toSpawn = 0,0,0
    publish("Wave",0)
    publish("Remaining",0)
    publish("BossHP",0)
    syncMission()
    setPhase("Lobby")
    local former = {}
    for p in roster do table.insert(former,p) end
    table.clear(roster)
    for _,p in former do
        p:SetAttribute("Queued",true)
        if p.Character then p.Character:Destroy() end
        table.insert(queue,p)
    end
    fill()
end

local function finish(won)
    table.clear(active)
    enemies:ClearAllChildren()
    publish("Remaining",0)
    publish("BossHP",0)
    publish("Survived",won)
    publish("Duration",math.floor(os.clock()-roundStart))
    setPhase("End",9)
end

local function startWave()
    wave += 1
    if wave == 1 then roundStart = os.clock() end
    teamSize = countPlayers()
    toSpawn,interval,cap = C.waveSize(wave,teamSize)
    sequence,nextSpawn = 0,os.clock()
    publish("Wave",wave)
    publish("Remaining",toSpawn)
    setPhase("Wave")
end

local function clearWave()
    local bonus = C.Waves[wave].reward
    payout(bonus)
    local offer = wave%2==1
    for p,data in roster do
        if offer then data.choices += 1 end
        if data.down then respawn(p,data) end
        local _,hum = alive(p)
        if hum then hum.Health = math.min(hum.MaxHealth,hum.Health+18) end
        refill(p,data)
        sync(p,data)
    end
    broadcast("Волна пройдена • +"..bonus.." лома")
    if wave==#C.Waves then
        setPhase("Escape")
    else
        setPhase("Break",C.Intermission)
    end
end

local function chooseGate(live)
    local best,score
    for i,pair in C.Gates do
        local pos = Vector3.new(pair[1],3.25,pair[2])
        local gap = math.huge
        for _,target in live do gap = math.min(gap,(pos-target.pos).Magnitude) end
        if gap < 36 then continue end
        local weight = math.abs(gap-68) + math.random()*42
        if wave==1 and sequence<3 then
            weight = i==sequence+1 and -1 or 100+weight
        end
        for _,z in active do
            if (pos-z.root.Position).Magnitude < 10 then weight += 70 end
        end
        if not best or weight < score then best,score = pos,weight end
    end
    return best
end

local function spawnEnemy(live,kind,hp)
    local point = chooseGate(live)
    if not point then return false end
    local z = Zombie.spawn(enemies,point,C.Waves[wave],kind,teamSize,hp)
    active[z.model] = z
    return true
end

local function tickHorde(now,dt,live)
    local count,boss = 0,0
    local stalled = {}
    for model,z in active do
        if now-z.lastProgress > 9 then
            table.insert(stalled,z)
            continue
        end
        local spread = Vector3.zero
        for _,other in active do
            if other==z then continue end
            local delta = z.root.Position-other.root.Position
            if delta.Magnitude < 3.1 then
                spread += Vector3.new(delta.X,0,delta.Z)*.18
            end
        end
        if spread.Magnitude > .65 then spread = spread.Unit*.65 end
        Zombie.step(z,live,now,dt,nav,walls,spread)
        count += 1
        if model.Name=="Captain" then boss=z.hp end
    end
    -- Reinsert stuck enemies after traversal so the iteration remains stable.
    for _,z in stalled do
        if z.model.Name=="Captain" then boss=z.hp end
        if spawnEnemy(live,z.model.Name,z.hp) then
            active[z.model] = nil
            z.model:Destroy()
        end
        count += 1
    end
    publish("BossHP",boss)
    if phase=="Wave" then
        if toSpawn>0 and count<cap and now>=nextSpawn then
            local kind = C.kind(wave,sequence+1)
            if spawnEnemy(live,kind) then
                sequence += 1
                toSpawn -= 1
                count += 1
                nextSpawn = now+C.spawnDelay(wave,sequence,interval)
                if kind=="Captain" then broadcast("Капитан на берегу • уходи из красного круга") end
            end
        end
        publish("Remaining",toSpawn+count)
        if toSpawn==0 and not next(active) then clearWave() end
    elseif phase=="Defend" and count < 4+teamSize*2 and now>=nextSpawn then
        spawnEnemy(live,math.random()<.35 and "Runner" or "Walker")
        nextSpawn = now+2.3/teamSize
    end
end

local function tickMission(live,dt)
    local stage = mission.stage
    if stage == 3 or stage == 5 then
        local point = stage==3 and points.Relay or points.Pier
        for _,actor in live do
            if (actor.pos-pointPosition(point)).Magnitude <= 14 then
                Mission.hold(mission,dt,true,C)
                break
            end
        end
        if mission.stage==4 then
            broadcast("Связь установлена • открыт тайник «Заря»")
            payout(40)
        elseif mission.stage==6 then
            setPhase("Board",C.BoardSeconds)
            broadcast("Катер пришёл • зайди в светящийся круг у воды")
        end
        syncMission()
    elseif stage==6 then
        for _,actor in live do
            if (actor.pos-Vector3.new(98,3,122)).Magnitude<=10 then
                actor.data.escaped=true
                actor.root.Anchored=true
                sync(actor.player,actor.data)
            end
        end
        local escaped,waiting = 0,0
        for _,data in roster do
            if data.escaped then escaped += 1 else waiting += 1 end
        end
        if waiting==0 or os.clock()>=deadline then finish(escaped>0) end
    end
end

local function tickRound(now,dt)
    if countPlayers()==0 then
        if phase~="Lobby" then reset() end
        return
    end
    if phase=="End" then
        publish("Timer",math.max(0,math.ceil(deadline-now)))
        if now>=deadline then reset() end
        return
    end
    local live, pending, escaped = {},false,false
    for p,data in roster do
        if data.reloadEnd>0 and now>=data.reloadEnd then refill(p,data) end
        if data.retryAt and now>=data.retryAt then respawn(p,data) end
        if data.loading or data.retryAt then pending = true end
        if data.escaped then escaped = true end
        local root,hum = alive(p)
        if root then
            hum.WalkSpeed = mission.carrier==p and 15 or C.RunSpeed
            table.insert(live,{player=p,root=root,pos=root.Position,humanoid=hum,data=data})
        elseif data.down and (phase=="Lobby" or phase=="Ready" or phase=="Break" or phase=="Escape") then
            respawn(p,data)
            pending = true
        end
    end
    if phase=="Lobby" then return end
    if #live==0 then
        if not pending then finish(escaped) end
        return
    end
    if phase=="Ready" or phase=="Break" or phase=="Board" then
        publish("Timer",math.max(0,math.ceil(deadline-now)))
        if now>=deadline and phase~="Board" then startWave() end
    end
    if phase=="Wave" or phase=="Defend" or phase=="Board" then tickHorde(now,dt,live) end
    if phase~="End" then tickMission(live,dt) end
end

local last = os.clock()
while true do
    task.wait(.065)
    local now = os.clock()
    tickRound(now,math.min(now-last,.2))
    last = now
end
