local config = require("config.main")
local utils = require("modules.client.utils")

local nuiReady = false
local characterCache = {}
local openingSession = false

local function setTargetingState(enabled)
    if GetResourceState("qb-target") ~= "started" then
        return
    end

    pcall(function()
        exports["qb-target"]:AllowTargeting(enabled)
    end)
end

NetworkStartSoloTutorialSession()
SetEntityVisible(PlayerPedId(), false, false)

function previewPed(citizenId, cacheIndex)
    if not citizenId then
        return
    end

    local clothing = nil
    local model = nil
    local cachedEntry = characterCache[cacheIndex]

    -- Check if we have cached appearance data
    if cachedEntry and cachedEntry.appearance then
        clothing = cachedEntry.appearance.clothing
        model = cachedEntry.appearance.model
        MultiDebug("[CACHE] Using cached appearance for: " .. citizenId)
    -- Check if we have raw skin data in cache (from getAllCharacters)
    elseif cachedEntry and cachedEntry.skin then
        print("^[2DEBUG^7] previewPed - Raw skin from cache:", cachedEntry.skin)
        local skinData = json.decode(cachedEntry.skin)
        print("^[2DEBUG^7] previewPed - Decoded skinData:", json.encode(skinData))
        if skinData then
            model = skinData.model or "mp_m_freemode_01"
            print("^[2DEBUG^7] previewPed - Extracted model:", model)
            clothing = skinData
            -- Remove model from clothing data
            if clothing then
                clothing = table.clone(clothing)
                clothing.model = nil
            end
            print("^[2DEBUG^7] previewPed - Final clothing (model removed):", json.encode(clothing))
            -- Cache the parsed appearance
            if not characterCache[cacheIndex].appearance then
                characterCache[cacheIndex].appearance = {}
            end
            characterCache[cacheIndex].appearance = {
                clothing = clothing,
                model = model
            }
            MultiDebug("[CACHE] Parsed skin data for: " .. citizenId .. ", model: " .. tostring(model))
        end
    else
        -- Fetch from server
        clothing, model = lib.callback.await("um-ronin-multicharacter:server:getClothing", false, citizenId)

        if model then
            if not characterCache[cacheIndex] then
                characterCache[cacheIndex] = {}
            end
            characterCache[cacheIndex].appearance = {
                clothing = clothing,
                model = model
            }
            MultiDebug("[CACHE] Fetched and cached data for: " .. citizenId)
        end
    end

    if not model then
        SetEntityVisible(PlayerPedId(), false, false)
        warn("No model found for preview, citizenId: " .. tostring(citizenId))
        return
    end

    -- Handle case where clothing is nil or empty (new character)
    -- Check if components and props arrays have actual data
    local hasComponents = clothing and clothing.components and #clothing.components > 0
    local hasProps = clothing and clothing.props and #clothing.props > 0
    local hasHeadBlend = clothing and clothing.headBlend and clothing.headBlend.shapeFirst ~= nil
    local isEmptySkin = not hasComponents and not hasProps and not hasHeadBlend
    
    if not clothing or isEmptySkin then
        print("^[2DEBUG^7] New character or empty appearance, using defaults")
        clothing = nil
    end

    print("^[2DEBUG^7] previewPed - Setting model:", model)
    utils.setModel(model)
    
    -- Wait for model to fully load before applying appearance
    Wait(500)
    
    print("^[2DEBUG^7] previewPed - Applying appearance:", json.encode(clothing))
    
    -- For new characters with empty appearance, set default variations
    if not clothing or (type(clothing) == "table" and not next(clothing)) then
        SetPedDefaultComponentVariation(PlayerPedId())
        print("^[2DEBUG^7] Applied default component variation for new character")
    else
        SetAppearance(PlayerPedId(), clothing)
    end
    
    SetEntityVisible(PlayerPedId(), true, false)
    MultiDebug("[previewPed] COMPLETED for citizenId: " .. citizenId)
end

