Config = {}

-- Inventory system selection
-- Supported values: 'ox', 'esx', 'qb', 'origen', 'ps', 'ak47'
-- Make sure this matches the inventory/framework you actually use on your server.
Config.inventory = 'ox'

-- Global settings
Config.global = {
    baseAlpha = 0.3,
    viewDistance = 10.0, -- Default view distance for particles (in units)
    trailUpdateDistance = 2.0,
    trailUpdateInterval = 1000, -- How often to create trail points (ms)
    decayCheckInterval = 1000, -- How often to check for expired trails (ms)
    syncInterval = 2000, -- How often to sync trails to server (ms)
    motionThreshold = 0.5, -- Velocity threshold for props in motion (m/s)
    nighttimeAlphaIncrease = 0.2, -- Alpha increase during nighttime (default: 20% = 0.2)
    nighttimeStartHour = 23, -- Nighttime starts at this hour (8pm = 20)
    nighttimeEndHour = 6, -- Nighttime ends at this hour (6am = 6)
}

-- Smell mode settings
Config.smellMode = {
    duration = 5000, -- Duration of smell mode in ms (default: 5 seconds)
    cooldown = 3000, -- Cooldown between uses in ms (default: 30 seconds)
    alphaIncrease = 0.15, -- Alpha increase percentage (default: 10% = 0.1)
    command = 'smellmode', -- Command name to activate smell mode
}

Config.pedSmell = {
    enabled = true,
    metadataKey = 'puzza',
    metadataAliases = { 'smell' },
    stateBagKey = 'smell_status',
    levelStateBagKey = 'smell_level',
    useEsxStatus = true,
    esxStatusName = 'puzza',
    esxStatusMax = 1000000,
    esxStatusColor = { r = 40, g = 180, b = 40 },
    esxStatusVisible = true,
    effectThreshold = 50,
    minVisibleLevel = 50,
    maxVisibleLevel = 100,
    passiveIncreaseInterval = 60000,
    passiveIncreaseStep = 1,
    particle = {
        dict = 'core',
        particle = 'veh_respray_smoke',
        color = rgb(0.2, 1.0, 0.2),
        scale = 1.0,
        alpha = 0.45,
        alphaMin = 0.15,
        alphaMax = 0.9,
        scaleMin = 0.45,
        scaleMax = 1.35,
        refreshInterval = 4000,
        offsets = {
            vector3(0.0, 0.0, 0.05),
            vector3(0.0, 0.0, 0.65)
        }
    },
    cleanBath = {
        enabled = true,
        useOxTarget = GetResourceState('ox_target') == 'started',
        useTextUI = true,
        prompt = '[E] Lavati nella vasca',
        successMessage = 'Ora sei pulito.',
        icon = 'fa-solid fa-bath',
        label = 'Lavati nella vasca',
        scanRadius = 2.5,
        interactDistance = 1.8,
        duration = 10000,
        model = `v_res_mbath`,
        -- Modelli di vasche alternativi
        models = {
            `v_res_mbath`,           -- Vasca standard
            `v_res_mbbath`,          -- Vasca moderna
            `v_res_tbath`,           -- Vasca triangolare
            `v_res_fh_bath`,         -- Vasca foot
            `imp_prop_impexp_bath_01a`, -- Vasca lusso
            `apa_mp_h_bath_01`       -- Vasca apartment
        },
        animation = {
            dict = 'anim@mp_yacht@shower@male@',
            animName = 'male_shower_idle_d',
            flag = 1
        },
        -- Opzioni animazioni alternative
        alternativeAnimations = {
            {
                name = 'doccia_vasca',
                dict = 'anim@mp_yacht@shower@male@',
                animName = 'male_shower_idle_d',
                flag = 1
            },
            {
                name = 'doccia',
                dict = 'mini@repair',
                animName = 'fixing_a_ped',
                flag = 1
            },
            {
                name = 'rilassato',
                dict = 'amb@world_human_aa_smoke@male@idle_a',
                animName = 'idle_c',
                flag = 1
            },
            {
                name = 'sciacquato',
                dict = 'switch@trevor@sponge',
                animName = 'trevor_sponge',
                flag = 1
            }
        }
    }
}

