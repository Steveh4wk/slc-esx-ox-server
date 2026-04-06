local query, stripPrefix = require("modules.server.query")
local ratelimit = require("modules.server.ratelimit")
local utils = require("modules.server.utils")
local spawn = require("bridge.spawn")
local sendLogs = require("modules.server.log").sendLogs
local deletePlayer = require("modules.server.chardel").deletePlayer

-- Get ESX framework reference for player state checks
local ESX = nil
if GetResourceState('es_extended') == 'started' then
    ESX = exports['es_extended']:getSharedObject()
end

local playerLoadedState = {}

local function GenerateSSN()
    return tostring(math.random(100000, 999999))
end

function canCreateCharacter(source)
    local license, fivemId = PlayerIdentifier(source)
    local strippedLicense = stripPrefix and stripPrefix(license) or license
    local strippedFivemId = stripPrefix and stripPrefix(fivemId) or fivemId
    
    local maxSlots = GetTotalCharacterSlotAndDeleteAccess(source) or 3
    
    local identifiers = {
        strippedLicense,
        strippedFivemId,
        license,
        fivemId,
        license:gsub("^license:", ""),
        fivemId:gsub("^license2:", "")
    }
    
    for i = 1, maxSlots do
        table.insert(identifiers, "char" .. i .. ":" .. license:gsub("^license:", ""))
        table.insert(identifiers, "char" .. i .. ":" .. fivemId:gsub("^license2:", ""))
        table.insert(identifiers, "char" .. i .. ":" .. strippedLicense)
        table.insert(identifiers, "char" .. i .. ":" .. strippedFivemId)
    end
    
    local placeholders = {}
    for _ = 1, #identifiers do
        table.insert(placeholders, "?")
    end
    
    local countSql = "SELECT COUNT(*) AS total FROM users WHERE " .. table.concat(placeholders, " OR ")
    local result = MySQL.query.await(countSql, identifiers)
    
    local charCount = result and result[1] and result[1].total or 0

    if charCount >= maxSlots then
        warn("^1[CHARACTER CREATION ERROR]^7 " .. GetPlayerName(source) .. " tried to create a character but has reached the maximum slot limit (" .. maxSlots .. ")")
        sendLogs(source, "exploit", "Tried to create a character but has reached the maximum slot limit (" .. maxSlots .. ")", "red", "exploit")

        SetTimeout(30000, function()
            ratelimit.clearProcess(source, "createCharacter")
        end)

        return false
    end

    return true
end

function getNextCid(source)
    if not source then
        return nil
    end

    local license, fivemId = PlayerIdentifier(source)
    local strippedLicense = stripPrefix and stripPrefix(license) or license
    local strippedFivemId = stripPrefix and stripPrefix(fivemId) or fivemId
    
    local maxSlots = GetTotalCharacterSlotAndDeleteAccess(source) or 3
    
    local identifiers = {
        strippedLicense,
        strippedFivemId,
        license,
        fivemId,
        license:gsub("^license:", ""),
        fivemId:gsub("^license2:", "")
    }
    
    for i = 1, maxSlots do
        table.insert(identifiers, "char" .. i .. ":" .. license:gsub("^license:", ""))
        table.insert(identifiers, "char" .. i .. ":" .. fivemId:gsub("^license2:", ""))
        table.insert(identifiers, "char" .. i .. ":" .. strippedLicense)
        table.insert(identifiers, "char" .. i .. ":" .. strippedFivemId)
    end
    
    local placeholders = {}
    for _ = 1, #identifiers do
        table.insert(placeholders, "?")
    end
    
    local sql = "SELECT identifier, id, firstname, lastname, dateofbirth, sex, height, accounts, job, job_grade, position, skin FROM users WHERE " .. table.concat(placeholders, " OR ") .. " ORDER BY id"
    
    local rows = MySQL.query.await(sql, identifiers)
    
    local usedSlots = {}
    if rows then
        for i = 1, #rows do
            local identifier = rows[i].identifier
            if identifier and identifier:match("^char(%d+):") then
                local slot = tonumber(identifier:match("^char(%d+):"))
                if slot then
                    usedSlots[slot] = true
                end
            end
        end
    end
    
    local nextSlot = 1
    while usedSlots[nextSlot] do
        nextSlot = nextSlot + 1
    end
    
    return nextSlot
end

