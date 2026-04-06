if Config.inventory == 'esx' then
    function IsPlayerCarryingItem(item_name)
        local ESX = exports.es_extended:getSharedObject()

        while not ESX do
            print('waiting for ESX to initialize...')
            Wait(100)
        end

        local xPlayer = ESX.GetPlayerData()
        
        if not xPlayer or not xPlayer.inventory then
            return false
        end
        
        for _, item in ipairs(xPlayer.inventory) do
            if item.name == item_name and item.count and item.count > 0 then
                return true
            end
        end
        
        return false
    end
end

