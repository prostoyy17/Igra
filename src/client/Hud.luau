-- Two layers: the reticle uses camera pixels, buttons respect device cutouts.
local Tween = game:GetService("TweenService")
local Hud = {}
local scale, size, vec = UDim2.fromScale, UDim2.fromOffset, Vector2.new
local function make(class,parent,properties)
    local object = Instance.new(class)
    for key,value in properties do object[key] = value end
    object.Parent = parent
    return object
end
local function round(frame,radius)
    make("UICorner",frame,{CornerRadius=UDim.new(0,radius)})
end
local ink = Color3.fromHex("0A1927")
local white = Color3.fromHex("F0F7FC")
local mint = Color3.fromHex("71F5D8")
local yellow = Color3.fromHex("FFCF66")
local red = Color3.fromHex("FF806D")
local slate = Color3.fromHex("274154")
local pale = Color3.fromHex("AED0DB")

local function box(parent,name,x,y,w,h,color,transparency,radius)
    local frame = make("Frame",parent,{
        Name=name,Position=size(x,y),Size=size(w,h),BorderSizePixel=0,
        BackgroundColor3=color or ink,BackgroundTransparency=transparency or .09,
    })
    if radius then round(frame,radius) end
    return frame
end
local function label(parent,x,y,w,h,value,fontSize,color,left)
    local t = make("TextLabel",parent,{
        BackgroundTransparency=1,Position=size(x,y),Size=size(w,h),Text=value,
        TextColor3=color or white,TextSize=fontSize,Font=Enum.Font.GothamBold,
        TextXAlignment=left and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center,
        TextWrapped=true,TextStrokeTransparency=.82,
    })
    return t
end
local function button(parent,name,x,y,w,h,text,bg,fg)
    local b = make("TextButton",parent,{
        Name=name,Position=size(x,y),Size=size(w,h),Text=text,Font=Enum.Font.GothamBold,
        TextSize=15,TextColor3=fg or white,BackgroundColor3=bg or slate,
        BackgroundTransparency=.05,TextWrapped=true,BorderSizePixel=0,
    })
    round(b,10)
    return b
end
local function at(object,ax,ay,x,y)
    object.AnchorPoint=vec(ax,ay)
    object.Position=UDim2.new(ax,x,ay,y)
    return object
end

