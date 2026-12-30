local Zombie = {}
local C = require(game.ReplicatedStorage.PrototypeConfig)
local Debris = game:GetService("Debris")

local function bodyPart(model, name, size, position, color)
    local part = Instance.new("Part")
    part.Name = name
    part.Size = size
    part.CFrame = CFrame.new(position)
    part.Color = Color3.fromHex(color)
    part.CanCollide = false
    part.CanTouch = false
    part.Massless = true
    part.TopSurface = Enum.SurfaceType.Smooth
    part.BottomSurface = Enum.SurfaceType.Smooth
    part.Parent = model
    return part
end

local function joint(a, b, offset, pivot)
    local motor = Instance.new("Motor6D")
    motor.Name = b.Name
    motor.Part0 = a
    motor.Part1 = b
    motor.C0 = CFrame.new(offset)
    motor.C1 = CFrame.new(pivot or Vector3.zero)
    b.CFrame = a.CFrame * motor.C0 * motor.C1:Inverse()
    motor.Parent = a
end

function Zombie.spawn(folder, position, wave, kind, team, bonusHP)
    local stats = C.Enemies[kind]
    local scale = stats.size
    position = Vector3.new(position.X,.18+scale*3,position.Z)
    local model = Instance.new("Model")
    model.Name = kind
    local root = bodyPart(model, "Body", Vector3.new(2,2,1.2)*scale, position, stats.color)
    root.Anchored = true
    local function piece(name, size, offset, color, pivot)
        local p = bodyPart(model, name, size*scale, position, color)
        joint(root, p, offset*scale, pivot and pivot*scale)
        return p
    end
    piece("Head",Vector3.new(1.48,1.4,1.34),Vector3.new(0,1.64,-.08),"9AB87C")
    for _,side in {-1,1} do
        local suffix = side == 1 and "R" or "L"
        piece("Arm"..suffix,Vector3.new(.83,1.9,.84),Vector3.new(side*1.41,.79,0),"789464",Vector3.new(0,.77,0))
        piece("Leg"..suffix,Vector3.new(.89,2,.91),Vector3.new(side*.5,-1,0),"263340",Vector3.new(0,1,0))
        local eye = piece("Eye"..suffix,Vector3.new(.29,.16,.09),Vector3.new(.31*side,1.72,-.78),"FFBC67")
        eye.Material = Enum.Material.Neon
        eye.CanQuery = false
    end
    local vest = piece("Stripe",Vector3.new(2.04,.17,1.25),Vector3.new(0,.43,0),"FFD371")
    vest.Material = Enum.Material.Neon
    vest.CanQuery = false
    if kind == "Guard" or kind == "Captain" then
        piece("Plate",Vector3.new(1.66,1.17,.33),Vector3.new(0,-.15,-.63),"293947")
        piece("Helmet",Vector3.new(1.7,.44,1.54),Vector3.new(0,2.22,-.08),"253540")
    elseif kind == "Brute" then
        piece("Pack",Vector3.new(2.7,1.32,.65),Vector3.new(0,.54,.63),"4B3C36")
    end
    local extra = kind == "Captain" and (1 + .62 * (team - 1)) or 1
    local hp = bonusHP or math.round(wave.hp * stats.health * extra)
    model.PrimaryPart = root
    model:SetAttribute("Health",hp)
    model:SetAttribute("MaxHealth",hp)
    model:SetAttribute("Winding",false)
    model.Parent = folder
    return {model=model, root=root, stats=stats, hp=hp, speed=wave.speed * stats.speed,
        nextAttack=0, lastProgress=os.clock(), lastPosition=position}
end

local function warn(z, now)
    z.strike = now + z.stats.windup
    z.model:SetAttribute("Winding",true)
    local ring = Instance.new("Part")
    ring.Shape = Enum.PartType.Cylinder
    ring.Size = Vector3.new(.08,2*z.stats.reach,2*z.stats.reach)
    ring.CFrame = CFrame.new(z.root.Position.X,.36,z.root.Position.Z) * CFrame.Angles(0,0,math.pi/2)
    ring.Anchored = true
    ring.Material = Enum.Material.Neon
    ring.Color = Color3.fromRGB(255,103,62)
    ring.Transparency = .66
    ring.CanCollide = false
    ring.CanTouch = false
    ring.CanQuery = false
    ring.Parent = z.model
    Debris:AddItem(ring,z.stats.windup+.04)
end

function Zombie.step(z, players, now, dt, nav, walls, spread)
    local origin = z.root.Position
    local nearest, distance = nil, math.huge
    for _, target in players do
        local gap = (target.pos-origin).Magnitude
        if gap < distance then nearest, distance = target, gap end
    end
    if not nearest then return end
    local function open(pos)
        return not workspace:Raycast(origin, pos-origin, walls)
    end
    if z.strike then
        if now >= z.strike then
            for _,target in players do
                if (target.pos-origin).Magnitude <= z.stats.reach + .5 and open(target.pos) then
                    if now >= target.data.safeUntil then
                        target.humanoid:TakeDamage(z.stats.damage)
                        target.data.safeUntil = now + .48
                    end
                end
            end
            z.strike = nil
            z.model:SetAttribute("Winding",false)
            z.nextAttack = now + .94
        end
        z.lastProgress = now
        return
    end
    local visible = open(nearest.pos)
    if distance <= z.stats.reach and visible then
        if now >= z.nextAttack then warn(z,now) end
        z.lastProgress = now
        return
    end
    local goal = nearest.pos
    local direction = Vector3.new(goal.X-origin.X,0,goal.Z-origin.Z)
    if direction.Magnitude < .01 then return end
    local step = direction.Unit * z.speed * dt
    if not visible or nav.inside(origin.X+step.X,origin.Z+step.Z,1.12) then
        nearest.data.route = nav.field(goal.X, goal.Z, nearest.data.route)
        local x, zPos = nav.waypoint(origin.X,origin.Z,nearest.data.route)
        direction = Vector3.new(x-origin.X,0,zPos-origin.Z)
    end
    if direction.Magnitude < .01 then return end
    local motion = direction.Unit + spread
    if motion.Magnitude < .01 then return end
    local nextPos = origin + motion.Unit * math.min(z.speed * dt,direction.Magnitude)
    if nav.inside(nextPos.X,nextPos.Z,.7) then
        nextPos = origin + direction.Unit * math.min(z.speed * dt,direction.Magnitude)
        if nav.inside(nextPos.X,nextPos.Z,.7) then return end
    end
    z.root.CFrame = CFrame.lookAt(nextPos, nextPos + direction)
    if (nextPos-z.lastPosition).Magnitude > 3 then
        z.lastPosition, z.lastProgress = nextPos, now
    end
end

return Zombie
