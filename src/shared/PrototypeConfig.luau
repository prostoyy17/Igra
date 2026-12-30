-- All distances are in studs. Shop and map use the same world coordinates.
local Config = {
    Capacity = 5,
    Range = 235,
    UseDistance = 12,
    RunSpeed = 18,
    Intermission = 24,
    RadioSeconds = 18,
    PierSeconds = 30,
    BoardSeconds = 24,
    Spawn = {0, 48},
    Rarity = {
        {name = "Обычное", color = "DAEAEF"},
        {name = "Редкое", color = "58BAFF"},
        {name = "Эпическое", color = "CD98FF"},
        {name = "Легендарное", color = "FFBB57"},
        {name = "Мифическое", color = "FF7786"},
    },
    -- Damage is per pellet. Hip fire has a central shot and a fixed spread ring.
    Weapons = {
        Pistol = {name = "Сигнал • пистолет", tier = 1, damage = 36, delay = .27, ammo = 16, reload = 1.05, cost = 0, barrel = .6},
        Carbine = {name = "Рейд • карабин", tier = 1, damage = 26, delay = .16, ammo = 24, reload = 1.3, cost = 0, barrel = 1.4},
        SMG = {name = "Искра • ПП", tier = 2, damage = 22, delay = .1, ammo = 36, reload = 1.35, cost = 65, barrel = .86},
        Scout = {name = "Егерь • винтовка", tier = 2, damage = 96, delay = .48, ammo = 10, reload = 1.35, cost = 65, barrel = 1.8, crit = 2},
        Breaker = {name = "Прибой • дробовик", tier = 3, damage = 29, pellets = 6, delay = .6, ammo = 9, reload = 1.55, cost = 140, barrel = 1.23},
        Pulse = {name = "Вектор • автомат", tier = 3, damage = 43, delay = .15, ammo = 32, reload = 1.4, cost = 140, barrel = 1.5},
        Storm = {name = "Шторм • пулемёт", tier = 4, damage = 44, delay = .115, ammo = 70, reload = 2.1, cost = 230, barrel = 1.65},
        Lance = {name = "Луч • рельсотрон", tier = 4, damage = 170, delay = .52, ammo = 12, reload = 1.65, cost = 230, barrel = 2, pierce = 3},
        Aurora = {name = "Заря • плазма", tier = 5, damage = 76, delay = .18, ammo = 40, reload = 1.45, cost = 300, barrel = 1.68, blast = 9},
    },
    Perks = {
        Power = {label = "Урон +15%", limit = 3},
        Vitality = {label = "Здоровье +25", limit = 3},
        Haste = {label = "Зарядка −18%", limit = 3},
    },
    PerkOrder = {"Power", "Vitality", "Haste"},
    Waves = {
        {count = 9,  hp = 64,  speed = 7,    interval = 3,   cap = 5,  reward = 55},
        {count = 14, hp = 78,  speed = 8,    interval = 2.7, cap = 6,  reward = 60},
        {count = 19, hp = 94,  speed = 8.5,  interval = 2.4, cap = 8,  reward = 70},
        {count = 24, hp = 112, speed = 9,    interval = 2.1, cap = 9,  reward = 75},
        {count = 29, hp = 130, speed = 9.5,  interval = 1.9, cap = 11, reward = 90},
        {count = 34, hp = 148, speed = 10,   interval = 1.7, cap = 12, reward = 100},
    },
    Enemies = {
        Walker = {name = "Бродяга", color = "497275", health = 1, speed = 1, damage = 10, reach = 4.4, windup = .55, size = 1},
        Runner = {name = "Бегун", color = "CC6339", health = .72, speed = 1.52, damage = 8, reach = 4.5, windup = .38, size = .94},
        Guard = {name = "Латник", color = "415274", health = 2.1, speed = .83, damage = 15, reach = 5, windup = .7, size = 1.14},
        Brute = {name = "Таран", color = "91613C", health = 3.15, speed = .76, damage = 21, reach = 6.8, windup = 1, size = 1.38},
        Captain = {name = "Капитан", color = "993947", health = 12, speed = .92, damage = 31, reach = 11, windup = 1.4, size = 1.85},
    },
    -- Main route and shop racks. Phase numbers are shared by the prompts and the server.
    Points = {
        {id = "Key", label = "Взять ключ", x = -91, z = 46, stage = 0, wave = 1},
        {id = "Part", label = "Забрать передатчик", x = -98, z = -62, stage = 1, wave = 2},
        {id = "Relay", label = "Установить передатчик", x = 92, z = -60, stage = 2, wave = 3},
        {id = "Pier", label = "Вызвать катер", x = 98, z = 89, stage = 4, wave = 6},
        {id = "Starter", label = "Забрать карабин", x = 8, z = 40, item = "Carbine"},
        {id = "West", label = "Пост охраны", x = -73, z = 51, item = "SMG"},
        {id = "Hill", label = "Смотровая", x = 29, z = -35, item = "Scout"},
        {id = "Depot", label = "Грузовой двор", x = -77, z = -57, item = "Breaker", unlock = 1},
        {id = "Garage", label = "Мастерская", x = -6, z = -35, item = "Pulse", unlock = 1},
        {id = "Tower", label = "Радиовышка", x = 72, z = -66, item = "Storm", unlock = 3},
        {id = "Docks", label = "Док", x = 75, z = 74, item = "Lance", unlock = 3},
        {id = "Vault", label = "Тайник спасателей", x = 111, z = -53, item = "Aurora", unlock = 4},
        {id = "Aid", label = "Аптечка +55", x = -15, z = 39, heal = 55, cost = 30},
        {id = "AidEast", label = "Аптечка +55", x = 115, z = 71, heal = 55, cost = 30},
        {id = "AidWest", label = "Аптечка +55", x = -64, z = -77, heal = 55, cost = 30},
    },
    Buildings = {
        {name = "ПОСТ  /  01", x = -105, z = 73, w = 46, d = 20, h = 13, color = "386B69", accent = "91F0CD"},
        {name = "СКЛАД  /  02", x = -99, z = -90, w = 60, d = 25, h = 18, color = "884A38", accent = "FFAE69"},
        {name = "РАДИО  /  03", x = 96, z = -91, w = 49, d = 23, h = 13, color = "405887", accent = "84CCFF"},
        {name = "СТАНЦИЯ", x = -24, z = -59, w = 51, d = 22, h = 12, color = "37666D", accent = "85F3E3"},
        {name = "ПРИЧАЛ  /  04", x = 50, z = 96, w = 30, d = 22, h = 12, color = "725349", accent = "FEC873"},
    },
    Containers = {
        {-46, 14, 21, 9}, {-109, -14, 10, 23}, {52, -6, 10, 24},
        {88, 35, 23, 10}, {-34, 94, 22, 10}, {14, -103, 20, 9},
    },
    Gates = {
        {0, -24}, {-33, -17}, {32, -18}, {-76, 5}, {78, 4},
        {-144, -113}, {-53, -120}, {43, -119}, {143, -95},
        {-144, -35}, {144, -25}, {-144, 56}, {145, 64},
        {-119, 117}, {-61, 119}, {3, 119}, {133, 116},
    },
}