function Hud.new(playerGui,C)
    local h = {mint=mint,white=white,yellow=yellow,red=red,pale=pale,perks={}}
    local function layer(name,insets,order)
        return make("ScreenGui",playerGui,{
            Name=name,ScreenInsets=insets,ResetOnSpawn=false,DisplayOrder=order,
            ZIndexBehavior=Enum.ZIndexBehavior.Sibling,
        })
    end
    local world = layer("StationAim",Enum.ScreenInsets.None,2)
    local screen = layer("StationHUD",Enum.ScreenInsets.DeviceSafeInsets,3)
    h.world = world
    h.hurt = box(world,"Damage",0,0,0,0,red,1)
    h.hurt.Size = scale(1,1)
    h.sight = box(world,"Sight",0,0,0,0,ink,1)
    h.sight.Size = scale(1,1)
    local center = at(box(h.sight,"Reticle",0,0,0,0,ink,1),.5,.5,0,0)
    for _,side in {-1,1} do
        box(center,"Bar",side*10-3,-1,6,2,white,0,1)
        box(center,"Bar",-1,side*10-3,2,6,white,0,1)
    end
    box(center,"Dot",-2,-2,4,4,white,0,2)
    h.hit=label(center,12,-38,120,28,"",18,mint,true)
    h.lock=box(h.sight,"Lock",0,0,30,30,ink,1,16)
    h.lock.AnchorPoint=vec(.5,.5)
    make("UIStroke",h.lock,{Color=mint,Thickness=2,Transparency=.18})
    h.health=box(h.lock,"Health",-8,-9,46,4,ink,0,2)
    h.fill=box(h.health,"Fill",0,0,46,4,red,0,2)
    h.goal=box(h.sight,"Waypoint",0,0,68,22,ink,.22,6)
    h.goal.AnchorPoint=vec(.5,.5)
    h.goalText=label(h.goal,0,0,68,22,"",13,yellow)
    h.danger=at(label(h.sight,0,0,182,24,"",15,red),.5,.5,0,47)

    local root=box(screen,"SafeArea",0,0,0,0,ink,1)
    local uiScale=make("UIScale",root,{Scale=1})
    local function resize()
        local s=screen.AbsoluteSize
        local factor=math.clamp(math.min(s.X/730,s.Y/390),.65,1.25)
        uiScale.Scale=factor
        root.Size=size(s.X/factor,s.Y/factor)
        h.compact=s.X/factor<640
    end
    screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
    resize()
    h.hud=box(root,"Match",0,0,0,0,ink,1)
    h.hud.Size=scale(1,1)
    local mission=at(box(h.hud,"Mission",0,0,316,58,ink,.1,11),.5,0,0,7)
    h.wave=label(mission,10,4,296,22,"",15,mint)
    h.task=label(mission,5,25,306,28,"",14,yellow)
    h.boss=box(mission,"Captain",32,55,252,5,ink,.1,3)
    h.bossFill=box(h.boss,"Bar",0,0,252,5,red,0,3)
    h.note=at(label(root,0,0,470,34,"",15,white),.5,0,0,69)
    h.note.TextStrokeTransparency=.32
    h.stats=at(box(h.hud,"Status",0,0,186,55,ink,.09,10),0,0,12,63)
    h.hp=label(h.stats,10,3,85,19,"",15,white,true)
    h.scrap=label(h.stats,93,3,84,19,"",14,yellow)
    local bar=box(h.stats,"Health",10,24,166,6,slate,0,4)
    h.hpBar=box(bar,"Value",0,0,166,6,mint,0,4)
    h.zone=label(h.stats,10,32,168,20,"",12,pale,true)
    h.radar=at(box(h.hud,"Radar",0,0,92,92,ink,.22,46),1,0,-14,60)
    make("UIStroke",h.radar,{Thickness=1,Color=pale,Transparency=.62})
    box(h.radar,"Axis",45,3,1,86,pale,.82)
    box(h.radar,"Axis",3,45,86,1,pale,.82)
    label(h.radar,36,34,20,22,"▲",16,white)
    local dots={}
    local n=0
    function h.beginRadar() n=0 end
    function h.dot(px,pz,tint,diameter)
        n+=1
        if not dots[n] then
            dots[n]=box(h.radar,"Blip",0,0,6,6,tint,0,5)
            dots[n].AnchorPoint=vec(.5,.5)
        end
        local dot=dots[n]
        dot.Visible=true
        dot.Size=size(diameter,diameter)
        dot.Position=size(46+px,46+pz)
        dot.BackgroundColor3=tint
    end
    function h.endRadar()
        for j=n+1,#dots do dots[j].Visible=false end
    end

    h.weapon=at(button(h.hud,"Reload",0,0,214,54,"",ink,white),.5,1,0,-10)
    h.gunName=label(h.weapon,4,3,206,21,"",14,white)
    h.ammo=label(h.weapon,5,23,204,26,"",16,white)
    h.use=at(button(h.hud,"Use",0,0,225,45,"",yellow,ink),.5,1,0,-71)
    h.fire=at(button(h.hud,"Fire",0,0,88,88,"ОГОНЬ",mint,ink),1,1,-37,-42)
    round(h.fire,44)
    h.fire.BackgroundTransparency=.18
    h.toggle=at(button(h.hud,"Assist",0,0,100,36,"АВТО",slate,mint),1,1,-31,-141)
    h.aim=at(button(h.hud,"Aim",0,0,67,44,"ЗУМ",slate,white),1,1,-137,-61)
    h.help=at(label(h.hud,0,0,560,25,"",14,white),.5,1,0,-125)
    h.help.TextStrokeTransparency=.35
    h.offer=at(box(h.hud,"Perks",0,0,386,66,ink,.05,12),.5,0,0,104)
    label(h.offer,6,3,374,17,"ВЫБЕРИ УСИЛЕНИЕ",12,mint)
    for i,key in C.PerkOrder do
        h.perks[key]=button(h.offer,key,8+(i-1)*125,24,120,35,C.Perks[key].label,slate,white)
        h.perks[key].TextSize=13
    end

    h.openMap=button(h.radar,"Map",0,0,92,92,"",ink)
    h.openMap.BackgroundTransparency=1
    h.mapLabel=label(h.openMap,2,65,88,18,"КАРТА",11,white)
    h.mapLabel.TextStrokeTransparency=.15
    h.chart=at(box(h.hud,"Island",0,0,602,332,ink,0,14),.5,.5,0,0)
    h.chart.Visible=false
    local chartScale=make("UIScale",h.chart,{Scale=1})
    local function fitChart()
        local s=screen.AbsoluteSize
        chartScale.Scale=math.clamp(math.min(s.X/610,s.Y/346)/uiScale.Scale,.45,1)
    end
    screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitChart)
    fitChart()
    local coast=box(h.chart,"Plan",12,16,350,300,Color3.fromHex("254754"),0,10)
    local function tile(x,z,w,d,color)
        local part=box(coast,"Site",0,0,w,d,color,0)
        part.AnchorPoint=vec(.5,.5)
        part.Position=size(175+x,150+z)
        return part
    end
    tile(0,0,312,264,Color3.fromHex("49606B"))
    tile(0,0,30,255,slate)
    tile(0,0,305,28,slate)
    for _,b in C.Buildings do tile(b.x,b.z,b.w,b.d,ink) end
    for _,v in C.Containers do tile(v[1],v[2],v[3],v[4],Color3.fromHex("32414B")) end
    for _,site in {{"ПОСТ",-105,73},{"СКЛАД",-99,-90},{"РАДИО",96,-91},{"ДОК",50,96},{"СТАРТ",0,63}} do
        label(coast,175+site[2]-36,150+site[3]-9,72,18,site[1],10,pale)
    end
    h.racks={}
    local index=0
    for _,point in C.Points do
        if point.item then
            index+=1
            local color=Color3.fromHex(C.Rarity[C.Weapons[point.item].tier].color)
            local icon=tile(point.x,point.z,18,18,color)
            round(icon,9)
            label(icon,0,0,18,18,tostring(index),12,ink)
            local pick=button(h.chart,point.id,374,45+30*(index-1),216,27,"",slate,color)
            pick.TextSize=13
            h.racks[point.id]={button=pick,index=index,color=color}
        elseif point.heal then
            label(coast,175+point.x-8,150+point.z-10,16,20,"+",19,mint)
        end
    end
    h.you=label(coast,0,0,20,20,"▲",17,white)
    h.marker=label(coast,0,0,22,22,"◇",22,yellow)
    h.balance=label(h.chart,374,8,162,31,"",15,mint,true)
    h.closeMap=button(h.chart,"Close",543,7,47,32,"✕",slate,white)
    h.clearPin=button(h.chart,"Objective",374,289,216,30,"К заданию",yellow,ink)
    label(coast,0,279,350,21,"▲ Ты     ◇ Цель     + Аптечка     •     Матч идёт",12,white)

    h.panel=at(box(root,"Briefing",0,0,430,250,ink,.04,16),.5,.5,0,10)
    make("UIStroke",h.panel,{Thickness=1,Color=mint,Transparency=.5})
    h.overline=label(h.panel,15,17,400,23,"",13,mint)
    h.title=label(h.panel,10,42,410,44,"НОЧНАЯ СТАНЦИЯ",30,white)
    h.summary=label(h.panel,17,90,396,67,"",16,pale)
    h.start=button(h.panel,"Play",20,175,242,53,"В БОЙ",mint,ink)
    h.invite=button(h.panel,"Invite",270,175,140,53,"ПОЗВАТЬ",slate,white)
    h.wait=label(h.panel,14,172,402,48,"",18,yellow)
    h.hud.Visible=false
    h.sight.Visible=false
    h.panel.Visible=false

    local toastUntil,hitEnd=0,0
    function h.toast(text)
        h.note.Text=text
        toastUntil=os.clock()+2.65
    end
    function h.confirm(amount,kills)
        h.hit.TextColor3=kills>0 and yellow or mint
        h.hit.Text=(kills>0 and "✕  " or "")..amount
        hitEnd=os.clock()+.32
    end
    function h.update(now)
        h.note.Visible=now<toastUntil
        h.hit.Visible=now<hitEnd
        h.hit.Position=size(16,-42+math.max(0,hitEnd-now)*36)
        h.stats.Position=size(12,h.compact and 112 or 63)
        h.radar.Position=UDim2.new(1,-14,0,h.compact and 104 or 60)
    end
    function h.damage()
        h.hurt.BackgroundTransparency=.78
        Tween:Create(h.hurt,TweenInfo.new(.36),{BackgroundTransparency=1}):Play()
    end
    function h.tag(part,text,color,range)
        local sign=make("BillboardGui",playerGui,{
            Name="Beacon",Size=size(148,38),Adornee=part,StudsOffsetWorldSpace=Vector3.new(0,5.6,0),
            MaxDistance=range,AlwaysOnTop=false,LightInfluence=0,ResetOnSpawn=false,
        })
        local l=label(sign,0,0,148,38,text,13,color)
        l.TextStrokeTransparency=.25
        return sign,l
    end
    return h
end
return Hud
