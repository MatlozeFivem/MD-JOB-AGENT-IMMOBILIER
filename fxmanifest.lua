fx_version 'cerulean'
game 'gta5'

author 'Matloze'
description 'Job agent immo réalisé pour Matloze Devloppement'
version '2.0.0'

shared_scripts {
    'config.lua',
    'lib/utils.lua'
}

client_scripts {
    'lib/RMenu.lua',
    'lib/menu/RageUI.lua',
    'lib/menu/Menu.lua',
    'lib/menu/MenuController.lua',
    'lib/components/*.lua',
    'lib/menu/elements/*.lua',
    'lib/menu/items/*.lua',
    'lib/menu/panels/*.lua',
    'lib/menu/windows/*.lua',
    'client/main.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua'
}

ui_page 'ui/index.html'

files {
    'ui/**/*'
}

lua54 'yes'
