local delay = 2000
local accepting_events = true

local function SetTimeout()
    accepting_events = false
    local timeout = GetGameTimer() + delay
    Citizen.CreateThread(function ()
        while true do
            if GetGameTimer() > timeout then
                accepting_events = true
                return
            end
            Citizen.Wait(100)
        end    
    end)
end

AddEventHandler('gameEventTriggered', function (name, args)
    if Config.events[name] and accepting_events and tonumber(args[1]) == PlayerPedId() then
        local config = Config.events[name]
            print('event registered')
        if config.attachToPlayer then
            SetTimeout()
            local playerPed = PlayerPedId()
            AddEventTrail(name, playerPed)
        end
    end
end)