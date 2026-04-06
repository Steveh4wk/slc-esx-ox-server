Config = {}

Config.Debug = false
Config.TargetDistance = 1.8
Config.MarkerDistance = 12.0
Config.SpawnDistance = 80.0
Config.InteractionIcon = 'fa-solid fa-shop'
Config.ModelName = 'vending_machine'
Config.Model = `vending_machine`
Config.ModelRotation = vec3(90.0, 0.0, 0.0)
Config.ModelHeadingOffset = 180.0
Config.AvailableModels = {
    { value = Config.ModelName, label = 'Custom vending machine' },
    -- Modelli vanilla tenuti commentati per un eventuale ripristino futuro.
    -- { value = 'prop_vend_snak_01', label = 'Snack machine vintage' },
    -- { value = 'prop_vend_coffe_01', label = 'Coffee machine vintage' },
    -- { value = 'prop_vend_fridge01', label = 'Fridge machine' }
}
Config.MaxSlots = 9
Config.MaxQuantityPerSlot = 100
Config.DefaultName = 'Distributore Vintage'
Config.PinLength = 4
Config.LicenseItem = 'vending_license'
Config.PlaceCommand = 'piazzadistributore'
Config.RemoveCommand = 'rimovidistributore'
Config.CollectCommand = 'ritiradistributore'
Config.UseOxTarget = GetResourceState('ox_target') == 'started'
Config.AllowBankFallback = true
Config.StartingBalance = 0
Config.CurrencySymbol = '$'
Config.UseTextUI = true
Config.EnableMarker = false
Config.MarkerType = 2
Config.MarkerScale = vec3(0.12, 0.12, 0.12)
Config.MarkerColor = {255, 180, 60, 180}
Config.EnableBlips = true
Config.BlipSprite = 52
Config.BlipColor = 47
Config.BlipScale = 0.85
Config.BlipShortRange = true

Config.Locale = {
    placed = 'Distributore piazzato con successo.',
    removed = 'Distributore rimosso.',
    not_owner = 'Non sei il proprietario di questo distributore.',
    machine_not_found = 'Distributore non trovato.',
    invalid_pin = 'PIN errato.',
    slot_saved = 'Slot salvato con successo.',
    purchase_success = 'Acquisto completato.',
    insufficient_money = 'Non hai abbastanza soldi.',
    insufficient_stock = 'Quantità insufficiente.',
    inventory_full = 'Inventario pieno.',
    invalid_item = 'Item non valido.',
    invalid_slot = 'Slot non valido.',
    invalid_quantity = 'Quantità non valida.',
    empty_balance = 'Il saldo del distributore è vuoto.',
    license_missing = 'Non possiedi la licenza per piazzare un distributore.',
    slot_limit = 'Hai superato la quantità massima per slot.'
}
