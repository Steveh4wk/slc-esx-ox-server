--[[
    um-multicharacter - Client
    Sistema multicharacter stabile per ESX + illenium-appearance
    Preview ped separati, no race condition, skin corretta
]]

-- ============================================================================
-- CONFIGURATION
-- ============================================================================

local Config = {
    previewCoords = vector4(-812.0, 175.0, 76.7, 112.0),
    previewCamCoords = vector3(-816.0, 178.0, 77.0),
    previewCamRot = vector3(0.0, 0.0, 240.0),
    defaultSpawn = vector4(-1037.11, -2732.96, 20.17, 0.0),
    maxCharacters = 4
}

-- ============================================================================
-- STATE
-- ============================================================================

local previewPeds = {}      -- Cache peds per slot
local currentPreview = nil  -- Slot attualmente mostrato
local characterCache = {}   -- Dati character ricevuti dal server
local isInSession = false   -- Se siamo in multicharacter
local previewCam = nil      -- Camera preview

-- ============================================================================
-- UTILITY FUNCTIONS
-- ============================================================================

---Debug print
local function debug(...)
    print('[^2um-multicharacter^7]', ...)
end

---Convert model name to hash
---@param model string|number
---@return number
local function getModelHash(model)
    if type(model) == 'number' then return model end
    if type(model) == 'string' then
        return GetHashKey(model)
    end
    return GetHashKey('mp_m_freemode_01')
end

---Request model with timeout
---@param model string|number
---@param timeout number
---@return boolean
local function requestModel(model, timeout)
    timeout = timeout or 5000
    local hash = getModelHash(model)
    
    if not IsModelValid(hash) then
        debug('[^1ERROR^7] Invalid model:', model)
        return false
    end
    
    RequestModel(hash)
    
    local startTime = GetGameTimer()
    while not HasModelLoaded(hash) do
        if GetGameTimer() - startTime > timeout then
            debug('[^1ERROR^7] Model load timeout:', model)
            return false
        end
        Wait(10)
    end
    
    return true
end

---Clear all preview peds
local function clearPreviewPeds()
    for slot, ped in pairs(previewPeds) do
        if DoesEntityExist(ped) then
            DeleteEntity(ped)
        end
    end
    previewPeds = {}
    currentPreview = nil
end

---Create preview camera
local function createPreviewCamera()
    if previewCam then return end
    
    previewCam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    SetCamCoord(previewCam, Config.previewCamCoords.x, Config.previewCamCoords.y, Config.previewCamCoords.z)
    SetCamRot(previewCam, Config.previewCamRot.x, Config.previewCamRot.y, Config.previewCamRot.z, 2)
    SetCamFov(previewCam, 30.0)
    SetCamActive(previewCam, true)
    RenderScriptCams(true, false, 0, true, true)
end

---Destroy preview camera
local function destroyPreviewCamera()
    if previewCam then
        RenderScriptCams(false, false, 0, true, true)
        DestroyCam(previewCam, false)
        previewCam = nil
    end
end

-- ============================================================================
-- PREVIEW PED SYSTEM (CRITICAL - NO RACE CONDITIONS)
-- ============================================================================

