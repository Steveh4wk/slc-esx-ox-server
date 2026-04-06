if Config.inventory == 'ps' then
    function IsPlayerCarryingItem(item_name)
        local hasItem = exports['ps-inventory']:HasItem(item_name)
        return hasItem == true
    end
end

