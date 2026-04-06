if Config.inventory == 'ak47' then
    function IsPlayerCarryingItem(item_name)
        local amount = exports['ak47_inventory']:Search('amount', item_name)

        return amount and amount > 0
    end
end