lib.callback.register("um-ronin-multicharacter:server:getAllCharacters", function(source)
    -- DISABLED: Delegato a bridge/framework/esx.lua che usa ESX direttamente
    return nil
end)

-- Callbacks ora gestiti dal bridge/framework/esx.lua
-- Non registrare qui per evitare conflitti

lib.callback.register("um-ronin-multicharacter:loadChar", function(source, citizenid)
    -- DISABLED: Delegato a bridge/framework/esx.lua che usa ESX direttamente
    return false
end)

lib.callback.register("um-ronin-multicharacter:server:deleteCharacter", function(source, cid)
    if not source then
        return
    end

    -- Debug: log what we received
    print("^[2DEBUG^7] deleteCharacter received cid:", json.encode(cid), "type:", type(cid))

    -- Handle table format: {cid = 1} or {cid = "1"}
    if type(cid) == "table" then
        cid = cid.cid
        print("^[2DEBUG^7] Extracted cid from table:", cid)
    end

    -- Handle citizenid string format: "char2:license..." -> extract "2"
    if type(cid) == "string" then
        -- Try to extract number from "char2:xxx" or just "2"
        local extracted = cid:match("^char(%d+):") or cid:match("^(%d+)$")
        if extracted then
            cid = tonumber(extracted)
            print("^[2DEBUG^7] Extracted cid number from string:", cid)
        else
            -- If it doesn't match expected patterns, try tonumber directly
            cid = tonumber(cid)
            print("^[2DEBUG^7] Converted string to number:", cid)
        end
    end

    -- Validate cid is a positive number
    if type(cid) ~= "number" or cid <= 0 then
        warn(("Invalid cid received for deleteCharacter from source %s (cid=%s, type=%s)"):format(source, tostring(cid), type(cid)))
        return false
    end

    local license, fivemId = PlayerIdentifier(source)

    if ratelimit.isProcessing(source, "deleteCharacter") then
        return
    end

    -- Build identifier pattern for query: char2:%
    local identifierPattern = ("char%s:%%"):format(cid)
    print("^[2DEBUG^7] Looking for identifier pattern:", identifierPattern)

    local ownerIdentifier = MySQL.scalar.await(query.deleteCharacterQuery, { identifierPattern })
    print("^[2DEBUG^7] Found ownerIdentifier:", ownerIdentifier, "player license:", license, "fivemId:", fivemId)

    -- Extract license ID from ownerIdentifier (char2:licenseId -> licenseId)
    local ownerLicenseId = ownerIdentifier and ownerIdentifier:match("^char%d+:(.+)$")
    -- Extract license ID from player identifiers
    local playerLicenseId = license and license:gsub("^license:", "")
    local playerFivemId = fivemId and fivemId:gsub("^license2:", "")
    
    print("^[2DEBUG^7] Comparing - ownerLicenseId:", ownerLicenseId, "playerLicenseId:", playerLicenseId, "playerFivemId:", playerFivemId)

    if ownerLicenseId and (ownerLicenseId == playerLicenseId or ownerLicenseId == playerFivemId) then
        local deleted = deletePlayer(ownerIdentifier, source)

        if deleted then
            MultiDebug(("Character with identifier %s has been deleted from the database."):format(ownerIdentifier))
            TriggerClientEvent("um-ronin-multicharacter:sessionStarted", source)
            ratelimit.clearProcess(source, "deleteCharacter")
            sendLogs(source, "deleteCharacter", ("Character with cid %s has been deleted from the database."):format(cid), "green", "deletecharacter")
            return true
        end
    else
        warn(("Player %s attempted to delete character %s without proper authorization."):format(license, cid))
        ratelimit.clearProcess(source, "deleteCharacter")
        sendLogs(source, "deleteCharacter", ("Player attempted to delete character %s without proper authorization."):format(cid), "red", "exploit")
        return false
    end
end)

lib.callback.register("setBucketRonin", function(source)
    if not source then
        return
    end

    local bucket = math.random(100, 10000)
    SetPlayerRoutingBucket(source, bucket)
end)

RegisterNetEvent("um-ronin-multicharacter:exitGame", function()
    DropPlayer(tostring(source), locale("exit"))
end)

AddEventHandler("esx:playerLoaded", function(source, xPlayer)
    Wait(1000)
    playerLoadedState[source] = true
end)

AddEventHandler("esx:playerDropped", function(source)
    playerLoadedState[source] = false
    ratelimit.clearPlayer(source)
end)
