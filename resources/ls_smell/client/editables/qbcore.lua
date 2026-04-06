if Config.inventory == 'qb' then
    function IsPlayerCarryingItem(item_name)
        local QBCore = exports['qb-core']:GetCoreObject()

        while not QBCore do
            print('waiting for QBCore to initialize...')
            Wait(100)
        end

        local PlayerData = QBCore.Functions.GetPlayerData()
        
        if not PlayerData or not PlayerData.items then
            return false
        end
        
        for _, item in pairs(PlayerData.items) do
            if item.name == item_name and item.amount and item.amount > 0 then
                return true
            end
        end
        
        return false
    end
end

