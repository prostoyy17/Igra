-- Run with Lune from the project root. Build the editable scenery into the place.
local r = require("@lune/roblox")
local fs = require("@lune/fs")
local config = require("../src/shared/PrototypeConfig")
local new, rgb, mat = r.Instance.new, r.Color3.fromHex, r.Enum.Material
local vec, cf, angle = r.Vector3.new, r.CFrame.new, r.CFrame.Angles
local map = new("Folder")
map.Name = "Night Station"
local function group(name)
    local folder = new("Folder")
    folder.Name = name
    folder.Parent = map
    return folder
end
local solids = group("Blocks")
local props = group("Scenery")
local markers = group("Stations")
local ground = group("Pavement")
local function block(parent, name, position, size, color, material, rotation)
    local p = new("Part")
    p.Name = name
    p.Anchored = true
    p.CanCollide = parent == solids or parent == ground
    p.CanTouch = false
    p.CanQuery = p.CanCollide
    p.CastShadow = material ~= mat.Neon
    p.CFrame = cf(position) * (rotation or cf())
    p.Size = size
    p.Color = rgb(color)
    p.Material = material or mat.Metal
    p.TopSurface = r.Enum.SurfaceType.Smooth
    p.BottomSurface = r.Enum.SurfaceType.Smooth
    p.Parent = parent
    return p
end
local function detail(name, x,y,z, w,h,d, color, material, rotation)
    return block(props, name, vec(x,y,z), vec(w,h,d), color, material, rotation)
end
local function beam(a,b,width,color)
    local p = detail("Strut",0,0,0,width,width,(a-b).Magnitude,color)
    p.CFrame = r.CFrame.lookAt((a+b)/2, b)
    return p
end
local function lamp(p, color, range, brightness)
    local light = new("PointLight")
    light.Brightness = brightness
    light.Color = rgb(color)
    light.Range = range
    light.Parent = p
end
local function sign(p, text, color, back)
    local surface = new("SurfaceGui")
    surface.Face = back and r.Enum.NormalId.Back or r.Enum.NormalId.Front
    surface.CanvasSize = r.Vector2.new(780, 120)
    surface.LightInfluence = 0
    surface.Parent = p
    local letters = new("TextLabel")
    letters.Size = r.UDim2.fromScale(.97,.85)
    letters.Position = r.UDim2.fromScale(.015,.075)
    letters.BackgroundTransparency = 1
    letters.Text = text
    letters.FontFace = r.Font.new("rbxasset://fonts/families/GothamSSm.json",r.Enum.FontWeight.Bold)
    letters.TextColor3 = rgb(color)
    letters.TextScaled = true
    letters.Parent = surface
end
local function deck(name, x,z,w,d,color,material,y)
    return block(ground,name,vec(x,y or .02,z),vec(w,.1,d),color,material)
end
block(ground,"Island",vec(0,-4,0),vec(320,8,272),"50665C",mat.Grass)
detail("Bay",0,-4.6,0,1350,1,1350,"24607A",mat.Glass)
deck("Quay",0,0,304,256,"586671",mat.Concrete)
deck("Road",0,0,30,255,"344554",mat.Asphalt,.08)
deck("Crossroad",0,0,305,28,"344554",mat.Asphalt,.09)
deck("Pier",97,99,82,60,"815D48",mat.WoodPlanks,.1)
for i=-120,120,10 do
    if math.abs(i)>14 then
        detail("Line",0,.17,i,.4,.04,5,"F3BF69")
        detail("Line",i,.17,0,5,.04,.4,"F3BF69")
    end
end
for _, side in {-1,1} do
    for i=-1,1,2 do
        detail("Edge",side*14,.18,i*71,.25,.05,112,"BACDD3")
        detail("Edge",i*83,.18,side*13,136,.05,.25,"BACDD3")
    end
    for _, row in {true,false} do
        local function border(y, height, color, parent)
            return block(parent,"Sea wall",row and vec(0,y,side*132) or vec(side*156,y,0),
                row and vec(314,height,.8) or vec(.8,height,265),color)
        end
        border(1.2,2.4,"435563",solids)
        border(2.45,.15,"AFC4D4",props)
        for i=-120,120,16 do
            detail("Post",row and i or side*156,1.6,row and side*132 or i,1,3.2,1,"293744")
            detail("Reflector",row and i or side*156,3.2,row and side*132 or i,.65,.18,.65,"FFB352",mat.Neon)
        end
    end
