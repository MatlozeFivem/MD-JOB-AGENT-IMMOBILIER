-- ============================================
-- MD Real Estate - Configuration
-- ============================================

Config = {}
Config.Debug = true -- Set to true to see debug messages in console

-- RageUI Menu Colors (Transparent Dark Blue background, Light Blue highlights)
Config.ColorMenuR = 0
Config.ColorMenuG = 100
Config.ColorMenuB = 255
Config.ColorMenuA = 150 -- Global background opacity for menus using these variables
-- Job name required to access the agency NUI
Config.JobName = 'agentimmo'

-- Society name for addon account billing
Config.SocietyName = 'society_agentimmo'

-- Commission percentage for the agent who sells a property (e.g., 0.10 = 10%)
Config.Commission = 0.10

-- ============================================
-- Agency Advanced Features Config
-- ============================================

-- Rent collection interval in real-world hours
-- Set to 24 for daily rent, 168 for weekly rent.
Config.RentIntervalHours = 24 
Config.ChangeLockPrice = 500 -- Price for owner to change lock autonomously

-- Enable Boss Menu (Uses esx_society by default matching Config.JobName 'society_agentimmo')
Config.EnableBossMenu = true

-- Agency Garage settings
Config.Garage = {
    banner = { dict = 'rageui', name = 'interaction_bgd' }, -- Texture settings for RageUI
    marker = vector3(-458.18988037109, -30.304437637329, 44.520889282227), -- Change this to the actual ped/marker spawn for the garage
    spawnPoint = vector3(-458.18988037109, -30.304437637329, 44.520889282227), -- Where the vehicle spawns
    spawnHeading = 184.09188842773,
    vehicles = {
        { model = 'baller2', label = 'Range Rover (Baller II)' },
        { model = 'cognoscenti', label = 'Cognoscenti' },
        { model = 'felon', label = 'Lampadati Felon' }
    }
}

-- Marker settings for property entrances
Config.Marker = {
    type = 27,
    size = vector3(1.0, 1.0, 1.0),
    color = {r = 203, g = 162, b = 93, a = 150},
    drawDistance = 15.0,
    interactDistance = 1.5
}

-- Marker settings for inside owned properties
Config.HomeMarkers = {
    menu = {
        type = 2,
        size = vector3(0.4, 0.4, 0.4),
        color = {r = 203, g = 162, b = 93, a = 200},
        drawDistance = 10.0,
        interactDistance = 1.5
    },
    wardrobe = {
        type = 21,
        size = vector3(0.5, 0.5, 0.5),
        color = {r = 100, g = 200, b = 255, a = 150},
        drawDistance = 10.0,
        interactDistance = 1.5
    },
    chest = {
        type = 20,
        size = vector3(0.5, 0.5, 0.5),
        color = {r = 255, g = 200, b = 100, a = 150},
        drawDistance = 10.0,
        interactDistance = 1.5
    }
}

-- Agency location (where the agent opens the NUI)
Config.Agency = {
    coords = vector3(-442.89282226562, -41.523136138916, 46.246231079102),
    catalogCoords = vector3(-440.96441650391, -22.098037719727, 46.250308990479), -- Coordinate for the customer catalog tablet/board
    blip = {
        sprite = 374, -- Dynasty 8 or house blip
        display = 4,
        scale = 0.8,
        color = 5, -- Yellow
        name = "Agence Immobilière"
    },
    marker = {
        type = 27,
        size = vector3(1.5, 1.5, 1.0),
        color = {r = 203, g = 162, b = 93, a = 200}
    },
    catalogMarker = {
        type = 29, -- Cash icon or a different style marker
        size = vector3(1.0, 1.0, 1.0),
        color = {r = 255, g = 255, b = 255, a = 200}
    },
    ownedBlip = {
        sprite = 40, -- House icon
        display = 4,
        scale = 0.6,
        color = 3, -- Green (or pick another color)
        name = "Mon Logement"
    },
    -- Reception Peds
    reception = {
        {
            model = "a_f_y_business_02",
            coords = vector3(-437.27923583984, -34.917762756348, 46.248565673828),
            heading = 7.8368563652039,
            anim = {dict = "anim@heists@heist_safehouse@intro@male", name = "idle"}
        },
        {
            model = "a_f_y_business_02",
            coords = vector3(-441.80422973633, -34.658653259277, 46.248596191406),
            heading = 357.54254150391,
            anim = {dict = "anim@heists@heist_safehouse@intro@male", name = "idle"}
        }
    }
}

