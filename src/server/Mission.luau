-- Team objectives share one state. Progress holds when the area is empty.
local Mission = {}

function Mission.new()
    return {stage=0, carrier=nil, progress=0, boarding=0}
end

function Mission.drop(mission,player)
    if mission.carrier == player then
        mission.carrier = nil
        mission.stage = 1
        return true
    end
    return false
end

function Mission.interact(mission, point, player, wave, clear)
    if point.stage == nil or point.stage ~= mission.stage then return false, "Следуй за жёлтой меткой" end
    if point.wave > wave then return false, "Доступно с волны " .. point.wave end
    if point.id == "Part" then
        mission.carrier = player
    elseif point.id == "Relay" then
        if mission.carrier ~= player then return false, "Передатчик у другого игрока" end
        mission.carrier = nil
    elseif point.id == "Pier" and not clear then
        return false, "Сначала отбей все волны"
    end
    mission.stage += 1
    mission.progress = 0
    return true
end

function Mission.hold(mission,dt,occupied,config)
    local stage = mission.stage
    if not occupied or (stage ~= 3 and stage ~= 5) then return end
    local required = stage == 3 and config.RadioSeconds or config.PierSeconds
    mission.progress += dt
    if mission.progress >= required then
        mission.stage += 1
        mission.progress = 0
        if stage == 5 then mission.boarding = config.BoardSeconds end
    end
end

return Mission
