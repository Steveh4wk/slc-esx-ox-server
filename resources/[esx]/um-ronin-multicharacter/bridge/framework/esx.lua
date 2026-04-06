if GetResourceState('es_extended') ~= 'started' then return end

-- ============================================================================
-- ESX DIRECT CHARACTER MANAGEMENT (NO um-multicharacter DEPENDENCY)
-- ============================================================================

local framework = exports['es_extended']:getSharedObject()
local is_server = IsDuplicityVersion()
local debug = require 'config.main'.debug

function MultiDebug(...)
    if not debug then return end
    lib.print.info('^6[um-ronin-multicharacter] \n^2', ...)
end

if is_server then
    -- Cache for player data
    local playerLoadedState = {}
    local loadingPlayers = {}
    
    function Login(source, identifier, newData)
        if not source then return end
        
        -- Se newData, crea prima il character
        if newData then
            local charData = {
                firstname = newData.firstname or (newData.charData and newData.charData.firstname),
                lastname = newData.lastname or (newData.charData and newData.charData.lastname),
                birthdate = newData.birthdate or (newData.charData and newData.charData.birthdate),
                gender = newData.gender or (newData.charData and newData.charData.gender),
                height = newData.height or (newData.charData and newData.charData.height),
                nationality = newData.nationality or (newData.charData and newData.charData.nationality),
                backstory = newData.backstory or (newData.charData and newData.charData.backstory)
            }
            
            local success, citizenid = createCharacter(source, charData)
            if success and citizenid then
                identifier = citizenid
            else
                return false
            end
        end
        
        return loadCharacter(source, identifier)
    end

    function Logout(source)
        if not source then
            print('[^1WARN^7] Logout called without source')
            return false
        end
        playerLoadedState[source] = nil
        loadingPlayers[source] = nil
        TriggerEvent('esx:playerDropped', source)
        return true
    end

    function PlayerIdentifier(source)
        return GetPlayerIdentifierByType(source, 'license'), GetPlayerIdentifierByType(source, 'license2')
    end

    function GetPlayer(source)
        local xPlayer = framework.GetPlayerFromId(source)
        if xPlayer then
            if not xPlayer.PlayerData then
                xPlayer.PlayerData = {
                    citizenid = xPlayer.identifier,
                    position = xPlayer.getCoords(true),
                    job = xPlayer.job,
                    money = {
                        cash = xPlayer.getAccount('money').money,
                        bank = xPlayer.getAccount('bank').money
                    },
                    metadata = {}
                }
            end
        end
        return xPlayer
    end

-- ============================================================================
-- ESX DIRECT CHARACTER MANAGEMENT (NO um-multicharacter DEPENDENCY)
-- ============================================================================

---Get license identifier for a player
---@param source number
---@return string|nil
local function getLicense(source)
    for _, identifier in ipairs(GetPlayerIdentifiers(source)) do
        if identifier:find('license:') then
            return identifier:gsub('license:', '')
        end
    end
    return nil
end

---Get next available character slot
---@param source number
---@return number
local function getNextSlot(source)
    local license = getLicense(source)
    if not license then return 1 end
    
    print('[^6DEBUG^7] getNextSlot - license:', license)
    
    -- Pattern matches char1:license:XXXX format (ESX legacy format)
    local pattern = '^char[0-9]+:license:' .. license .. '$'
    print('[^6DEBUG^7] getNextSlot - REGEXP pattern:', pattern)
    
    local rows = MySQL.query.await([[
        SELECT identifier FROM users 
        WHERE identifier REGEXP ?
    ]], {pattern})
    
    print('[^6DEBUG^7] getNextSlot - rows found:', rows and #rows or 0)
    
    local maxSlot = 0
    if rows then
        for _, row in ipairs(rows) do
            print('[^6DEBUG^7] getNextSlot - checking identifier:', row.identifier)
            local slot = tonumber(row.identifier:match("^char(%d+)"))
            print('[^6DEBUG^7] getNextSlot - extracted slot:', slot)
            if slot and slot > maxSlot then
                maxSlot = slot
            end
        end
    end
    
    print('[^6DEBUG^7] getNextSlot - maxSlot:', maxSlot, 'returning:', maxSlot + 1)
    return maxSlot + 1
end

---Get all characters for a player
---@param source number
---@return table
local function getPlayerCharacters(source)
    local license = getLicense(source)
    if not license then return {} end
    
    -- Build all possible identifier patterns (support both old and new formats)
    local patterns = {}
    for i = 1, 4 do
        -- ESX legacy format: char1:license:licenseid
        table.insert(patterns, ('char%d:license:%s'):format(i, license))
    end
    
    -- Add base identifiers
    table.insert(patterns, 1, 'license:' .. license)
    table.insert(patterns, 2, license)
    
    local query = "SELECT identifier, firstname, lastname, dateofbirth, sex, height, accounts, job, job_grade, position, skin FROM users WHERE "
    local params = {}
    local conditions = {}
    
    for _, pattern in ipairs(patterns) do
        table.insert(conditions, "identifier = ?")
        table.insert(params, pattern)
    end
    
    query = query .. table.concat(conditions, " OR ")
    
    local rows = MySQL.query.await(query, params)
    local characters = {}
    
    if rows then
        for _, row in ipairs(rows) do
            local slot = 1
            local cid = row.identifier:match("^char(%d+)")
            if cid then
                slot = tonumber(cid)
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
                money = row.accounts and json.decode(row.accounts) or { cash = 0, bank = 5000 },
                position = row.position and json.decode(row.position) or nil,
                skin = row.skin and json.decode(row.skin) or nil
            })
        end
    end
    
    return characters
