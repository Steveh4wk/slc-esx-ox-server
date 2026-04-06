local ESX = exports['es_extended']:getSharedObject()

local Machines = {}
local SpawnedObjects = {}
local MachineBlips = {}
local CurrentMachineId = nil
local NUIOpen = false
local ActiveTextMachine = nil
local uiCamera = nil

local function notify(description, type)
    lib.notify({
        title = 'Distributore',
        description = description,
        type = type or 'inform'
    })
end

local function trim(s)
    if not s then return '' end
    return s:gsub('^%s+', ''):gsub('%s+$', '')
end

local function destroyAppearanceCamera()
    if uiCamera and DoesCamExist(uiCamera) then
        RenderScriptCams(false, true, 250, true, true)
        SetCamActive(uiCamera, false)
        DestroyCam(uiCamera, false)
    end

    uiCamera = nil
end

local function closeUI()
    if Config.UseTextUI then
        if lib.isTextUIOpen() then
            lib.hideTextUI()
        end
    end

    destroyAppearanceCamera()
    NUIOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'closeAll' })
end

local function createAppearanceCamera()
    if uiCamera and DoesCamExist(uiCamera) then
        return
    end

    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)

    uiCamera = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    SetCamCoord(uiCamera, coords.x + 0.3, coords.y + 1.5, coords.z + 0.7)
    PointCamAtEntity(uiCamera, ped, 0.0, 0.0, 0.6, true)
    SetCamActive(uiCamera, true)
    RenderScriptCams(true, true, 500, true, true)
end

local function makePublicMachine(machine)
    return {
        id = machine.id,
        owner = machine.owner,
        ownerName = machine.ownerName,
        name = machine.name,
        x = machine.x,
        y = machine.y,
        z = machine.z,
        heading = machine.heading,
        object = machine.object,
        items = machine.items,
        balance = machine.balance,
        maxSlots = machine.maxSlots or Config.MaxSlots,
        maxQuantityPerSlot = machine.maxQuantityPerSlot or Config.MaxQuantityPerSlot
    }
end

local function requestSync()
    TriggerServerEvent('slc_vending:server:requestSync')
end

local function deleteSpawned(machineId)
    local entity = SpawnedObjects[machineId]
    if entity and DoesEntityExist(entity) then
        DeleteEntity(entity)
    end
    SpawnedObjects[machineId] = nil
end

local function deleteBlip(machineId)
    local blip = MachineBlips[machineId]
    if blip and DoesBlipExist(blip) then
        RemoveBlip(blip)
    end

    MachineBlips[machineId] = nil
end

