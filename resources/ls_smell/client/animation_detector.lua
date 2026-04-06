Citizen.CreateThread(function()
    while true do
        local playerPed = PlayerPedId()

        if DoesEntityExist(playerPed) and not IsEntityDead(playerPed) and Config.animations then
            for animationKey, animConfig in pairs(Config.animations) do
                local animDict = animConfig.animDict
                local animName = animConfig.animName

                if animDict and animName then
                    if not HasAnimDictLoaded(animDict) then
                        RequestAnimDict(animDict)
                    end
                    if HasAnimDictLoaded(animDict) and IsEntityPlayingAnim(playerPed, animDict, animName, 3) then
                        AddAnimationTrail(animationKey, playerPed)
                    end
                end
            end
        end

        Citizen.Wait(Config.global.trailUpdateInterval)
    end
end)

