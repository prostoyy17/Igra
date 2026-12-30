local ReplicatedStorage = game:GetService("ReplicatedStorage")
local C = require(ReplicatedStorage.PrototypeConfig)
local Combat = require(ReplicatedStorage.Combat)
local Weapons = {}

function Weapons.equip(character, name)
    local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
    if not torso then return end
    local old = character:FindFirstChild("FieldKit")
    if old then old:Destroy() end
    local gun = C.Weapons[name]
    local shell = Instance.new("Model")
    shell.Name = "FieldKit"
    local accent = C.Rarity[gun.tier].color
    local function piece(title, x,y,z, width,height,length, color, lit)
        local part = Instance.new("Part")
        part.Name = title
        part.Size = Vector3.new(width,height,length)
        part.CFrame = torso.CFrame * CFrame.new(x,y,z)
        part.Color = Color3.fromHex(color)
        part.Material = lit and Enum.Material.Neon or Enum.Material.Metal
        part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
        part.Massless = true
        part.Parent = shell
        local weld = Instance.new("WeldConstraint")
        weld.Part0, weld.Part1 = torso, part
        weld.Parent = part
    end
    local length = gun.barrel
    piece("Receiver",1.28,.04,-1.56,.39,.44,1.11,"253347")
    piece("Sight",1.28,.32,-1.62,.25,.13,.57,accent,true)
    piece("Grip",1.28,-.29,-1.48,.3,.52,.28,"374656")
    piece("Barrel",1.28,.09,-2-length/2,.24,.24,length,"657987")
    piece("Muzzle",1.28,.09,-2-length,.27,.27,.18,accent,true)
    if name ~= "Pistol" then
        piece("Stock",1.28,.01,-.8,.36,.38,.66,"334052")
        piece("Magazine",1.28,-.36,-1.91,.32,.6,.3,accent)
    end
    if gun.pellets then piece("Pump",1.28,-.13,-2.53,.41,.27,.77,"BC774D") end
    if gun.pierce or gun.crit then piece("Scope",1.28,.51,-1.62,.28,.29,.76,"192637") end
    if gun.blast then
        for _,side in {-1,1} do
            piece("Rail",1.28+side*.22,.1,-2.81,.12,.18,1.34,accent,true)
        end
    end
    if name == "Storm" then piece("Drum",1.28,-.38,-1.93,.82,.76,.58,"243548") end
    shell.Parent = character
end

function Weapons.reload(player, data, now)
    if Combat.reload(C.Weapons[data.weapon],data,now) then
        player:SetAttribute("Reloading",true)
    end
end

function Weapons.fire(player, data, origin, aim, active, walls, action, now)
    if typeof(aim) ~= "Vector3" or not Combat.canShoot(data.ammo,data.reloadEnd,data.nextShot,now) then return end
    local delta = aim-origin
    if not (delta.Magnitude > .05 and delta.Magnitude <= C.Range+24) then return end
    local gun = C.Weapons[data.weapon]
    data.nextShot = math.max(now, data.nextShot+.025) + gun.delay - .025
    data.ammo -= 1
    player:SetAttribute("Ammo",data.ammo)
    local barrel = CFrame.lookAt(origin,aim)
    local damageByEnemy = {}
    local function damage(model, amount)
        damageByEnemy[model] = (damageByEnemy[model] or 0)+amount
    end
    local ends = {}
    for shot = 1, gun.pellets or 1 do
        local direction = barrel.LookVector
        if shot > 1 then
            local a = (shot-2)*math.pi*2/(gun.pellets-1)
            direction = (direction + .052*(barrel.RightVector*math.cos(a)+barrel.UpVector*math.sin(a))).Unit
        end
        local ignored = {}
        for _,p in game.Players:GetPlayers() do
            if p.Character then table.insert(ignored,p.Character) end
        end
        local params = RaycastParams.new()
        local tip = origin+direction*C.Range
        for _ = 1, gun.pierce or 1 do
            params.FilterDescendantsInstances = ignored
            local hit = workspace:Raycast(origin,direction*C.Range,params)
            if not hit then break end
            tip = hit.Position
            local model = hit.Instance.Parent
            local z = active[model]
            if not z then break end
            damage(model, Combat.damage(gun,data.Power,hit.Instance.Name=="Head" or hit.Instance.Name=="Helmet",model.Name=="Guard"))
            table.insert(ignored,model)
            if gun.blast then
                for neighbor, actor in active do
                    local vector = actor.root.Position-tip
                    if neighbor ~= model and vector.Magnitude < gun.blast and not workspace:Raycast(tip,vector,walls) then
                        damage(neighbor,math.round(gun.damage*.5))
                    end
                end
            end
        end
        table.insert(ends,tip)
    end
    local total, killed = 0, 0
    for model, amount in damageByEnemy do
        local z = active[model]
        total += math.min(z.hp,amount)
        z.hp = math.max(0,z.hp-amount)
        model:SetAttribute("Health",z.hp)
        if z.hp == 0 then
            killed += 1
            active[model] = nil
            model:Destroy()
        end
    end
    local kit = player.Character:FindFirstChild("FieldKit")
    local muzzle = kit and kit:FindFirstChild("Muzzle")
    action:FireAllClients("Shot",player,muzzle and muzzle.Position or origin,ends,total,killed,gun.tier)
    if data.ammo == 0 then Weapons.reload(player,data,now) end
    return killed
end

return Weapons