---Create preview ped for character
---@param slot number
---@param character table|nil
---@return number|nil (entity handle)
local function createPreviewPed(slot, character)
    -- Remove existing ped for this slot
    if previewPeds[slot] and DoesEntityExist(previewPeds[slot]) then
        DeleteEntity(previewPeds[slot])
    end
    
    -- Determine model
    local model = 'mp_m_freemode_01'
    if character and character.skin and character.skin.model then
        model = character.skin.model
    elseif character and character.gender == 1 then
        model = 'mp_f_freemode_01'
    end
    
    -- Request model with timeout
    if not requestModel(model, 5000) then
        model = 'mp_m_freemode_01'
        if not requestModel(model, 5000) then
            debug('[^1ERROR^7] Failed to load default model')
            return nil
        end
    end
    
    -- Create ped (NOT player ped - separate entity)
    local hash = getModelHash(model)
    local ped = CreatePed(4, hash, Config.previewCoords.x, Config.previewCoords.y, Config.previewCoords.z, Config.previewCoords.w, false, false)
    
    -- Wait for ped to exist
    local timeout = 50
    while not DoesEntityExist(ped) and timeout > 0 do
        Wait(10)
        timeout = timeout - 1
    end
    
    if not DoesEntityExist(ped) then
        debug('[^1ERROR^7] Ped creation failed')
        SetModelAsNoLongerNeeded(hash)
        return nil
    end
    
    -- Setup ped
    FreezeEntityPosition(ped, true)
    SetEntityInvincible(ped, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedCanRagdoll(ped, false)
    SetPedCanPlayAmbientAnims(ped, false)
    SetPedCanPlayAmbientBaseAnims(ped, false)
    SetEntityCollision(ped, false, false)
    SetEntityCompletelyDisableCollision(ped, false)
    
    -- Wait a frame for ped to fully initialize
    Wait(100)
    
    -- Apply appearance if exists
    if character and character.skin then
        -- Use illenium-appearance export
        local success, err = pcall(function()
            exports['illenium-appearance']:setPedAppearance(ped, character.skin)
        end)
        
        if not success then
            debug('[^1WARN^7] Failed to apply appearance:', err)
            -- Apply default variation as fallback
            SetPedDefaultComponentVariation(ped)
        end
    else
        -- New character - default variation
        SetPedDefaultComponentVariation(ped)
    end
    
    -- Make visible
    SetEntityVisible(ped, true, false)
    
    -- Cleanup model from memory
    SetModelAsNoLongerNeeded(hash)
    
    -- Store in cache
    previewPeds[slot] = ped
    
    debug('[^2DEBUG^7] Preview ped created for slot', slot, 'model:', model)
    return ped
end

---Show preview for specific slot
---@param slot number
---@param character table|nil
local function showPreview(slot, character)
    -- Hide all peds
    for s, ped in pairs(previewPeds) do
        if DoesEntityExist(ped) then
            SetEntityVisible(ped, s == slot, false)
        end
    end
    
    -- Create or show ped for this slot
    if not previewPeds[slot] or not DoesEntityExist(previewPeds[slot]) then
        createPreviewPed(slot, character)
    else
        SetEntityVisible(previewPeds[slot], true, false)
    end
    
    currentPreview = slot
end

-- ============================================================================
-- CHARACTER LOADING & SPAWNING
-- ============================================================================

---Load and spawn character
---@param citizenid string
---@param skin table|nil
local function spawnCharacter(citizenid, skin)
    isInSession = false
    
    -- Clear preview peds
    clearPreviewPeds()
    destroyPreviewCamera()
    
    -- Fade out
    DoScreenFadeOut(500)
    while not IsScreenFadedOut() do
        Wait(10)
    end
    
    -- End tutorial session
    NetworkEndTutorialSession()
    
    -- Set player visible
    local playerPed = PlayerPedId()
    SetEntityVisible(playerPed, true, false)
    FreezeEntityPosition(playerPed, false)
    SetEntityInvincible(playerPed, false)
    
    -- Get last position or default
    local spawnPos = Config.defaultSpawn
    for _, char in ipairs(characterCache) do
        if char.citizenid == citizenid and char.position then
            spawnPos = vector4(
                char.position.x or Config.defaultSpawn.x,
                char.position.y or Config.defaultSpawn.y,
                char.position.z or Config.defaultSpawn.z,
                char.position.w or Config.defaultSpawn.w
            )
            break
        end
    end
    
    -- Set player position
    SetEntityCoords(playerPed, spawnPos.x, spawnPos.y, spawnPos.z, false, false, false, false)
    SetEntityHeading(playerPed, spawnPos.w)
    
    -- Request collision
    RequestCollisionAtCoord(spawnPos.x, spawnPos.y, spawnPos.z)
    
    -- Fade in
    DoScreenFadeIn(1000)
    
    -- Apply skin after spawn
    if skin then
        Wait(500)
        local success, err = pcall(function()
            exports['illenium-appearance']:setPlayerAppearance(skin)
        end)
        
        if not success then
            debug('[^1WARN^7] Failed to apply player skin:', err)
        else
            debug('[^2DEBUG^7] Player skin applied successfully')
        end
    end
    
    -- Trigger inventory load
    TriggerEvent('esx:playerLoaded')
    
    debug('[^2DEBUG^7] Character spawned:', citizenid)
end

---Open appearance for new character
---@param citizenid string
local function openAppearanceForNewCharacter(citizenid)
    -- Wait for ESX to be ready
    local timeout = 100
    while not ESX.IsPlayerLoaded() and timeout > 0 do
        Wait(100)
        timeout = timeout - 1
    end
    
    -- Open illenium-appearance
    local success, err = pcall(function()
        exports['illenium-appearance']:startPlayerCustomization(function(appearance)
            if appearance then
                -- Save appearance
                TriggerServerEvent('um-multi:saveSkin', appearance)
                debug('[^2DEBUG^7] New character appearance saved')
                
                -- Spawn character
                spawnCharacter(citizenid, appearance)
            else
                -- Player cancelled - use default
                spawnCharacter(citizenid, nil)
            end
        end, {
            ped = true,
            headBlend = true,
            faceFeatures = true,
            headOverlays = true,
            components = true,
            props = true,
            allowExit = true
        })
    end)
    
    if not success then
        debug('[^1ERROR^7] Failed to open appearance:', err)
        -- Spawn anyway
        spawnCharacter(citizenid, nil)
    end
end

-- ============================================================================
-- SESSION MANAGEMENT
-- ============================================================================

---Start multicharacter session
local function startSession()
    if isInSession then return end
    isInSession = true
    
    -- Hide player
    local playerPed = PlayerPedId()
    SetEntityVisible(playerPed, false, false)
    FreezeEntityPosition(playerPed, true)
    SetEntityCoords(playerPed, Config.previewCoords.x, Config.previewCoords.y - 50.0, Config.previewCoords.z, false, false, false, false)
    
    -- Start tutorial session (blocks input)
    NetworkStartSoloTutorialSession()
    
    -- Get characters from server
    lib.callback('um-multi:getCharacters', false, function(characters)
        characterCache = characters or {}
        
        -- Create camera
        createPreviewCamera()
        
        -- Create preview peds for all characters
        for _, char in ipairs(characterCache) do
            createPreviewPed(char.slot, char)
            Wait(100) -- Small delay between spawns to prevent issues
        end
        
        -- Show first character or empty slot
        if #characterCache > 0 then
            showPreview(characterCache[1].slot, characterCache[1])
        else
            showPreview(1, nil)
        end
        
        -- Open UI (um-ronin compatibility)
        -- This would trigger your UI to open
        TriggerEvent('um-multicharacter:sessionStarted', characterCache)
        
        debug('[^2DEBUG^7] Session started with', #characterCache, 'characters')
    end)
end

---End session (logout)
local function endSession()
    isInSession = false
    clearPreviewPeds()
    destroyPreviewCamera()
    
    -- Start session again
    startSession()
end

-- ============================================================================
-- EVENT HANDLERS
-- ============================================================================

-- Session started event
RegisterNetEvent('um-multicharacter:sessionStarted', function(characters)
    -- This is where UI would be triggered
    -- For integration with um-ronin, trigger their NUI
    SendNUIMessage({
        type = 'open',
        data = {
            character = characters,
            remainingSlots = Config.maxCharacters - #characters
        }
    })
    SetNuiFocus(true, true)
end)

-- Character selected from UI
RegisterNUICallback('selectCharacter', function(data, cb)
    local slot = data.slot
    local citizenid = nil
    local character = nil
    
    -- Find character by slot
    for _, char in ipairs(characterCache) do
        if char.slot == slot then
            citizenid = char.citizenid
            character = char
            break
        end
    end
    
    if not citizenid then
        -- Create new character
        cb({ action = 'create', slot = slot })
        return
    end
    
    -- Load character on server
    lib.callback('um-multi:selectCharacter', false, function(success)
        if success then
            -- Get skin and spawn
            lib.callback('um-multi:getSkin', false, function(skin)
                spawnCharacter(citizenid, skin)
            end, citizenid)
            
            SetNuiFocus(false, false)
            SendNUIMessage({ type = 'close' })
            cb({ action = 'play' })
        else
            cb({ action = 'error', message = 'Failed to load character' })
        end
    end, citizenid)
end)

-- Create new character
RegisterNUICallback('createCharacter', function(data, cb)
    lib.callback('um-multi:createCharacter', false, function(success, citizenid)
        if success and citizenid then
            -- Load the new character
            lib.callback('um-multi:selectCharacter', false, function(loaded)
                if loaded then
                    SetNuiFocus(false, false)
                    SendNUIMessage({ type = 'close' })
                    
                    -- Open appearance creator
                    openAppearanceForNewCharacter(citizenid)
                    cb({ action = 'creating' })
                else
                    cb({ action = 'error', message = 'Failed to load new character' })
                end
            end, citizenid)
        else
            cb({ action = 'error', message = citizenid or 'Failed to create character' })
        end
    end, data)
end)

-- Delete character
RegisterNUICallback('deleteCharacter', function(data, cb)
    lib.callback('um-multi:deleteCharacter', false, function(success)
        if success then
            -- Refresh character list
            startSession()
            cb({ action = 'deleted' })
        else
            cb({ action = 'error', message = 'Failed to delete character' })
        end
    end, data.citizenid)
end)

-- Change character (preview)
RegisterNUICallback('changeCharacter', function(data, cb)
    local slot = data.slot
    
    -- Find character
    local character = nil
    for _, char in ipairs(characterCache) do
        if char.slot == slot then
            character = char
            break
        end
    end
    
    -- Show preview
    showPreview(slot, character)
    
    cb({ success = true })
end)

-- Close UI
RegisterNUICallback('closeUI', function(data, cb)
    SetNuiFocus(false, false)
    cb({ success = true })
end)

-- ============================================================================
-- COMMANDS
-- ============================================================================

-- Logout command
RegisterCommand('logout', function()
    if not isInSession then
        TriggerServerEvent('esx:playerDropped')
        Wait(1000)
        endSession()
    end
end)

-- Reload skin command (for debugging)
RegisterCommand('reloadskin', function()
    lib.callback('um-multi:getSkin', false, function(skin)
        if skin then
            exports['illenium-appearance']:setPlayerAppearance(skin)
            debug('[^2DEBUG^7] Skin reloaded')
        end
    end)
end)

-- ============================================================================
-- INITIALIZATION
-- ============================================================================

-- Auto-start on resource start
AddEventHandler('onResourceStart', function(resource)
    if resource == GetCurrentResourceName() then
        Wait(2000)
        startSession()
    end
end)

-- On player spawn
AddEventHandler('playerSpawned', function()
    if not isInSession then
        return
    end
    
    -- Hide player ped during session
    local playerPed = PlayerPedId()
    SetEntityVisible(playerPed, false, false)
    FreezeEntityPosition(playerPed, true)
end)

-- Cleanup on resource stop
AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then
        clearPreviewPeds()
        destroyPreviewCamera()
        
        local playerPed = PlayerPedId()
        SetEntityVisible(playerPed, true, false)
        FreezeEntityPosition(playerPed, false)
        SetEntityInvincible(playerPed, false)
        NetworkEndTutorialSession()
    end
end)

-- Main thread
CreateThread(function()
    Wait(1000)
    debug('[^2INFO^7] um-multicharacter client initialized')
    
    -- Wait for spawn manager to disable auto-spawn
    while GetResourceState('spawnmanager') ~= 'started' do
        Wait(100)
    end
    
    exports.spawnmanager:setAutoSpawn(false)
    debug('[^2INFO^7] Auto-spawn disabled')
end)

-- Thread to keep preview peds frozen
CreateThread(function()
    while true do
        Wait(1000)
        
        if isInSession then
            for slot, ped in pairs(previewPeds) do
                if DoesEntityExist(ped) then
                    -- Ensure ped stays in place
                    if not IsEntityPositionFrozen(ped) then
                        FreezeEntityPosition(ped, true)
                    end
                    -- Ensure ped is visible
                    if not IsEntityVisible(ped) and slot == currentPreview then
                        SetEntityVisible(ped, true, false)
                    end
                end
            end
        end
    end
end)

-- Export functions
exports('startSession', startSession)
exports('endSession', endSession)
exports('getPreviewPed', function(slot) return previewPeds[slot] end)
