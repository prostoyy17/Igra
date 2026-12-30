-- Uniform grid for this flat island. All blockers are axis-aligned parts.
-- One reverse breadth-first search per destination serves the entire horde.
local Navigation = {}
local step, columns, rows = 4, 77, 65
local function index(x, z)
    local col = math.clamp(math.round(x / step) + 39, 1, columns)
    local row = math.clamp(math.round(z / step) + 33, 1, rows)
    return (row - 1) * columns + col
end

local function coordinates(id)
    return ((id - 1) % columns - 38) * step, (math.floor((id - 1) / columns) - 32) * step
end

function Navigation.build(parts)
    local obstacles = {}
    for _, object in parts do
        local p, s = object.Position, object.Size
        table.insert(obstacles, {p.X - s.X/2, p.X + s.X/2, p.Z - s.Z/2, p.Z + s.Z/2})
    end
    local function inside(x, z, margin)
        for _, b in obstacles do
            if x > b[1]-margin and x < b[2]+margin and z > b[3]-margin and z < b[4]+margin then
                return true
            end
        end
        return false
    end
    local edges = {}
    for id = 1, columns * rows do
        local x, z = coordinates(id)
        if not inside(x,z,2) then edges[id] = {} end
    end
    for id, neighbors in edges do
        local x,z = coordinates(id)
        for _, offset in {-columns, -1, 1, columns} do
            local other = id + offset
            if edges[other] then
                local a,b = coordinates(other)
                if math.abs(x-a) <= step and not inside((x+a)/2, (z+b)/2, 1.65) then
                    table.insert(neighbors, other)
                end
            end
        end
    end
    local function nearest(x,z)
        local id = index(x,z)
        if edges[id] then return id end
        local best, min = nil, math.huge
        for candidate in edges do
            local a,b = coordinates(candidate)
            local dist = (x-a)^2 + (z-b)^2
            if dist < min then best, min = candidate, dist end
        end
        return best
    end
    local function field(x,z,previous)
        local goal = nearest(x,z)
        if previous and previous.goal == goal then return previous end
        local queue = {goal}
        local toward = {[goal] = goal}
        local head = 1
        while head <= #queue do
            local id = queue[head]
            for _, n in edges[id] do
                if not toward[n] then
                    toward[n] = id
                    table.insert(queue,n)
                end
            end
            head += 1
        end
        return {goal = goal, toward = toward}
    end
    local function waypoint(x,z,route)
        local id = nearest(x,z)
        local nextId = route.toward[id] or id
        return coordinates(nextId)
    end
    return {field = field, waypoint = waypoint, nearest = nearest, inside = inside}
end
return Navigation
