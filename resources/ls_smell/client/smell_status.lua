local smellConfig = Config.pedSmell or {}

if not smellConfig.enabled then
    return
end

local currentSmellLevel = 0
local lastSentSmellLevel = nil
local esxStatusRegistered = false

local function CanLowerSmell(reason)
    return reason == 'bath_clean'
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

local function HasEsxStatus()
    return smellConfig.useEsxStatus and GetResourceState('esx_status') == 'started'
end

local function GetEsxStatusMax()
    return tonumber(smellConfig.esxStatusMax) or 1000000
end

local function GetEsxStatusName()
    return smellConfig.esxStatusName or 'puzza'
end

local function GetEsxStatusColor()
    local color = smellConfig.esxStatusColor or { r = 40, g = 180, b = 40 }

    if type(color) == 'string' then
        return color
    end

    if type(color) == 'table' then
        local r = Clamp(color.r, 0, 255)
        local g = Clamp(color.g, 0, 255)
        local b = Clamp(color.b, 0, 255)
        return ('rgb(%d, %d, %d)'):format(r, g, b)
    end

    return 'rgb(40, 180, 40)'
end

local function RegisterEsxStatusIfNeeded()
    if not HasEsxStatus() or esxStatusRegistered then
        return
    end

    local statusName = GetEsxStatusName()
    local color = GetEsxStatusColor()
    local visible = smellConfig.esxStatusVisible ~= false

    TriggerEvent('esx_status:unregisterStatus', statusName)
    TriggerEvent('esx_status:registerStatus', statusName, 0, color, function()
        return visible
    end, function()
    end)

    esxStatusRegistered = true
end

local function SyncEsxStatusValue(level)
    if not HasEsxStatus() then
        return
    end

    RegisterEsxStatusIfNeeded()

    TriggerEvent('esx_status:set', GetEsxStatusName(), math.floor((Clamp(level, 0, 100) / 100) * GetEsxStatusMax()))
end

local function SyncSmellLevel(level, reason)
    reason = reason or 'client_sync'
    level = Clamp(level, 0, 100)

    if level < currentSmellLevel and not CanLowerSmell(reason) then
        level = currentSmellLevel
    end

    if lastSentSmellLevel == level and currentSmellLevel == level then
        return
    end

    currentSmellLevel = level
    lastSentSmellLevel = level
    SyncEsxStatusValue(level)

    TriggerServerEvent('ls_smell:server:setSmellLevel', level, reason)
end

function SetSmellLevel(level, reason)
    SyncSmellLevel(level, reason or 'manual_set')
end

function AddSmell(amount, reason)
    amount = tonumber(amount) or 0
    if amount <= 0 then
        return
    end

    SyncSmellLevel(currentSmellLevel + amount, reason or 'manual_add')
end

function ResetSmell(reason)
    if not CanLowerSmell(reason) then
        return
    end

    SyncSmellLevel(0, reason)
end

function GetSmellLevel()
    return currentSmellLevel
end

RegisterNetEvent('ls_smell:client:smellUpdated', function(level)
    currentSmellLevel = Clamp(level, 0, 100)
    lastSentSmellLevel = currentSmellLevel
    SyncEsxStatusValue(currentSmellLevel)
end)

RegisterNetEvent('esx_status:loaded', function()
    RegisterEsxStatusIfNeeded()
    SyncEsxStatusValue(currentSmellLevel)
end)

RegisterNetEvent('ls_smell:setSmellLevel', function(level, reason)
    SetSmellLevel(level, reason)
end)

RegisterNetEvent('ls_smell:addSmell', function(amount, reason)
    AddSmell(amount, reason)
end)

RegisterNetEvent('ls_smell:resetSmell', function(reason)
    ResetSmell(reason)
end)

exports('SetSmellLevel', SetSmellLevel)
exports('AddSmell', AddSmell)
exports('ResetSmell', ResetSmell)
exports('GetSmellLevel', GetSmellLevel)

RegisterCommand('setpuzza', function(_, args)
    local value = tonumber(args[1])
    if value == nil then
        print('^3[ls_smell] Usage: /setpuzza [0-100]^7')
        return
    end

    SetSmellLevel(value, 'debug_command')
end, false)

RegisterCommand('addpuzza', function(_, args)
    local value = tonumber(args[1])
    if value == nil or value <= 0 then
        print('^3[ls_smell] Usage: /addpuzza [positive amount]^7')
        return
    end

    AddSmell(value, 'debug_command')
end, false)

CreateThread(function()
    Wait(1500)
    RegisterEsxStatusIfNeeded()
    SyncEsxStatusValue(currentSmellLevel)
end)

CreateThread(function()
    local passiveIncreaseInterval = math.max(1000, tonumber(smellConfig.passiveIncreaseInterval) or 60000)
    local passiveIncreaseStep = math.max(1, tonumber(smellConfig.passiveIncreaseStep) or 1)

    while true do
        Wait(passiveIncreaseInterval)

        if currentSmellLevel < 100 then
            AddSmell(passiveIncreaseStep, 'passive_growth')
        end
    end
end)
