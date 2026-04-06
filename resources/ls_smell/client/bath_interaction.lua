local smellConfig = Config.pedSmell or {}

if not smellConfig.enabled then
    return
end

local cleanConfig = smellConfig.cleanBath or {}

if cleanConfig.enabled == false then
    return
end

local targetName = 'ls_smell_clean_bath'
local showingPrompt = false
local cleaning = false
local bathModels = {}
local debugBathEntity = nil

local function NormalizeModel(model)
    if type(model) == 'string' then
        return joaat(model)
    end

    return tonumber(model)
end

local function LoadBathModels()
    local models = cleanConfig.models or cleanConfig.model or `v_res_mbath`

    if type(models) ~= 'table' then
        models = { models }
    end

    for i = 1, #models do
        local model = NormalizeModel(models[i])
        if model then
            bathModels[#bathModels + 1] = model
        end
    end
end

local function HasSmell()
    return type(GetSmellLevel) == 'function' and GetSmellLevel() > 0
end

local function HidePrompt()
    if showingPrompt and lib.isTextUIOpen() then
        lib.hideTextUI()
    end

    showingPrompt = false
end

local function DeleteDebugBath()
    if debugBathEntity and DoesEntityExist(debugBathEntity) then
        DeleteEntity(debugBathEntity)
    end

    debugBathEntity = nil
end

local function NotifyCleaned()
    if cleanConfig.successMessage and cleanConfig.successMessage ~= '' then
        lib.notify({
            title = 'Puzza',
            description = cleanConfig.successMessage,
            type = 'success'
        })
    end
end

local function FaceEntity(entity)
    local ped = PlayerPedId()
    local coords = GetEntityCoords(entity)

    TaskTurnPedToFaceCoord(ped, coords.x, coords.y, coords.z, 500)
    Wait(400)
end

local function StartBathCleaning(entity)
    if cleaning or not entity or entity == 0 or not DoesEntityExist(entity) or not HasSmell() then
        return
    end

    cleaning = true
    HidePrompt()
    FaceEntity(entity)

    local success = lib.progressCircle({
        duration = tonumber(cleanConfig.duration) or 10000,
        position = 'middle',
        label = cleanConfig.label or 'Lavati nella vasca',
        canCancel = true,
        disable = {
            move = true,
            car = true,
            combat = true,
            mouse = false
        },
        anim = {
            dict = 'amb@prop_human_bum_bin@base',
            animName = 'base',
            flag = 1
        }
    })

    if success then
        ResetSmell('bath_clean')
        NotifyCleaned()
    end

    cleaning = false
end

local function GetNearbyBath()
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local scanRadius = tonumber(cleanConfig.scanRadius) or 2.5
    local closestEntity, closestDistance

    for i = 1, #bathModels do
        local entity = GetClosestObjectOfType(coords.x, coords.y, coords.z, scanRadius, bathModels[i], false, false, false)

        if entity and entity ~= 0 and DoesEntityExist(entity) then
            local distance = #(coords - GetEntityCoords(entity))

            if distance <= scanRadius and (not closestDistance or distance < closestDistance) then
                closestEntity = entity
                closestDistance = distance
            end
        end
    end

    return closestEntity, closestDistance
end

local function RegisterTarget()
    if cleanConfig.useOxTarget ~= true or GetResourceState('ox_target') ~= 'started' or #bathModels == 0 then
        return
    end

    exports.ox_target:removeModel(bathModels, targetName)
    exports.ox_target:addModel(bathModels, {
        {
            name = targetName,
            icon = cleanConfig.icon or 'fa-solid fa-bath',
            label = cleanConfig.label or 'Lavati nella vasca',
            distance = tonumber(cleanConfig.interactDistance) or 1.8,
            canInteract = function()
                return not cleaning and not lib.progressActive() and HasSmell()
            end,
            onSelect = function(data)
                StartBathCleaning(data.entity)
            end
        }
    })
end

local function SpawnDebugBath()
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local heading = GetEntityHeading(ped)
    local forward = GetEntityForwardVector(ped)
    local model = bathModels[1] or `v_res_mbath`

    DeleteDebugBath()
    lib.requestModel(model)

    debugBathEntity = CreateObject(model, coords.x + (forward.x * 1.5), coords.y + (forward.y * 1.5), coords.z - 1.0, true, true, false)

    if not debugBathEntity or debugBathEntity == 0 then
        lib.notify({
            title = 'Puzza',
            description = 'Spawn vasca fallito.',
            type = 'error'
        })
        return
    end

    SetEntityHeading(debugBathEntity, heading)
    PlaceObjectOnGroundProperly(debugBathEntity)
    FreezeEntityPosition(debugBathEntity, true)
    SetEntityAsMissionEntity(debugBathEntity, true, true)
    SetModelAsNoLongerNeeded(model)

    lib.notify({
        title = 'Puzza',
        description = 'Vasca di test spawnata.',
        type = 'success'
    })
end

LoadBathModels()

RegisterCommand('spawnvasca', function()
    SpawnDebugBath()
end, false)

RegisterCommand('deletevasca', function()
    DeleteDebugBath()
    lib.notify({
        title = 'Puzza',
        description = 'Vasca di test rimossa.',
        type = 'inform'
    })
end, false)

CreateThread(function()
    Wait(1000)
    RegisterTarget()
end)

CreateThread(function()
    if cleanConfig.useOxTarget == true and GetResourceState('ox_target') == 'started' then
        return
    end

    local prompt = cleanConfig.prompt or '[E] Lavati nella vasca'
    local interactDistance = tonumber(cleanConfig.interactDistance) or 1.8

    while true do
        local waitTime = 1000
        local ped = PlayerPedId()

        if not cleaning and not IsPedInAnyVehicle(ped, false) and HasSmell() then
            local entity, distance = GetNearbyBath()

            if entity and distance and distance <= interactDistance then
                waitTime = 0

                if cleanConfig.useTextUI ~= false and not showingPrompt then
                    showingPrompt = true
                    lib.showTextUI(prompt)
                end

                if IsControlJustReleased(0, 38) and not lib.progressActive() then
                    StartBathCleaning(entity)
                end
            else
                HidePrompt()
            end
        else
            HidePrompt()
        end

        Wait(waitTime)
    end
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then
        return
    end

    HidePrompt()
    DeleteDebugBath()

    if cleanConfig.useOxTarget == true and GetResourceState('ox_target') == 'started' and #bathModels > 0 then
        exports.ox_target:removeModel(bathModels, targetName)
    end
end)
