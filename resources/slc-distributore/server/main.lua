local ESX = exports['es_extended']:getSharedObject()

local VendingMachines = {}

local function debugPrint(...)
    if Config.Debug then
        print('[slc-distributore]', ...)
    end
end

local function getIdentifier(xPlayer)
    return xPlayer and xPlayer.identifier or nil
end

local function defaultSlot(i)
    return {
        name = nil,
        label = ('Slot %s'):format(i),
        price = 0,
        quantity = 0
    }
end

local function normalizeItems(items)
    local decoded = items

    if type(decoded) == 'string' then
        decoded = json.decode(decoded)
    end

    if type(decoded) ~= 'table' then
        decoded = {}
    end

    local normalized = {}

    for i = 1, Config.MaxSlots do
        local slot = decoded[i] or decoded[tostring(i)] or {}
        normalized[i] = {
            name = slot.name and tostring(slot.name) or nil,
            label = slot.label and tostring(slot.label) or ('Slot %s'):format(i),
            price = math.max(0, math.floor(tonumber(slot.price) or 0)),
            quantity = math.max(0, math.floor(tonumber(slot.quantity) or 0))
        }

        if normalized[i].quantity > Config.MaxQuantityPerSlot then
            normalized[i].quantity = Config.MaxQuantityPerSlot
        end

        if not normalized[i].name or normalized[i].name == '' or normalized[i].quantity <= 0 then
            normalized[i] = defaultSlot(i)
        end
    end

    return normalized
end

local buildPublicItems

local function publicMachine(machine)
    return {
        id = machine.id,
        owner = machine.owner,
        ownerName = machine.ownerName,
        name = machine.name,
        x = machine.x,
        y = machine.y,
        z = machine.z,
        heading = machine.heading,
        object = machine.object,
        items = buildPublicItems(machine.items),
        balance = machine.balance,
        maxSlots = Config.MaxSlots,
        maxQuantityPerSlot = Config.MaxQuantityPerSlot
    }
end

local function buildSnapshot()
    local snapshot = {}

    for id, machine in pairs(VendingMachines) do
        snapshot[id] = publicMachine(machine)
    end

    return snapshot
end

local function syncAll()
    TriggerClientEvent('slc_vending:client:syncMachines', -1, buildSnapshot())
end

local function syncOne(src)
    TriggerClientEvent('slc_vending:client:syncMachines', src, buildSnapshot())
end

local function saveMachine(machineId)
    local machine = VendingMachines[machineId]
    if not machine then return end

    MySQL.update.await(
        'UPDATE vending_machines SET name = ?, items = ?, balance = ?, x = ?, y = ?, z = ?, heading = ?, object = ?, owner_name = ? WHERE id = ?',
        {
            machine.name,
            json.encode(machine.items),
            machine.balance,
            machine.x,
            machine.y,
            machine.z,
            machine.heading,
            machine.object,
            machine.ownerName,
            machine.id
        }
    )
end

local function deleteMachine(machineId)
    VendingMachines[machineId] = nil
    MySQL.update.await('DELETE FROM vending_machines WHERE id = ?', { machineId })
end

local function getPlayerMoney(xPlayer)
    local cash = xPlayer.getMoney() or 0
    local bank = 0

    if Config.AllowBankFallback then
        local bankAccount = xPlayer.getAccount('bank')
        bank = bankAccount and bankAccount.money or 0
    end

    return cash, bank
end

local function trim(value)
    return tostring(value or ''):gsub('^%s+', ''):gsub('%s+$', '')
end

local function getMachineModel()
    return Config.ModelName or 'vending_machine'
end

local inventoryImagePath = GetConvar('inventory:imagepath', 'nui://ox_inventory/web/images')

local function buildItemImagePath(value)
    local image = trim(value)

    if image == '' then
        return nil
    end

    if image:find('^https?://') or image:find('^nui://') or image:find('^data:') then
        return image
    end

    if not image:find('%.%w+$') then
        image = ('%s.png'):format(image)
    end

    return ('%s/%s'):format(inventoryImagePath, image)
end

