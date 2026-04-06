fx_version 'cerulean'
game 'gta5'

author 'um-multicharacter'
description 'Sistema multicharacter stabile per ESX + illenium-appearance'
version '1.0.0'

lua54 'yes'

shared_scripts {
    '@ox_lib/init.lua',
    '@es_extended/imports.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server.lua'
}

client_scripts {
    'client.lua'
}

dependencies {
    'es_extended',
    'ox_lib',
    'oxmysql',
    'illenium-appearance',
    'spawnmanager'
}