end
for _, b in config.Buildings do
    local x,z,w,d,h = b.x,b.z,b.w,b.d,b.h
    local side = z < 0 and 1 or -1
    local face = z+side*d/2
    block(solids,b.name,vec(x,h/2,z),vec(w,h,d),b.color,mat.Brick)
    detail("Cornice",x,h,z,w+1.5,1,d+2,"27384B")
    detail("Roof light",x,h-.45,face+side*1.05,w+1,.24,.2,b.accent,mat.Neon)
    for _, endX in {-1,1} do
        detail("Column",x+endX*(w/2-.6),h/2,face,1,h,.8,"274053")
        for i=1,3 do
            local winX = x + endX*(w*.27+i*1.62)
            detail("Window",winX,6,face+side*.2,1.4,3,.25,"FFCA84",mat.Neon)
        end
        detail("Vent",x+endX*w*.33,h+1,z,5,2.3,4,"4A5A6C")
        for i=1,4 do
            detail("Louvre",x+endX*w*.33,h+.16+i*.36,z+side*2.1,4,.12,.1,"1C2A34")
        end
    end
    detail("Door",x,4.3,face+side*.15,13,8.6,.42,"1C303E")
    for y=1,7 do
        detail("Door slat",x,y,face+side*.4,12,.85,.22,"526678",mat.DiamondPlate)
    end
    local board = detail("Marquee",x,h-2.6,face+side*.65,23,3.1,.8,"132635")
    sign(board,b.name,b.accent,side==1)
    lamp(board,b.accent,28,1.7)
    for _, slope in {-1,1} do
        detail("Roof",x,h+1.55,z+slope*d*.26,w+2,.65,d*.55,"2A3A4A",mat.Metal,angle(slope*.21,0,0))
    end
end
for i,c in config.Containers do
    local x,z,w,d = table.unpack(c)
    local color = ({"B55C3E","377E84","A17745"})[1+(i-1)%3]
    block(solids,"Freight",vec(x,4,z),vec(w,8,d),color,mat.Metal)
    for _, side in {-1,1} do
        for rib=-math.floor(w*.44),w*.44,2 do
            detail("Rib",x+rib,4,z+side*d/2,.38,7.7,.34,color)
        end
        for rib=-math.floor(d*.44),d*.44,2 do
            detail("Rib",x+side*w/2,4,z+rib,.34,7.7,.38,color)
        end
        detail("Trim",x,4+side*3.8,z,w+.4,.38,d+.4,"2B4050")
    end
end
-- Taxi shelter, fuel canopy and warning stripes.
for _, x in {-26,26} do
    for _,z in {30,60} do
        block(solids,"Pillar",vec(x,6,z),vec(1.5,12,1.5),"284F5B")
        detail("Stripe",x,2,z,1.65,1,1.65,"FFB35E")
    end
end
detail("Canopy",0,13,45,56,1.5,34,"183D50")
for _, z in {28,62} do
    detail("Trim",0,12.85,z,56,.5,.35,"77F6DE",mat.Neon)
    local board = detail("Welcome",0,14.7,z,23,3.3,1,"102736")
    sign(board,"НОЧНАЯ СТАНЦИЯ","A1FFF0",z>45)
end
for _, x in {-17,17} do
    lamp(detail("Light",x,12,45,5,.25,1,"FFF2C4",mat.Neon),"FFE2AD",33,2.2)
end
for _, pair in {{-53,-21},{-53,28},{51,24},{52,-26},{-131,24},{-125,-65},{137,-70},{130,65},{77,114},{-82,108},{-14,-112},{41,-74}} do
    local x,z = table.unpack(pair)
    local side = x>0 and -1 or 1
    block(solids,"Streetlight",vec(x,7,z),vec(.65,14,.65),"283A4A")
    beam(vec(x,13,z),vec(x+side*4,15,z),.48,"293B47")
    local glow = detail("Lamp",x+side*4,14.8,z,3,.42,1.4,"FFDFA0",mat.Neon)
    lamp(glow,"FFD392",32,2.7)
end
-- Landmark visible across the eastern courtyard.
for _, side in {-1,1} do
    for _, front in {-1,1} do
        beam(vec(96+side*6,15,-91+front*6),vec(96+side,58,-91+front),.65,"FF9373")
    end
    for level=0,4 do
        local y = 16+level*8
        local width = 6-level
        beam(vec(96+side*width,y,-91+width),vec(96-side*(width-1),y+8,-91+width-1),.4,"E6DBCC")
        beam(vec(96+width,y,-91+side*width),vec(96+width-1,y+8,-91-side*(width-1)),.4,"E6DBCC")
    end