local function getItemPresentation(itemName, metadata)
    if not itemName or itemName == '' then
        return {
            label = '',
            description = '',
            image = nil
        }
    end

    local itemData = exports.ox_inventory:Items(itemName)
    local meta = type(metadata) == 'table' and metadata or {}
    local clientData = itemData and type(itemData.client) == 'table' and itemData.client or {}
    local label = trim(meta.label or (itemData and itemData.label) or itemName)
    local description = trim(meta.description or (itemData and itemData.description) or clientData.description or '')
    local image = buildItemImagePath(meta.imageurl or meta.image or clientData.image or (itemData and itemData.image) or itemName)

    if label == '' then
        label = itemName
    end

    return {
        label = label,
        description = description,
        image = image
    }
end

local function decorateMachineSlot(slot, index)
    local baseSlot = slot or defaultSlot(index)

    if not baseSlot.name or baseSlot.name == '' or (tonumber(baseSlot.quantity) or 0) <= 0 then
        return defaultSlot(index)
    end

    local presentation = getItemPresentation(baseSlot.name)
    local label = trim(baseSlot.label)

    if label == '' then
        label = presentation.label
    end

    return {
        name = baseSlot.name,
        label = label ~= '' and label or baseSlot.name,
        price = math.max(0, math.floor(tonumber(baseSlot.price) or 0)),
        quantity = math.max(0, math.floor(tonumber(baseSlot.quantity) or 0)),
        description = presentation.description,
        image = presentation.image
    }
end

buildPublicItems = function(items)
    local publicItems = {}

    for i = 1, Config.MaxSlots do
        publicItems[i] = decorateMachineSlot(items and items[i], i)
    end

    return publicItems
end

