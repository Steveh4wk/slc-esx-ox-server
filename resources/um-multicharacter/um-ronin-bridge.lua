--[[
    um-ronin-bridge.lua
    Bridge per compatibilità con um-ronin UI
    Da aggiungere come client script in fxmanifest
]]

-- ============================================================================
-- BRIDGE um-ronin → um-multicharacter
-- ============================================================================

-- When um-ronin opens, redirect to our system
AddEventHandler('um-ronin-multicharacter:sessionStarted', function()
    -- Let um-ronin handle the UI, but we manage the backend
    -- This event is triggered by um-ronin when it wants to start
end)

-- ============================================================================
-- OVERRIDE um-ronin CALLBACKS
-- ============================================================================

-- Override getAllCharacters to use our system
if lib then
    -- Unregister old callback if exists (handled by resource restart)
    
    -- Register our version
    lib.callback.register('um-ronin-multicharacter:server:getAllCharacters', function(source)
        -- Call our function
        local characters = exports['um-multicharacter']:getPlayerCharacters(source)
        
        -- Format for um-ronin compatibility
        local formatted = {}
        for _, char in ipairs(characters) do
            table.insert(formatted, {
                cid = char.slot,
                citizenid = char.citizenid,
                firstname = char.firstname,
                lastname = char.lastname,
                dob = char.birthdate,
                nationality = char.nationality or 'Unknown',
                gender = char.gender,
                job = char.job,
                gang = { name = 'none' }, -- ESX doesn't have gangs by default
                charinfo = json.encode({
                    firstname = char.firstname,
                    lastname = char.lastname,
                    birthdate = char.birthdate,
                    nationality = char.nationality,
                    gender = char.gender == 0 and 'm' or 'f',
                    height = char.height
                }),
                skin = char.skin and json.encode(char.skin) or nil,
                position = char.position
            })
        end
        
        -- Return in format um-ronin expects
        return formatted, 4, true
    end)
    
    -- Override create character
    lib.callback.register('um-ronin-multicharacter:server:createNewCharacter', function(source, data)
        -- Format data for our system
        local charData = {
            firstname = data.firstname,
            lastname = data.lastname,
            birthdate = data.birthdate,
            gender = data.gender,
            height = data.height,
            nationality = data.nationality,
            backstory = data.backstory
        }
        
        local success, citizenid = exports['um-multicharacter']:createCharacter(source, charData)
        
        if success then
            -- Load the character
            exports['um-multicharacter']:loadCharacter(source, citizenid)
            return true
        end
        
        return false
    end)
    
    -- Override load character
    lib.callback.register('um-ronin-multicharacter:server:loadChar', function(source, citizenid)
        return exports['um-multicharacter']:loadCharacter(source, citizenid)
    end)
    
    -- Override delete character
    lib.callback.register('um-ronin-multicharacter:server:deleteCharacter', function(source, citizenid)
        return exports['um-multicharacter']:deleteCharacter(source, citizenid)
    end)
    
    -- Override get clothing (for preview)
    lib.callback.register('um-ronin-multicharacter:server:getClothing', function(source, citizenid)
        local skin = exports['um-multicharacter']:getSkin(citizenid)
        
        if skin then
            return skin.clothing or {}, skin.model or 'mp_m_freemode_01'
        end
        
        return {}, 'mp_m_freemode_01'
    end)
end

-- ============================================================================
-- CLIENT BRIDGE
-- ============================================================================

-- When um-ronin wants to preview a character
RegisterNetEvent('um-ronin-multicharacter:previewCharacter', function(slot, citizenid)
    -- Get character data
    lib.callback('um-multi:getCharacters', false, function(characters)
        for _, char in ipairs(characters) do
            if char.citizenid == citizenid then
                -- Use our preview system
                exports['um-multicharacter']:showPreview(char.slot, char)
                break
            end
        end
    end)
end)

-- Override NUI callbacks from um-ronin
CreateThread(function()
    Wait(5000) -- Wait for um-ronin to load
    
    -- Replace um-ronin's callbacks with ours
    if RegisterNUICallback then
        -- Intercept createCharacter
        local originalCreate = nil
        
        -- We need to hook into the existing callbacks
        -- This is a simplified version - full integration requires modifying um-ronin's client files
    end
end)

print('[^2um-ronin-bridge^7] Bridge loaded for um-ronin compatibility')
