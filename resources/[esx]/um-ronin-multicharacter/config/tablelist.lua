return {
    -- ESX Main user table (required for character deletion)
    {
        table = 'users',
        column = 'identifier',
        type = 'citizenid'
    },
    -- QB-Core / Other tables (will be ignored if not present)
    {
        table = 'properties', -- example table name
        column = 'owner',     -- example column name
        type = 'citizenid'    -- identifier type: 'citizenid', 'license', 'discord', 'steam',
    },
    {
        table = 'players',
        column = 'citizenid',
        type = 'citizenid'
    },
    {
        table = 'apartments',
        column = 'citizenid',
        type = 'citizenid'
    },
    {
        table = 'bank_accounts',
        column = 'citizenid',
        type = 'citizenid'
    },
    {
        table = 'crypto_transactions',
        column = 'citizenid',
        type = 'citizenid'
    },
    {
        table = 'phone_invoices',
        column = 'citizenid',
        type = 'citizenid'
    },
    {
        table = 'phone_messages',
        column = 'citizenid',
        type = 'citizenid'
    },
    {
        table = 'playerskins',
        column = 'citizenid',
        type = 'citizenid'
    },
    {
        table = 'player_contacts',
        column = 'citizenid',
        type = 'citizenid'
    },
    {
        table = 'player_houses',
        column = 'citizenid',
        type = 'citizenid'
    },
    {
        table = 'player_mails',
        column = 'citizenid',
        type = 'citizenid'
    },
    {
        table = 'player_outfits',
        column = 'citizenid',
        type = 'citizenid'
    },
    {
        table = 'player_vehicles',
        column = 'citizenid',
        type = 'citizenid'
    }
}