local function getSellableInventory(source)
    local items = exports.ox_inventory:GetInventoryItems(source) or {}
    local aggregated = {}

    for _, slotData in pairs(items) do
        if slotData and slotData.name and (tonumber(slotData.count) or 0) > 0 then
            local itemData = exports.ox_inventory:Items(slotData.name)

            if itemData and itemData.stack ~= false then
                local entry = aggregated[slotData.name]
                local presentation = getItemPresentation(slotData.name, slotData.metadata)

                if not entry then
                    entry = {
                        name = slotData.name,
                        label = slotData.label or presentation.label or itemData.label or slotData.name,
                        count = 0,
                        description = presentation.description,
                        image = presentation.image
                    }
                    aggregated[slotData.name] = entry
                end

                entry.count = entry.count + math.floor(tonumber(slotData.count) or 0)

                if (not entry.description or entry.description == '') and presentation.description ~= '' then
                    entry.description = presentation.description
                end

                if not entry.image and presentation.image then
                    entry.image = presentation.image
                end
            end
        end
    end

    local result = {}

    for _, entry in pairs(aggregated) do
        result[#result + 1] = entry
    end

    table.sort(result, function(a, b)
        local aLabel = string.lower(a.label or a.name)
        local bLabel = string.lower(b.label or b.name)

        if aLabel == bLabel then
            return a.name < b.name
        end

        return aLabel < bLabel
    end)

    return result
end

local function getOwnedMachine(source, machineId)
    local xPlayer = ESX.GetPlayerFromId(source)
    local machine = VendingMachines[tonumber(machineId)]

    if not xPlayer or not machine then
        return nil, nil, Config.Locale.machine_not_found
    end

    if machine.owner ~= getIdentifier(xPlayer) then
        return nil, nil, Config.Locale.not_owner
    end

    return xPlayer, machine
end

local function getMachineStock(machine)
    local stock = {}

    for i = 1, Config.MaxSlots do
        local slot = machine.items[i]

        if slot and slot.name and slot.quantity > 0 then
            local existing = stock[slot.name]

            if not existing then
                existing = {
                    name = slot.name,
                    label = slot.label or slot.name,
                    quantity = 0
                }
                stock[slot.name] = existing
            end

            existing.quantity = existing.quantity + slot.quantity
        end
    end

    local list = {}

    for _, entry in pairs(stock) do
        list[#list + 1] = entry
    end

    return list
end

local function returnMachineStockToOwner(source, machine)
    local stock = getMachineStock(machine)
    local returned = {}

    for i = 1, #stock do
        local entry = stock[i]
        local success = exports.ox_inventory:AddItem(source, entry.name, entry.quantity)

        if not success then
            for j = 1, #returned do
                exports.ox_inventory:RemoveItem(source, returned[j].name, returned[j].quantity, nil, nil, true)
            end

            return false, 'Libera spazio nel tuo inventario prima di chiudere il distributore.'
        end

        returned[#returned + 1] = {
            name = entry.name,
            quantity = entry.quantity
        }
    end

    return true, returned
end

MySQL.ready(function()
    local result = MySQL.query.await('SELECT * FROM vending_machines') or {}

    for _, row in ipairs(result) do
        VendingMachines[row.id] = {
            id = row.id,
            owner = row.owner,
            ownerName = row.owner_name or 'Sconosciuto',
            name = row.name or Config.DefaultName,
            pin = tostring(row.pin or '0000'),
            x = tonumber(row.x) or 0.0,
            y = tonumber(row.y) or 0.0,
            z = tonumber(row.z) or 0.0,
            heading = tonumber(row.heading) or 0.0,
            object = getMachineModel(),
            items = normalizeItems(row.items),
            balance = math.max(0, math.floor(tonumber(row.balance) or 0))
        }
    end

    debugPrint(('Caricati %s distributori.'):format(#result))
end)

RegisterNetEvent('slc_vending:server:requestSync', function()
    syncOne(source)
end)

AddEventHandler('esx:playerLoaded', function(playerId)
    Wait(1500)
    syncOne(playerId)
end)

ESX.RegisterServerCallback('slc_vending:server:getMachines', function(source, cb)
    cb(buildSnapshot())
end)

ESX.RegisterServerCallback('slc_vending:server:placeMachine', function(source, cb, payload)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then
        return cb(false, 'Giocatore non valido.')
    end

    local licenseCount = exports.ox_inventory:Search(source, 'count', Config.LicenseItem) or 0
    if licenseCount < 1 then
        return cb(false, Config.Locale.license_missing)
    end

    local name = tostring(payload.name or Config.DefaultName)
    local pin = tostring(payload.pin or '0000')
    local coords = payload.coords or {}
    local heading = tonumber(payload.heading) or 0.0
    local model = getMachineModel()
    local ownerIdentifier = getIdentifier(xPlayer)

    if #pin < Config.PinLength then
        return cb(false, ('Il PIN deve avere almeno %s cifre.'):format(Config.PinLength))
    end

    local licenseRemoved = exports.ox_inventory:RemoveItem(source, Config.LicenseItem, 1)
    if not licenseRemoved then
        return cb(false, Config.Locale.license_missing)
    end

    local insertId = MySQL.insert.await(
        'INSERT INTO vending_machines (owner, owner_name, name, pin, x, y, z, heading, object, items, balance) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        {
            ownerIdentifier,
            xPlayer.getName(),
            name,
            pin,
            tonumber(coords.x) or 0.0,
            tonumber(coords.y) or 0.0,
            tonumber(coords.z) or 0.0,
            heading,
            model,
            json.encode(normalizeItems({})),
            Config.StartingBalance
        }
    )

    if not insertId then
        exports.ox_inventory:AddItem(source, Config.LicenseItem, 1)
        return cb(false, 'Impossibile salvare il distributore nel database.')
    end

    VendingMachines[insertId] = {
        id = insertId,
        owner = ownerIdentifier,
        ownerName = xPlayer.getName(),
        name = name,
        pin = pin,
        x = tonumber(coords.x) or 0.0,
        y = tonumber(coords.y) or 0.0,
        z = tonumber(coords.z) or 0.0,
        heading = heading,
        object = model,
        items = normalizeItems({}),
        balance = Config.StartingBalance
    }

    syncAll()
    cb(true, insertId)
end)

ESX.RegisterServerCallback('slc_vending:server:verifyPin', function(source, cb, machineId, pin)
    local xPlayer, machine, err = getOwnedMachine(source, machineId)

    if not xPlayer or not machine then
        return cb(false, err)
    end

    if tostring(machine.pin) ~= tostring(pin) then
        return cb(false, Config.Locale.invalid_pin)
    end

    cb(true, {
        machine = publicMachine(machine),
        inventory = getSellableInventory(source)
    })
end)

ESX.RegisterServerCallback('slc_vending:server:saveSlot', function(source, cb, machineId, slot, payload)
    local xPlayer, machine, err = getOwnedMachine(source, machineId)
    slot = tonumber(slot)

    if not xPlayer or not machine then
        return cb(false, err)
    end

    if not slot or slot < 1 or slot > Config.MaxSlots then
        return cb(false, Config.Locale.invalid_slot)
    end

    local machineSlot = machine.items[slot]
    if not machineSlot or not machineSlot.name or machineSlot.quantity <= 0 then
        return cb(false, 'Lo slot e vuoto. Aggiungi prima un oggetto dal tuo inventario.')
    end

    local label = trim(payload and payload.label)
    local price = math.floor(tonumber(payload and payload.price) or machineSlot.price or 0)

    if price < 0 then
        return cb(false, 'Prezzo non valido.')
    end

    machineSlot.price = price
    if label ~= '' then
        machineSlot.label = label
    end

    saveMachine(machine.id)
    syncAll()

    cb(true, {
        machine = publicMachine(machine),
        inventory = getSellableInventory(source)
    })
end)

ESX.RegisterServerCallback('slc_vending:server:getVendorInventory', function(source, cb, machineId)
    local xPlayer, machine, err = getOwnedMachine(source, machineId)

    if not xPlayer or not machine then
        return cb(false, err)
    end

    cb(true, {
        machine = publicMachine(machine),
        inventory = getSellableInventory(source)
    })
end)

ESX.RegisterServerCallback('slc_vending:server:depositItem', function(source, cb, machineId, slot, payload)
    local xPlayer, machine, err = getOwnedMachine(source, machineId)
    slot = tonumber(slot)

    if not xPlayer or not machine then
        return cb(false, err)
    end

    if not slot or slot < 1 or slot > Config.MaxSlots then
        return cb(false, Config.Locale.invalid_slot)
    end

    local machineSlot = machine.items[slot] or defaultSlot(slot)
    local requestedName = trim(payload and payload.name)
    local selectedName = machineSlot.name or requestedName
    local quantity = math.floor(tonumber(payload and payload.quantity) or 0)
    local price = math.floor(tonumber(payload and payload.price) or machineSlot.price or 0)

    if selectedName == '' then
        return cb(false, 'Seleziona un oggetto dal tuo inventario.')
    end

    if quantity < 1 then
        return cb(false, Config.Locale.invalid_quantity)
    end

    if price < 0 then
        return cb(false, 'Prezzo non valido.')
    end

    local itemData = exports.ox_inventory:Items(selectedName)
    if not itemData or itemData.stack == false then
        return cb(false, 'Puoi inserire solo oggetti stackabili presenti nel tuo inventario.')
    end

    if machineSlot.name and machineSlot.name ~= selectedName then
        return cb(false, 'Lo slot contiene gia un altro oggetto. Ritira prima lo stock esistente.')
    end

    local currentQuantity = math.floor(tonumber(machineSlot.quantity) or 0)
    if currentQuantity + quantity > Config.MaxQuantityPerSlot then
        return cb(false, ('%s (%s)'):format(Config.Locale.slot_limit, Config.MaxQuantityPerSlot))
    end

    local removed, response = exports.ox_inventory:RemoveItem(source, selectedName, quantity)
    if not removed then
        if response == 'not_enough_items' then
            return cb(false, 'Non possiedi abbastanza pezzi di questo oggetto.')
        end

        return cb(false, 'Impossibile spostare l\'oggetto dal tuo inventario al distributore.')
    end

    local customLabel = trim(payload and payload.label)
    local existingLabel = machineSlot.name and machineSlot.label or nil

    machine.items[slot] = {
        name = selectedName,
        label = customLabel ~= '' and customLabel or (existingLabel or itemData.label or selectedName),
        quantity = currentQuantity + quantity,
        price = price
    }

    saveMachine(machine.id)
    syncAll()

    cb(true, {
        machine = publicMachine(machine),
        inventory = getSellableInventory(source),
        moved = quantity
    })
end)

ESX.RegisterServerCallback('slc_vending:server:withdrawStock', function(source, cb, machineId, slot, quantity)
    local xPlayer, machine, err = getOwnedMachine(source, machineId)
    slot = tonumber(slot)
    quantity = math.floor(tonumber(quantity) or 0)

    if not xPlayer or not machine then
        return cb(false, err)
    end

    if not slot or slot < 1 or slot > Config.MaxSlots then
        return cb(false, Config.Locale.invalid_slot)
    end

    local machineSlot = machine.items[slot]
    if not machineSlot or not machineSlot.name or machineSlot.quantity <= 0 then
        return cb(false, 'Lo slot non contiene oggetti da ritirare.')
    end

    if quantity < 1 then
        return cb(false, Config.Locale.invalid_quantity)
    end

    if quantity > machineSlot.quantity then
        return cb(false, 'La quantita richiesta supera lo stock nel distributore.')
    end

    if not exports.ox_inventory:CanCarryItem(source, machineSlot.name, quantity) then
        return cb(false, Config.Locale.inventory_full)
    end

    local added = exports.ox_inventory:AddItem(source, machineSlot.name, quantity)
    if not added then
        return cb(false, Config.Locale.inventory_full)
    end

    machineSlot.quantity = machineSlot.quantity - quantity

    if machineSlot.quantity <= 0 then
        machine.items[slot] = defaultSlot(slot)
    end

    saveMachine(machine.id)
    syncAll()

    cb(true, {
        machine = publicMachine(machine),
        inventory = getSellableInventory(source),
        moved = quantity
    })
end)

ESX.RegisterServerCallback('slc_vending:server:buyItem', function(source, cb, machineId, slot, quantity)
    local xPlayer = ESX.GetPlayerFromId(source)
    local machine = VendingMachines[tonumber(machineId)]
    slot = tonumber(slot)
    quantity = math.floor(tonumber(quantity) or 1)

    if not xPlayer or not machine then
        return cb(false, Config.Locale.machine_not_found)
    end

    if quantity < 1 then
        return cb(false, Config.Locale.invalid_quantity)
    end

    local item = machine.items[slot]
    if not item or not item.name then
        return cb(false, 'Slot vuoto.')
    end

    if item.quantity < quantity then
        return cb(false, Config.Locale.insufficient_stock)
    end

    local totalPrice = item.price * quantity
    local cash, bank = getPlayerMoney(xPlayer)

    if cash < totalPrice and bank < totalPrice then
        return cb(false, Config.Locale.insufficient_money)
    end

    if not exports.ox_inventory:CanCarryItem(source, item.name, quantity) then
        return cb(false, Config.Locale.inventory_full)
    end

    if cash >= totalPrice then
        xPlayer.removeMoney(totalPrice)
    else
        xPlayer.removeAccountMoney('bank', totalPrice)
    end

    local added = exports.ox_inventory:AddItem(source, item.name, quantity)
    if not added then
        if cash >= totalPrice then
            xPlayer.addMoney(totalPrice)
        else
            xPlayer.addAccountMoney('bank', totalPrice)
        end

        return cb(false, Config.Locale.inventory_full)
    end

    item.quantity = item.quantity - quantity
    if item.quantity <= 0 then
        machine.items[slot] = defaultSlot(slot)
    end

    machine.balance = machine.balance + totalPrice
    saveMachine(machine.id)
    syncAll()

    cb(true, {
        item = item.name,
        label = item.label,
        quantity = quantity,
        totalPrice = totalPrice,
        machine = publicMachine(machine)
    })
end)

ESX.RegisterServerCallback('slc_vending:server:withdrawBalance', function(source, cb, machineId)
    local xPlayer, machine, err = getOwnedMachine(source, machineId)

    if not xPlayer or not machine then
        return cb(false, err)
    end

    if machine.balance <= 0 then
        return cb(false, Config.Locale.empty_balance)
    end

    local amount = machine.balance
    machine.balance = 0
    saveMachine(machine.id)

    xPlayer.addMoney(amount)
    syncAll()

    cb(true, amount)
end)

ESX.RegisterServerCallback('slc_vending:server:removeMachine', function(source, cb, machineId)
    local xPlayer, machine, err = getOwnedMachine(source, machineId)

    if not xPlayer or not machine then
        return cb(false, err)
    end

    local stockReturned, returnedItems = returnMachineStockToOwner(source, machine)
    if not stockReturned then
        return cb(false, returnedItems)
    end

    local returnedMoney = machine.balance
    if returnedMoney > 0 then
        xPlayer.addMoney(returnedMoney)
    end

    deleteMachine(machine.id)
    syncAll()

    cb(true, {
        money = returnedMoney,
        items = returnedItems
    })
end)
