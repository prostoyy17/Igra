-- Lune offline tests: verify the actual place as well as gameplay rules.
local fs=require("@lune/fs")
local roblox=require("@lune/roblox")
local process=require("@lune/process")
local C=require("../src/shared/PrototypeConfig")
local Combat=require("../src/shared/Combat")
local Nav=require("../src/server/Navigation")
local Mission=require("../src/server/Mission")
local file=process.args[1] or "Igra.rbxl"
local place=roblox.deserializePlace(fs.readFile(file))
local map=place:GetService("Workspace"):FindFirstChild("Night Station")
assert(map and #map:GetDescendants()>1000)
local function verify(folder,directory)
    for _,name in fs.readDir("src/"..directory) do
        local instance=folder:FindFirstChild(name:match("^[^.]+"))
        assert(instance and instance.Source==fs.readFile("src/"..directory.."/"..name),"Stale source: "..name)
        local expected=name:find("client%.luau") and "LocalScript" or name:find("server%.luau") and "Script" or "ModuleScript"
        assert(instance.ClassName==expected and (expected=="ModuleScript" or not instance.Disabled),name)
    end
end
verify(place:GetService("StarterPlayer").StarterPlayerScripts,"client")
verify(place:GetService("StarterPlayer").StarterCharacterScripts,"character")
verify(place:GetService("ServerScriptService"),"server")
verify(place:GetService("ReplicatedStorage"),"shared")
local spawn=map:FindFirstChild("Station entry")
assert(spawn:IsA("SpawnLocation") and spawn.CFrame.Position.Z==C.Spawn[2])
assert(math.abs(place:GetService("Lighting").ClockTime-18.7)<.01)
assert(map.Pavement.Island.Size.X==320 and map.Pavement.Island.Size.Z==272)
local blocks={}
for _,part in map.Blocks:GetChildren() do
    assert(part.CanCollide and part.Anchored and part.CanQuery)
    table.insert(blocks,{Size=part.Size,Position=part.CFrame.Position})
end
local nav=Nav.build(blocks)
local route=nav.field(C.Spawn[1],C.Spawn[2])
assert(nav.field(0,48,route)==route)
local function reachable(x,z,name)
    assert(not nav.inside(x,z,2),"Obstacle at "..name)
    local id=nav.nearest(x,z)
    for _=1,150 do
        if id==route.goal then return end
        local a,b=nav.waypoint(x,z,route)
        x,z=a,b
        id=nav.nearest(a,b)
    end
    error("No route for "..name)
end
local points,weapons={}, {Pistol=true}
for _,point in C.Points do
    points[point.id]=point
    local pad=map.Stations:FindFirstChild(point.id)
    assert(pad and pad.CFrame.Position.X==point.x and pad.CFrame.Position.Z==point.z,point.id)
    reachable(point.x,point.z,point.id)
    if point.item then weapons[point.item]=true end
end
for i,g in C.Gates do reachable(g[1],g[2],"gate "..i) end
reachable(98,122,"evacuation")
print("Place verified:",#map:GetDescendants(),"instances,",#C.Points,"stations,",#C.Gates,"gates")
local tiers={}
for id,g in C.Weapons do
    assert(weapons[id],id)
    assert(g.damage>0 and g.delay>0 and g.ammo>0 and C.Rarity[g.tier])
    tiers[g.tier]=true
    local state={ammo=g.ammo,reloadEnd=0,nextShot=1,Haste=1}
    assert(not Combat.reload(g,state,1))
    assert(not Combat.canShoot(state.ammo,0,state.nextShot,.99))
    assert(Combat.canShoot(state.ammo,0,state.nextShot,1))
    state.ammo=0
    assert(Combat.reload(g,state,1))
    assert(not Combat.reload(g,state,1.1))
    assert(state.reloadEnd>1 and state.reloadEnd<1+g.reload)
    assert(not Combat.canShoot(5,state.reloadEnd,0,1))
    assert(Combat.damage(g,1,true,false)>Combat.damage(g,1,false,false))
    assert(Combat.damage(g,0,false,true)<g.damage)
end
assert(#tiers==5)
assert(Combat.assistScore(58,0,30,390,true,false))
assert(not Combat.assistScore(58,0,30,390,false,false))
assert(not Combat.assistScore(0,0,-1,390,true,false))
assert(Combat.assistScore(0,0,20,390,true,true)<Combat.assistScore(0,0,20,390,true,false))
local state={choices=3,Power=0}
assert(not Combat.upgrade(C,state,"Other"))
for i=1,3 do assert(Combat.upgrade(C,state,"Power") and state.Power==i) end
assert(not Combat.upgrade(C,state,"Power") and state.choices==0)
assert(C.purchase(points.Starter,0,0,"Pistol",true)==0)
assert(not C.purchase(points.Vault,3,1000,"Carbine",true))
assert(not C.purchase(points.Vault,4,299,"Carbine",true))
assert(C.purchase(points.Vault,4,300,"Carbine",true)==0)
assert(not C.purchase(points.Aid,1,40,"SMG",true))
assert(C.purchase(points.Aid,1,40,"SMG",false)==10)
assert(not C.purchase(points.Starter,1,500,"Storm",false))
for players=1,C.Capacity do
    local total,captains,earnings=0,0,0
    for i,w in C.Waves do
        local count,interval,cap=C.waveSize(i,players)
        assert(count>=w.count and interval>0 and cap<=28 and cap<=count)
        local pack=i<4 and 2 or 3
        local duration=0
        for j=1,pack do duration+=C.spawnDelay(i,j,interval) end
        assert(math.abs(duration-pack*interval)<.001)
        total+=count
        earnings+=count+w.reward
        if i==1 then assert(earnings+15>=C.Weapons.SMG.cost) end
        if i==2 then assert(earnings+15>=C.Weapons.Pulse.cost) end
        if i==5 then assert(earnings+80>=C.Weapons.Aurora.cost+C.Weapons.Pulse.cost) end
        for j=1,count do
            local typeName=C.kind(i,j)
            assert(C.Enemies[typeName])
            if typeName=="Captain" then captains+=1 end
        end
    end
    assert(captains==1)
    print(players,"players:",total,"enemies,",earnings+80,"scrap per player before defense")
end
local mission=Mission.new()
local function use(id,user,wave,clear)
    return Mission.interact(mission,points[id],user,wave,clear)
end
assert(not use("Key","A",0))
assert(not use("Relay","A",3))
assert(use("Key","A",1))
assert(not use("Part","A",1))
assert(use("Part","A",2))
assert(not Mission.drop(mission,"B"))
assert(Mission.drop(mission,"A") and mission.stage==1)
assert(use("Part","B",2))
assert(not use("Relay","A",3))
assert(use("Relay","B",3) and mission.carrier==nil)
Mission.hold(mission,8,true,C)
Mission.hold(mission,99,false,C)
assert(mission.progress==8)
Mission.hold(mission,10,true,C)
assert(mission.stage==4)
assert(not use("Pier","A",6,false))
assert(use("Pier","A",6,true))
Mission.hold(mission,29,true,C)
assert(mission.stage==5)
Mission.hold(mission,1,true,C)
assert(mission.stage==6 and mission.boarding==C.BoardSeconds)
print("All rule and route checks passed")
