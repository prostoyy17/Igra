local Combat = {}

function Combat.assistScore(dx, dy, depth, viewportHeight, touch, sticky)
    if depth <= 0 then return nil end
    local radius = touch and .20 or .066
    if depth < 22 then radius += touch and .14 or .075 end
    local error = math.sqrt(dx*dx + dy*dy) / viewportHeight
    if error > radius then return nil end
    return error / radius + math.min(depth / 200, 1) * .18 - (sticky and .18 or 0)
end

function Combat.damage(gun, power, headshot, armor)
    local multiplier = headshot and (gun.crit or 1.6) or (armor and .70 or 1)
    return math.round(gun.damage * (1 + .15 * power) * multiplier)
end

function Combat.reloadTime(gun, haste)
    return gun.reload * (.82 ^ haste)
end

function Combat.canShoot(ammo, reloadEnd, nextShot, now)
    return ammo > 0 and reloadEnd == 0 and now >= nextShot
end

function Combat.reload(gun, state, now)
    if state.ammo >= gun.ammo or state.reloadEnd > 0 then return false end
    state.reloadEnd = now + Combat.reloadTime(gun, state.Haste)
    return true
end

function Combat.upgrade(config, state, perk)
    local option = config.Perks[perk]
    if not option or state.choices < 1 or state[perk] >= option.limit then return false end
    state[perk] += 1
    state.choices -= 1
    return true
end

return Combat