-- Key item name in ox_inventory
Config.KeyItem = 'cle_logement'
Config.ContractItem = 'realestate_contract'

-- Furniture Placement Controls
Config.PlacementKeys = {
    Up = 44,    -- Physical 'A' on AZERTY (Cover)
    Down = 48,  -- Physical 'W' on AZERTY (HUD Special)
}

-- Agency Cloakroom (Vestiaire)
Config.Cloakroom = {
    coords = vector3(-461.19848632812, -36.039936065674, 49.854827880859),
    banner = { dict = 'rageui', name = 'interaction_bgd' }, -- Same banner as garage
    outfits = {
        { label = 'Tenue Formelle', male = { ['tshirt_1'] = 15, ['tshirt_2'] = 0, ['torso_1'] = 10, ['torso_2'] = 0, ['pants_1'] = 10, ['pants_2'] = 0 }, female = { ['tshirt_1'] = 15, ['tshirt_2'] = 0, ['torso_1'] = 10, ['torso_2'] = 0, ['pants_1'] = 10, ['pants_2'] = 0 } },
        { label = 'Direction', male = { ['tshirt_1'] = 15, ['tshirt_2'] = 0, ['torso_1'] = 31, ['torso_2'] = 0, ['pants_1'] = 24, ['pants_2'] = 0 }, female = { ['tshirt_1'] = 15, ['tshirt_2'] = 0, ['torso_1'] = 31, ['torso_2'] = 0, ['pants_1'] = 24, ['pants_2'] = 0 } },
    }
}

-- Available IPL Interiors
Config.Interiors = {
    {
        id = 'apt_low_1',
        label = 'Appartement Standard',
        description = 'Un petit appartement fonctionnel avec l\'essentiel. Idéal pour débuter.',
        image = 'img/apt_low_1.png',
        ipl = nil,
        coords = vector3(266.1, -1007.2, -101.0),
        exit = vector3(265.0, -999.5, -99.0),
        heading = 270.0,
        menu = vector3(265.0, -999.5, -99.0), -- Same as exit for small apts
        wardrobe = vector3(259.6, -1003.1, -99.0),
        chest = vector3(264.4, -1002.3, -99.0)
    },
    {
        id = 'apt_medium_1',
        label = 'Appartement Moyen',
        description = 'Un appartement confortable avec des finitions modernes et un bel espace de vie.',
        image = 'img/apt_medium_1.png',
        ipl = nil,
        coords = vector3(347.2, -999.1, -99.2),
        exit = vector3(346.5, -1012.5, -99.2),
        heading = 0.0,
        menu = vector3(346.5, -1012.5, -99.2),
        wardrobe = vector3(351.2, -1001.0, -99.2),
        chest = vector3(350.5, -993.4, -99.2)
    },
    {
        id = 'apt_high_1',
        label = 'Appartement Luxe',
        description = 'Luxe et raffinement. Baies vitrées, vue panoramique et mobilier haut de gamme.',
        image = 'img/apt_high_1.png',
        ipl = 'apa_v_mp_h_01_a',
        coords = vector3(-786.8, 315.7, 217.6),
        exit = vector3(-787.5, 334.9, 217.6),
        heading = 0.0,
        menu = vector3(-787.5, 334.9, 217.6),
        wardrobe = vector3(-761.5, 330.1, 210.4), -- Specific coordinates for high ends usually need floor change or room
        chest = vector3(-765.2, 327.9, 210.4)
    },
    {
        id = 'apt_high_2',
        label = 'Penthouse Moderne',
        description = 'Le summum du prestige. Double hauteur, design contemporain et vue imprenable.',
        image = 'img/apt_high_2.png',
        ipl = 'apa_v_mp_h_02_a',
        coords = vector3(-786.8, 315.7, 187.9),
        exit = vector3(-787.5, 334.9, 187.9),
        heading = 0.0,
        menu = vector3(-787.5, 334.9, 187.9),
        wardrobe = vector3(-761.5, 330.1, 180.7),
        chest = vector3(-765.2, 327.9, 180.7)
    },
    {
        id = 'house_1',
        label = 'Maison de campagne',
        description = 'Une maison chaleureuse avec une atmosphère rustique. Parfaite pour la tranquillité.',
        image = 'img/house_1.png',
        ipl = nil,
        coords = vector3(152.2, -1004.5, -98.9),
        exit = vector3(151.2, -1008.0, -98.9),
        heading = 340.0,
        menu = vector3(151.2, -1008.0, -98.9),
        wardrobe = vector3(151.3, -1000.8, -99.0),
        chest = vector3(151.6, -1003.5, -99.0)
    }
}

