-- Construct the real GUI classes and check the route and context prompts,
-- without simulating rendering or OS-level touch input.
local r=require("@lune/roblox")
local fs=require("@lune/fs")
local luau=require("@lune/luau")
local process=require("@lune/process")
local C=require("../src/shared/PrototypeConfig")
local place=r.deserializePlace(fs.readFile(process.args[1] or "Igra.rbxl"))
local client=place:GetService("StarterPlayer").StarterPlayerScripts
local function noop() end
r.implementMethod("Instance","GetPropertyChangedSignal",function() return {Connect=noop} end)
r.implementMethod("Instance","WaitForChild",function(o,name) return o:FindFirstChild(name) end)
local viewport=r.Vector2.new(724,375)
local function new(kind)
    local instance=r.Instance.new(kind)
    if kind=="ScreenGui" then instance.AbsoluteSize=viewport end
    return instance
end
local player=new("Player")
player.DisplayName="Tester"
local game={}
function game:GetService(name)
    if name=="Players" then return {LocalPlayer=player,GetPlayers=function() return {player} end} end
    return {}
end
local env={game=game,Instance={new=new},Vector2=r.Vector2,Vector3=r.Vector3,Color3=r.Color3,
    Enum=r.Enum,UDim=r.UDim,UDim2=r.UDim2,workspace={Raycast=noop}}
local function load(module)
    return luau.load(module.Source,{environment=env,debugName=module.Name})()
end
local Hud,Route=load(client.Hud),load(client.Route)
local gui=new("PlayerGui")
local map=place:GetService("Workspace")["Night Station"]
local state=new("Folder")
local enemies=new("Folder")
local control={horizontal=r.CFrame.new(),touch=true}
local h=Hud.new(gui,C)
local route=Route.new(C,state,map,enemies,h,control,{})
local root={Position=r.Vector3.new(0,3,48)}
local humanoid={Health=100,MaxHealth=100}
state:SetAttribute("Stage",0)
state:SetAttribute("Wave",0)
route.update("Ready",root,humanoid,"Pistol")
assert(h.use.Visible and control.subject=="Starter")
assert(h.use.Text:find("карабин"))
state:SetAttribute("Wave",1)
root.Position=r.Vector3.new(-91,3,46)
control.touch=false
route.update("Wave",root,humanoid,"Carbine")
assert(h.use.Text=="E  Взять ключ")
state:SetAttribute("Stage",3)
root.Position=r.Vector3.new(92,3,-60)
route.update("Wave",root,humanoid,"Carbine")
assert(h.task.Text:find("18 с"))
control.pin="Tower"
route.update("Wave",root,humanoid,"Carbine")
assert(h.task.Text:find("Шторм") and h.marker.Visible)
assert(h.racks.Vault.button.Text:find("Связь"))
route.update("Wave",root,humanoid,"Storm")
assert(control.pin==nil)
state:SetAttribute("Stage",6)
route.update("Board",root,humanoid,"Carbine")
assert(h.task.Text:find("круг"))
h.confirm(18,1)
h.update(0)
assert(h.hit.Visible)
print("HUD construction, prompts and route OK")

-- Check that phone assistance is wider, preserves direct aim, and respects cover.
local combat=require("../src/shared/Combat")
game.ReplicatedStorage={WaitForChild=function() return combat end}
env.require=function(x) return x end
local controller=load(client.Controller)
local camera={ViewportSize=viewport,CFrame=r.CFrame.new()}
local vec=r.Vector3.new
function camera:ViewportPointToRay()
    return {Origin=vec(0,0,0),Direction=vec(0,0,-1)}
end
function camera:WorldToViewportPoint(p)
    return vec(viewport.X/2+50,viewport.Y/2,-p.Z),true
end
local body={Position=vec(4,0,-40)}
local mob={FindFirstChild=function() return body end}
local group={GetChildren=function() return {mob} end}
mob.Parent=group
body.Parent=mob
local function acquire(touch)
    return controller.acquire(camera,vec(0,0,0),nil,touch,group,"walls","rays",C.Range)
end
assert(acquire(true)==mob and acquire(false)==nil)
env.workspace.Raycast=function(_,_,_,filter)
    if filter=="walls" then return {} end
    return nil
end
assert(acquire(true)==nil)
env.workspace.Raycast=function(_,_,_,filter)
    if filter=="rays" then return {Instance=body,Position=vec(4,1,-40)} end
    return nil
end
local target,aim=acquire(false)
assert(target==mob and aim.Y==1)
print("Touch assist, cover and direct aim OK")