Config.presets = {
    weed = {
        color = rgb(0, 1.0, 0),
        dict = 'core',
        particle = 'veh_respray_smoke',
        scale = 0.2,
        alpha = 0.6 -- nil = use global base alpha, or set a specific value (0.0-1.0)
    },
    alcohol = {
        color = rgb(0.8, 0.8, 0),
        dict = 'core',
        particle = 'veh_respray_smoke',
        scale = 0.2,
        alpha = 0.6
    },
    purple_weed = {
        color = rgb(0.7, 0, 1.0),
        dict = 'scr_paintnspray',
        particle = 'scr_respray_smoke',
        scale = 0.3,
        alpha = 0.1
    },
    petrol = {
        color = rgb(255, 165, 0),
        dict = 'scr_paintnspray',
        particle = 'scr_respray_smoke',
        scale = 0.3,
        alpha = 0.3
    },
    blood = {
        color = rgb(255, 0, 0),
        dict = 'core',
        particle = 'veh_respray_smoke',
        scale = 0.3,
        alpha = 0.2
    },
    gunpowder = {
        color = rgb(100, 100, 100),
        dict = 'core',
        particle = 'veh_respray_smoke',
        scale = 0.6,
        alpha = nil
    }
}

-- List of all scenarios can be found here: https://wiki.rage.mp/wiki/Scenarios
Config.scenarios = {
    WORLD_HUMAN_DRUG_DEALER = {
        preset = 'purple_weed',
        ttl = 5000,
        alpha = 0.2,
        scale = 0.3,
        offset = vector3(0, 0, 0.7)
    },
    PROP_HUMAN_SEAT_BENCH_DRINK_BEER = {
        preset = 'alcohol',
        ttl = 5000,
        alpha = 0.2,
        scale = 0.3,
        offset = vector3(0, 0, 0.7)
    }
}

-- Animations that should emit smells while they are playing on the player
-- Uses IsEntityPlayingAnim under the hood (see client/animation_detector.lua)
-- Key is a custom identifier, you must provide animDict and animName.
Config.animations = {
    coffee_idle = {
        animDict = 'amb@world_human_drinking@coffee@male@idle_a',
        animName = 'idle_c',
        label = 'Alcohol smell',
        preset = 'alcohol',
        ttl = 50000,
        alpha = 0.1,
        scale = 0.3,
        offset = vector3(0, 0, 0.7)
    }
}

--Read how to add your own events: link_to_docs
Config.events = {
    --When player gets shot
    CEventNetworkEntityDamage = {
        label = 'Blood smell',
        preset = 'blood', -- nil or omit to not use preset (define dict, particle, color, scale, ttl directly)
        ttl = 50000,
        attachToPlayer = true,
        offset = nil
    }
}

-- Writhe state smell configuration (when player is in writhe state - injured/dying)
Config.writhe = {
    enabled = true, -- Set to false to disable writhe smell
    label = 'Blood smell',
    preset = 'blood', -- nil or omit to not use preset (define dict, particle, color, scale, ttl directly)
    ttl = 5000, -- Duration in ms
    attachToPlayer = true,
    -- Optional world-space offset for the particle relative to the player position.
    -- Example: vector3(0,0,1)  to raise particles slightly above feet.
    offset = nil,
    scale = 0.5
}

--Items that produce smell either on ground or when being carried
-- Key is the item identifier from your inventory system
Config.smelly_items = {
    ls_weed = {
        label = 'Weed smell',
        preset = 'purple_weed', -- nil or omit to not use preset (define dict, particle, color, scale, ttl directly)
        viewDistance = nil, -- nil = use global, or override with number
        dict = '', -- Leave empty to use preset, or define directly if preset is nil
        particle = '', -- Leave empty to use preset, or define directly if preset is nil
        scale = 0.4, -- nil = use preset, or override
        color = nil, -- nil = use preset color, or define directly (rgb(r, g, b))
        alpha = 0.3, -- nil = use preset alpha (or global base alpha), or override with value (0.0-1.0)
        -- Optional world-space offset for the particle relative to the player position.
        -- Example: vector3(0,0,1) to raise particles above the object.
        offset = vector3(0,0,0.8)
    }
}

