-- Barra di status personalizzata per ls_smell
local smellConfig = Config.pedSmell or {}
local currentLevel = 0
local showing = false

if not smellConfig.enabled then
    return
end

-- Funzione per creare la barra
local function CreateStatusBar()
    local html = [[
        <div id="ls_smell_status_bar" style="
            position: fixed;
            top: 20px;
            right: 20px;
            background: linear-gradient(135deg, rgba(0,0,0,0.8) 0%, rgba(40,40,40,0.9) 100%);
            border: 2px solid rgba(40,180,40,0.8);
            border-radius: 15px;
            padding: 15px 20px;
            font-family: 'Arial', sans-serif;
            font-size: 14px;
            font-weight: bold;
            color: white;
            text-shadow: 2px 2px 4px rgba(0,0,0,0.7);
            box-shadow: 0 4px 15px rgba(0,0,0,0.5);
            z-index: 9999;
            min-width: 250px;
            backdrop-filter: blur(10px);
            transition: all 0.3s ease;
            display: none;
        ">
            <div style="
                display: flex;
                align-items: center;
                justify-content: space-between;
                margin-bottom: 8px;
            ">
                <div style="
                    display: flex;
                    align-items: center;
                    gap: 10px;
                ">
                    <div style="
                        width: 20px;
                        height: 20px;
                        background: radial-gradient(circle, rgba(40,180,40,0.8) 0%, rgba(40,180,40,0.3) 70%);
                        border-radius: 50%;
                        border: 2px solid rgba(255,255,255,0.6);
                        box-shadow: 0 0 10px rgba(40,180,40,0.6);
                    "></div>
                    <span style="color: #4CAF50; font-size: 16px;">💧</span>
                    <span>Puzza</span>
                </div>
                <div id="smell_percentage" style="
                    font-size: 16px;
                    font-weight: bold;
                    color: #4CAF50;
                    text-shadow: 0 0 5px rgba(76,175,80,0.5);
                ">0%</div>
            </div>
            <div style="
                width: 100%;
                height: 8px;
                background: rgba(255,255,255,0.1);
                border-radius: 4px;
                overflow: hidden;
                margin-top: 5px;
            ">
                <div id="smell_progress_bar" style="
                    height: 100%;
                    background: linear-gradient(90deg, #4CAF50 0%, #2E7D32 100%);
                    border-radius: 4px;
                    width: 0%;
                    transition: width 0.5s ease;
                    box-shadow: 0 0 10px rgba(76,175,80,0.4);
                "></div>
            </div>
            <div style="
                display: flex;
                justify-content: space-between;
                margin-top: 8px;
                font-size: 11px;
                opacity: 0.8;
            ">
                <span id="smell_status_text">Pulito</span>
                <span id="smell_time_text">Aggiornamento: ora</span>
            </div>
        </div>
    ]]
    
    SendNUIMessage({
        action = "createStatusBar",
        html = html
    })
end

-- Funzione per aggiornare la barra
local function UpdateStatusBar(level)
    if not showing then return end
    
    currentLevel = level
    local percentage = math.floor(level)
    
    -- Colore basato sul livello
    local color, statusText
    if level <= 20 then
        color = "#4CAF50" -- Verde
        statusText = "Pulito"
    elseif level <= 40 then
        color = "#8BC34A" -- Verde chiaro
        statusText = "Leggero"
    elseif level <= 60 then
        color = "#FFC107" -- Giallo
        statusText = "Moderato"
    elseif level <= 80 then
        color = "#FF9800" -- Arancione
        statusText = "Puzzolente"
    else
        color = "#F44336" -- Rosso
        statusText = "Molto Puzzolente"
    end
    
    SendNUIMessage({
        action = "updateStatusBar",
        percentage = percentage,
        color = color,
        statusText = statusText,
        timeText = os.date("%H:%M:%S")
    })
end

-- Funzione per mostrare/nascondere la barra
local function ToggleStatusBar(show)
    showing = show
    SendNUIMessage({
        action = "toggleStatusBar",
        show = show
    })
end

-- Comandi per test
RegisterCommand('barra_puzza', function(_, args)
    local action = args[1]
    
    if action == "mostra" or action == "show" then
        CreateStatusBar()
        ToggleStatusBar(true)
        UpdateStatusBar(currentLevel)
        TriggerEvent('chat:addMessage', '^2[ls_smell] ^7Barra puzza mostrata')
        
    elseif action == "nascondi" or action == "hide" then
        ToggleStatusBar(false)
        TriggerEvent('chat:addMessage', '^2[ls_smell] ^7Barra puzza nascosta')
        
    elseif action == "test" then
        local testLevel = tonumber(args[2]) or 50
        if not showing then
            CreateStatusBar()
            ToggleStatusBar(true)
        end
        UpdateStatusBar(testLevel)
        TriggerEvent('chat:addMessage', ('^2[ls_smell] ^7Test barra: %d%% - %s'):format(testLevel, 
            testLevel <= 20 and "Pulito" or
            testLevel <= 40 and "Leggero" or
            testLevel <= 60 and "Moderato" or
            testLevel <= 80 and "Puzzolente" or "Molto Puzzolente"))
            
    elseif action == "animazione" then
        -- Test animazioni
        local animIndex = tonumber(args[2]) or 1
        local animations = {
            {dict = 'mp_safehouseshower@male@', anim = 'male_shower_idle_c', name = 'Doccia'},
            {dict = 'mini@repair', anim = 'fixing_a_ped', name = 'Riparazione'},
            {dict = 'amb@world_human_aa_smoke@male@idle_a', anim = 'idle_c', name = 'Rilassato'},
            {dict = 'switch@trevor@sponge', anim = 'trevor_sponge', name = 'Schiacquato'}
        }
        
        if animIndex > #animations then animIndex = 1 end
        local anim = animations[animIndex]
        
        local ped = PlayerPedId()
        if DoesEntityExist(ped) then
            RequestAnimDict(anim.dict)
            while not HasAnimDictLoaded(anim.dict) do
                Wait(0)
            end
            TaskPlayAnim(ped, anim.dict, anim.anim, 8.0, -8.0, -1, 1, 0, false, false, false)
            TriggerEvent('chat:addMessage', ('^2[ls_smell] ^7Animazione test: %s'):format(anim.name))
        end
        
    else
        TriggerEvent('chat:addMessage', '^2[ls_smell] ^7Uso: /barra_puzza [mostra|nascondi|test [livello]|animazione [indice]]')
    end
end, false)

-- Sincronizzazione con il sistema esistente
CreateThread(function()
    Wait(2000) -- Aspetta che il sistema si inizializzi
    
    -- Aggiorna la barra quando cambia il livello
    while true do
        local level = GetSmellLevel and GetSmellLevel() or 0
        
        if showing and level ~= currentLevel then
            UpdateStatusBar(level)
        end
        
        Wait(1000) -- Aggiorna ogni secondo
    end
end)

-- Esporta funzioni
exports('ShowStatusBar', function() 
    if not showing then
        CreateStatusBar()
        ToggleStatusBar(true)
        UpdateStatusBar(currentLevel)
    end
end)

exports('HideStatusBar', function()
    ToggleStatusBar(false)
end)

exports('UpdateStatusBar', UpdateStatusBar)
