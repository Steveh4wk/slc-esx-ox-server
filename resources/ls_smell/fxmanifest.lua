fx_version 'cerulean'
game 'gta5'
lua54 'yes'
version '1.0.0'

author 'LSS'
description 'Sistema di odori e puzza avanzato'
repository 'https://github.com/ls-smell'

shared_scripts {
    '@ox_lib/init.lua',
    'helper.lua',
    'config.lua'
}

client_scripts {
    'client/cache.lua',
    'client/create_particles.lua',
    'client/trail_manager.lua',
    'client/prop_detector.lua',
    'client/item_detector.lua',
    'client/scenario_detector.lua',
    'client/animation_detector.lua',
    'client/smell_status.lua',
    'client/ped_smell_effects.lua',
    'client/smell_mode.lua',
    'client/bath_interaction.lua',
    'client/status_bar.lua',
    'client/editables/editables.lua'
}

server_scripts {
    'server/server.lua'
}

ui_page 'client/status_bar_nui.html'

files {
    'client/status_bar_nui.html'
}

dependencies {
    'ox_lib',
    'es_extended'
}
