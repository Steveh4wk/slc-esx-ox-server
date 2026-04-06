local detectedClothing = nil

-- MultiDebug function (copied from bridge/framework/esx.lua)
local function MultiDebug(...)
    local debug = require 'config.main'.debug
    if not debug then return end
    lib.print.info('^6[um-ronin-multicharacter] \n^2', ...)
end

local clothingHandlers = {
    {
        name = 'bl_appearance',
        handler = function(citizenid)
            local appearance = exports.bl_appearance:GetPlayerAppearance(citizenid)

            if not appearance then
                return nil, nil
            end

            return appearance, appearance.model
        end
    },
    {
        name = 'rcore_clothing',
        handler = function(citizenid)
            local skin = exports.rcore_clothing:getSkinByIdentifier(citizenid)

            if not skin then
                return nil, nil
            end

            return skin.skin, skin.ped_model
        end
    },
    {
        name = 'tgiann-clothing',
        handler = function(citizenid)
            local skin = MySQL.single.await('SELECT `model`, `skin` FROM `tgiann_skin` WHERE `citizenid` = ? LIMIT 1',
                { citizenid })

            if not skin then
                return nil, nil
            end

            return json.decode(skin.skin), skin.model
        end
    },
    {
        name = 'origen_clothing',
        handler = function(citizenid)
            local skin = MySQL.single.await(
                'SELECT `model`, `skin` FROM `origen_clothing_skins` WHERE `citizenid` = ? AND `active` = 1 LIMIT 1',
                { citizenid }
            )

            if not skin then
                return nil, nil
            end

            return json.decode(skin.skin), skin.model
        end
    },
    {
        name = 'illenium-appearance',
        handler = function(citizenid)
            local result = MySQL.single.await('SELECT `skin` FROM `users` WHERE `identifier` = ? LIMIT 1',
                { citizenid })

            if not result or not result.skin then
                return nil, nil
            end

            local skinData = json.decode(result.skin)
            if not skinData then
                return nil, nil
            end
            
            -- illenium stores model inside the skin JSON
            local model = skinData.model or "mp_m_freemode_01"
            -- Remove the model from skin to get just the appearance data
            local appearance = table.clone(skinData)
            appearance.model = nil
            
            return appearance, model
        end
    },
}

local function getPlayerClothing(source, citizenid)
    if not source or not citizenid then return nil, nil end

    -- Strip prefix if present
    local strippedId = citizenid
    if citizenid:find("license:") or citizenid:find("license2:") then
        local prefix, id = citizenid:match("^(.-):(.+)$")
        if prefix and id then
            strippedId = id
        end
    end
    
    print("^[2DEBUG^7] getPlayerClothing - original:", citizenid, "stripped:", strippedId)

    if detectedClothing then
        print('^[2DEBUG^7] [INFO] Using detected clothing system for character')
        return detectedClothing.handler(strippedId)
    end

    -- Default fallback: illenium-appearance / qb-clothing and etc
    local result = MySQL.single.await('SELECT * FROM playerskins WHERE citizenid = ? AND active = 1 LIMIT 1',
        { citizenid })

    if not result then return nil, nil end

    MultiDebug('No clothing handler system detected, using default query')
    return json.decode(result.skin), result.model
end

lib.callback.register('um-ronin-multicharacter:server:getClothing', function(source, citizenid)
    MultiDebug("getClothing called - source:", source, "citizenid:", citizenid)
    local result = getPlayerClothing(source, citizenid)
    MultiDebug("getClothing result - clothing:", result and "present" or "nil")
    print("^[2DEBUG^7] getClothing result - clothing:", result and "present" or "nil")
    return result
end)

CreateThread(function()
    for _, config in ipairs(clothingHandlers) do
        local state = GetResourceState(config.name)
        print("^[2DEBUG^7] Clothing system check:", config.name, "state:", state)
        if state == 'started' then
            detectedClothing = config
    print('^[2DEBUG^7] [INFO] Detected clothing system: ' .. config.name)
            break
        end
    end
end)
