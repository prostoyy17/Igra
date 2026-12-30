local Input=game:GetService("UserInputService")
local Gui=game:GetService("GuiService")
local Combat=require(game.ReplicatedStorage:WaitForChild("Combat"))
local Controller={}

function Controller.new(h,C,action)
    local touch=Input.TouchEnabled and not Input.MouseEnabled
    local auto=touch
    local pad=false
    local held,zoom=false,false
    local finger,trigger,last
    local stick=Vector2.zero
    local yaw,pitch=0,-.105
    local focused=true
    local c={running=false,zoom=false,auto=auto,touch=touch,pad=pad}
    local function clear()
        finger,trigger=nil,nil
        stick=Vector2.zero
        held,zoom=false,false
        c.zoom=false
    end
    local function showMap(show)
        clear()
        h.chart.Visible=show
    end
    h.openMap.Activated:Connect(function() showMap(true) end)
    h.closeMap.Activated:Connect(function() showMap(false) end)
    h.clearPin.Activated:Connect(function()
        c.pin=nil
        showMap(false)
    end)
    for id,entry in h.racks do
        entry.button.Activated:Connect(function()
            c.pin=id
            showMap(false)
        end)
    end
    local function toggle()
        auto=not auto
        c.auto=auto
        h.toast(auto and "Автоогонь включён" or "Ручной огонь • удерживай для серии")
    end
    local function reload()
        if c.running then action:FireServer("Reload") end
    end
    local function interact()
        if c.running and c.interaction then action:FireServer(c.interaction,c.subject) end
    end
    h.toggle.Activated:Connect(toggle)
    h.weapon.Activated:Connect(reload)
    h.aim.Activated:Connect(function() zoom=not zoom end)
    h.use.Activated:Connect(interact)
    h.fire.InputBegan:Connect(function(i)
        if i.UserInputType==Enum.UserInputType.Touch then
            trigger=i
            finger=i
            last=i.Position
        end
    end)
    for key,b in h.perks do
        b.Activated:Connect(function() action:FireServer("Perk",key) end)
    end
    local K=Enum.KeyCode
    local T=Enum.UserInputType
    local perks={[K.One]=1,[K.Two]=2,[K.Three]=3,[K.DPadLeft]=1,[K.DPadUp]=2,[K.DPadRight]=3}
    Input.InputBegan:Connect(function(i,processed)
        if processed or Gui.MenuIsOpen or Input:GetFocusedTextBox() then return end
        local key=i.KeyCode
        if (key==K.Return or key==K.ButtonA) and h.start.Visible and h.panel.Visible then
            action:FireServer("Start")
        end
        if key==K.M and h.hud.Visible then
            showMap(not h.chart.Visible)
            return
        end
        if not c.running or h.chart.Visible then return end
        if i.UserInputType==T.Touch and i.Position.X>=workspace.CurrentCamera.ViewportSize.X*.42 and not finger then
            finger=i
            last=i.Position
        elseif i.UserInputType==T.MouseButton1 or key==K.ButtonR2 then
            held=true
        elseif i.UserInputType==T.MouseButton2 or key==K.ButtonL2 then
            zoom=true
        elseif key==K.E or key==K.ButtonY then
            interact()
        elseif key==K.R or key==K.ButtonX then
            reload()
        elseif key==K.T or key==K.ButtonB then
            toggle()
        elseif perks[key] then
            action:FireServer("Perk",C.PerkOrder[perks[key]])
        end
    end)
    local function rotate(x,y)
        local sensitivity=zoom and .58 or 1
        yaw-=x*sensitivity
        pitch=math.clamp(pitch-y*sensitivity,-.93,.69)
    end
    Input.InputChanged:Connect(function(i)
        if not c.running then return end
        if i==finger then
            local delta=i.Position-last
            last=i.Position
            local speed=3.4/math.max(420,workspace.CurrentCamera.ViewportSize.X)
            rotate(delta.X*speed,delta.Y*speed)
        elseif i.KeyCode==K.Thumbstick2 then
            stick=Vector2.new(i.Position.X,-i.Position.Y)
        end
    end)
    Input.InputEnded:Connect(function(i)
        if i==finger then finger=nil end
        if i==trigger then trigger=nil end
        if i.UserInputType==T.MouseButton1 or i.KeyCode==K.ButtonR2 then held=false end
        if i.UserInputType==T.MouseButton2 or i.KeyCode==K.ButtonL2 then zoom=false end
    end)
    Input.LastInputTypeChanged:Connect(function(kind)
        local isPad=kind.Name:match("^Gamepad")~=nil
        if kind~=T.Touch and kind~=T.Keyboard and kind~=T.MouseButton1 and not isPad then return end
        pad=isPad
        if touch~=(kind==T.Touch) then
            touch=kind==T.Touch
            auto=touch
        end
        c.touch,c.auto,c.pad=touch,auto,pad
    end)
    Input.WindowFocusReleased:Connect(function()
        focused=false
        clear()
    end)
    Input.WindowFocused:Connect(function() focused=true end)
    Gui.MenuOpened:Connect(clear)
    function c.frame(running,dt)
        if not running then h.chart.Visible=false end
        local enabled=running and not h.chart.Visible and focused and not Gui.MenuIsOpen and not Input:GetFocusedTextBox()
        if not enabled then clear() end
        c.running=enabled
        local mouse=enabled and not touch and not pad
        Input.MouseBehavior=mouse and Enum.MouseBehavior.LockCenter or Enum.MouseBehavior.Default
        Input.MouseIconEnabled=not mouse
        if mouse then
            local delta=Input:GetMouseDelta()
            rotate(delta.X*.0033,delta.Y*.0033)
        elseif enabled and stick.Magnitude>.13 then
            rotate(stick.X*dt*3.4,stick.Y*dt*2.25)
        end
        c.zoom=zoom
        c.shooting=enabled and (held or trigger~=nil)
        c.rotation=CFrame.fromOrientation(pitch,yaw,0)
        c.horizontal=CFrame.Angles(0,yaw,0)
    end
    function c.reset()
        yaw,pitch=0,-.105
        clear()
    end
    return c
end

-- Direct shots retain exact head aim. For assists require two unobstructed
-- lines, one from the shoulder camera and one from the shooter's head.
function Controller.acquire(camera,head,locked,assist,enemies,walls,rays,range)
    local viewport=camera.ViewportSize
    local center=viewport*.5
    local from=camera.CFrame.Position
    local ray=camera:ViewportPointToRay(center.X,center.Y)
    local hit=workspace:Raycast(ray.Origin,ray.Direction*range,rays)
    local free=hit and hit.Position or ray.Origin+ray.Direction*range
    if hit and hit.Instance.Parent and hit.Instance.Parent.Parent==enemies
        and not workspace:Raycast(head,free-head,walls) then
        return hit.Instance.Parent,free
    end
    local best,body,score
    for _,model in enemies:GetChildren() do
        local b=model:FindFirstChild("Body")
        if not b or (b.Position-head).Magnitude>range then continue end
        local aim=b.Position+Vector3.yAxis*.35
        local projected,visible=camera:WorldToViewportPoint(aim)
        if not visible then continue end
        local rank=Combat.assistScore(projected.X-center.X,projected.Y-center.Y,projected.Z,viewport.Y,assist,locked==model)
        if not rank or (score and rank>=score) then continue end
        if workspace:Raycast(from,aim-from,walls) or workspace:Raycast(head,aim-head,walls) then continue end
        best,body,score=model,b,rank
    end
    return best,body and body.Position+Vector3.yAxis*.35 or free
end

return Controller
