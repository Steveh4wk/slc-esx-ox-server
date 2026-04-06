local smellConfig = Config.pedSmell or {}
local smellCache = {}

local function CanLowerSmell(reason)
    return reason == 'bath_clean'
        or reason == 'player_loaded'
        or reason == 'resource_start'
        or reason == 'export'
        or reason == 'manual'
        or reason == 'debug_command'
end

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

local function GetESX()
    if GetResourceState('es_extended') ~= 'started' then
        return nil
    end

    return exports.es_extended:getSharedObject()
end

local function GetMetadataKeys()
    local keys = {}
    local seen = {}

    local function AddKey(key)
        if type(key) ~= 'string' or key == '' or seen[key] then
            return
        end

        seen[key] = true
        keys[#keys + 1] = key
    end

    AddKey(smellConfig.metadataKey or 'puzza')

    for _, key in ipairs(smellConfig.metadataAliases or {}) do
        AddKey(key)
    end

    return keys
end

local function GetStoredSmellLevel(playerId)
    local ESX = GetESX()
    if not ESX then
        return 0
    end

    local xPlayer = ESX.GetPlayerFromId(playerId)
    if not xPlayer then
        return 0
    end

    for _, key in ipairs(GetMetadataKeys()) do
        local value = xPlayer.getMeta(key)
        if type(value) == 'number' then
            return Clamp(value, 0, 100)
        end
    end

    return 0
end

local function SetStoredSmellLevel(playerId, level)
    local ESX = GetESX()
    if not ESX then
        return
    end

    local xPlayer = ESX.GetPlayerFromId(playerId)
    if not xPlayer then
        return
    end

    for _, key in ipairs(GetMetadataKeys()) do
        xPlayer.setMeta(key, level)
    end
end

local function SetPedSmellState(playerId, level, reason)
    local ped = GetPlayerPed(playerId)
    if not ped or ped == 0 then
        return false
    end

    local levelStateBagKey = smellConfig.levelStateBagKey or 'smell_level'
    local stateBagKey = smellConfig.stateBagKey or 'smell_status'
    local effectThreshold = smellConfig.effectThreshold or 70
    local stateBag = Entity(ped).state

    stateBag:set(levelStateBagKey, level, true)
    stateBag:set(stateBagKey, {
        level = level,
        isDirty = level >= effectThreshold,
        reason = reason or 'sync',
        updatedAt = os.time()
    }, true)

    return true
end

local function EnsurePedSmellState(playerId, level, reason)
    if SetPedSmellState(playerId, level, reason) then
        return
    end

    CreateThread(function()
        for _ = 1, 20 do
            Wait(500)

            if SetPedSmellState(playerId, level, reason) then
                return
            end
        end
    end)
end

local function ApplySmellLevel(playerId, level, reason, skipPersistence)
    if not smellConfig.enabled then
        return 0
    end

    playerId = tonumber(playerId)
    if not playerId then
        return 0
    end

    reason = reason or 'sync'
    level = Clamp(level, 0, 100)

    local previousLevel = smellCache[playerId]
    if previousLevel == nil then
        previousLevel = GetStoredSmellLevel(playerId)
    end

    if level < previousLevel and not CanLowerSmell(reason) then
        level = previousLevel
    end

    smellCache[playerId] = level

    EnsurePedSmellState(playerId, level, reason)

    if not skipPersistence then
        SetStoredSmellLevel(playerId, level)
    end

    TriggerClientEvent('ls_smell:client:smellUpdated', playerId, level)

    return level
end

RegisterNetEvent('ls_smell:updateTrails', function(trails)
    local src = source
    local playerPed = GetPlayerPed(src)
    
    if not playerPed or playerPed == 0 then
        return
    end
    
    local stateBag = Entity(playerPed).state
    local stateBagTrails = {}
    
    for sourceId, sourceData in pairs(trails) do
        for itemType, points in pairs(sourceData) do
            if not stateBagTrails[itemType] then
                stateBagTrails[itemType] = {}
            end
            
            for _, point in ipairs(points) do
                table.insert(stateBagTrails[itemType], {
                    coords = point.coords,
                    timestamp = point.timestamp,
                    particleData = point.particleData
                })
            end
        end
    end
    
    stateBag:set('smell_trails', stateBagTrails, true)
end)

RegisterNetEvent('ls_smell:server:setSmellLevel', function(level, reason)
    ApplySmellLevel(source, level, reason, false)
end)

AddEventHandler('playerDropped', function()
    local src = source
    local playerPed = GetPlayerPed(src)
    
    if playerPed and playerPed ~= 0 then
        local stateBag = Entity(playerPed).state
        stateBag:set('smell_trails', nil, true)
        stateBag:set(smellConfig.levelStateBagKey or 'smell_level', nil, true)
        stateBag:set(smellConfig.stateBagKey or 'smell_status', nil, true)
    end

    smellCache[src] = nil
end)

AddEventHandler('esx:playerLoaded', function(playerId)
    if not smellConfig.enabled then
        return
    end

    ApplySmellLevel(playerId, GetStoredSmellLevel(playerId), 'player_loaded', true)
end)

for _, playerId in ipairs(GetPlayers()) do
    local playerPed = GetPlayerPed(playerId)
    if playerPed and playerPed ~= 0 then
        local stateBag = Entity(playerPed).state
        stateBag:set('smell_trails', nil, true)
    end
end

CreateThread(function()
    if not smellConfig.enabled then
        return
    end

    Wait(1000)

    for _, playerId in ipairs(GetPlayers()) do
        playerId = tonumber(playerId)
        ApplySmellLevel(playerId, GetStoredSmellLevel(playerId), 'resource_start', true)
    end
end)

exports('SetPlayerSmellLevel', function(playerId, level, reason)
    return ApplySmellLevel(playerId, level, reason or 'export', false)
end)

exports('GetPlayerSmellLevel', function(playerId)
    playerId = tonumber(playerId)
    if not playerId then
        return 0
    end

    if smellCache[playerId] == nil then
        smellCache[playerId] = GetStoredSmellLevel(playerId)
    end

    return smellCache[playerId]
end)