function loadingCharacter(characterData, totalSlots, deleteAccess)
    MultiDebug("[loadingCharacter] STARTED")

    local playerPed = PlayerPedId()

    local jobName = characterData and characterData.job and characterData.job.name
    local gangName = characterData and characterData.gang and characterData.gang.name

    local selectedLocation = utils.getSelectedCoords(
        jobName or "unknown",
        gangName or "unknown",
        config.randomCoords
    )

    local coords = selectedLocation.coords
    if not characterData then
        coords = config.registerShowCoords
    end

    utils.reqAndSetPlayer(coords, playerPed)

    local distance = utils.getPedDistance(coords, playerPed)
    while distance > 1.0 do
        Wait(0)
        MultiDebug("Loading character spawn collision, distance:", distance)
        distance = utils.getPedDistance(coords, playerPed)
        SetEntityCoordsNoOffset(playerPed, coords.x, coords.y, coords.z, false, false, false)

        local heading = coords and coords.w or 0.0
        SetEntityHeading(playerPed, heading)
    end

    NetworkStartSoloTutorialSession()

    while not NetworkIsInTutorialSession() do
        Wait(0)
    end

    Wait(1500)
    DisplayRadar(false)
    ShutdownLoadingScreen()
    ShutdownLoadingScreenNui()
    config.hideHud(true)
    WeatherAndTime(config.weatherAndTimeForce.enable)
    SetFollowPedCamViewMode(2)

    lib.callback.await("setBucketRonin")

    if characterData then
        SetEntityVisible(playerPed, true, false)

        local emote = selectedLocation.emote
        if not emote then
            emote = { animName = utils.getRandomEmote() }
        end

        SetScenarioModes({
            citizenid = characterData and characterData.citizenid,
            coords = coords,
            camMode = selectedLocation.camMode,
            emote = emote
        })
    end

    DoScreenFadeIn(100)

    local camMode = (characterData and selectedLocation.camMode) or 4
    local camOptions = (characterData and selectedLocation.camOptions) or nil

    local cameraReady = Citizen.Await(CamCreate(camMode, camOptions))

    Wait(500)
    MultiDebug("Camera ready, showing NUI")

    if cameraReady then
        print("^[2DEBUG^7] NUI: Showing character selection")
        SetNuiFocus(true, true)
        SendNUIMessage({
            type = "open",
            data = {
                character = characterData or false,
                remainingSlots = characterData and (totalSlots - #characterCache) or totalSlots,
                characterCount = characterData and #characterCache or 0,
                deleteAccess = (characterData and deleteAccess) or false
            }
        })
    else
        print("^[2DEBUG^7] NUI: Camera NOT ready!")
    end
end

RegisterNetEvent("um-ronin-multicharacter:sessionStarted", function()
    print("^[2DEBUG^7] Session: sessionStarted event FIRED")
    if openingSession then
        MultiDebug("sessionStarted ignored because the Ronin lobby is already opening")
        return
    end

    print("^[2DEBUG^7] Session: nuiReady =", nuiReady)

    openingSession = true
    local ok, err = xpcall(function()
        DoScreenFadeOut(0)
        SetEntityVisible(PlayerPedId(), false, false)
        SetNuiFocus(false, false)
        setTargetingState(false)

        print("^[2DEBUG^7] Session: Fetching all characters...")
        local characters, totalSlots, hasDeleteAccess = lib.callback.await("um-ronin-multicharacter:server:getAllCharacters", false)

        print("^[2DEBUG^7] Session: Characters received:", json.encode(characters))
        
        characterCache = characters or {}

        local firstCharacter = characterCache and characterCache[1]

        print("^[2DEBUG^7] Session: characterCache length:", #characterCache)
        print("^[2DEBUG^7] Session: firstCharacter:", firstCharacter and firstCharacter.citizenid or "nil")

        MultiDebug("First character data fetched:", (firstCharacter and firstCharacter.citizenid) or "No character found")

        previewPed(firstCharacter and firstCharacter.citizenid, 1)
        loadingCharacter(firstCharacter, totalSlots, hasDeleteAccess)
    end, debug.traceback)

    openingSession = false

    if not ok then
        warn(("Failed to open Ronin session: %s"):format(err))
    end
end)

RegisterNUICallback("changeCharacter", function(data, cb)
    print("^[2DEBUG^7] changeCharacter called with data:", json.encode(data))
    
    local characterData = characterCache and characterCache[data]
    print("^[2DEBUG^7] changeCharacter - characterData:", characterData and characterData.citizenid or "nil")
    print("^[2DEBUG^7] changeCharacter - characterCache length:", #characterCache)
    for i, char in ipairs(characterCache) do
        print("^[2DEBUG^7] Cache["..i.."]:", char.citizenid, "skin:", char.skin and "yes" or "no")
    end

    if not (characterData and characterData.citizenid) then
        return warn("No character data found for key: " .. tostring(data))
    end

    local playerPed = PlayerPedId()
    local fadeInDuration = 50

    local jobName = characterData and characterData.job and characterData.job.name
    local gangName = characterData and characterData.gang and characterData.gang.name

    local selectedLocation = utils.getSelectedCoords(
        jobName or "unknown",
        gangName or "unknown",
        false
    )

    local coords = selectedLocation.coords
    local distance = utils.getPedDistance(selectedLocation.coords, playerPed)

    ClearScenarioModes()

    if distance > 50 then
        fadeInDuration = 500
    end

    DoScreenFadeOut(50)

    while not IsScreenFadedOut() do
        Wait(0)
    end

    CamDestroy()
    utils.reqAndSetPlayer(coords, playerPed)
    previewPed(characterData.citizenid, data)

    Wait(100)

    local emote = selectedLocation.emote
    if not emote then
        emote = { animName = utils.getRandomEmote() }
    end

    SetScenarioModes({
        coords = coords,
        citizenid = characterData.citizenid,
        camMode = selectedLocation.camMode,
        emote = emote
    })

    Citizen.Await(CamCreate(selectedLocation.camMode, selectedLocation.camOptions, true))

    DoScreenFadeIn(fadeInDuration)

    while not IsScreenFadedIn() do
        Wait(0)
    end

    cb({ newCharacter = characterData })
end)

RegisterNUICallback("getLoadingData", function(_, cb)
    local locale = GetConvar("ox:locale", "en")
    local localeData = lib.loadJson("locales." .. locale)
    local nuiLocale = localeData.nui

    local kvp = require("modules.client.kvp")
    local settings = kvp.getSettings()

    cb({
        locale = nuiLocale,
        settingsData = settings,
        storeURL = config.storeURL,
        logoURL = config.logoURL,
        credits = config.credits
    })

    MultiDebug("Sent loading data to NUI")
end)

lib.callback.register("getNextAvailableCid", function()
    if not next(characterCache) then
        return 1
    end

    local usedCids = {}
    for i = 1, #characterCache do
        local cid = characterCache[i] and characterCache[i].cid
        if cid then
            usedCids[cid] = true
        end
    end

    local nextCid = 1
    while usedCids[nextCid] do
        nextCid = nextCid + 1
    end

    return nextCid
end)

RegisterNetEvent("um-ronin-multicharacter:saveCharacterKVP", function(data)
    if GetInvokingResource() then
        return
    end

    if not data then
        return
    end

    local playerData = GetPlayerData()
    local citizenId = playerData and playerData.citizenid

    local kvp = require("modules.client.kvp")
    kvp.setHeightOrBackstory(citizenId, data.height, data.backstory)

    MultiDebug("Character KVP saved for setHeightOrBackstory")
end)

RegisterNUICallback("roninReady", function(_, cb)
    cb("ok")
    nuiReady = true
    MultiDebug("Ronin is ready")
end)

if config.manuelStart then
    return
end

CreateThread(function()
    while true do
        Wait(0)

        if NetworkIsSessionStarted() and nuiReady then
            Wait(300)

            pcall(function()
                exports.spawnmanager:setAutoSpawn(false)
            end)

            if config.experimentalCrashPreventionForYmtLimits then
                local pedModels = { -1667301416, 1885233650 }
                for _, modelHash in pairs(pedModels) do
                    lib.requestModel(modelHash)
                end
            end

            TriggerEvent("um-ronin-multicharacter:sessionStarted")
            break
        end
    end

    while NetworkIsInTutorialSession() do
        SetEntityInvincible(PlayerPedId(), true)
        Wait(250)
    end

    SetEntityInvincible(PlayerPedId(), false)
end)
