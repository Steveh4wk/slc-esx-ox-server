--[[
    um-multicharacter - Server
    Sistema multicharacter stabile per ESX + illenium-appearance
    Identifier format: charX:license:xxxxx
]]

local ESX = exports['es_extended']:getSharedObject()

-- ============================================================================
-- UTILITY FUNCTIONS
-- ============================================================================

---Get player license identifier
---@param source number
---@return string|nil
local function getLicense(source)
    for i = 0, GetNumPlayerIdentifiers(source) - 1 do
        local id = GetPlayerIdentifier(source, i)
        if id and id:match('^license:') then
            return id
        end
    end
    return nil
end

---Get full character identifier
---@param slot number
---@param license string
---@return string
local function getCharIdentifier(slot, license)
    local cleanLicense = license:gsub('^license:', '')
    return ('char%d:%s'):format(slot, cleanLicense)
end

---Extract slot from identifier
---@param identifier string
---@return number|nil
local function getSlotFromIdentifier(identifier)
    if not identifier then return nil end
    local slot = identifier:match('^char(%d+):')
    return slot and tonumber(slot) or nil
end

---Log debug messages
---@param ... any
local function debug(...)
    print('[^2um-multicharacter^7]', ...)
end

-- ============================================================================
-- DATABASE QUERIES
-- ============================================================================

