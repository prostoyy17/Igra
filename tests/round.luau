-- Drive the compiled server sources through deterministic sessions without Studio.
-- This harness models the network boundary and simplified line hits in open space.
-- It does not emulate Roblox physics, client control, replication or latency.
local r=require("@lune/roblox")
local fs=require("@lune/fs")
local luau=require("@lune/luau")
local process=require("@lune/process")
local place=r.deserializePlace(fs.readFile(process.args[1] or "Igra.rbxl"))
local C=require("../src/shared/PrototypeConfig")
local function signal()
    local s={}
    function s:Connect(fn) self.call=fn end
    s.Once=s.Connect
    return s
end
local methods={}
local meta={}
function meta.__index(o,key)
    if key=="Position" then return o.CFrame.Position end
    if key=="Parent" then return o.parent end
    if methods[key] then return methods[key] end
    for _,child in o.children do if child.Name==key then return child end end
    return nil
end
function meta.__newindex(o,key,v)
    if key=="Parent" then
        if o.parent then table.remove(o.parent.children,table.find(o.parent.children,o)) end
        if v then table.insert(v.children,o) end
        rawset(o,"parent",v)
    else
        rawset(o,key,v)
    end
end
local function create(class,name,parent)
    local o=setmetatable({children={},attributes={},ClassName=class,Name=name or class},meta)
    o.Parent=parent
    if class=="RemoteEvent" then o.OnServerEvent=signal() end
    return o
end
function methods:GetChildren() return self.children end
methods.GetPlayers=methods.GetChildren
function methods:WaitForChild(name) return assert(self[name],name) end
function methods:FindFirstChild(name) return self[name] end
function methods:FindFirstChildOfClass(class) return self[class] end
function methods:SetAttribute(key,value) self.attributes[key]=value end
function methods:GetAttribute(key) return self.attributes[key] end
function methods:Destroy() self.Parent=nil end
function methods:ClearAllChildren() table.clear(self.children) end
function methods:FireAllClients() end
function methods:FireClient() end
function methods:AddItem() end
function methods:TakeDamage(n)
    if self.Health<=0 then return end
    self.Health=math.max(0,self.Health-n)
    if self.Health<=0 then self.Died.call() end
end
function methods:PivotTo(cf)
    self.HumanoidRootPart.CFrame=cf
    self.Head.CFrame=cf+r.Vector3.yAxis*1.5
    self.UpperTorso.CFrame=cf
end
function methods:LoadCharacterAsync()
    self.Character=create("Model")
    local h=create("Humanoid","Humanoid",self.Character)
    h.Health,h.Died=100,signal()
    for _,name in {"Head","HumanoidRootPart","UpperTorso"} do
        create("Part",name,self.Character)
    end
    self.Character:PivotTo(r.CFrame.new(0,3,48))
end
function methods:Raycast(origin,dir,params)
    if params.FilterType==r.Enum.RaycastFilterType.Include then return nil end
    local best,result=dir.Magnitude,nil
    for _,mob in self.Zombies.children do
        if table.find(params.FilterDescendantsInstances,mob) then continue end
        local delta=mob.Body.Position-origin
        local proj=dir.Unit:Dot(delta)
        if proj>0 and proj<best and (delta-dir.Unit*proj).Magnitude<1.2 then
            best=proj
            result={Position=mob.Body.Position,Instance=mob.Body}
        end
    end
    return result
end

