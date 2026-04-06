local hideHud = require("config.main").hideHud

-- Lock to prevent multiple simultaneous character loading
local isLoadingCharacter = false

local function setTargetingState(enabled)
    if GetResourceState("qb-target") ~= "started" then
        return
    end

    pcall(function()
        exports["qb-target"]:AllowTargeting(enabled)
    end)
end

function closeMulticharacter()
    SetNuiFocus(false, false)
    DoScreenFadeOut(5000)
    CamDestroy(true)

    while not IsScreenFadedOut() do
        Wait(0)
    end

    ClearScenarioModes()
    Wait(500)
    WeatherAndTime(false)
    
    print("^[2DEBUG^7] Ending tutorial session...")
    NetworkEndTutorialSession()

    local timeout = 100
    while NetworkIsInTutorialSession() and timeout > 0 do
        Wait(0)
        timeout = timeout - 1
    end
    
    if NetworkIsInTutorialSession() then
        print("^[2DEBUG^7] WARNING: Tutorial session still active!")
    else
        print("^[2DEBUG^7] Tutorial session ended successfully")
    end

    SetTimecycleModifier("default")
    hideHud(false)
    setTargetingState(true)
    
    -- Ensure player ped is correctly set up for interactions
    local ped = PlayerPedId()
    SetEntityInvincible(ped, false)
    FreezeEntityPosition(ped, false)
    print("^[2DEBUG^7] Player ped ready - invincible: false, frozen: false")
end

RegisterNUICallback("createCharacter", function(data, cb)
    cb("ok")
    
    -- Prevent multiple character creation/loading
    if isLoadingCharacter then
        print("^[2DEBUG^7] Character creation already in progress, ignoring")
        return
    end
    isLoadingCharacter = true

    local setModel = require("modules.client.utils").setModel

    closeMulticharacter()

    if "male" == data.gender then
        data.gender = 0
        setModel(1885233650)
    elseif "female" == data.gender then
        data.gender = 1
        setModel(-1667301416)
    end

    MultiDebug("Creating character with data:", data)

    SetEntityVisible(PlayerPedId(), true, false)
    local success, citizenid = lib.callback.await("um-ronin-multicharacter:createNewCharacter", false, data)
    
    if success and citizenid then
        print("^[2DEBUG^7] Character created:", citizenid, "- now loading...")
        -- Now load the character
        print("^[2DEBUG^7] Calling loadChar for citizenid:", citizenid)
        local loaded = lib.callback.await("um-ronin-multicharacter:loadChar", false, citizenid)
        print("^[2DEBUG^7] Character loaded result:", loaded)
    else
        print("^[2DEBUG^7] Character creation failed or no citizenid - success:", success, "citizenid:", citizenid)
        isLoadingCharacter = false
    end
    
    DoScreenFadeIn(1000)
end)

RegisterNUICallback("wakeUP", function(data, cb)
    cb("ok")
    
    -- Prevent multiple character loading
    if isLoadingCharacter then
        print("^[2DEBUG^7] Character loading already in progress, ignoring")
        return
    end
    isLoadingCharacter = true
    
    closeMulticharacter()
    lib.callback.await("um-ronin-multicharacter:loadChar", false, data.citizenid)
end)

RegisterNUICallback("deleteCharacter", function(data, cb)
    print("[DEBUG] deleteCharacter NUI callback received:", json.encode(data), "type:", type(data))
    
    -- Extract cid from various possible data formats
    local cid = nil
    
    if type(data) == "string" then
        -- Direct string: "char2:license..." or "2"
        cid = data
        print("[DEBUG] Data is string, using directly:", cid)
    elseif type(data) == "table" then
        cid = data.cid or data.id or data.characterId or data.slot
        print("[DEBUG] Extracted cid from table:", cid)
    elseif type(data) == "number" then
        cid = tostring(data)
        print("[DEBUG] Using data directly as cid:", cid)
    end
    
    if not cid then
        print("[ERROR] Could not extract cid from deleteCharacter data")
        cb("error")
        return
    end
    
    -- Pass the citizenid string to server (server will extract the number)
    local result = lib.callback.await("um-ronin-multicharacter:server:deleteCharacter", false, cid)
    cb(result and "ok" or "error")
end)

RegisterNUICallback("redeemCode", function(data, cb)
    local result, message = lib.callback.await("um-ronin-multicharacter:redeem", false, data.code)
    cb({
        result = result,
        message = message
    })
end)

RegisterNUICallback("exitGame", function(_, cb)
    cb("ok")
    TriggerServerEvent("um-ronin-multicharacter:exitGame")
end)

-- Command to open ped menu for character customization
RegisterCommand("pedmenu", function()
    if GetResourceState("illenium-appearance") == "started" then
        local config = {
            components = true,
            props = true,
            headBlend = true,
            faceFeatures = true,
            headOverlays = true,
            tattoos = true
        }
        exports['illenium-appearance']:startPlayerCustomization(config)
        MultiDebug("Opened illenium-appearance ped menu via command")
    else
        MultiDebug("illenium-appearance not available")
    end
end, false)

-- Event to open ped menu for character customization (can be triggered by other scripts)
RegisterNetEvent("um-ronin-multicharacter:openPedMenu", function()
    if GetResourceState("illenium-appearance") == "started" then
        local config = {
            components = true,
            props = true,
            headBlend = true,
            faceFeatures = true,
            headOverlays = true,
            tattoos = true
        }
        exports['illenium-appearance']:startPlayerCustomization(config)
        MultiDebug("Opened illenium-appearance ped menu via event")
    else
        MultiDebug("illenium-appearance not available")
    end
end)

RegisterNUICallback("deletePartner", function(data, cb)
    cb("ok")
    DeletePartner(data and data.citizenid)
end)

RegisterNUICallback("rotateCharacter", function(data, cb)
    cb("ok")

    if not cache.ped or not DoesEntityExist(cache.ped) then
        return
    end

    local currentHeading = GetEntityHeading(cache.ped)
    local deltaX = data.deltaX or 0
    local newHeading = currentHeading + (deltaX * 0.5)

    if newHeading > 360 then
        newHeading = newHeading - 360
    elseif newHeading < 0 then
        newHeading = newHeading + 360
    end

    SetEntityHeading(cache.ped, newHeading)
end)

AddEventHandler("onResourceStop", function(resourceName)
    if resourceName ~= GetCurrentResourceName() then
        return
    end
    ClearScenarioModes()
end)
