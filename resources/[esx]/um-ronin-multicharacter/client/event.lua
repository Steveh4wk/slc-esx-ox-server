local defaultSpawnCoords = require 'config.main'.defaultSpawnCoords
local reqAndSetPlayer = require 'modules.client.utils'.reqAndSetPlayer

local appearanceOpen = false

RegisterNetEvent('esx:playerLoaded', function()
    print("^[2DEBUG^7] Client: esx:playerLoaded event received - Handled by multichar logic")
    -- Prevent ESX from automatically opening appearance
    if appearanceOpen then return end
end)

RegisterNetEvent('um-ronin-multicharacter:spawnLastLocation', function(data)
    if GetInvokingResource() then return end

    local ped = PlayerPedId()
    local coords = type(data.lastloc) == 'string' and json.decode(data.lastloc) or data.lastloc

    reqAndSetPlayer(coords, ped)

    SetEntityVisible(ped, true, false)
    FreezeEntityPosition(ped, false)

    Wait(1000)
    DoScreenFadeIn(1000)
end)


RegisterNetEvent('um-ronin-multicharacter:outsideSpawnForNewCharacter', function()
    print("^[2DEBUG^7] Client: outsideSpawnForNewCharacter EVENT RECEIVED")
    if GetInvokingResource() then return end
    if appearanceOpen then 
        print("^[3WARN^7] Client: Appearance already open, skipping duplicate call")
        return 
    end
    print("^[2DEBUG^7] Client: Not invoked by resource, continuing")

    appearanceOpen = true

    local defaultSpawnCoords = require 'config.main'.defaultSpawnCoords
    local ped = PlayerPedId()
    print("^[2DEBUG^7] Client: Ped ID:", ped)

    reqAndSetPlayer(defaultSpawnCoords, ped)
    
    -- Ensure ped is properly loaded and visible
    Wait(1000)
    
    print("^[2DEBUG^7] Client: Setting up ped before fade in")
    
    -- Force default component variation BEFORE fade in
    SetPedDefaultComponentVariation(ped)
    SetPedComponentVariation(ped, 0, 0, 0, 2)
    
    -- Ensure ped is visible and properly positioned
    SetEntityVisible(ped, true, false)
    FreezeEntityPosition(ped, true) -- Keep frozen during customization
    
    -- Reset ped head blend data and face features for clean start
    SetPedHeadBlendData(ped, 0, 0, 0, 0, 0, 0, 0.0, 0.0, 0.0, false)
    
    print("^[2DEBUG^7] Client: Ped setup complete, doing screen fade in")

    DoScreenFadeIn(1000)
    while not IsScreenFadedIn() do
        Wait(10)
    end
    
    print("^[2DEBUG^7] Client: Screen faded in, checking ped")
    local currentModel = GetEntityModel(ped)
    local visible = IsEntityVisible(ped)
    print("^[2DEBUG^7] Ped exists:", DoesEntityExist(ped), "Model:", currentModel, "Visible:", visible)
    
    print("^[2DEBUG^7] Client: Checking illenium-appearance state")
    local illeniumState = GetResourceState("illenium-appearance")
    print("^[2DEBUG^7] illenium-appearance state:", illeniumState)

    if illeniumState == "started" then
        print("^[2DEBUG^7] Client: Ensuring ped is ready for customization")
        
        -- IMPORTANT: Get fresh ped reference after all the waiting
        ped = PlayerPedId()
        
        -- Ensure ped has a valid model and is visible
        local currentModel = GetEntityModel(ped)
        print("^[2DEBUG^7] Current ped model:", currentModel)
        
        -- If model is not a freemode model, set it
        if currentModel ~= 1885233650 and currentModel ~= -1667301416 then
            print("^[2DEBUG^7] Setting default male model")
            local utils = require("modules.client.utils")
            utils.setModel("mp_m_freemode_01")
            Wait(500)
            ped = PlayerPedId()
        end
        
        -- Ensure ped is visible and frozen
        SetEntityVisible(ped, true, false)
        FreezeEntityPosition(ped, true)
        
        -- Apply default component variation BEFORE opening illenium
        SetPedDefaultComponentVariation(ped)
        Wait(100)
        
        -- Also set some basic components to ensure visibility
        SetPedComponentVariation(ped, 0, 0, 0, 2)  -- Head
        SetPedComponentVariation(ped, 2, 0, 0, 2)  -- Hair
        SetPedComponentVariation(ped, 3, 0, 0, 2)  -- Torso
        SetPedComponentVariation(ped, 4, 0, 0, 2)  -- Legs
        SetPedComponentVariation(ped, 6, 0, 0, 2)  -- Shoes
        SetPedComponentVariation(ped, 8, 0, 0, 2)  -- Undershirt
        SetPedComponentVariation(ped, 11, 0, 0, 2) -- Jacket
        
        -- Small delay to ensure everything is ready
        Wait(300)
        
        local customizationOptions = {
            ped = true,
            headBlend = true,
            faceFeatures = true,
            headOverlays = true,
            components = true,
            componentConfig = {
                masks = true,
                upperBody = true,
                lowerBody = true,
                bags = true,
                shoes = true,
                scarfAndChains = true,
                bodyArmor = true,
                shirts = true,
                decals = true,
                jackets = true
            },
            props = true,
            propConfig = {
                hats = true,
                glasses = true,
                ear = true,
                watches = true,
                bracelets = true
            },
            tattoos = true,
            enableExit = false
        }
        
        local function onCustomizationComplete(appearance)
            print("^[2DEBUG^7] illenium-appearance callback received:", appearance ~= nil)
            appearanceOpen = false
            
            SetNuiFocus(false, false)
            SetNuiFocusKeepInput(false)
            
            SendNUIMessage(json.encode({
                type = "appearance_hide",
                payload = {}
            }))
            
            Wait(100)
            
            if appearance then
                TriggerServerEvent('illenium-appearance:server:saveAppearance', appearance)
                print("^[2DEBUG^7] Appearance saved to server")
            end
            
            print("^[2DEBUG^7] Spawning player after customization")
            
            Wait(500)
            
            local ped = PlayerPedId()
            reqAndSetPlayer(defaultSpawnCoords, ped)
            
            SetEntityVisible(ped, true, false)
            FreezeEntityPosition(ped, false)
            
            DoScreenFadeIn(1000)
            
            print("^[2DEBUG^7] Player spawned, customization complete")
        end
        
        local success, err = pcall(function()
            exports['illenium-appearance']:startPlayerCustomization(onCustomizationComplete, customizationOptions)
        end)
        
        if not success then
            print("^[1ERROR^7] illenium-appearance export failed:", err)
        else
            print("^[2DEBUG^7] Client: Export called!")
        end
    else
        print("^[1ERROR^7] illenium-appearance not started, cannot open customization")
    end
end)