local function simulate(team,lose)
    local now=100
    local game=create("DataModel")
    local players=create("Players","Players",game)
    players.PlayerAdded=signal()
    players.PlayerRemoving=signal()
    local storage=create("ReplicatedStorage","ReplicatedStorage",game)
    local world=create("Workspace","Workspace",game)
    local map=create("Folder","Night Station",world)
    create("Folder","Blocks",map)
    create("Debris","Debris",game)
    function game:GetService(key) return self[key] end
    local env={
        os={clock=function() return now end},workspace=world,game=game,Instance={new=create},
        Enum=r.Enum,Color3=r.Color3,Vector3=r.Vector3,CFrame=r.CFrame,RaycastParams={new=function() return {} end},
        task={wait=coroutine.yield,spawn=function(fn) fn() end},
        require=function(module) return assert(module,"missing module") end,
    }
    local server=place:GetService("ServerScriptService")
    local function compile(script)
        return luau.load(script.Source,{debugName=script.Name,environment=env})
    end
    storage.PrototypeConfig=C
    storage.Combat=require("../src/shared/Combat")
    local modules={Navigation=require("../src/server/Navigation"),Mission=require("../src/server/Mission")}
    modules.Zombie=compile(server.Zombie)()
    modules.Weapons=compile(server.Weapons)()
    env.script={Parent=modules}
    local session=coroutine.create(compile(server.Prototype))
    local function advance(dt)
        now+=dt
        local ok,result=coroutine.resume(session)
        if not ok then error(debug.traceback(session,tostring(result))) end
        assert(type(result)=="number","server stopped")
    end
    advance(.1)
    local state=storage.NightShift
    local function attr(key) return state:GetAttribute(key) end
    local function send(p,verb,arg) state.Action.OnServerEvent.call(p,verb,arg) end
    local function add()
        local name="Tester"..(#players.children+1)
        local p=create("Player",name,players)
        p.DisplayName=name
        players.PlayerAdded.call(p)
        return p
    end
    local party={}
    for _=1,team do table.insert(party,add()) end
    local lead=party[1]
    assert(attr("Phase")=="Lobby" and attr("Team")==team)
    send(lead,"Start")
    assert(attr("Phase")=="Ready")
    advance(.2)
    for _,p in party do
        send(p,"Use","Starter")
        assert(p:GetAttribute("Weapon")=="Carbine")
    end
    local backup,soloDown,seenBoss=false,false,false
    local waves=0
    for _=1,10000 do
        advance(.1)
        local phase,wave,stage=attr("Phase"),attr("Wave"),attr("Stage")
        waves=math.max(waves,wave)
        if phase=="End" then break end
        if phase=="Wave" and not backup then
            backup=add()
            assert(backup:GetAttribute("Queued"))
            if lose or team==1 then lead.Character.Humanoid:TakeDamage(200) end
        end
        if lose then
            if wave>0 and not lead:GetAttribute("Down") then lead.Character.Humanoid:TakeDamage(200) end
            continue
        end
        if team==1 and wave==1 and lead:GetAttribute("Down") then
            soloDown=true
            continue
        end
        if attr("BossHP") and attr("BossHP")>0 then seenBoss=true end
        for _,p in party do
            if p:GetAttribute("Escaped") then continue end
            local function move(x,z)
                p.Character:PivotTo(r.CFrame.new(x,3,z))
            end
            if stage==0 and wave>=1 then
                move(-91,46)
                send(p,"Use","Key")
            elseif stage==1 and wave>=2 then
                move(-98,-62)
                send(p,"Use","Part")
            elseif stage==2 and wave>=3 then
                move(92,-60)
                send(p,"Use","Relay")
            elseif stage==4 and phase=="Escape" then
                move(98,89)
                send(p,"Use","Pier")
            elseif stage==6 then
                move(98,122)
            elseif p:GetAttribute("Choices")>0 then
                send(p,"Perk","Power")
            elseif stage==4 and p:GetAttribute("Scrap")>=300 and p:GetAttribute("Weapon")~="Aurora" then
                move(111,-53)
                send(p,"Use","Vault")
            end
            local target=world.Zombies.children[1]
            if target then send(p,"Fire",target.Body.Position) end
        end
    end
    assert(attr("Phase")=="End","stalled at "..attr("Phase").." stage "..attr("Stage"))
    assert(attr("Survived")==not lose)
    if not lose then
        assert(waves==6 and seenBoss and (team>1 or soloDown))
        for _,p in party do
            assert(p:GetAttribute("Weapon")=="Aurora" and p:GetAttribute("Escaped"))
        end
    end
    advance(10)
    assert(attr("Phase")=="Lobby" and not backup:GetAttribute("Queued"))
    assert(attr("Wave")==0 and attr("Stage")==0 and #world.Zombies.children==0)
    print("Server session OK:",team,"player(s),",lose and "defeat" or "evacuation","and reset")
end
math.randomseed(37)
simulate(1,true)
simulate(1,false)
simulate(5,false)