end
detail("Aerial",96,62,-91,.6,12,.6,"BFCFD6")
lamp(detail("Beacon",96,68,-91,1.8,2,1.8,"FF6247",mat.Neon),"FF7759",14,3)
-- Rescue cutter. Boarding is measured on the dock inside the rail.
local boat = group("Cutter")
local function hull(name,y,z,w,h,d,color,material)
    return block(boat,name,vec(98,y,z),vec(w,h,d),color,material)
end
hull("Keel",-1.8,149,38,5,14,"213C53")
hull("Hull",1,149,41,3,16,"D96539")
hull("Deck",2.6,149,40,.5,16,"CBD1C8")
hull("Cabin",5.5,150,14,6,10,"E8DDCB")
hull("Window",6.6,144.9,13,2,.4,"28465A")
hull("Roof",8.7,150,16,.6,12,"19404E")
hull("Mast",11,151,.55,5,.55,"4A697B")
hull("Rescue",13.6,151,1.5,.7,1.5,"FF8750",mat.Neon)
for _, x in {81,85,111,115} do
    block(boat,"Float",vec(x,2,141),vec(2,2,1),"253748")
end
for _, point in config.Points do
    local x,z = point.x,point.z
    local gun = config.Weapons[point.item]
    local tint = gun and config.Rarity[gun.tier].color or (point.heal and "76F2BE" or "FFCF65")
    local pad = block(markers,point.id,vec(x,.24,z),vec(6,.18,6),"20303D",mat.DiamondPlate)
    for _,side in {-1,1} do
        detail("Floor light",x+2.9*side,.36,z,.16,.1,6,tint,mat.Neon)
        detail("Floor light",x,.36,z+2.9*side,6,.1,.16,tint,mat.Neon)
    end
    if point.id ~= "Pier" then
        detail("Case",x,1.08,z,4.4,1.8,2.2,"263C4C",mat.DiamondPlate)
        detail("Lid",x,2.08,z,4.55,.3,2.35,tint)
        for _,side in {-1,1} do
            detail("Lock",x+side*1.45,1.7,z,.32,1,2.4,"172A3C")
        end
        if gun then
            detail("Receiver",x,3.24,z,1.6,.52,.5,tint,mat.Neon)
            detail("Stock",x-.7,2.93,z,.28,.7,.34,"19242E")
            detail("Barrel",x+gun.barrel*.5+.8,3.3,z,gun.barrel,.24,.24,"172839")
        elseif point.heal then
            detail("First aid",x,3,z,1.3,.38,.38,tint,mat.Neon)
            detail("First aid",x,3,z,.38,1.3,.38,tint,mat.Neon)
        else
            detail("Console",x,2.9,z,1.6,1.4,1.2,"2F4C5A")
            detail("Display",x,3.3,z,1.62,.3,1.22,tint,mat.Neon)
        end
    end
    lamp(pad,tint,11,1.6)
end
math.randomseed(37)
for i=1,55 do
    local x,z = math.random(-340,340),math.random(-355,-245)
    if i%3==0 then x,z = z,x end
    if i%4==0 then x=-x end
    local h=math.random(24,66)
    detail("Cliff",x,h*.21-6,z,58,h*.55,62,"304958",mat.Slate,angle(.1,math.random(),.15))
    for tier=1,3 do
        local width = 29-tier*6
        detail("Fir",x,h*.42+tier*6,z,width,11,width,"20474A",mat.Grass,angle(0,tier*.7,0))
    end
end
for i=1,65 do
    detail("Wave",math.random(-300,300),-4.03,math.random(161,310),math.random(3,14),.16,.32,"5AA2B0")
end
local spawn = new("SpawnLocation")
spawn.Name = "Station entry"
spawn.Size = vec(8,.2,8)
spawn.CFrame = cf(config.Spawn[1],.3,config.Spawn[2])
spawn.Transparency = 1
spawn.Anchored = true
spawn.CanCollide = false
spawn.CanQuery = false
spawn.Duration = 0
spawn.Neutral = true
spawn.Parent = map
fs.writeFile("assets/NightStation.rbxm", r.serializeModel({map}))
print("Built station:", #map:GetDescendants(), "instances")