function Config.waveSize(index, team)
    local w = Config.Waves[index]
    local scale = 1 + .60 * (team - 1)
    return math.round(w.count * scale), w.interval / scale, w.cap + (team - 1) * 4
end

-- Keep the overall pacing, but form short packs instead of a single file.
function Config.spawnDelay(index,sequence,interval)
    if index==1 then return interval end
    local pack=index<4 and 2 or 3
    local rush=interval*.58
    return sequence%pack==0 and interval*pack-rush*(pack-1) or rush
end

function Config.kind(index, sequence)
    if index == 6 and sequence == 5 then return "Captain" end
    if index >= 4 and sequence % 11 == 0 then return "Brute" end
    if index >= 3 and sequence % 7 == 0 then return "Guard" end
    if index >= 2 and sequence % 4 == 0 then return "Runner" end
    return "Walker"
end

function Config.zone(x, z)
    if x < -54 then return z < 0 and "Грузовой двор" or "Пост охраны" end
    if x > 55 then return z < 0 and "Радиовышка" or "Причал" end
    return z < -20 and "Мастерская" or "Станция"
end

function Config.purchase(point, stage, cash, current, fullHealth)
    if point.item then
        local gun = Config.Weapons[point.item]
        if stage < (point.unlock or 0) then return nil, "Сначала выполни задание" end
        if current == point.item then return nil, "Уже в руках" end
        if gun.tier < Config.Weapons[current].tier then return nil, "У тебя оружие выше классом" end
    elseif point.heal then
        if fullHealth then return nil, "Здоровье полное" end
    else
        return nil, "Это цель задания"
    end
    local price = point.cost or Config.Weapons[point.item].cost
    if price > cash then return nil, "Не хватает лома: " .. (price - cash) end
    return cash - price
end

return Config