end

---Create a new character
---@param source number
---@param data table
---@return boolean, string|nil
local function createCharacter(source, data)
    local license = getLicense(source)
    if not license then return false, nil end
    
    local slot = getNextSlot(source)
    -- ESX legacy format: char1:license:licenseid
    local citizenid = ('char%d:license:%s'):format(slot, license)
    
    local accounts = json.encode({ money = 0, bank = 5000 })
    local position = json.encode({ x = -1037.11, y = -2732.96, z = 20.17, w = 0.0 })
    local sex = data.gender == 0 and 'm' or 'f'
    local dob = data.birthdate or '01/01/2000'
    
    local success = MySQL.insert.await([[
        INSERT INTO users (identifier, firstname, lastname, dateofbirth, sex, height, job, job_grade, accounts, position)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    ]], {
        citizenid,
        data.firstname,
        data.lastname,
        dob,
        sex,
        data.height or 170,
        'unemployed',
        0,
        accounts,
        position
    })
    
    if success then
        print('[^2DEBUG^7] Character created:', citizenid)
        return true, citizenid
    end
    
    return false, nil
end

---Load a character into ESX
---@param source number
---@param citizenid string
---@return boolean
local function loadCharacter(source, citizenid)
    -- Prevent duplicate loading
    if loadingPlayers[source] then
        print('[^1ERROR^7] Player already being loaded:', source)
        return false
    end
    
    loadingPlayers[source] = true
    
    -- Check if ESX player already exists and drop it
    local currentPlayer = framework.GetPlayerFromId(source)
    if currentPlayer then
        print('[^2DEBUG^7] Dropping existing ESX player before loading')
        TriggerEvent('esx:playerDropped', source)
        Wait(1000)
    end
    
    -- Double check player was dropped
    currentPlayer = framework.GetPlayerFromId(source)
    if currentPlayer then
        print('[^1ERROR^7] Failed to drop existing player')
        loadingPlayers[source] = nil
        return false
    end
    
    -- Load character data from DB
    local rows = MySQL.query.await('SELECT * FROM users WHERE identifier = ?', { citizenid })
    if not rows or #rows == 0 then
        print('[^1ERROR^7] Character not found in DB:', citizenid)
        loadingPlayers[source] = nil
        return false
    end
    
    -- Try to use ESX export if available
    local esxExport = exports['es_extended']
    if esxExport and esxExport.loadESXPlayer then
        print('[^2DEBUG^7] Using ESX loadESXPlayer export')
        esxExport.loadESXPlayer(citizenid, source, false)
    else
        print('[^3WARN^7] ESX loadESXPlayer not available as export, trying event trigger')
        -- Alternative: trigger the player loading through event
        -- This will let ESX handle it when the player is ready
    end
    
    -- Wait for ESX to load the player
    local timeout = 100
    local xPlayer = nil
    while timeout > 0 do
        xPlayer = framework.GetPlayerFromId(source)
        if xPlayer and xPlayer.identifier == citizenid then
            break
        end
        Wait(100)
        timeout = timeout - 1
    end
    
    if not xPlayer then
        print('[^1ERROR^7] ESX player failed to load for:', citizenid)
        loadingPlayers[source] = nil
        return false
    end
    
    -- Wait for ESX to fully initialize
    Wait(500)
    
    -- Set player as loaded
    playerLoadedState[source] = true
    
    loadingPlayers[source] = nil
    print('[^2DEBUG^7] Character loaded:', citizenid)
    return true
end

---Delete a character
---@param source number
---@param citizenid string
---@return boolean
local function deleteCharacter(source, citizenid)
    local license = getLicense(source)
    if not license then return false end
    
    -- Verify ownership
    if not citizenid:find(license) then
        print('[^1ERROR^7] Cannot delete - character does not belong to player')
        return false
    end
    
    local result = MySQL.query.await('DELETE FROM users WHERE identifier = ?', { citizenid })
    return result and result.affectedRows > 0