local Queries = {
    GET_CHARACTERS = [[
        SELECT identifier, firstname, lastname, dateofbirth, sex, 
               height, accounts, job, job_grade, position, skin
        FROM users 
        WHERE identifier LIKE ?
        ORDER BY identifier
    ]],
    
    GET_CHARACTER = [[
        SELECT identifier, firstname, lastname, dateofbirth, sex,
               height, accounts, job, job_grade, position, skin
        FROM users
        WHERE identifier = ?
        LIMIT 1
    ]],
    
    CREATE_CHARACTER = [[
        INSERT INTO users (
            identifier, firstname, lastname, dateofbirth, sex,
            height, accounts, job, job_grade, position, skin
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    ]],
    
    DELETE_CHARACTER = [[
        DELETE FROM users WHERE identifier = ?
    ]],
    
    UPDATE_SKIN = [[
        UPDATE users SET skin = ? WHERE identifier = ?
    ]],
    
    GET_SKIN = [[
        SELECT skin FROM users WHERE identifier = ?
    ]],
    
    COUNT_CHARACTERS = [[
        SELECT COUNT(*) FROM users WHERE identifier LIKE ?
    ]]
}

-- ============================================================================
-- CHARACTER MANAGEMENT
-- ============================================================================

-- Cache for player loaded state (for ox_inventory compatibility)
local playerLoadedState = {}

-- Track players currently being loaded to prevent duplicate loads
local loadingPlayers = {}

---Get all characters for a player
---@param source number
---@return table
local function getPlayerCharacters(source)
    local license = getLicense(source)
    if not license then
        debug('[^1ERROR^7] No license found for source:', source)
        return {}
    end
    
    local cleanLicense = license:gsub('^license:', '')
    local pattern = 'char%%:' .. cleanLicense
    
    local result = MySQL.query.await(Queries.GET_CHARACTERS, { pattern })
    local characters = {}
    
    if result then
        for _, row in ipairs(result) do
            local slot = getSlotFromIdentifier(row.identifier)
            if slot then
                -- Parse accounts JSON
                local accounts = {}
                if row.accounts then
                    accounts = json.decode(row.accounts) or { money = 0, bank = 0 }
                end
                
                -- Parse position JSON
                local position = { x = 0, y = 0, z = 0, w = 0 }
                if row.position then
                    position = json.decode(row.position) or position
                end
                
                -- Parse skin JSON
                local skin = nil
                if row.skin and row.skin ~= '' then
                    skin = json.decode(row.skin)
                end
                
                table.insert(characters, {
                    slot = slot,
                    citizenid = row.identifier,
                    firstname = row.firstname,
                    lastname = row.lastname,
                    birthdate = row.dateofbirth,
                    gender = row.sex == 'm' and 0 or 1,
                    height = row.height,
                    job = row.job or 'unemployed',
                    job_grade = row.job_grade or 0,
                    money = accounts,
                    position = position,
                    skin = skin
                })
            end
        end
    end
    
    debug('[^2DEBUG^7] Found', #characters, 'characters for license:', cleanLicense)
    return characters
end

---Create new character
---@param source number
---@param data table
---@return boolean, string|nil
local function createCharacter(source, data)
    local license = getLicense(source)
    if not license then
        return false, 'No license found'
    end
    
    -- Check slot availability
    local cleanLicense = license:gsub('^license:', '')
    local pattern = 'char%%:' .. cleanLicense
    local count = MySQL.scalar.await(Queries.COUNT_CHARACTERS, { pattern }) or 0
    
    if count >= 4 then
        return false, 'Character limit reached'
    end
    
    -- Find next available slot
    local existing = getPlayerCharacters(source)
    local usedSlots = {}
    for _, char in ipairs(existing) do
        usedSlots[char.slot] = true
    end
    
    local slot = 1
    while usedSlots[slot] and slot <= 4 do
        slot = slot + 1
    end
    
    if slot > 4 then
        return false, 'No slots available'
    end
    
    -- Create identifier
    local identifier = getCharIdentifier(slot, license)
    
    -- Default skin for new character
    local defaultSkin = json.encode({
        model = data.gender == 1 and 'mp_f_freemode_01' or 'mp_m_freemode_01',
        components = {},
        props = {}
    })
    
    -- Default accounts
    local accounts = json.encode({
        money = 0,
        bank = 5000
    })
    
    -- Default position
    local position = json.encode({
        x = -1037.11,
        y = -2732.96,
        z = 20.17,
        w = 0.0
    })
    
    local success = MySQL.insert.await(Queries.CREATE_CHARACTER, {
        identifier,
        data.firstname,
        data.lastname,
        data.birthdate,
        data.gender == 0 and 'm' or 'f',
        data.height or 170,
        accounts,
        'unemployed',
        0,
        position,
        defaultSkin
    })
    
    if success then
        debug('[^2DEBUG^7] Created character:', identifier)
        return true, identifier
    else
        return false, 'Database error'
    end
end

---Delete character
---@param source number
---@param citizenid string
---@return boolean
local function deleteCharacter(source, citizenid)
    local license = getLicense(source)
    if not license then
        return false
    end
    
    -- Verify ownership
    local charData = MySQL.query.await(Queries.GET_CHARACTER, { citizenid })
    if not charData or #charData == 0 then
        return false
    end
    
    local ownerLicense = getLicense(source)
    if not ownerLicense then
        return false
    end
    
    -- Check if identifier belongs to this player
    local cleanLicense = ownerLicense:gsub('^license:', '')
    if not citizenid:match(cleanLicense) then
        debug('[^1ERROR^7] Unauthorized delete attempt:', source, citizenid)
        return false
    end
    
    -- Delete from database
    MySQL.update.await(Queries.DELETE_CHARACTER, { citizenid })
    
    debug('[^2DEBUG^7] Deleted character:', citizenid)
    return true
end

---Load character into ESX
---@param source number
---@param citizenid string
---@return boolean
local function loadCharacter(source, citizenid)
    -- Prevent duplicate loading
    if loadingPlayers[source] then
        debug('[^1ERROR^7] Player already being loaded:', source)
        return false
    end
    
    loadingPlayers[source] = true
    
    -- Reset player loaded state
    playerLoadedState[source] = false
    
    -- Check if ESX player already exists and drop it
    local currentPlayer = ESX.GetPlayerFromId(source)
    if currentPlayer then
        debug('[^2DEBUG^7] Dropping existing ESX player before loading')
        TriggerEvent('esx:playerDropped', source)
        Wait(1000) -- Increased wait time
    end
    
    -- Double check player was dropped
    currentPlayer = ESX.GetPlayerFromId(source)
    if currentPlayer then
        debug('[^1ERROR^7] Failed to drop existing player, aborting load')
        loadingPlayers[source] = nil
        return false
    end
    
    -- Extract slot from identifier
    local slot = getSlotFromIdentifier(citizenid)
    if not slot then
        debug('[^1ERROR^7] Invalid citizenid format:', citizenid)
        return false
    end
    
    -- ESX expects charX format (without license)
    local esxId = ('char%d'):format(slot)
    
    -- Trigger ESX player joined
    TriggerEvent('esx:onPlayerJoined', source, esxId)
    
    -- Wait for ESX to load with timeout
    local timeout = 20
    local xPlayer = nil
    while timeout > 0 do
        xPlayer = ESX.GetPlayerFromId(source)
        if xPlayer then
            break
        end
        Wait(100)
        timeout = timeout - 1
    end
    
    if not xPlayer then
        debug('[^1ERROR^7] ESX player failed to load for:', citizenid)
        loadingPlayers[source] = nil
        return false
    end
    
    -- Wait a moment for ESX to fully initialize the player (including inventory)
    Wait(500)
    
    -- Set player as loaded (for ox_inventory)
    playerLoadedState[source] = true
    
    -- Trigger esx:playerLoaded on client for inventory and other systems
    TriggerClientEvent('esx:playerLoaded', source, xPlayer.getCoords(true), false)
    
    loadingPlayers[source] = nil
    debug('[^2DEBUG^7] Character loaded:', citizenid)
    return true
end

-- ============================================================================
-- SKIN MANAGEMENT (illenium-appearance)
-- ============================================================================

---Save skin to database
---@param source number
---@param skin table
---@return boolean
local function saveSkin(source, skin)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then
        return false
    end
    
    local identifier = xPlayer.identifier
    if not identifier then
        return false
    end
    
    -- Convert to full format for DB
    local slot = identifier:match('^char(%d+)$')
    if slot then
        local license = getLicense(source)
        if license then
            identifier = getCharIdentifier(tonumber(slot), license)
        end
    end
    
    local skinJson = json.encode(skin)
    MySQL.update.await(Queries.UPDATE_SKIN, { skinJson, identifier })
    
    debug('[^2DEBUG^7] Skin saved for:', identifier)
    return true
end

---Get skin from database
---@param citizenid string
---@return table|nil
local function getSkin(citizenid)
    local result = MySQL.query.await(Queries.GET_SKIN, { citizenid })
    
    if result and result[1] and result[1].skin then
        local skin = json.decode(result[1].skin)
        return skin
    end
    
    return nil
end

-- ============================================================================
-- OX_LIB CALLBACKS - Registered after resource start to ensure availability
-- ============================================================================

CreateThread(function()
    -- Wait for ox_lib to be fully loaded
    Wait(1000)
    
    -- Get all characters for player
    lib.callback.register('um-multi:getCharacters', function(source)
        return getPlayerCharacters(source)
    end)
    
    -- Create new character
    lib.callback.register('um-multi:createCharacter', function(source, data)
        return createCharacter(source, data)
    end)
    
    -- Delete character
    lib.callback.register('um-multi:deleteCharacter', function(source, citizenid)
        return deleteCharacter(source, citizenid)
    end)
    
    -- Select/load character
    lib.callback.register('um-multi:selectCharacter', function(source, citizenid)
        return loadCharacter(source, citizenid)
    end)
    
    -- Get skin for preview
    lib.callback.register('um-multi:getSkin', function(source, citizenid)
        return getSkin(citizenid)
    end)
    
    -- Save skin
    lib.callback.register('um-multi:saveSkin', function(source, skin)
        return saveSkin(source, skin)
    end)
    
    debug('[^2INFO^7] Callbacks registered successfully')
end)

-- ============================================================================
-- EVENTS
-- ============================================================================

-- Player loading event (for ox_inventory compatibility)
AddEventHandler('esx:playerLoaded', function(source, xPlayer)
    playerLoadedState[source] = true
    debug('[^2DEBUG^7] Player loaded event:', source)
end)

-- Player dropped cleanup
AddEventHandler('esx:playerDropped', function(source)
    playerLoadedState[source] = nil
    debug('[^2DEBUG^7] Player dropped:', source)
end)

-- Player connecting - setup
AddEventHandler('playerConnecting', function(name, setKickReason, deferrals)
    local source = source
    deferrals.defer()
    
    Wait(0)
    
    local license = getLicense(source)
    if not license then
        deferrals.done('[^1ERROR^7] Could not find license identifier')
        return
    end
    
    deferrals.done()
end)

-- ============================================================================
-- EXPORTS
-- ============================================================================

exports('getPlayerCharacters', getPlayerCharacters)
exports('createCharacter', createCharacter)
exports('deleteCharacter', deleteCharacter)
exports('loadCharacter', loadCharacter)
exports('getSkin', getSkin)
exports('saveSkin', saveSkin)

-- ============================================================================
-- INITIALIZATION
-- ============================================================================

CreateThread(function()
    Wait(1000)
    debug('[^2INFO^7] um-multicharacter server initialized')
    debug('[^2INFO^7] Using identifier format: charX:license:xxxxx')
end)
