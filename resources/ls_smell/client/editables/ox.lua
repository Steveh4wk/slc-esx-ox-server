if Config.inventory == 'ox' then
    function IsPlayerCarryingItem(item_name)
        local count = exports.ox_inventory:GetItemCount(item_name)

        return count and count > 0
    end
end