local function buildOrderedMachines()
    local ordered = {}

    for _, machine in pairs(Machines) do
        ordered[#ordered + 1] = machine
    end

    table.sort(ordered, function(a, b)
        local aName = string.lower(a.name or '')
        local bName = string.lower(b.name or '')

        if aName == bName then
            return (tonumber(a.id) or 0) < (tonumber(b.id) or 0)
        end

        return aName < bName
    end)

    return ordered
end

local function refreshBlips()
    if not Config.EnableBlips then
        for machineId in pairs(MachineBlips) do
            deleteBlip(machineId)
        end

        return
    end

    for machineId in pairs(MachineBlips) do
        if not Machines[machineId] then
            deleteBlip(machineId)
        end
    end

    local orderedMachines = buildOrderedMachines()
    local totalMachines = #orderedMachines

    for index, machine in ipairs(orderedMachines) do
        local blip = MachineBlips[machine.id]

        if not blip or not DoesBlipExist(blip) then
            blip = AddBlipForCoord(machine.x + 0.0, machine.y + 0.0, machine.z + 0.0)
            SetBlipSprite(blip, Config.BlipSprite)
            SetBlipDisplay(blip, 4)
            SetBlipScale(blip, Config.BlipScale)
            SetBlipColour(blip, Config.BlipColor)
            SetBlipAsShortRange(blip, Config.BlipShortRange)
            MachineBlips[machine.id] = blip
        else
            SetBlipCoords(blip, machine.x + 0.0, machine.y + 0.0, machine.z + 0.0)
        end

        BeginTextCommandSetBlipName('STRING')
        AddTextComponentString(('Distributori - %s %s/%s'):format(machine.name or Config.DefaultName, index, totalMachines))
        EndTextCommandSetBlipName(blip)
    end
end

local function ensureModelLoaded(model)
    if type(model) == 'string' then
        model = joaat(model)
    end

    if not IsModelValid(model) then return false end
    RequestModel(model)
    while not HasModelLoaded(model) do Wait(0) end
    return model
end

local function applyMachineRotation(entity, heading)
    local rotation = Config.ModelRotation or vec3(0.0, 0.0, 0.0)
    local headingOffset = Config.ModelHeadingOffset or 0.0
    SetEntityRotation(entity, rotation.x + 0.0, rotation.y + 0.0, (heading or 0.0) + rotation.z + headingOffset + 0.0, 2, true)
end

local function spawnMachine(machine)
    if SpawnedObjects[machine.id] and DoesEntityExist(SpawnedObjects[machine.id]) then
        return
    end

    local model = ensureModelLoaded(machine.object or Config.Model)
    if not model then return end

    local obj = CreateObjectNoOffset(model, machine.x, machine.y, machine.z, false, false, false)
    PlaceObjectOnGroundProperly(obj)
    applyMachineRotation(obj, machine.heading or 0.0)
    FreezeEntityPosition(obj, true)
    SetEntityInvincible(obj, true)
    SetEntityAsMissionEntity(obj, true, true)

    SpawnedObjects[machine.id] = obj

    if Config.UseOxTarget and GetResourceState('ox_target') == 'started' then
        exports.ox_target:addLocalEntity(obj, {
            {
                name = ('slc_vending_buy_%s'):format(machine.id),
                icon = Config.InteractionIcon,
                label = ('Apri %s'):format(machine.name),
                distance = 1.8,
                onSelect = function()
                    local playerData = ESX.GetPlayerData()
                    if playerData and playerData.identifier == machine.owner then
                        SetNuiFocus(true, true)
                        NUIOpen = true
                        CurrentMachineId = machine.id
                        createAppearanceCamera()
                        SendNUIMessage({ action = 'openVendor', machine = makePublicMachine(Machines[machine.id]) })
                    else
                        SetNuiFocus(true, true)
                        NUIOpen = true
                        CurrentMachineId = machine.id
                        createAppearanceCamera()
                        SendNUIMessage({ action = 'openBuyer', machine = makePublicMachine(Machines[machine.id]) })
                    end
                end
            }
        })
    end
end

local function refreshObjects()
    for machineId, entity in pairs(SpawnedObjects) do
        if not Machines[machineId] then
            if DoesEntityExist(entity) then
                DeleteEntity(entity)
            end
            SpawnedObjects[machineId] = nil
        end
    end

    local ped = PlayerPedId()
    local pCoords = GetEntityCoords(ped)

    for machineId, machine in pairs(Machines) do
        local distance = #(pCoords - vec3(machine.x, machine.y, machine.z))
        if distance <= Config.SpawnDistance then
            spawnMachine(machine)
        else
            deleteSpawned(machineId)
        end
    end
end

RegisterNetEvent('slc_vending:client:syncMachines', function(snapshot)
    Machines = snapshot or {}
    refreshObjects()
    refreshBlips()

    if NUIOpen then
        SendNUIMessage({ action = 'syncMachines', machines = Machines })
    end
end)

CreateThread(function()
    Wait(1000)
    requestSync()
end)

CreateThread(function()
    while true do
        refreshObjects()
        Wait(3000)
    end
end)

if not Config.UseOxTarget then
    CreateThread(function()
        while true do
            local wait = 1000
            local ped = PlayerPedId()
            local pCoords = GetEntityCoords(ped)
            local playerData = ESX.GetPlayerData()
            local shown = false

            for machineId, machine in pairs(Machines) do
                local distance = #(pCoords - vec3(machine.x, machine.y, machine.z))

                if Config.EnableMarker and distance <= Config.MarkerDistance then
                    wait = 0
                    DrawMarker(
                        Config.MarkerType,
                        machine.x, machine.y, machine.z + 1.1,
                        0.0, 0.0, 0.0,
                        0.0, 0.0, 0.0,
                        Config.MarkerScale.x, Config.MarkerScale.y, Config.MarkerScale.z,
                        Config.MarkerColor[1], Config.MarkerColor[2], Config.MarkerColor[3], Config.MarkerColor[4],
                        false, true, 2, false, nil, nil, false
                    )
                end

                if distance <= Config.TargetDistance then
                    wait = 0
                    shown = true
                    ActiveTextMachine = machineId

                    if Config.UseTextUI and not lib.isTextUIOpen() then
                        lib.showTextUI(('[E] Interagisci con %s'):format(machine.name))
                    end

                    if IsControlJustReleased(0, 38) and not NUIOpen then
                        CurrentMachineId = machineId
                        NUIOpen = true
                        SetNuiFocus(true, true)
                        createAppearanceCamera()

                        if playerData and playerData.identifier == machine.owner then
                            SendNUIMessage({ action = 'openVendor', machine = makePublicMachine(machine) })
                        else
                            SendNUIMessage({ action = 'openBuyer', machine = makePublicMachine(machine) })
                        end
                    end
                end
            end

            if Config.UseTextUI and not shown and lib.isTextUIOpen() then
                lib.hideTextUI()
                ActiveTextMachine = nil
            end

            Wait(wait)
        end
    end)
end

RegisterCommand(Config.PlaceCommand, function()
    local input = lib.inputDialog('Piazza distributore', {
        { type = 'input', label = 'Nome distributore', required = true, default = Config.DefaultName, max = 40 },
        { type = 'number', label = 'PIN (4 cifre o più)', required = true, min = 0, max = 999999 },
    })

    if not input then return end

    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local forward = GetEntityForwardVector(ped)
    local placeCoords = vec3(coords.x + forward.x * 1.0, coords.y + forward.y * 1.0, coords.z - 1.0)

    ESX.TriggerServerCallback('slc_vending:server:placeMachine', function(success, response)
        if success then
            notify(Config.Locale.placed, 'success')
        else
            notify(response or 'Errore nel piazzamento.', 'error')
        end
    end, {
        name = trim(input[1]),
        pin = tostring(input[2]),
        object = Config.ModelName,
        heading = GetEntityHeading(ped),
        coords = {
            x = placeCoords.x,
            y = placeCoords.y,
            z = placeCoords.z
        },
        items = {}
    })
end, false)

RegisterCommand(Config.RemoveCommand, function()
    local machineId = CurrentMachineId

    if not machineId then
        local ped = PlayerPedId()
        local pCoords = GetEntityCoords(ped)
        local closest, dist = nil, 999.0
        for id, machine in pairs(Machines) do
            local d = #(pCoords - vec3(machine.x, machine.y, machine.z))
            if d < dist then
                dist = d
                closest = id
            end
        end
        if dist <= 2.5 then
            machineId = closest
        end
    end

    if not machineId then
        return notify('Nessun distributore vicino.', 'error')
    end

    ESX.TriggerServerCallback('slc_vending:server:removeMachine', function(success, response)
        if success then
            notify(Config.Locale.removed, 'success')
            closeUI()
        else
            notify(response or 'Errore rimozione distributore.', 'error')
        end
    end, machineId)
end, false)

RegisterNUICallback('close', function(_, cb)
    closeUI()
    cb('ok')
end)

RegisterNUICallback('rotate', function(data, cb)
    local dir = tonumber(data.dir) or 0.0
    if dir ~= 0.0 then
        local ped = PlayerPedId()
        local heading = GetEntityHeading(ped)
        SetEntityHeading(ped, heading + dir)
    end
    cb('ok')
end)

RegisterNUICallback('zoom', function(data, cb)
    local offset = tonumber(data.offset) or 1.5
    if uiCamera and DoesCamExist(uiCamera) then
        local coords = GetEntityCoords(PlayerPedId())
        SetCamCoord(uiCamera, coords.x + 0.3, coords.y + offset, coords.z + 0.7)
    end
    cb('ok')
end)

RegisterNUICallback('verifyPin', function(data, cb)
    ESX.TriggerServerCallback('slc_vending:server:verifyPin', function(success, response)
        if success then
            cb({
                success = true,
                machine = response.machine,
                inventory = response.inventory
            })
        else
            cb({ success = false, message = response })
        end
    end, data.machineId, data.pin)
end)

RegisterNUICallback('saveSlot', function(data, cb)
    ESX.TriggerServerCallback('slc_vending:server:saveSlot', function(success, response)
        if success then
            cb({
                success = true,
                machine = response.machine,
                inventory = response.inventory
            })
        else
            cb({ success = false, message = response })
        end
    end, data.machineId, data.slot, data.payload)
end)

RegisterNUICallback('depositItem', function(data, cb)
    ESX.TriggerServerCallback('slc_vending:server:depositItem', function(success, response)
        if success then
            cb({
                success = true,
                machine = response.machine,
                inventory = response.inventory,
                moved = response.moved
            })
        else
            cb({ success = false, message = response })
        end
    end, data.machineId, data.slot, data.payload)
end)

RegisterNUICallback('withdrawStock', function(data, cb)
    ESX.TriggerServerCallback('slc_vending:server:withdrawStock', function(success, response)
        if success then
            cb({
                success = true,
                machine = response.machine,
                inventory = response.inventory,
                moved = response.moved
            })
        else
            cb({ success = false, message = response })
        end
    end, data.machineId, data.slot, data.quantity)
end)

RegisterNUICallback('buy', function(data, cb)
    ESX.TriggerServerCallback('slc_vending:server:buyItem', function(success, response)
        if success then
            cb({ success = true, data = response })
        else
            cb({ success = false, message = response })
        end
    end, data.machineId, data.slot, data.quantity)
end)

RegisterNUICallback('withdrawBalance', function(data, cb)
    ESX.TriggerServerCallback('slc_vending:server:withdrawBalance', function(success, response)
        if success then
            cb({ success = true, amount = response })
        else
            cb({ success = false, message = response })
        end
    end, data.machineId)
end)

RegisterNUICallback('removeMachine', function(data, cb)
    ESX.TriggerServerCallback('slc_vending:server:removeMachine', function(success, response)
        if success then
            cb({ success = true, data = response })
        else
            cb({ success = false, message = response })
        end
    end, data.machineId)
end)

RegisterNUICallback('requestRefresh', function(_, cb)
    requestSync()
    cb({ success = true })
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then return end
    closeUI()
    for machineId in pairs(SpawnedObjects) do
        deleteSpawned(machineId)
    end
    for machineId in pairs(MachineBlips) do
        deleteBlip(machineId)
    end
end)