-- Furniture available for players to buy/place
-- Furniture available for players to buy/place
Config.Furniture = {
    {
        category = "Assises",
        items = {
            { model = "apa_mp_h_din_chair_04", label = "Chaise de salle à manger (Cuir)", price = 350 },
            { model = "v_res_m_dinechair", label = "Chaise en bois classique", price = 280 },
            { model = "prop_chateau_chair_01", label = "Chaise de luxe", price = 450 },
            { model = "prop_clown_chair", label = "Chaise en bois rustique", price = 150 },
            { model = "apa_mp_h_st_chair_02", label = "Fauteuil moderne", price = 800 },
            { model = "v_res_mp_sofa", label = "Grand Canapé d'angle", price = 1500 },
            { model = "apa_mp_h_st_sofa_01", label = "Canapé cuir luxe", price = 2500 },
            { model = "prop_off_chair_04", label = "Chaise de bureau Executive", price = 600 },
            { model = "prop_patio_lounger1", label = "Transat en bois", price = 400 },
        }
    },
    {
        category = "Tables",
        items = {
            { model = "apa_mp_h_din_table_01", label = "Grande table à manger", price = 1200 },
            { model = "apa_mp_h_din_table_06", label = "Table ronde moderne", price = 1000 },
            { model = "apa_mp_h_st_coff_table_01", label = "Table basse design", price = 600 },
            { model = "v_med_cor_table", label = "Bureau en bois de direction", price = 850 },
            { model = "prop_fbi3_coffee_table", label = "Petite table basse moderne", price = 300 },
            { model = "prop_ven_market_table1", label = "Table de jardin pliante", price = 150 },
        }
    },
    {
        category = "Chambre",
        items = {
            { model = "apa_mp_h_bed_double_08", label = "Lit King Size Moderne", price = 3500 },
            { model = "apa_mp_h_bed_double_09", label = "Lit King Size Luxe", price = 4500 },
            { model = "apa_mp_h_bed_wide_05", label = "Lit Double Contemporain", price = 2800 },
            { model = "v_res_m_cupboard", label = "Armoire moderne", price = 1200 },
        }
    },
    {
        category = "Bureau & Électronique",
        items = {
            { model = "prop_tv_flat_01", label = "Écran Plat 4K", price = 2000 },
            { model = "prop_ld_lap_top", label = "Ordinateur Portable", price = 1200 },
            { model = "prop_laptop_jimmy", label = "Ordinateur Portable Gaming", price = 1500 },
            { model = "prop_pc_02a", label = "Tour PC Gamer", price = 1800 },
            { model = "prop_ld_monitor_01", label = "Écran PC Professionnel", price = 500 },
            { model = "prop_printer_01", label = "Imprimante Laser", price = 350 },
            { model = "prop_keyboard_01b", label = "Clavier Gaming", price = 150 },
            { model = "prop_mouse_01b", label = "Souris Sans Fil", price = 80 },
            { model = "prop_phone_ing_03", label = "Smartphone (S3)", price = 600 },
            { model = "prop_cs_tablet", label = "Tablette Tactile", price = 800 },
        }
    },
    {
        category = "Cuisine & Appareils",
        items = {
            { model = "prop_micro_01", label = "Four Micro-ondes", price = 450 },
            { model = "prop_toaster_01", label = "Grille-pain", price = 120 },
            { model = "prop_kettle", label = "Bouilloire Inox", price = 100 },
            { model = "prop_kitch_juicer", label = "Mixeur / Centrifugeuse", price = 250 },
            { model = "prop_kitch_pot_huge", label = "Grande Marmite", price = 150 },
            { model = "prop_coffee_cup_trailer", label = "Gobelet Café", price = 5 },
            { model = "prop_plate_04", label = "Assiette garnie", price = 20 },
            { model = "prop_cs_fork", label = "Fourchette", price = 10 },
            { model = "prop_cs_bowl_01", label = "Bol de céréales", price = 15 },
        }
    },
    {
        category = "Loisirs & Sport",
        items = {
            { model = "prop_airhockey_01", label = "Table Air Hockey", price = 3500 },
            { model = "prop_pooltable_02", label = "Table de Billard", price = 4500 },
            { model = "prop_jukebox_01", label = "Jukebox Rétro", price = 5000 },
            { model = "prop_dart_bd_cab_01", label = "Cible de fléchettes", price = 600 },
            { model = "prop_acc_guitar_01", label = "Guitare Acoustique", price = 800 },
            { model = "prop_el_guitar_02", label = "Guitare Électrique Moderne", price = 1200 },
            { model = "prop_bball_arcade_01", label = "Jeux Arcade Basket", price = 6000 },
            { model = "prop_curl_bar_01", label = "Barre d'haltères", price = 500 },
        }
    },
    {
        category = "Décoration & Détails",
        items = {
            { model = "prop_vanity_mirror_01", label = "Miroir de Vanité", price = 450 },
            { model = "prop_shaving_mirror", label = "Miroir de Rasage", price = 180 },
            { model = "prop_single_rose", label = "Rose (Vase)", price = 50 },
            { model = "prop_mem_candle_04", label = "Bougie parfumée", price = 30 },
            { model = "prop_mr_raspberry_01", label = "Ours en Peluche", price = 120 },
            { model = "prop_cs_ashtray", label = "Cendrier", price = 25 },
            { model = "prop_sculpture_01", label = "Statue Moderne", price = 1500 },
            { model = "v_res_mr_rug", label = "Tapis de Salon", price = 600 },
            { model = "prop_cork_board", label = "Tableau en liège", price = 200 },
            { model = "prop_plant_int_04a", label = "Plante d'intérieur (Grande)", price = 350 },
            { model = "prop_potted_plant_05", label = "Petite Plante en Pot", price = 120 },
        }
    },
    {
        category = "Jardin & Extérieur",
        items = {
            { model = "prop_bbq_3", label = "Barbecue en briques", price = 1800 },
            { model = "prop_beach_fire", label = "Petit feu de camp", price = 100 },
            { model = "prop_parasol_01", label = "Parasol de terrasse", price = 350 },
            { model = "prop_wateringcan", label = "Arrosoir de jardin", price = 40 },
            { model = "prop_beachball_02", label = "Ballon de plage", price = 15 },
        }
    },
    {
        category = "Éclairage",
        items = {
            { model = "prop_lamp_01a", label = "Lampadaire classique", price = 500 },
            { model = "v_res_m_lamp_f", label = "Lampe design", price = 350 },
            { model = "v_res_m_lampstack", label = "Lampe de bureau", price = 250 },
        }
    }
}
