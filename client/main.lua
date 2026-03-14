local ESX = nil

Citizen.CreateThread(function()
    while ESX == nil do
        TriggerEvent('esx:getSharedObject', function(obj) ESX = obj end)
        Wait(100)
    end

    while not ESX.IsPlayerLoaded() do
        Wait(100)
    end

    -- Initial load
    LoadProperties(true)
end)
local isMenuOpen = false
local properties = {}
local isInsideProperty = false
local currentPropertyId = nil
local currentProp = nil
local currentInterior = nil
local isPlacingProperty = false
local placementInterior = nil
local myPropertyBlips = {}
local spawnedFurniture = {}
local isPlayerVisiting = false
local isPlacingFurniture = false

-- ============================================
-- Load properties from server
-- ============================================
function LoadProperties(doRecovery)
    ESX.TriggerServerCallback('md_realestate:getProperties', function(result)
        properties = result or {}
        debugPrint('Properties loaded:', #properties)
        UpdateOwnedPropertyBlips()
        
        -- Refresh currentProp if we are inside
        if isInsideProperty and currentPropertyId then
            for _, p in ipairs(properties) do
                if p.id == currentPropertyId then
                    currentProp = p
                    
                    -- Update visit status (e.g. if they just bought it while inside)
                    ESX.TriggerServerCallback('md_realestate:hasKey', function(hasKey, isVisit)
                        isPlayerVisiting = isVisit or not hasKey
                    end, currentPropertyId)
                    
                    break
                end
            end
        elseif doRecovery then
            -- Only check interior recovery if explicitly requested (usually only at startup)
            CheckInteriorRecovery()
        end
    end)
end

function CheckInteriorRecovery()
    CreateThread(function()
        local retryCount = 0
        local recovered = false
        
        while not recovered and retryCount < 5 do
            local pCoords = GetEntityCoords(PlayerPedId())
            local xPlayer = ESX.GetPlayerData()
            local myIdentifier = xPlayer and xPlayer.identifier or nil
            
            local candidateProperties = {}
            for _, prop in ipairs(properties) do
                local interior = nil
                for _, v in ipairs(Config.Interiors) do
                    if v.id == prop.interior then interior = v break end
                end

                if interior then
                    local dist = #(pCoords - interior.coords)
                    if dist < 50.0 then
                        table.insert(candidateProperties, {prop = prop, interior = interior})
                    end
                end
            end

            if #candidateProperties > 0 then
                local target = nil
                -- Priority 1: Owned property
                for _, cand in ipairs(candidateProperties) do
                    if myIdentifier and cand.prop.owner == myIdentifier then
                        target = cand
                        break
                    end
                end

                -- Priority 2: First found
                if not target then
                    target = candidateProperties[1]
                end

                if target then
                    debugPrint('Interior recovered! Property ID:', target.prop.id)
                    
                    ESX.TriggerServerCallback('md_realestate:hasKey', function(hasKey, isVisit)
                        isInsideProperty = true
                        currentPropertyId = target.prop.id
                        currentProp = target.prop
                        currentInterior = target.interior
                        isPlayerVisiting = isVisit or not hasKey
                        
                        LoadPropertyFurniture(target.prop.id)
                    end, target.prop.id)
                    
                    recovered = true
                    break
                end
            end
            
            retryCount = retryCount + 1
            Wait(2000)
        end
    end)
end

-- ============================================
-- Update Owned Property Blips
-- ============================================
function UpdateOwnedPropertyBlips()
    -- Clear current blips
    for _, blip in ipairs(myPropertyBlips) do
        RemoveBlip(blip)
    end
    myPropertyBlips = {}

    local xPlayer = ESX.GetPlayerData()
    if not xPlayer or not xPlayer.identifier then return end

    local myIdentifier = xPlayer.identifier
    local bCfg = Config.Agency.ownedBlip or {sprite = 40, display = 4, scale = 0.6, color = 3, name = "Mon Logement"}

    for _, prop in ipairs(properties) do
        if prop.owner == myIdentifier then
            local blip = AddBlipForCoord(prop.entrance_x, prop.entrance_y, prop.entrance_z)
            SetBlipSprite(blip, bCfg.sprite)
            SetBlipDisplay(blip, bCfg.display)
            SetBlipScale(blip, bCfg.scale)
            SetBlipColour(blip, bCfg.color)
            SetBlipAsShortRange(blip, true)

            BeginTextCommandSetBlipName("STRING")
            AddTextComponentSubstringPlayerName(prop.name or bCfg.name)
            EndTextCommandSetBlipName(blip)

            table.insert(myPropertyBlips, blip)
        end
    end
end

-- ============================================
-- Open Menu (agent or customer)
-- ============================================
function OpenRealEstateMenu(isCustomer)
    if isMenuOpen then return end

    local playerData = ESX.GetPlayerData()
    
    if not isCustomer and (not playerData or not playerData.job or not playerData.job.name) then
        ESX.ShowNotification("~r~Erreur: Données de joueur non synchronisées.")
        return
    end

    -- If not a customer, verify if they are an agent
    if not isCustomer and playerData.job.name ~= Config.JobName then
        ESX.ShowNotification("~r~Vous n'êtes pas agent immobilier.")
        return
    end

    isMenuOpen = true
    SetNuiFocus(true, true)

    -- Use optimized consolidated callback
    ESX.TriggerServerCallback('md_realestate:getMenuData', function(data)
        local isBoss = playerData.job.grade_name == 'boss' and Config.EnableBossMenu
        
        -- Build interiors list for NUI
        local interiors = {}
        for _, v in ipairs(Config.Interiors) do
            table.insert(interiors, {
                id = v.id,
                label = v.label,
                description = v.description,
                image = v.image
            })
        end
        
        properties = data.properties or {}

        SendNUIMessage({
            type = 'show',
            playerName = GetPlayerName(PlayerId()),
            properties = properties,
            nearbyPlayers = data.players or {},
            interiors = interiors,
            logs = data.logs or {},
            isCustomer = isCustomer or false,
            isBoss = isBoss,
            bossData = data.bossData or nil
        })
    end)
end

-- ============================================
-- Close Menu
-- ============================================
function CloseRealEstateMenu()
    if isMenuOpen then
        isMenuOpen = false
        SetNuiFocus(false, false)
        SendNUIMessage({type = 'hide'})
    end
end

-- ============================================
-- NUI Callbacks
-- ============================================
RegisterNUICallback('bossAction', function(data, cb)
    TriggerServerEvent('md_realestate:bossAction', data.action, tonumber(data.amount))
    CloseRealEstateMenu()
    cb('ok')
end)

RegisterNUICallback('recruitPlayer', function(data, cb)
    TriggerServerEvent('md_realestate:recruitPlayer', tonumber(data.targetId))
    cb('ok')
end)

RegisterNUICallback('setGrade', function(data, cb)
    TriggerServerEvent('md_realestate:setGrade', data.identifier, tonumber(data.grade))
    cb('ok')
end)

RegisterNUICallback('fireEmployee', function(data, cb)
    TriggerServerEvent('md_realestate:fireEmployee', data.identifier)
    cb('ok')
end)


-- ============================================
-- NUI Callbacks
-- ============================================
RegisterNUICallback('close', function(data, cb)
    CloseRealEstateMenu()
    cb('ok')
end)

-- Create property: agent enters placement mode
RegisterNUICallback('createProperty', function(data, cb)
    CloseRealEstateMenu()
    isPlacingProperty = true
    placementInterior = data.interior

    ESX.ShowNotification("~g~Allez à l'endroit souhaité et appuyez sur ~y~E~g~ pour placer l'entrée.")

    -- Wait for player to place
    CreateThread(function()
        while isPlacingProperty do
            DisableControlAction(0, 200, true) -- Disable ESC (Pause Menu)
            ESX.ShowHelpNotification("Appuyez sur ~INPUT_CONTEXT~ pour placer l'entrée ici. ~INPUT_FRONTEND_CANCEL~ pour annuler.")

            if IsControlJustReleased(0, 38) then -- E
                local coords = GetEntityCoords(PlayerPedId())
                local heading = GetEntityHeading(PlayerPedId())

                TriggerServerEvent('md_realestate:createProperty', {
                    name = data.name,
                    price = tonumber(data.price),
                    interior = data.interior,
                    entrance = {x = coords.x, y = coords.y, z = coords.z},
                    heading = heading,
                    is_rental = data.is_rental or false
                })

                isPlacingProperty = false
                LoadProperties()
            end

            if IsDisabledControlJustReleased(0, 200) or IsControlJustReleased(0, 177) or IsControlJustReleased(0, 202) then -- ESC or Back/Cancel
                isPlacingProperty = false
                ESX.ShowNotification("~r~Placement annulé.")
            end

            Wait(0)
        end
    end)

    cb('ok')
end)

-- Sell property to a player
RegisterNUICallback('sellProperty', function(data, cb)
    CloseRealEstateMenu()
    TriggerServerEvent('md_realestate:sellProperty', data.propertyId, data.targetId)
    cb('ok')
end)

-- Delete property
RegisterNUICallback('deleteProperty', function(data, cb)
    TriggerServerEvent('md_realestate:deleteProperty', data.propertyId)
    cb('ok')
end)

-- Revoke (Saisir) property
RegisterNUICallback('revokeProperty', function(data, cb)
    TriggerServerEvent('md_realestate:revokeProperty', data.propertyId)
    cb('ok')
end)

-- Edit property
RegisterNUICallback('editProperty', function(data, cb)
    TriggerServerEvent('md_realestate:editProperty', data.propertyId, data.name, data.price)
    cb('ok')
end)

-- Manage keys
RegisterNUICallback('manageKeys', function(data, cb)
    TriggerServerEvent('md_realestate:manageKeys', data.propertyId, data.action, tonumber(data.playerId))
    cb('ok')
end)

-- Start a visit as a solo customer
RegisterNUICallback('startClientVisit', function(data, cb)
    CloseRealEstateMenu()

    local prop = nil
    for _, p in ipairs(properties) do
        if p.id == data.propertyId then
            prop = p
            break
        end
    end

    if not prop then
        ESX.ShowNotification("~r~Propriété introuvable.")
        cb('error')
        return
    end

    -- Trigger server event which will now handle GPS for everyone
    TriggerServerEvent('md_realestate:startVisit', prop.id, GetPlayerServerId(PlayerId()))
    cb('ok')
end)

-- Start a visit as an agent for a client
RegisterNUICallback('startAgentVisit', function(data, cb)
    CloseRealEstateMenu()
    TriggerServerEvent('md_realestate:startVisit', data.propertyId, data.targetId)
    cb('ok')
end)

-- ============================================
-- ESC detection thread
-- ============================================
CreateThread(function()
    while true do
        if isMenuOpen then
            if IsDisabledControlJustReleased(0, 200) then
                CloseRealEstateMenu()
            end
        end
        Wait(isMenuOpen and 0 or 500)
    end
end)

-- ============================================
-- Refresh properties (triggered by server)
-- ============================================
RegisterNetEvent('md_realestate:refreshProperties')
AddEventHandler('md_realestate:refreshProperties', function()
    LoadProperties(false)
end)

-- ============================================
-- Contract System (Use Item -> Open -> Sign)
-- ============================================
RegisterNetEvent('md_realestate:openContract')
AddEventHandler('md_realestate:openContract', function(metadata)
    if not metadata then
        ESX.ShowNotification("~r~Contrat invalide.")
        return
    end
    
    SetNuiFocus(true, true)
    SendNUIMessage({
        type = 'openContract',
        data = metadata
    })
end)

-- Commande /contrat + touche F7 pour ouvrir le contrat depuis l'inventaire
RegisterCommand('contrat', function()
    TriggerServerEvent('md_realestate:useContract')
end, false)

RegisterKeyMapping('contrat', 'Ouvrir le contrat de vente', 'keyboard', 'F7')

RegisterNUICallback('signContract', function(data, cb)
    SetNuiFocus(false, false)
    TriggerServerEvent('md_realestate:signContract', tonumber(data.propertyId), tonumber(data.price), data.agentIdentifier)
    cb('ok')
end)

RegisterNUICallback('closeContract', function(data, cb)
    debugPrint('Contrat fermé par le joueur')
    SetNuiFocus(false, false)
    cb('ok')
end)

RegisterNUICallback('prepareContract', function(data, cb)
    local rid = data.requestId or 'N/A'
    debugPrint(('[REQ:%s] NUI Callback prepareContract reçu - ID: %s, Price: %s, Target: %s'):format(rid, data.propertyId, data.price, data.targetId))
    TriggerServerEvent('md_realestate:prepareContract', data.propertyId, data.price, data.targetId, rid)
    cb('ok')
end)

local isPlacingFurniture = false
RegisterNUICallback('startPlacement', function(data, cb)
    if isPlayerVisiting then
        ESX.ShowNotification("~r~Vous ne pouvez pas aménager pendant une visite.")
        SetNuiFocus(false, false)
        isMenuOpen = false
        cb('error')
        return
    end
    SetNuiFocus(false, false)
    isMenuOpen = false
    cb('ok')
    StartFurniturePlacement(data.model, data.price, data.label, nil, data.propertyId) -- Added propertyId
end)

RegisterNUICallback('moveFurniture', function(data, cb)
    if isPlayerVisiting then
        ESX.ShowNotification("~r~Vous ne pouvez pas déplacer de meubles pendant une visite.")
        SetNuiFocus(false, false)
        isMenuOpen = false
        cb('error')
        return
    end
    SetNuiFocus(false, false)
    isMenuOpen = false
    cb('ok')
    CloseRealEstateMenu()
    StartFurniturePlacement(data.model, 0, data.label, data.id, data.propertyId) -- Added propertyId
end)

RegisterNUICallback('deleteFurniture', function(data, cb)
    cb('ok')
    TriggerServerEvent('md_realestate:deleteFurniture', currentPropertyId, data.id)
end)

function StartFurniturePlacement(model, price, label, furnitureId, propertyId)
    local targetProperty = propertyId or currentPropertyId
    debugPrint("StartFurniturePlacement - Model:", model, "Property:", targetProperty)
    
    if isPlacingFurniture then 
        debugPrint("Placement aborted: isPlacingFurniture already true")
        return 
    end
    
    if not targetProperty then 
        debugPrint("Placement aborted: no targetProperty found")
        ESX.ShowNotification("~r~Erreur : ID de propriété introuvable.")
        return 
    end
    
    isPlacingFurniture = true

    local propHash = GetHashKey(model)
    debugPrint("startPlacement - Model:", model, "Hash:", propHash)
    
    RequestModel(propHash)
    local timeout = 0
    while not HasModelLoaded(propHash) and timeout < 500 do 
        Wait(10) 
        timeout = timeout + 1
    end

    if not HasModelLoaded(propHash) then
        debugPrint("Model load FAILED (Timeout) - Model:", model)
        ESX.ShowNotification("~r~Erreur : Impossible de charger le mobilier.")
        isPlacingFurniture = false
        return
    end

    local playerPed = PlayerPedId()
    local coords = GetOffsetFromEntityInWorldCoords(playerPed, 0.0, 1.5, 0.0)
    
    -- Si on déplace un meuble existant, on le cache temporairement
    if furnitureId then
        for _, obj in ipairs(spawnedFurniture) do
            if Entity(obj).state.furnitureId == furnitureId then
                SetEntityVisible(obj, false, false)
                coords = GetEntityCoords(obj)
                break
            end
        end
    end

    local ghostProp = CreateObject(propHash, coords.x, coords.y, coords.z, false, false, false)
    if not DoesEntityExist(ghostProp) then
        debugPrint("GhostProp creation FAILED")
        isPlacingFurniture = false
        return
    end
    
    local currentHeight = coords.z
    local currentHeading = 0.0
    if furnitureId then
        for _, obj in ipairs(spawnedFurniture) do
            if Entity(obj).state.furnitureId == furnitureId then
                currentHeading = GetEntityHeading(obj)
                break
            end
        end
    end

    debugPrint("GhostProp created at", coords)
    SetEntityAlpha(ghostProp, 180, false)
    SetEntityCollision(ghostProp, false, false)
    SetEntityHeading(ghostProp, currentHeading)
    
    local title = furnitureId and "Repositionnement" or "Aménagement"
    ESX.ShowNotification("~g~" .. title .. " : ~w~" .. label)
    
    CreateThread(function()
        while isPlacingFurniture do
            -- Disable interaction keys but ALLOW movement
            DisableControlAction(0, 38, true) -- E (Interaction)
            DisableControlAction(0, 24, true) -- Attack
            DisableControlAction(0, 25, true) -- Aim
            DisableControlAction(0, 44, true) -- Q/A (Cover) - Important to disable to detect for height
            
            local upKey = Config.PlacementKeys and Config.PlacementKeys.Up or 34
            local downKey = Config.PlacementKeys and Config.PlacementKeys.Down or 48
            
            -- ESC / Backspace always disabled to catch them for cancel
            DisableControlAction(0, 177, true)
            DisableControlAction(0, 200, true)
            DisableControlAction(0, 202, true)
            
            local currentCoords = GetEntityCoords(ghostProp)
            
            local helpMsg = "~INPUT_CELLPHONE_UP~ ~INPUT_CELLPHONE_DOWN~ ~INPUT_CELLPHONE_LEFT~ ~INPUT_CELLPHONE_RIGHT~ Déplacer\n~INPUT_WEAPON_WHEEL_NEXT~ ~INPUT_WEAPON_WHEEL_PREV~ Rotation | [A] [W] Hauteur\n~INPUT_CONTEXT~ Confirmer (~g~" .. price .. "$~w~)\n~INPUT_FRONTEND_CANCEL~ Annuler"
            if furnitureId then
                helpMsg = "~INPUT_CELLPHONE_UP~ ~INPUT_CELLPHONE_DOWN~ ~INPUT_CELLPHONE_LEFT~ ~INPUT_CELLPHONE_RIGHT~ Déplacer\n~INPUT_WEAPON_WHEEL_NEXT~ ~INPUT_WEAPON_WHEEL_PREV~ Rotation | [A] [W] Hauteur\n~INPUT_CONTEXT~ Valider nouvelle position\n~INPUT_FRONTEND_CANCEL~ Annuler"
            end
            ESX.ShowHelpNotification(helpMsg)

            -- Speed multiplier
            local speed = IsControlPressed(0, 21) and 0.1 or 0.02

            -- Movement (relative to world, simple for now)
            if IsControlPressed(0, 172) then SetEntityCoords(ghostProp, currentCoords.x, currentCoords.y + speed, currentHeight) end -- Up
            if IsControlPressed(0, 173) then SetEntityCoords(ghostProp, currentCoords.x, currentCoords.y - speed, currentHeight) end -- Down
            if IsControlPressed(0, 174) then SetEntityCoords(ghostProp, currentCoords.x - speed, currentCoords.y, currentHeight) end -- Left
            if IsControlPressed(0, 175) then SetEntityCoords(ghostProp, currentCoords.x + speed, currentCoords.y, currentHeight) end -- Right
            
            -- Height (Smoother and slower for precision)
            local hSpeed = 0.02
            if IsDisabledControlPressed(0, upKey) then 
                currentHeight = currentHeight + hSpeed
                SetEntityCoords(ghostProp, currentCoords.x, currentCoords.y, currentHeight) 
            end 
            if IsDisabledControlPressed(0, downKey) then 
                currentHeight = currentHeight - hSpeed
                SetEntityCoords(ghostProp, currentCoords.x, currentCoords.y, currentHeight) 
            end 

            -- Rotation (Mouse Wheel)
            if IsDisabledControlPressed(0, 14) then 
                currentHeading = (currentHeading + 2.5) % 360
                SetEntityHeading(ghostProp, currentHeading) 
            end -- Wheel Next
            if IsDisabledControlPressed(0, 15) then 
                currentHeading = (currentHeading - 2.5) % 360
                SetEntityHeading(ghostProp, currentHeading) 
            end -- Wheel Prev

            -- Confirm
            if IsDisabledControlJustReleased(0, 38) then
                debugPrint("Confirmation triggered (E)")
                local finalCoords = GetEntityCoords(ghostProp)
                -- We use Heading for Z-axis rotation as it's more stable
                local finalHeading = GetEntityHeading(ghostProp)
                finalCoords = vector3(finalCoords.x, finalCoords.y, currentHeight)
                
                debugPrint(("[CONFIRMING placement - Property: %s, Model: %s, Coords: %s, Heading: %s"):format(targetProperty, model, finalCoords, finalHeading))
                TriggerServerEvent('md_realestate:saveFurniture', targetProperty, model, finalCoords, vector3(0.0, 0.0, finalHeading), price, furnitureId)
                
                DeleteObject(ghostProp)
                isPlacingFurniture = false
            end

            -- Cancel
            if IsDisabledControlJustReleased(0, 177) or IsDisabledControlJustReleased(0, 200) or IsDisabledControlJustReleased(0, 202) then
                debugPrint("Placement cancelled via ESC or Backspace")
                DeleteObject(ghostProp)
                isPlacingFurniture = false
                if furnitureId then
                    -- Réafficher l'objet original
                    for _, obj in ipairs(spawnedFurniture) do
                        if Entity(obj).state.furnitureId == furnitureId then
                            SetEntityVisible(obj, true, false)
                            break
                        end
                    end
                end
                ESX.ShowNotification("~r~Placement annulé.")
            end

            Wait(0)
        end
    end)
end

-- ============================================
-- Test command
-- ============================================
RegisterCommand('testre', function()
    OpenRealEstateMenu()
end, false)

-- ============================================
-- Create Blips
-- ============================================
CreateThread(function()
    if Config.Agency and Config.Agency.blip then
        local b = Config.Agency.blip
        local blip = AddBlipForCoord(Config.Agency.coords.x, Config.Agency.coords.y, Config.Agency.coords.z)

        SetBlipSprite(blip, b.sprite)
        SetBlipDisplay(blip, b.display)
        SetBlipScale(blip, b.scale)
        SetBlipColour(blip, b.color)
        SetBlipAsShortRange(blip, true)

        BeginTextCommandSetBlipName("STRING")
        AddTextComponentSubstringPlayerName(b.name)
        EndTextCommandSetBlipName(blip)
    end
end)

-- ============================================
-- Agency marker + interaction
-- ============================================
CreateThread(function()
    while true do
        local sleep = 1500
        local playerPed = PlayerPedId()
        local playerCoords = GetEntityCoords(playerPed)
        
        -- Agent PC Marker
        local distAgent = #(playerCoords - Config.Agency.coords)
        if distAgent < 15.0 then
            sleep = 0
            local m = Config.Agency.marker
            DrawMarker(m.type, Config.Agency.coords.x, Config.Agency.coords.y, Config.Agency.coords.z - 1.0,
                0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
                m.size.x, m.size.y, m.size.z,
                m.color.r, m.color.g, m.color.b, m.color.a,
                false, true, 2, false, false, false, false)

            if distAgent < 2.0 then
                ESX.ShowHelpNotification("Appuyez sur ~INPUT_CONTEXT~ pour accéder à l'agence")
                if IsControlJustReleased(0, 38) then
                    local xPlayer = ESX.GetPlayerData()
                    if xPlayer and xPlayer.job and xPlayer.job.name == Config.JobName then
                        OpenRealEstateMenu(false) -- Open as agent
                    else
                        ESX.ShowNotification("~r~Vous n'êtes pas agent immobilier.")
                    end
                end
            end
        end

        -- Catalog Marker
        if Config.Agency.catalogCoords then
            local distCatalog = #(playerCoords - Config.Agency.catalogCoords)
            if distCatalog < 15.0 then
                sleep = 0
                local cm = Config.Agency.catalogMarker
                DrawMarker(cm.type, Config.Agency.catalogCoords.x, Config.Agency.catalogCoords.y, Config.Agency.catalogCoords.z,
                    0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
                    cm.size.x, cm.size.y, cm.size.z,
                    cm.color.r, cm.color.g, cm.color.b, cm.color.a,
                    false, true, 2, false, false, false, false)

                if distCatalog < 2.0 then
                    ESX.ShowHelpNotification("Appuyez sur ~INPUT_CONTEXT~ pour consulter le catalogue")
                    if IsControlJustReleased(0, 38) then
                        OpenRealEstateMenu(true) -- Open as customer
                    end
                end
            end
        end

        Wait(sleep)
    end
end)

-- ============================================
-- Property entrance markers + Enter system
-- ============================================
RegisterNetEvent('es_extended:playerLoaded')
AddEventHandler('es_extended:playerLoaded', function(xPlayer)
	Wait(1000)
    LoadProperties()
end)

CreateThread(function()
    while ESX == nil do Wait(50) end
    
    -- Wait for player data to be fully synced
    local xPlayer = ESX.GetPlayerData()
    local timeout = 0
    while (not ESX.IsPlayerLoaded() or not xPlayer.identifier) and timeout < 200 do
        Wait(100)
        xPlayer = ESX.GetPlayerData()
        timeout = timeout + 1
    end
    
    -- Wait for coordinates to be stable (non-zero)
    timeout = 0
    local pCoords = GetEntityCoords(PlayerPedId())
    while #(pCoords) < 1.0 and timeout < 50 do
        Wait(100)
        pCoords = GetEntityCoords(PlayerPedId())
        timeout = timeout + 1
    end
    
    Wait(1000)
    LoadProperties()
end)

CreateThread(function()
    while true do
        local sleep = 1500
        
        if not isInsideProperty then
            local playerPed = PlayerPedId()
            local playerCoords = GetEntityCoords(playerPed)

            for _, prop in ipairs(properties) do
                local entranceCoords = vector3(prop.entrance_x, prop.entrance_y, prop.entrance_z)
                local dist = #(playerCoords - entranceCoords)

                if dist < Config.Marker.drawDistance then
                    sleep = 0
                    if dist < 3.0 then
                        -- print('[md_realestate] Drawing entrance marker for:', prop.id)
                    end
                    local mc = Config.Marker.color
                    DrawMarker(Config.Marker.type, entranceCoords.x, entranceCoords.y, entranceCoords.z - 1.0,
                        0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
                        Config.Marker.size.x, Config.Marker.size.y, Config.Marker.size.z,
                        mc.r, mc.g, mc.b, mc.a,
                        false, true, 2, false, false, false, false)

                    if dist < Config.Marker.interactDistance then
                        ESX.ShowHelpNotification("Appuyez sur ~INPUT_CONTEXT~ pour entrer dans ~y~" .. prop.name)

                        if IsControlJustReleased(0, 38) then
                            EnterProperty(prop)
                        end
                    end
                end
            end
        end

        Wait(sleep)
    end
end)

-- ============================================
-- Enter a property
-- ============================================
function EnterProperty(prop)
    debugPrint('EnterProperty called for ID:', prop.id)
    local propertyId = prop.id

    ESX.TriggerServerCallback('md_realestate:hasKey', function(hasKey, isVisit)
        local xPlayer = ESX.GetPlayerData()
        local isAgent = xPlayer and xPlayer.job and xPlayer.job.name == Config.JobName
        if not hasKey and not isAgent then
            ESX.ShowNotification("~r~Vous n'avez pas la clé de ce logement.")
            return
        end

        isPlayerVisiting = isVisit or not hasKey

        -- Find the interior config
        local interior = nil
        for _, v in ipairs(Config.Interiors) do
            if v.id == prop.interior then
                interior = v
                break
            end
        end

        if not interior then
            ESX.ShowNotification("~r~Intérieur introuvable.")
            return
        end

        -- Load IPL if needed
        if interior.ipl then
            RequestIpl(interior.ipl)
            Wait(500)
        end

        -- Fade out
        DoScreenFadeOut(500)
        Wait(600)

        -- Teleport to interior
        SetEntityCoords(PlayerPedId(), interior.coords.x, interior.coords.y, interior.coords.z)
        SetEntityHeading(PlayerPedId(), interior.heading)

        isInsideProperty = true
        currentPropertyId = propertyId
        currentProp = prop
        currentInterior = interior

        LoadPropertyFurniture(propertyId)

        Wait(500)
        DoScreenFadeIn(500)

        ESX.ShowNotification("~g~Bienvenue chez vous !")
        print('[md_realestate] Entrée dans logement ID: ' .. propertyId .. ' (Intérieur: ' .. interior.id .. ')')
    end, propertyId)
end

-- ============================================
-- Exit property function
-- ============================================
function ExitProperty(prop)
    print('[md_realestate] Tentative de sortie du logement ID:', prop.id)
    DoScreenFadeOut(500)
    Wait(600)

    local targetCoords = vector3(prop.entrance_x, prop.entrance_y, prop.entrance_z)

    ESX.Game.Teleport(PlayerPedId(), targetCoords, function()
        print('[md_realestate] Téléportation de sortie réussie vers:', targetCoords)
        SetEntityHeading(PlayerPedId(), prop.heading or 0.0)
        isInsideProperty = false
        currentProp = nil
        currentInterior = nil
        currentPropertyId = nil

        UnloadPropertyFurniture()
        TriggerServerEvent('md_realestate:endVisit')
        isPlayerVisiting = false

        Wait(500)
        DoScreenFadeIn(500)
        ESX.ShowNotification("~y~Vous êtes sorti du logement.")
    end)
end

-- ============================================
-- Keyboard Input Helper
-- ============================================
function KeyboardInput(TextEntry, ExampleText, MaxStringLength)
    AddTextEntry('FMMC_KEY_TIP1', TextEntry)
    DisplayOnscreenKeyboard(1, "FMMC_KEY_TIP1", "", ExampleText, "", "", "", MaxStringLength)
    while UpdateOnscreenKeyboard() ~= 1 and UpdateOnscreenKeyboard() ~= 2 do
        Wait(0)
    end
    if UpdateOnscreenKeyboard() ~= 2 then
        local result = GetOnscreenKeyboardResult()
        Wait(500)
        return result
    else
        Wait(500)
        return nil
    end
end

-- ============================================
-- Agency F6 Menu (Billing/Management)
-- ============================================
local agentMenuOpen = false
local agentMenu = nil
local subMenuAnnonces = nil
local subMenuClient = nil

RegisterNetEvent('md_realestate:openAgentMenu')
AddEventHandler('md_realestate:openAgentMenu', function()
    local xPlayer = ESX.GetPlayerData()
    if xPlayer.job.name ~= Config.JobName then return end

    if agentMenu == nil then
        while RageUI == nil do Wait(50) end -- Attendre que RageUI soit chargé
        
        -- Pre-load custom dictionary to avoid white box
        if not HasStreamedTextureDictLoaded("rageui") then
            RequestStreamedTextureDict("rageui", true)
            local timeout = 0
            while not HasStreamedTextureDictLoaded("rageui") and timeout < 50 do
                Wait(100)
                timeout = timeout + 1
            end
        end

        -- Banner Image Menu settings
        agentMenu = RageUI.CreateMenu("Agence", "Menu Agent Immobilier")
        agentMenu:SetSpriteBanner("rageui", "interaction_bgd")
        
        -- Submenus
        subMenuAnnonces = RageUI.CreateSubMenu(agentMenu, "Annonces", "Gérer les annonces")
        subMenuAnnonces:SetSpriteBanner("rageui", "interaction_bgd")

        subMenuClient = RageUI.CreateSubMenu(agentMenu, "Client", "Actions sur les clients")
        subMenuClient:SetSpriteBanner("rageui", "interaction_bgd")

        agentMenu.Closed = function()
            agentMenuOpen = false
        end
    end

    if agentMenuOpen then
        agentMenuOpen = false
        RageUI.Visible(agentMenu, false)
        return
    else
        agentMenuOpen = true
        RageUI.Visible(agentMenu, true)
        CreateThread(function()
            while agentMenuOpen do
                Wait(0)
                
                -- MAIN MENU
                RageUI.IsVisible(agentMenu, true, true, true, function()
                    RageUI.Button("Gestion Propriétés", "Ouvrir le panneau de gestion NUI", {RightLabel = "→"}, true, {
                        onSelected = function()
                            OpenRealEstateMenu(false)
                        end
                    })
                    RageUI.Button("Annonces", "Faire une annonce à la ville", {RightLabel = "→"}, true, {}, subMenuAnnonces)
                    RageUI.Button("Actions Client", "Gérer un client proche", {RightLabel = "→"}, true, {}, subMenuClient)
                end)

                -- SUBMENU: ANNONCES
                RageUI.IsVisible(subMenuAnnonces, true, true, true, function()
                    RageUI.Button("Ouverture", "Annoncer que l'agence est ouverte", {RightLabel = "→"}, true, {
                        onSelected = function()
                            TriggerServerEvent('md_realestate:sendAnnounce', "L'agence immobilière Dynasty 8 est désormais ~g~ouverte~s~ ! Rendez-vous sur place.")
                            ESX.ShowNotification("~g~Annonce d'ouverture envoyée.")
                        end
                    })

                    RageUI.Button("Fermeture", "Annoncer que l'agence est fermée", {RightLabel = "→"}, true, {
                        onSelected = function()
                            TriggerServerEvent('md_realestate:sendAnnounce', "L'agence immobilière Dynasty 8 est maintenant ~r~fermée~s~. À bientôt !")
                            ESX.ShowNotification("~g~Annonce de fermeture envoyée.")
                        end
                    })

                    RageUI.Button("Recrutement", "Annoncer que l'agence recrute", {RightLabel = "→"}, true, {
                        onSelected = function()
                            TriggerServerEvent('md_realestate:sendAnnounce', "L'agence immobilière Dynasty 8 ~y~recrute~s~ ! Venez déposer votre candidature à l'agence.")
                            ESX.ShowNotification("~g~Annonce de recrutement envoyée.")
                        end
                    })

                    RageUI.Button("Personnalisée", "Écrire un message personnalisé", {RightLabel = "→"}, true, {
                        onSelected = function()
                            local message = KeyboardInput('Votre annonce', "", 100)
                            if not message or message == "" then
                                ESX.ShowNotification("~r~Annonce annulée.")
                                return
                            end

                            TriggerServerEvent('md_realestate:sendAnnounce', message)
                            ESX.ShowNotification("~g~Annonce envoyée.")
                        end
                    })
                end)

                -- SUBMENU: ACTIONS CLIENT
                RageUI.IsVisible(subMenuClient, true, true, true, function()
                    RageUI.Button("Facturer un client", "Créer une facture pour le joueur le plus proche", {RightLabel = "→"}, true, {
                        onSelected = function()
                            local closestPlayer, closestDistance = ESX.Game.GetClosestPlayer()
                            
                            if closestPlayer == -1 or closestDistance > 3.0 then
                                ESX.ShowNotification("~r~Aucun joueur à proximité.")
                                return
                            end

                            local amountStr = KeyboardInput('Montant de la facture ($)', "", 10)
                            if not amountStr or amountStr == "" then return end
                            local amount = tonumber(amountStr)
                            if not amount or amount <= 0 then 
                                ESX.ShowNotification("~r~Montant invalide.")
                                return 
                            end

                            local reason = KeyboardInput('Motif de la facture', "", 50)
                            if not reason or reason == "" then 
                                ESX.ShowNotification("~r~Motif invalide.")
                                return 
                            end

                            TriggerServerEvent('esx_billing:sendBill', GetPlayerServerId(closestPlayer), 'society_agentimmo', reason, amount)
                            ESX.ShowNotification("~g~Facture envoyée.")
                        end
                    })
                end)

            end
        end)
    end
end)

RegisterCommand('agentmenu', function()
    TriggerEvent('md_realestate:openAgentMenu')
end, false)

RegisterKeyMapping('agentmenu', 'Ouvrir menu Agent Immobilier', 'keyboard', 'F6')

-- ============================================
-- Agency Garage 
-- ============================================
local garageMenuOpen = false
local garageMenu = nil

CreateThread(function()
    while true do
        local sleep = 1500
        
        -- Check if player is agent
        local xPlayer = ESX.GetPlayerData()
        if xPlayer and xPlayer.job and xPlayer.job.name == Config.JobName then
            local pPed = PlayerPedId()
            local pCoords = GetEntityCoords(pPed)
            
            if Config.Garage and Config.Garage.marker then
                local dist = #(pCoords - Config.Garage.marker)
                
                if dist < 15.0 then
                    sleep = 0
                    DrawMarker(36, Config.Garage.marker.x, Config.Garage.marker.y, Config.Garage.marker.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 1.0, 203, 162, 93, 200, false, true, 2, false, false, false, false)
                    
                    if dist < 2.0 then
                        ESX.ShowHelpNotification("Appuyez sur ~INPUT_CONTEXT~ pour accéder au ~y~Garage de l'Agence")
                        if IsControlJustReleased(0, 38) then
                            OpenAgencyGarage()
                        end
                    end
                end
            end
        end
        
        Wait(sleep)
    end
end)

function OpenAgencyGarage()
    local pPed = PlayerPedId()

    if IsPedInAnyVehicle(pPed, false) then
        local veh = GetVehiclePedIsIn(pPed, false)
        TaskLeaveVehicle(pPed, veh, 0)
        Wait(1500)
        ESX.Game.DeleteVehicle(veh)
        ESX.ShowNotification("~g~Véhicule rentré.")
        return
    end

    if garageMenu == nil then
        while RageUI == nil do Wait(50) end -- Attendre que RageUI soit chargé
        garageMenu = RageUI.CreateMenu("Garage", "Véhicules de fonction")
        
        -- Set custom banner dictionary if it exists
        if Config.Garage and Config.Garage.banner then
            garageMenu:SetSpriteBanner(Config.Garage.banner.dict, Config.Garage.banner.name)
        else
            garageMenu:SetSpriteBanner("rageui", "interaction_bgd") -- Default banner
        end

        garageMenu.Closed = function()
            garageMenuOpen = false
        end
    end

    if garageMenuOpen then
        garageMenuOpen = false
        RageUI.Visible(garageMenu, false)
        return
    else
        garageMenuOpen = true
        RageUI.Visible(garageMenu, true)
        CreateThread(function()
            while garageMenuOpen do
                Wait(0)
                RageUI.IsVisible(garageMenu, true, true, true, function()
                    for i, v in ipairs(Config.Garage.vehicles) do
                        RageUI.Button(v.label, "Sortir ce véhicule de fonction", {RightLabel = "→"}, true, {
                            onSelected = function()
                                if ESX.Game.IsSpawnPointClear(Config.Garage.spawnPoint, 3.0) then
                                    ESX.Game.SpawnVehicle(v.model, Config.Garage.spawnPoint, Config.Garage.spawnHeading, function(vehicle)
                                        TaskWarpPedIntoVehicle(pPed, vehicle, -1)
                                        SetVehicleNumberPlateText(vehicle, "AGENCE")
                                        SetVehicleCustomPrimaryColour(vehicle, 203, 162, 93) -- Match marker color loosely
                                        SetVehicleCustomSecondaryColour(vehicle, 0, 0, 0)
                                        
                                        -- Add keys for ox_inventory if needed, or just let lock system handle unlocked spawn
                                        SetVehicleHasBeenOwnedByPlayer(vehicle, true)
                                        local plate = GetVehicleNumberPlateText(vehicle)
                                        TriggerServerEvent('md_realestate:giveVehicleKeys', plate) -- Optionnel, si systeme de clé externe au script
                                        
                                        ESX.ShowNotification("~g~Véhicule de fonction sorti.")
                                        RageUI.CloseAll()
                                        garageMenuOpen = false
                                    end)
                                else
                                    ESX.ShowNotification("~r~La sortie du garage est bloquée.")
                                end
                            end
                        })
                    end
                end)
            end
        end)
    end
end

-- ============================================
local isVisiting = false
local CurrentInterior = nil

RegisterNetEvent('md_realestate:setVisitGPS')
AddEventHandler('md_realestate:setVisitGPS', function(x, y, propName)
    SetNewWaypoint(x, y)
end)

RegisterNetEvent('md_realestate:doVisitTeleport')
AddEventHandler('md_realestate:doVisitTeleport', function(interiorId)
    -- This is kept in case we want to revert to TP, but currently unused by the new visit logic
    CurrentInterior = interiorId
    local interior = nil
    for _, v in ipairs(Config.Interiors) do
        if v.id == interiorId then
            interior = v
            break
        end
    end

    if not interior then return end

    if interior.ipl then
        RequestIpl(interior.ipl)
        Wait(500)
    end

    DoScreenFadeOut(500)
    Wait(600)

    SetEntityCoords(PlayerPedId(), interior.coords.x, interior.coords.y, interior.coords.z)
    SetEntityHeading(PlayerPedId(), interior.heading)

    isVisiting = true

    Wait(500)
    DoScreenFadeIn(500)
end)

-- Use the standard door marker to exit.

-- ============================================
-- Property Management: Markers & Interaction
-- ============================================
CreateThread(function()
    while true do
        local sleep = 1000
        if isInsideProperty and currentInterior then
            sleep = 0
            local pPed = PlayerPedId()
            local pCoords = GetEntityCoords(pPed)
            local interior = currentInterior

            -- Menu/Exit Marker
            local mCoords = nil
            if currentProp and (currentProp.exit_x and currentProp.exit_x ~= 0.0) then
                mCoords = vector3(currentProp.exit_x, currentProp.exit_y, currentProp.exit_z)
            elseif interior.menu then
                mCoords = interior.menu
            end

            if mCoords then
                local mCfg = Config.HomeMarkers.menu
                local distMenu = #(pCoords - mCoords)
                if distMenu < mCfg.drawDistance then
                    DrawMarker(mCfg.type, mCoords.x, mCoords.y, mCoords.z, 0, 0, 0, 0, 0, 0, mCfg.size.x, mCfg.size.y, mCfg.size.z, mCfg.color.r, mCfg.color.g, mCfg.color.b, mCfg.color.a, false, true, 2, false, false, false, false)
                    if distMenu < mCfg.interactDistance then
                        ESX.ShowHelpNotification("Appuyez sur ~INPUT_CONTEXT~ pour sortir ou gérer le logement")
                        if IsControlJustReleased(0, 38) then OpenHomeMenu(currentPropertyId) end
                    end
                end
            end
            
            -- Wardrobe Marker
            local wCoords = nil
            if currentProp and (currentProp.wardrobe_x and currentProp.wardrobe_x ~= 0.0) then
                wCoords = vector3(currentProp.wardrobe_x, currentProp.wardrobe_y, currentProp.wardrobe_z)
            elseif interior and interior.wardrobe then
                wCoords = interior.wardrobe
            end

            if wCoords then
                local wCfg = Config.HomeMarkers.wardrobe
                local distWard = #(pCoords - wCoords)
                if distWard < wCfg.drawDistance then
                    DrawMarker(wCfg.type, wCoords.x, wCoords.y, wCoords.z, 0, 0, 0, 0, 0, 0, wCfg.size.x, wCfg.size.y, wCfg.size.z, wCfg.color.r, wCfg.color.g, wCfg.color.b, wCfg.color.a, false, true, 2, false, false, false, false)
                    if distWard < wCfg.interactDistance then
                        ESX.ShowHelpNotification("Appuyez sur ~INPUT_CONTEXT~ pour accéder au vestiaire")
                        if IsControlJustReleased(0, 38) then OpenWardrobe() end
                    end
                end
            end

            -- Chest Marker
            local cCoords = nil
            if currentProp and (currentProp.chest_x and currentProp.chest_x ~= 0.0) then
                cCoords = vector3(currentProp.chest_x, currentProp.chest_y, currentProp.chest_z)
            elseif interior and interior.chest then
                cCoords = interior.chest
            end

            if cCoords then
                local cCfg = Config.HomeMarkers.chest
                local distChest = #(pCoords - cCoords)
                if distChest < cCfg.drawDistance then
                    DrawMarker(cCfg.type, cCoords.x, cCoords.y, cCoords.z, 0, 0, 0, 0, 0, 0, cCfg.size.x, cCfg.size.y, cCfg.size.z, cCfg.color.r, cCfg.color.g, cCfg.color.b, cCfg.color.a, false, true, 2, false, false, false, false)
                    if distChest < cCfg.interactDistance then
                        ESX.ShowHelpNotification("Appuyez sur ~INPUT_CONTEXT~ pour ouvrir le coffre")
                        if IsControlJustReleased(0, 38) then OpenChest(currentPropertyId) end
                    end
                end
            end
        end
        Wait(sleep)
    end
end)

RegisterCommand('logement', function()
    if isInsideProperty and currentPropertyId then
        OpenHomeMenu(currentPropertyId)
    else
        ESX.ShowNotification("~r~Vous devez être à l'intérieur de votre logement pour utiliser cette commande.")
    end
end, false)

function OpenHomeMenu(propertyId)
    ESX.TriggerServerCallback('md_realestate:getHomeData', function(data)
        if data then
            data.id = propertyId
            isMenuOpen = true
            SetNuiFocus(true, true)
            SendNUIMessage({
                type = 'showHome',
                homeData = data,
                furnitureCatalog = Config.Furniture
            })
            
            -- Refresh furniture list for the management tab
            LoadPropertyFurniture(propertyId)
        end
    end, propertyId)
end

-- ============================================
-- Furniture Logic
-- ============================================

function LoadPropertyFurniture(propertyId)
    UnloadPropertyFurniture()
    ESX.TriggerServerCallback('md_realestate:getFurniture', function(furniture)
        for _, item in ipairs(furniture) do
            local hash = GetHashKey(item.model)
            RequestModel(hash)
            while not HasModelLoaded(hash) do Wait(0) end

            local obj = CreateObject(hash, item.x, item.y, item.z, false, false, false)
            print(("[DEBUG] Spawning %s - ID: %s, Pos: %s, Heading: %s"):format(item.model, item.id, vector3(item.x, item.y, item.z), item.rot_z))
            
            Wait(0) 
            SetEntityHeading(obj, item.rot_z)
            FreezeEntityPosition(obj, true)
            
            -- Stocker l'ID DB dans l'entité via StateBag pour le retrouver plus tard
            Entity(obj).state.furnitureId = item.id
            Entity(obj).state.model = item.model
            
            table.insert(spawnedFurniture, obj)
        end
        
        -- Envoyer la liste formatée au NUI si besoin
        if isMenuOpen then
            local formatted = {}
            for _, item in ipairs(furniture) do
                table.insert(formatted, {
                    id = item.id,
                    model = item.model,
                    label = GetFurnitureLabel(item.model)
                })
            end
            SendNUIMessage({
                type = 'updatePlacedFurniture',
                items = formatted
            })
        end
    end, propertyId)
end

function GetFurnitureLabel(model)
    for _, cat in ipairs(Config.Furniture) do
        for _, item in ipairs(cat.items) do
            if item.model == model then
                return item.label
            end
        end
    end
    return "Objet inconnu"
end

function UnloadPropertyFurniture()
    for _, obj in ipairs(spawnedFurniture) do
        if DoesEntityExist(obj) then
            DeleteObject(obj)
        end
    end
    spawnedFurniture = {}
end

RegisterNetEvent('md_realestate:refreshFurniture')
AddEventHandler('md_realestate:refreshFurniture', function(propertyId)
    if isInsideProperty and currentPropertyId == propertyId then
        LoadPropertyFurniture(propertyId)
    end
end)

local wardrobeMenuOpen = false
local wardrobeMenu = nil
local wardrobeSubMenu = nil
local selectedOutfit = nil
local playerOutfits = {}

function OpenWardrobe()
    if isPlayerVisiting then
        ESX.ShowNotification("~r~Vous ne pouvez pas accéder au vestiaire pendant une visite.")
        return
    end
    if wardrobeMenu == nil then
        wardrobeMenu = RageUI.CreateMenu("Vestiaire", "Vos tenues sauvegardées")
        wardrobeSubMenu = RageUI.CreateSubMenu(wardrobeMenu, "Actions", "Que voulez-vous faire ?")
        wardrobeMenu.Closed = function()
            wardrobeMenuOpen = false
        end
    end

    if wardrobeMenuOpen then
        wardrobeMenuOpen = false
        RageUI.Visible(wardrobeMenu, false)
    else
        ESX.TriggerServerCallback('md_realestate:getPlayerOutfits', function(outfits)
            playerOutfits = outfits
            wardrobeMenuOpen = true
            RageUI.Visible(wardrobeMenu, true)
            
            CreateThread(function()
                while wardrobeMenuOpen do
                    Wait(0)
                    RageUI.IsVisible(wardrobeMenu, true, true, true, function()
                        RageUI.Button("~g~Sauvegarder la tenue actuelle", "Enregistre ce que vous portez", {RightLabel = "→"}, true, {
                            onSelected = function()
                                local name = KeyboardInput("Nom de la tenue", "", 30)
                                if name and name ~= "" then
                                    TriggerEvent('skinchanger:getSkin', function(skin)
                                        TriggerServerEvent('md_realestate:saveOutfit', name, skin)
                                        -- Refresh list locally
                                        table.insert(playerOutfits, {name = name, skin = skin})
                                    end)
                                end
                            end
                        })

                        if #playerOutfits == 0 then
                            RageUI.Separator("~r~Aucune tenue sauvegardée")
                        else
                            RageUI.Separator("--- Vos Tenues ---")
                            for i, v in ipairs(playerOutfits) do
                                RageUI.Button(v.name, "Mettre ou supprimer cette tenue", {RightLabel = "→"}, true, {
                                    onSelected = function()
                                        selectedOutfit = {data = v, index = i}
                                    end
                                }, wardrobeSubMenu)
                            end
                        end
                    end)

                    RageUI.IsVisible(wardrobeSubMenu, true, true, true, function()
                        if selectedOutfit then
                            RageUI.Separator("Tenue : ~y~" .. selectedOutfit.data.name)
                            
                            RageUI.Button("Mettre la tenue", nil, {RightLabel = "👕"}, true, {
                                onSelected = function()
                                    TriggerServerEvent('md_realestate:setOutfit', selectedOutfit.data.name, selectedOutfit.data.skin)
                                    RageUI.GoBack()
                                end
                            })

                            RageUI.Button("~r~Supprimer la tenue", nil, {RightLabel = "🗑️"}, true, {
                                onSelected = function()
                                    TriggerServerEvent('md_realestate:deleteOutfit', selectedOutfit.data.id, selectedOutfit.data.name)
                                    table.remove(playerOutfits, selectedOutfit.index)
                                    RageUI.GoBack()
                                end
                            })
                        end
                    end)
                end
            end)
        end)
    end
end

function OpenChest(propertyId)
    if isPlayerVisiting then
        ESX.ShowNotification("~r~Vous ne pouvez pas accéder au coffre pendant une visite.")
        return
    end
    print('[md_realestate] Tentative d\'ouverture du coffre pour propriété ID:', propertyId)
    -- Integration with ox_inventory stash
    local stashName = 'property_' .. propertyId
    exports.ox_inventory:openInventory('stash', stashName)
end

RegisterNUICallback('homeAction', function(data, cb)
    local propertyId = data.id
    local action = data.action

    local ped = select(1, GetPlayerPed(-1))
    local coords = GetEntityCoords(ped)

    if action == 'wardrobe' then
        TriggerServerEvent('md_realestate:placeMarker', propertyId, 'wardrobe', coords)
        CloseRealEstateMenu()
    elseif action == 'chest' then
        TriggerServerEvent('md_realestate:placeMarker', propertyId, 'chest', coords)
        CloseRealEstateMenu()
    elseif action == 'rename' then
        TriggerServerEvent('md_realestate:renameProperty', propertyId, data.newName)
        CloseRealEstateMenu()
    elseif action == 'changelock' then
        TriggerServerEvent('md_realestate:ownerChangeLock', propertyId)
        CloseRealEstateMenu()
    elseif action == 'exit' then
        CloseRealEstateMenu()
        local prop = nil
        for _, p in ipairs(properties) do
            if p.id == propertyId then prop = p break end
        end
        if prop then ExitProperty(prop) end
    elseif action == 'setExit' then
        TriggerServerEvent('md_realestate:updateExit', propertyId, coords)
        CloseRealEstateMenu()
    end
    cb('ok')
end)

-- ============================================
-- Debug & Rescue Commands
-- ============================================

RegisterCommand('debug_maison', function()
    print('--- Debug Logement ---')
    print('isInsideProperty:', isInsideProperty)
    print('currentPropertyId:', currentPropertyId)
    print('currentProp:', currentProp and currentProp.name or 'nil')
    print('currentInterior:', currentInterior and currentInterior.id or 'nil')
    print('Nb total propriétés:', #properties)
    print('Player Coords:', GetEntityCoords(PlayerPedId()))
    
    if #properties == 0 then
        print('[DEBUG] La liste des propriétés est vide. Rafraîchissement...')
        LoadProperties()
    else
        print('[DEBUG] Tentative de récupération forcée...')
        CheckInteriorRecovery()
    end
    
    Wait(500)
    if isInsideProperty then
        ESX.ShowNotification("~y~DEBUG: Vous êtes considéré comme à l'intérieur (ID: " .. (currentPropertyId or "None") .. ")")
    else
        ESX.ShowNotification("~r~DEBUG: Vous êtes considéré comme à l'extérieur.")
    end
end)

-- ============================================
-- Cloakroom (Vestiaire)
-- ============================================
function OpenCloakroomMenu()
    local mainMenu = RageUI.CreateMenu("Vestiaire", "DYNASTY 8 REAL ESTATE")
    
    -- Custom Banner
    if Config.Cloakroom and Config.Cloakroom.banner then
        mainMenu:SetSpriteBanner(Config.Cloakroom.banner.dict, Config.Cloakroom.banner.name)
    else
        mainMenu:SetSpriteBanner("rageui", "interaction_bgd")
    end

    RageUI.Visible(mainMenu, not RageUI.Visible(mainMenu))

    CreateThread(function()
        while mainMenu do
            Wait(0)
            RageUI.IsVisible(mainMenu, true, true, true, function()
                RageUI.Button("Remettre sa tenue", "Reprendre vos habits personnels.", {RightLabel = "→"}, true, {
                    onSelected = function()
                        ESX.TriggerServerCallback('esx_skin:getPlayerSkin', function(skin)
                            TriggerEvent('skinchanger:loadSkin', skin)
                        end)
                        ESX.ShowNotification("~g~Vous avez remis votre tenue civile.")
                    end
                })

                for _, outfit in ipairs(Config.Cloakroom.outfits) do
                    RageUI.Button("Prendre sa " .. outfit.label, "Mettre cette tenue de travail.", {RightLabel = "→"}, true, {
                        onSelected = function()
                            TriggerEvent('skinchanger:getSkin', function(skin)
                                if skin.sex == 0 then
                                    TriggerEvent('skinchanger:loadClothes', skin, outfit.male)
                                else
                                    TriggerEvent('skinchanger:loadClothes', skin, outfit.female)
                                end
                            end)
                            ESX.ShowNotification("~g~Tenue mise : " .. outfit.label)
                        end
                    })
                end
            end, function() end)

            if not RageUI.Visible(mainMenu) then
                mainMenu = nil
                break
            end
        end
    end)
end

-- Markers & Interaction Loop
CreateThread(function()
    while true do
        local wait = 1000
        local pPed = PlayerPedId()
        local pCoords = GetEntityCoords(pPed)
        
        -- Cloakroom
        local cCfg = Config.Cloakroom
        if cCfg then
            local dist = #(pCoords - cCfg.coords)
            if dist < 10.0 then
                wait = 0
                DrawMarker(27, cCfg.coords.x, cCfg.coords.y, cCfg.coords.z - 0.95, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.8, 0.8, 0.8, 203, 162, 93, 150, false, false, 2, false, nil, nil, false)
                if dist < 1.5 then
                    ESX.ShowHelpNotification("Appuyez sur ~INPUT_CONTEXT~ pour accéder au vestiaire.")
                    if IsControlJustReleased(0, 38) then OpenCloakroomMenu() end
                end
            end
        end

        Wait(wait)
    end
end)

-- ============================================
-- Reception System: Peds & Menu
-- ============================================
local spawnedPeds = {}
local receptionMenuOpen = false
local receptionMenu = nil

-- Handle Spawning
CreateThread(function()
    while true do
        local playerCoords = GetEntityCoords(PlayerPedId())
        local reception = Config.Agency.reception
        
        if reception then
            for i, data in ipairs(reception) do
                local dist = #(playerCoords - data.coords)
                
                if dist < 50.0 and not spawnedPeds[i] then
                    local model = type(data.model) == 'number' and data.model or GetHashKey(data.model)
                    
                    if IsModelValid(model) then
                        RequestModel(model)
                        local timeout = 0
                        while not HasModelLoaded(model) and timeout < 300 do
                            Wait(10)
                            timeout = timeout + 1
                        end
                        
                        if HasModelLoaded(model) then
                            local ped = CreatePed(4, model, data.coords.x, data.coords.y, data.coords.z - 1.0, data.heading, false, true)
                            SetEntityAsMissionEntity(ped, true, true)
                            SetBlockingOfNonTemporaryEvents(ped, true)
                            SetEntityInvincible(ped, true)
                            FreezeEntityPosition(ped, true)
                            
                            if data.anim then
                                RequestAnimDict(data.anim.dict)
                                local animTimeout = 0
                                while not HasAnimDictLoaded(data.anim.dict) and animTimeout < 300 do
                                    Wait(10)
                                    animTimeout = animTimeout + 1
                                end
                                if HasAnimDictLoaded(data.anim.dict) then
                                    TaskPlayAnim(ped, data.anim.dict, data.anim.name, 8.0, -8.0, -1, 1, 0, false, false, false)
                                end
                            end
                            
                            spawnedPeds[i] = ped
                        else
                            print("[MD RealEstate] Erreur: Le modèle du Ped de réception n'a pas pu être chargé: " .. tostring(data.model))
                        end
                    else
                        print("[MD RealEstate] Erreur: Modèle de Ped invalide fourni dans la configuration: " .. tostring(data.model))
                    end
                    
                elseif dist > 100.0 and spawnedPeds[i] then
                    DeleteEntity(spawnedPeds[i])
                    spawnedPeds[i] = nil
                end
            end
        end
        Wait(2000)
    end
end)

-- Cleanup on Stop
AddEventHandler('onResourceStop', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end
    for _, ped in pairs(spawnedPeds) do
        if DoesEntityExist(ped) then DeleteEntity(ped) end
    end
end)

function OpenReceptionMenu()
    if receptionMenu == nil then
        receptionMenu = RageUI.CreateMenu("Accueil", "Comment pouvons-nous vous aider ?")
        receptionMenu:SetSpriteBanner("rageui", "interaction_bgd")
        
        receptionMenu.Closed = function()
            receptionMenuOpen = false
        end
    end

    if receptionMenuOpen then
        receptionMenuOpen = false
        RageUI.Visible(receptionMenu, false)
        return
    else
        receptionMenuOpen = true
        RageUI.Visible(receptionMenu, true)
        CreateThread(function()
            while receptionMenuOpen do
                Wait(0)
                RageUI.IsVisible(receptionMenu, true, true, true, function()
                    RageUI.Button("Demander un employé", "Prévenir qu'un client attend à l'accueil", {RightLabel = "→"}, true, {
                        onSelected = function()
                            TriggerServerEvent('md_realestate:requestReception')
                            ESX.ShowNotification("~g~Un agent a été prévenu de votre arrivée.")
                            RageUI.CloseAll()
                            receptionMenuOpen = false
                        end
                    })
                end)
            end
        end)
    end
end

-- Interaction loop
CreateThread(function()
    while true do
        local wait = 1000
        local pPed = PlayerPedId()
        local pCoords = GetEntityCoords(pPed)
        local reception = Config.Agency.reception
        
        if reception then
            for _, data in ipairs(reception) do
                local dist = #(pCoords - data.coords)
                if dist < 5.0 then
                    wait = 0
                    DrawMarker(20, data.coords.x, data.coords.y, data.coords.z + 1.1, 0.0, 0.0, 0.0, 0.0, 180.0, 0.0, 0.3, 0.3, 0.3, 203, 162, 93, 200, true, true, 2, false, false, false, false)
                    if dist < 3.0 then
                        ESX.ShowHelpNotification("Appuyez sur ~INPUT_CONTEXT~ pour parler à la réception.")
                        if IsControlJustReleased(0, 38) then OpenReceptionMenu() end
                    end
                end
            end
        end
        Wait(wait)
    end
end)
