fx_version 'cerulean'
game 'gta5'
lua54 'yes'

author 'OpenAI for SLC Stefano Luciano'
description 'Distributore vintage anni 70 con ESX, ox_inventory, ox_lib e NUI realtime'
version '2.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'shared/config.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua'
}

client_scripts {
    'client/main.lua'
}

ui_page 'html/index.html'

data_file 'DLC_ITYP_REQUEST' 'stream/vending_machine.ytyp'

files {
    'html/index.html',
    'html/vendor.html',
    'html/style.css',
    'html/script.js',
    'html/img/*.png',
    'stream/vending_machine.ytyp'
}

dependencies {
    'ox_lib',
    'ox_inventory',
    'es_extended',
    'oxmysql'
}