end

---Get skin for a character
---@param citizenid string
---@return table|nil
local function getSkin(citizenid)
    local rows = MySQL.query.await('SELECT skin FROM users WHERE identifier = ?', { citizenid })
    if rows and rows[1] and rows[1].skin then
        return json.decode(rows[1].skin)
    end
    return nil
end

function RefreshCommand(source)
    return MultiDebug('ESX framework does not require command refresh', source)
end
    
    -- Character creation - DIRECT ESX IMPLEMENTATION
    lib.callback.register('um-ronin-multicharacter:createNewCharacter', function(source, data)
        print('[^6DEBUG^7] createNewCharacter received:', json.encode(data))
        
        local success, citizenid = createCharacter(source, data)
        
        if success and citizenid then
            print('[^6DEBUG^7] Character created:', citizenid)
            return true, citizenid
        end
        
        return false
    end)
    
    -- Character loading - DIRECT ESX IMPLEMENTATION
    lib.callback.register('um-ronin-multicharacter:loadChar', function(source, citizenid)
        print('[^6DEBUG^7] loadChar called for citizenid:', citizenid)
        
        local result = loadCharacter(source, citizenid)
        print('[^6DEBUG^7] loadCharacter result:', result)
        
        if result then
            -- Check if this is a new character (no skin saved yet)
            local skin = getSkin(citizenid)
            print('[^6DEBUG^7] getSkin result:', skin and 'has skin' or 'no skin')
            
            local isNewCharacter = not skin or (skin and not skin.components) or (skin and skin.components and #skin.components == 0)
            print('[^6DEBUG^7] isNewCharacter:', isNewCharacter)
            
            if isNewCharacter then
                print('[^6DEBUG^7] New character loaded, waiting for ESX to settle...')
                Wait(2000) -- Give more time for ESX and player ped to be ready
                TriggerClientEvent('um-ronin-multicharacter:outsideSpawnForNewCharacter', source)
                print('[^6DEBUG^7] outsideSpawnForNewCharacter triggered for source:', source)
            else
                print('[^6DEBUG^7] Character has existing skin, skipping appearance')
            end
        else
            print('[^6DEBUG^7] loadCharacter failed')
        end
        
        return result
    end)
    
    -- Get all characters - DIRECT ESX IMPLEMENTATION
    lib.callback.register('um-ronin-multicharacter:getAllCharacters', function(source)
        local characters = getPlayerCharacters(source)
        
        local formatted = {}
        local totalSlots = 4
        
        for i, char in ipairs(characters or {}) do
            table.insert(formatted, {
                cid = char.slot,
                citizenid = char.citizenid,
                firstname = char.firstname,
                lastname = char.lastname,
                dob = char.birthdate,
                nationality = 'Unknown',
                gender = char.gender,
                job = { name = char.job, grade = char.job_grade },
                gang = { name = 'none', grade = 0 },
                money = char.money or { cash = 0, bank = 5000 },
                charinfo = json.encode({
                    firstname = char.firstname,
                    lastname = char.lastname,
                    birthdate = char.birthdate,
                    nationality = 'Unknown',
                    gender = char.gender == 0 and 'm' or 'f',
                    height = char.height,
                    backstory = ''
                }),
                skin = char.skin and json.encode(char.skin) or nil,
                position = char.position
            })
        end
        
        return formatted, totalSlots, true
    end)
    
    -- Get all characters (server: version)
    lib.callback.register('um-ronin-multicharacter:server:getAllCharacters', function(source)
        return lib.callback.await('um-ronin-multicharacter:getAllCharacters', false, source)
    end)
    
    -- Delete character - DIRECT ESX IMPLEMENTATION
    lib.callback.register('um-ronin-multicharacter:deleteCharacter', function(source, citizenid)
        return deleteCharacter(source, citizenid)
    end)
    
    -- Get clothing for preview - DIRECT ESX IMPLEMENTATION
    lib.callback.register('um-ronin-multicharacter:getClothing', function(source, citizenid)
        local skin = getSkin(citizenid)
        if skin then
            return skin, skin.model or 'mp_m_freemode_01'
        end
        return {}, 'mp_m_freemode_01'
    end)
    
    -- Set bucket
    lib.callback.register('setBucketRonin', function(source)
        local bucket = math.random(100, 10000)
        SetPlayerRoutingBucket(source, bucket)
        return bucket
    end)

else
    -- CLIENT
    
    function GetPlayerData()
        local PlayerData = framework.GetPlayerData()
        if PlayerData and not PlayerData.citizenid then
            PlayerData.citizenid = PlayerData.identifier
        end
        return PlayerData
    end
end

print('^2[um-ronin-multicharacter] ^7Bridge attivo - ESX Direct Mode (no um-multicharacter)')
