if Config.inventory == 'origen' then
    function IsPlayerCarryingItem(item_name)
        local count = exports.origen_inventory:GetItemCount(item_name)
        return count and count > 0
    end
end

