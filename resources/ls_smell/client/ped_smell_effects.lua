local smellConfig = Config.pedSmell or {}

if not smellConfig.enabled then
    return
end

local effectConfig = smellConfig.particle or {}
local activeEffects = {}
local refreshInterval = math.max(1000, tonumber(effectConfig.refreshInterval) or 4000)

local function Clamp(value, minValue, maxValue)
    value = tonumber(value) or 0
    if value < minValue then
        return minValue
    end
    if value > maxValue then
        return maxValue
    end
    return value
end

local function LoadParticleDictionary(dict)
    RequestNamedPtfxAsset(dict)

    local attempts = 0
    while not HasNamedPtfxAssetLoaded(dict) do
        Wait(0)
        attempts = attempts + 1

        if attempts > 50 then
            print('^1[ls_smell] Failed to load smell particle dictionary: ' .. dict)
            return false
        end
    end

    return true
end

local function Lerp(fromValue, toValue, alpha)
    return fromValue + ((toValue - fromValue) * alpha)
end

local function GetEffectStrength(level)
    local minLevel = tonumber(smellConfig.minVisibleLevel) or 50
    local maxLevel = tonumber(smellConfig.maxVisibleLevel) or 100

    if level < minLevel then
        return 0.0
    end

    if level >= maxLevel then
        return 1.0
    end

    return (level - minLevel) / math.max(1, (maxLevel - minLevel))
end

local function GetEffectProfile(level)
    local strength = GetEffectStrength(level)

    return {
        strength = strength,
        alpha = Lerp(effectConfig.alphaMin or 0.15, effectConfig.alphaMax or 0.9, strength),
        scale = Lerp(effectConfig.scaleMin or 0.45, effectConfig.scaleMax or 1.35, strength),
        count = strength > 0.55 and 2 or 1,
        bucket = math.floor(strength * 10)
    }
end

local function GetPedSmellLevel(ped)
    if not ped or ped == 0 then
        return 0
    end

    local state = Entity(ped).state
    if not state then
        return 0
    end

    local smellStatus = state[smellConfig.stateBagKey or 'smell_status']
    if type(smellStatus) == 'table' and smellStatus.level ~= nil then
        return Clamp(smellStatus.level, 0, 100)
    end

    return Clamp(state[smellConfig.levelStateBagKey or 'smell_level'], 0, 100)
end

local function StopEffect(playerId)
    local effect = activeEffects[playerId]
    if not effect then
        return
    end

    for _, handle in ipairs(effect.handles or {}) do
        if handle then
            StopParticleFxLooped(handle, false)
        end
    end

    activeEffects[playerId] = nil
end

local function IsEffectAlive(effect)
    if not effect or not effect.handles or #effect.handles == 0 then
        return false
    end

    for _, handle in ipairs(effect.handles) do
        if not handle or handle == 0 then
            return false
        end

        if DoesParticleFxLoopedExist and not DoesParticleFxLoopedExist(handle) then
            return false
        end
    end

    return true
end

local function StartEffect(playerId, ped, profile)
    if not LoadParticleDictionary(effectConfig.dict) then
        return
    end

    local handles = {}
    local offsets = effectConfig.offsets or { effectConfig.offset or vector3(0.0, 0.0, 0.0) }

    for index = 1, math.min(profile.count, #offsets) do
        local offset = offsets[index]

        UseParticleFxAssetNextCall(effectConfig.dict)

        local handle = StartParticleFxLoopedOnEntity(
            effectConfig.particle,
            ped,
            offset.x or 0.0,
            offset.y or 0.0,
            offset.z or 0.0,
            0.0,
            0.0,
            0.0,
            profile.scale,
            false,
            false,
            false
        )

        if handle and handle ~= 0 then
            if effectConfig.color then
                SetParticleFxLoopedColour(
                    handle,
                    effectConfig.color.r or 0.2,
                    effectConfig.color.g or 1.0,
                    effectConfig.color.b or 0.2,
                    false
                )
            end

            SetParticleFxLoopedAlpha(handle, profile.alpha)
            handles[#handles + 1] = handle
        end
    end

    RemoveNamedPtfxAsset(effectConfig.dict)

    if #handles == 0 then
        print('^1[ls_smell] Failed to create attached smell effect on ped ' .. tostring(playerId))
        return
    end

    activeEffects[playerId] = {
        handles = handles,
        ped = ped,
        bucket = profile.bucket,
        refreshedAt = GetGameTimer()
    }
end

CreateThread(function()
    while true do
        local seenPlayers = {}
        local players = GetActivePlayers()

        for _, player in ipairs(players) do
            local playerId = GetPlayerServerId(player)
            local ped = GetPlayerPed(player)
            local activeEffect = activeEffects[playerId]

            seenPlayers[playerId] = true

            if ped and ped ~= 0 then
                local smellLevel = GetPedSmellLevel(ped)
                local profile = GetEffectProfile(smellLevel)
                local shouldShow = profile.strength > 0.0

                if shouldShow then
                    local needsRefresh = activeEffect and activeEffect.refreshedAt and (GetGameTimer() - activeEffect.refreshedAt) >= refreshInterval

                    if not activeEffect or activeEffect.ped ~= ped or activeEffect.bucket ~= profile.bucket then
                        StopEffect(playerId)
                        StartEffect(playerId, ped, profile)
                    elseif not IsEffectAlive(activeEffect) then
                        StopEffect(playerId)
                        StartEffect(playerId, ped, profile)
                    elseif needsRefresh then
                        StopEffect(playerId)
                        StartEffect(playerId, ped, profile)
                    elseif activeEffect.handles then
                        for _, handle in ipairs(activeEffect.handles) do
                            SetParticleFxLoopedAlpha(handle, profile.alpha)
                        end
                    end
                else
                    StopEffect(playerId)
                end
            else
                StopEffect(playerId)
            end
        end

        for playerId in pairs(activeEffects) do
            if not seenPlayers[playerId] then
                StopEffect(playerId)
            end
        end

        Wait(1000)
    end
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then
        return
    end

    for playerId in pairs(activeEffects) do
        StopEffect(playerId)
    end
end)
