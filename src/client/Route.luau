local Route={}
local Players=game:GetService("Players")
local localPlayer=Players.LocalPlayer

function Route.new(C,state,map,enemies,h,control,walls)
    local stages,positions,markers={},{},{}
    local tint={}
    for _,point in C.Points do
        if point.stage then stages[point.stage]=point end
        positions[point.id]=Vector3.new(point.x,3,point.z)
        local gun=C.Weapons[point.item]
        local color=gun and Color3.fromHex(C.Rarity[gun.tier].color) or (point.heal and h.mint or h.yellow)
        tint[point.id]=color
        local title=gun and gun.name or point.label
        local tag,text=h.tag(map.Stations:WaitForChild(point.id),title,color,gun and 48 or 36)
        markers[point.id]={tag=tag,text=text,title=title}
    end
    local goal
    local route={}
    function route.clear()
        for _,m in markers do m.tag.Enabled=false end
    end
    local function attr(key) return state:GetAttribute(key) or 0 end
    function route.update(phase,root,hum,weapon)
        local stage=attr("Stage")
        local wave=attr("Wave")
        local target=stages[stage]
        local current=C.Weapons[weapon]
        local pinned
        local cash=localPlayer:GetAttribute("Scrap") or 0
        local pos=root.Position
        local forward=control.horizontal.LookVector
        local right=control.horizontal.RightVector
        local function radar(p,color,diameter)
            local d=p-pos
            local factor=41/math.max(d.Magnitude,95)
            h.dot(d:Dot(right)*factor,-d:Dot(forward)*factor,color,diameter)
        end
        local prompt,argument,method
        local best=math.huge
        local function offer(label,arg,priority,action)
            if priority>=best then return end
            best=priority
            prompt,argument,method=label,arg,action or "Use"
        end
        local upgrade,upgradeDistance=nil,math.huge
        h.beginRadar()
        h.balance.Text=cash.." лома • Оружие"
        h.mapLabel.Text=control.touch and "КАРТА" or "M   КАРТА"
        h.you.Position=UDim2.fromOffset(165+pos.X,140+pos.Z)
        h.you.Rotation=math.deg(math.atan2(forward.X,-forward.Z))
        for _,point in C.Points do
            local p=positions[point.id]
            local m=markers[point.id]
            local gap=(p-pos).Magnitude
            local gun=C.Weapons[point.item]
            local locked=stage<(point.unlock or 0)
            local title=m.title
            if gun then
                local cost=gun.cost==0 and "Бесплатно" or gun.cost.." лома"
                local tier=C.Rarity[gun.tier].name
                local rack=h.racks[point.id]
                local owned=weapon==point.item or gun.tier<current.tier
                local statusLabel=locked and (point.unlock==1 and "Ключ" or point.unlock==3 and "Вышка" or "Связь") or gun.cost
                if owned then statusLabel=weapon==point.item and "В руках" or "Ниже" end
                rack.button.Text=rack.index.."   "..gun.name:match("^(.-) •").."   /   "..statusLabel
                rack.button.TextColor3=(owned or locked) and h.pale or rack.color
                rack.button.Active=not owned and not locked
                if point.id==control.pin then
                    if owned or locked then control.pin=nil else pinned=point end
                end
                local status=locked and (point.unlock==1 and "Нужен ключ" or point.unlock==3 and "Нужна вышка" or "Нужна связь") or cost
                m.text.Text=title.."\n"..tier.." • "..status
                m.tag.Enabled=gun.tier>=current.tier and weapon~=point.item
                title=locked and status or (gun.name.."  •  "..cost)
                if not locked and gun.cost<=cash and gun.tier>current.tier then
                    radar(p,tint[point.id],6)
                    if gap<upgradeDistance then upgrade,upgradeDistance=point,gap end
                end
            elseif point.heal then
                m.tag.Enabled=hum.Health<hum.MaxHealth
                title=title.." • "..point.cost
                m.text.Text=title
                if hum.Health<=hum.MaxHealth*.6 then radar(p,h.mint,6) end
            else
                m.tag.Enabled=target==point
            end
            if m.tag.Enabled and gap<=C.UseDistance and not workspace:Raycast(pos,p-pos,walls) then
                offer(title,point.id,gap-(point.stage and 15 or 0))
            end
        end

        local taskText
        if phase=="Ready" or (wave==1 and weapon=="Pistol" and (pos-positions.Starter).Magnitude<23) then
            taskText=weapon=="Pistol" and "Забери бесплатный карабин" or "Первая волна со стороны дороги"
            goal=weapon=="Pistol" and positions.Starter or nil
        elseif target then
            goal=positions[target.id]
            taskText=target.label
            if wave<target.wave then taskText=taskText.." • с волны "..target.wave end
            if stage==2 and state:GetAttribute("Carrier")~=localPlayer.DisplayName then
                taskText="Сопровождай • "..(state:GetAttribute("Carrier") or "")
            end
            if stage==4 and phase~="Escape" then
                taskText="Связь есть • отбей все волны"
                goal=nil
            end
        elseif stage==3 or stage==5 then
            goal=stage==3 and positions.Relay or positions.Pier
            local time=(stage==3 and C.RadioSeconds or C.PierSeconds)-attr("Progress")
            taskText=((pos-goal).Magnitude<=14 and "Держи круг" or "Вернись в круг").." • "..time.." с"
        else
            goal=Vector3.new(98,3,122)
            taskText="Зайди в зелёный круг у воды"
        end
        if phase=="Break" and upgrade and (not goal or (target and target.wave>wave)) then
            goal=positions[upgrade.id]
            taskText="Оружие рядом • "..C.Weapons[upgrade.item].name
        end
        if pinned and stage<5 and phase~="Ready" then
            goal=positions[pinned.id]
            taskText=C.Weapons[pinned.item].name.." • "..C.Weapons[pinned.item].cost.." лома"
        end
        for _,p in Players:GetPlayers() do
            if p==localPlayer or p:GetAttribute("Queued") or p:GetAttribute("Escaped") then continue end
            local down=p:GetAttribute("Down")
            local other=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
            if down then
                if (down-pos).Magnitude<=10 and not workspace:Raycast(pos,down-pos,walls) then
                    offer("Спасти "..p.DisplayName,p,-30,"Revive")
                end
                if stage<6 and (not goal or (down-pos).Magnitude<(goal-pos).Magnitude or (down-pos).Magnitude<24) then
                    taskText="Помоги • "..p.DisplayName
                    goal=down
                end
                radar(down,h.yellow,9)
            elseif other then
                radar(other.Position,h.mint,6)
            end
        end
        local alert,bestDistance="",35
        for _,z in enemies:GetChildren() do
            local body=z:FindFirstChild("Body")
            if not body then continue end
            radar(body.Position,h.red,z.Name=="Captain" and 10 or 5)
            local d=body.Position-pos
            if d.Magnitude<bestDistance and d:Dot(forward)<0 then
                bestDistance=d.Magnitude
                alert=d:Dot(right)>0 and "Сзади справа  ›" or "‹  Сзади слева"
            end
        end
        h.marker.Visible=goal~=nil
        if goal then
            radar(goal,h.yellow,8)
            h.marker.Position=UDim2.fromOffset(164+goal.X,139+goal.Z)
        end
        h.endRadar()
        h.danger.Text=alert
        h.task.Text=taskText
        control.interaction,control.subject=method,argument
        h.use.Visible=prompt~=nil
        h.use.Text=(control.touch and "" or control.pad and "Y  " or "E  ")..(prompt or "")
    end

    function route.project(camera,pos)
        h.goal.Visible=goal~=nil and (goal-pos).Magnitude>9
        if not h.goal.Visible then return end
        local delta=goal-pos
        local v=camera.ViewportSize
        local p=camera:WorldToViewportPoint(goal+Vector3.yAxis*5)
        local x,y=p.X,p.Y
        local left,right=56,v.X-56
        local arrow=""
        if p.Z<0 or x<left or x>right then
            local east=delta:Dot(control.horizontal.RightVector)>0
            x,y=east and right or left,v.Y*.5
            arrow=east and "  ›" or "‹  "
        end
        local dist=math.floor(delta.Magnitude).." ед."
        h.goalText.Text=arrow=="‹  " and arrow..dist or dist..arrow
        if math.abs(x-v.X/2)<55 and math.abs(y-v.Y/2)<44 then y=v.Y/2-53 end
        h.goal.Position=UDim2.fromOffset(x,math.clamp(y,math.min(84,v.Y*.3),math.max(90,v.Y-95)))
    end
    return route
end
return Route