-- Props/Objects that produce smell (model names)
-- Key is the object model name
Config.smelly_props = {
    -- Props per lavaggio e pulizia
    prop_shower_01 = {
        preset = 'weed',
        label = 'Shower smell',
        viewDistance = nil,
        emitWhenStationary = true,
        emitWhenMoving = false,
        dict = nil,
        particle = nil,
        color = rgb(0.5, 0.8, 1.0),  -- Blu acqua
        scale = 0.6,
        alpha = 0.4,
        offset = vector3(0,0,1.2)
    },
    prop_shower_head_01 = {
        preset = 'weed',
        label = 'Shower head smell',
        viewDistance = nil,
        emitWhenStationary = true,
        emitWhenMoving = false,
        dict = nil,
        particle = nil,
        color = rgb(0.5, 0.8, 1.0),  -- Blu acqua
        scale = 0.4,
        alpha = 0.3,
        offset = vector3(0,0,0.8)
    },
    prop_sink_01 = {
        preset = 'alcohol',
        label = 'Soap smell',
        viewDistance = nil,
        emitWhenStationary = true,
        emitWhenMoving = false,
        dict = nil,
        particle = nil,
        color = rgb(1.0, 1.0, 0.8),  -- Giallo sapone
        scale = 0.3,
        alpha = 0.5,
        offset = vector3(0,0,0.6)
    },
    prop_weed_01 = {
        preset = 'purple_weed', -- nil or omit to not use preset (define dict, particle, color, scale, ttl directly)
        label = 'Weed smell',
        viewDistance = nil,
        emitWhenStationary = true,
        emitWhenMoving = true,
        dict = nil, -- nil = use preset, or define directly if preset is nil
        particle = nil, -- nil = use preset, or define directly if preset is nil
        color = nil, -- nil = use preset color, or define directly (rgb(r, g, b))
        scale = nil, -- nil = use preset, or override
        alpha = nil, -- nil = use preset alpha (or global base alpha), or override with value (0.0-1.0)
        -- Example: vector3(0,0,1) to raise particles above the object.
        offset = vector3(0,0,1)
    },
    prop_bbq_1 = {
        preset = 'weed',
        label = 'Weed smell',
        viewDistance = nil,
        emitWhenStationary = true,
        emitWhenMoving = true,
        dict = nil,
        particle = nil,
        color = rgb(0,0,1),
        scale = 0.5,
        alpha = 0.5,
        offset = vector3(0,0,1)
    },
    bkr_prop_weed_med_01b = {
        preset = 'purple_weed',
        label = 'Weed smell',
        viewDistance = nil,
        emitWhenStationary = true,
        emitWhenMoving = true,
        dict = nil,
        particle = nil,
        color = nil,
        scale = nil,
        alpha = nil,
        offset = vector3(0,0,1)
    },
    prop_gas_pump_old2 = {
        preset = 'petrol',
        label = 'Weed smell',
        viewDistance = nil,
        emitWhenStationary = true,
        emitWhenMoving = true,
        dict = nil,
        particle = nil,
        color = nil,
        scale = nil,
        alpha = nil,
        offset = vector3(0,0,1)
    },
    prop_bin_07c = {
        preset = 'weed',
        label = 'Trash smell',
        viewDistance = nil,
        emitWhenStationary = true,
        emitWhenMoving = true,
        dict = nil,
        particle = nil,
        color = rgb(0, 1.8, 0),
        scale = nil,
        alpha = nil,
        offset = vector3(0,0,1)
    },
    prop_rub_binbag_06 = {
        preset = 'weed',
        label = 'Trash Smell',
        viewDistance = nil,
        emitWhenStationary = true,
        emitWhenMoving = true,
        dict = nil,
        particle = nil,
        color = nil,
        scale = 0.2,
        alpha = nil,
        offset = vector3(0,0,0.4)
    },
    p_cs_joint_01 = {
        preset = 'purple_weed',
        label = 'Weed smell',
        viewDistance = nil,
        emitWhenStationary = true,
        emitWhenMoving = true,
        dict = nil,
        particle = nil,
        color = nil,
        scale = 0.4,
        alpha = 0.5,
        offset = vector3(0,0,0.2)
    }
}
