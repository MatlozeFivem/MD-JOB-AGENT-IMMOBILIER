local ESX = exports["es_extended"]:getSharedObject()
local ActiveVisits = {}

-- ============================================
-- Initialize Property Stashes (ox_inventory)
-- ============================================
MySQL.ready(function()
    MySQL.Async.fetchAll('SELECT id, name, interior FROM md_realestate_properties', {}, function(results)
        for _, prop in ipairs(results) do
            local stashName = 'property_' .. prop.id
            exports.ox_inventory:RegisterStash(stashName, 'Coffre: ' .. prop.name, 50, 100000) -- 50 slots, 100kg
        end
        debugPrint(#results .. ' stashes registered.')
    end)
end)

-- All consolidated into getMenuData (Optimization)

-- ============================================
-- Helper: Insert a Log Entry
-- ============================================
local function LogAgencyAction(agentName, action, propertyName, clientName, amount)
    MySQL.Async.execute(
        'INSERT INTO md_realestate_logs (agent_name, action, property_name, client_name, amount) VALUES (@agent, @action, @property, @client, @amount)',
        {
            ['@agent'] = agentName,
            ['@action'] = action,
            ['@property'] = propertyName,
            ['@client'] = clientName,
            ['@amount'] = amount or 0
        }
    )
end

-- All consolidated into getMenuData (Optimization)

-- ============================================
-- Create a property (agent only)
-- ============================================
RegisterNetEvent('md_realestate:createProperty')
AddEventHandler('md_realestate:createProperty', function(data)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)

    if xPlayer.job.name ~= Config.JobName then
        return debugPrint('Unauthorized create attempt by ' .. src)
    end

    MySQL.Async.insert(
        'INSERT INTO md_realestate_properties (name, price, interior, entrance_x, entrance_y, entrance_z, heading, is_rental, rental_price) VALUES (@name, @price, @interior, @x, @y, @z, @h, @is_rental, @rental_price)',
        {
            ['@name'] = data.name,
            ['@price'] = data.price,
            ['@interior'] = data.interior,
            ['@x'] = data.entrance.x,
            ['@y'] = data.entrance.y,
            ['@z'] = data.entrance.z,
            ['@h'] = data.heading or 0.0,
            ['@is_rental'] = data.is_rental or false,
            ['@rental_price'] = (data.is_rental and data.price) or 0
        },
        function(insertedId)
            if insertedId > 0 then
                -- Register stash immediately so it works without restart
                local stashName = 'property_' .. insertedId
                exports.ox_inventory:RegisterStash(stashName, 'Coffre: ' .. data.name, 50, 100000)
                debugPrint('Dynamic stash registered: ' .. stashName)

                TriggerClientEvent('md_realestate:refreshProperties', -1)
                TriggerClientEvent('ox_lib:notify', src, {title = 'Agence Immobilière', description = 'Propriété créée avec succès !', type = 'success'})
                LogAgencyAction(xPlayer.getName(), "Création", data.name, nil, data.price)
            end
        end
    )
end)

-- ============================================
-- Sell a property to a player
-- ============================================
RegisterNetEvent('md_realestate:sellProperty')
AddEventHandler('md_realestate:sellProperty', function(propertyId, targetId)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    local tPlayer = ESX.GetPlayerFromId(targetId)

    if xPlayer.job.name ~= Config.JobName then
        return debugPrint('Unauthorized sell attempt by ' .. src)
    end

    if not tPlayer then
        TriggerClientEvent('ox_lib:notify', src, {title = 'Agence Immobilière', description = 'Joueur introuvable.', type = 'error'})
        return
    end

    -- Fetch property
    MySQL.Async.fetchAll('SELECT * FROM md_realestate_properties WHERE id = @id AND for_sale = 1', {['@id'] = propertyId}, function(result)
        if #result == 0 then
            TriggerClientEvent('ox_lib:notify', src, {title = 'Agence Immobilière', description = 'Propriété non disponible.', type = 'error'})
            return
        end

        local property = result[1]

        -- Check buyer money
        local paid = false
        if tPlayer.getMoney() >= property.price then
            tPlayer.removeMoney(property.price, 'Achat immobilier: ' .. property.name)
            paid = true
        elseif tPlayer.getAccount('bank').money >= property.price then
            tPlayer.removeAccountMoney('bank', property.price, 'Achat immobilier: ' .. property.name)
            paid = true
        else
            TriggerClientEvent('ox_lib:notify', src, {title = 'Agence Immobilière', description = 'Le joueur n\'a pas assez d\'argent.', type = 'error'})
            return
        end

        if paid then
            -- Handle society money
            TriggerEvent('esx_addonaccount:getSharedAccount', Config.SocietyName, function(account)
                if account then
                    local commission = math.floor(property.price * (Config.Commission or 0.10))
                    local societyPart = property.price - commission
                    
                    account.addMoney(societyPart)
                    xPlayer.addMoney(commission, 'Commission Agence')
                    TriggerClientEvent('ox_lib:notify', src, {title = 'Agence Immobilière', description = 'Commission reçue: ' .. commission .. '$', type = 'success'})
                end
            end)

            -- Update property owner with initial key version 1
            local qry = 'UPDATE md_realestate_properties SET owner = @owner, owner_name = @name, for_sale = 0, key_version = 1 WHERE id = @id'
            if property.is_rental == 1 or property.is_rental == true then
                qry = 'UPDATE md_realestate_properties SET owner = @owner, owner_name = @name, for_sale = 0, key_version = 1, rent_last_paid = CURRENT_TIMESTAMP WHERE id = @id'
            end

            MySQL.Async.execute(
                qry,
                {
                    ['@owner'] = tPlayer.identifier,
                    ['@name'] = tPlayer.getName(),
                    ['@id'] = propertyId
                }
            )

            -- Give key to buyer
            exports.ox_inventory:AddItem(targetId, Config.KeyItem, 1, {
                propertyId = propertyId, 
                propertyName = property.name,
                key_version = 1
            })

            local verbSrc = property.is_rental and 'louée' or 'vendue'
            local verbTgt = property.is_rental and 'loué' or 'acheté'

            -- Notify both
            TriggerClientEvent('ox_lib:notify', src, {title = 'Agence Immobilière', description = 'Propriété '..verbSrc..' à ' .. tPlayer.getName() .. ' !', type = 'success'})
            TriggerClientEvent('ox_lib:notify', targetId, {title = 'Agence Immobilière', description = 'Vous avez '..verbTgt..': ' .. property.name .. ' ! Clé ajoutée à votre inventaire.', type = 'success'})

            -- Log to agency
            local logAction = property.is_rental and "Location" or "Vente"
            LogAgencyAction(xPlayer.getName(), logAction, property.name, tPlayer.getName(), property.price)

            -- Refresh for everyone
            TriggerClientEvent('md_realestate:refreshProperties', -1)
        end
    end)
end)

-- ============================================
-- Delete a property (agent boss only)
-- ============================================
RegisterNetEvent('md_realestate:deleteProperty')
AddEventHandler('md_realestate:deleteProperty', function(propertyId)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)

    if xPlayer.job.name ~= Config.JobName then return end

    MySQL.Async.fetchAll('SELECT name FROM md_realestate_properties WHERE id = @id', {['@id'] = propertyId}, function(result)
        if result[1] then
            local pName = result[1].name
            MySQL.Async.execute('DELETE FROM md_realestate_properties WHERE id = @id', {['@id'] = propertyId}, function(rowsChanged)
                if rowsChanged > 0 then
                    TriggerClientEvent('md_realestate:refreshProperties', -1)
                    TriggerClientEvent('ox_lib:notify', src, {title = 'Agence Immobilière', description = 'Propriété supprimée.', type = 'success'})
                    LogAgencyAction(xPlayer.getName(), "Suppression", pName, nil, 0)
                end
            end)
        end
    end)
end)

-- ============================================
-- Revoke (Saisir) a property
-- ============================================
RegisterNetEvent('md_realestate:revokeProperty')
AddEventHandler('md_realestate:revokeProperty', function(propertyId)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)

    if xPlayer.job.name ~= Config.JobName then return end

    MySQL.Async.fetchAll('SELECT name FROM md_realestate_properties WHERE id = @id', {['@id'] = propertyId}, function(result)
        if result[1] then
            local pName = result[1].name
            MySQL.Async.execute(
                'UPDATE md_realestate_properties SET for_sale = 1, owner = NULL, owner_name = NULL WHERE id = @id',
                {
                    ['@id'] = propertyId
                },
                function(rowsChanged)
                    if rowsChanged > 0 then
                        TriggerClientEvent('md_realestate:refreshProperties', -1)
                        TriggerClientEvent('ox_lib:notify', src, {title = 'Agence Immobilière', description = 'Propriété saisie et remise en vente.', type = 'success'})
                        LogAgencyAction(xPlayer.getName(), "Saisie", pName, nil, 0)
                    end
                end
            )
        end
    end)
end)

-- ============================================
-- Edit an existing property
-- ============================================
RegisterNetEvent('md_realestate:editProperty')
AddEventHandler('md_realestate:editProperty', function(propertyId, newName, newPrice)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)

    if xPlayer.job.name ~= Config.JobName then return end

    MySQL.Async.execute(
        'UPDATE md_realestate_properties SET name = @name, price = @price WHERE id = @id',
        {
            ['@name'] = newName,
            ['@price'] = newPrice,
            ['@id'] = propertyId
        },
        function(rowsChanged)
            if rowsChanged > 0 then
                TriggerClientEvent('md_realestate:refreshProperties', -1)
                TriggerClientEvent('ox_lib:notify', src, {title = 'Agence Immobilière', description = 'Propriété modifiée avec succès.', type = 'success'})
                LogAgencyAction(xPlayer.getName(), "Modification", newName, nil, newPrice)
            end
        end
    )
end)

-- ============================================
-- Manage Keys (Duplicate / Change Lock)
-- ============================================
RegisterNetEvent('md_realestate:manageKeys')
AddEventHandler('md_realestate:manageKeys', function(propertyId, action, targetId)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)

    if not xPlayer or xPlayer.job.name ~= Config.JobName then return end

    if action == 'duplicate' then
        local tId = targetId
        if not tId or tId == "" or tId == 0 then tId = src end
        
        local tPlayer = ESX.GetPlayerFromId(tId)
        if not tPlayer then
            TriggerClientEvent('ox_lib:notify', src, {title = 'Clés', description = 'Joueur introuvable.', type = 'error'})
            return 
        end

        MySQL.Async.fetchAll('SELECT name, key_version FROM md_realestate_properties WHERE id = @id', {['@id'] = propertyId}, function(result)
            if result[1] then
                exports.ox_inventory:AddItem(tId, Config.KeyItem, 1, {
                    propertyId = propertyId,
                    propertyName = result[1].name,
                    key_version = result[1].key_version or 1
                })
                TriggerClientEvent('ox_lib:notify', src, {title = 'Clés', description = 'Double de clé ('..result[1].name..') créé.', type = 'success'})
                LogAgencyAction(xPlayer.getName(), "Clés", result[1].name, tPlayer.getName(), 0)
            end
        end)

    elseif action == 'changelock' then
        MySQL.Async.fetchAll('SELECT name, key_version FROM md_realestate_properties WHERE id = @id', {['@id'] = propertyId}, function(result)
            if result[1] then
                local newVersion = (result[1].key_version or 1) + 1
                MySQL.Async.execute('UPDATE md_realestate_properties SET key_version = @v WHERE id = @id', {
                    ['@v'] = newVersion, 
                    ['@id'] = propertyId
                }, function(rows)
                    if rows > 0 then
                        TriggerClientEvent('ox_lib:notify', src, {title = 'Clés', description = 'Serrure changée. Anciennes clés inutilisables.', type = 'success'})
                        -- Give new key to agent
                        exports.ox_inventory:AddItem(src, Config.KeyItem, 1, {
                            propertyId = propertyId,
                            propertyName = result[1].name,
                            key_version = newVersion
                        })
                        LogAgencyAction(xPlayer.getName(), "Serrure", result[1].name, nil, 0)
                    end
                end)
            end
        end)
    end
end)

-- ============================================
-- Check if player has key for a property
-- ============================================
ESX.RegisterServerCallback('md_realestate:hasKey', function(source, cb, propertyId)
    propertyId = tonumber(propertyId)

    local items = exports.ox_inventory:GetInventoryItems(source)
    local xPlayer = ESX.GetPlayerFromId(source)

    MySQL.Async.fetchAll('SELECT owner, key_version FROM md_realestate_properties WHERE id = @id', {['@id'] = propertyId}, function(result)
        if not result[1] then
            cb(false, false)
            return
        end

        local prop = result[1]
        debugPrint('hasKey check - Player:', xPlayer and xPlayer.getName() or 'Unknown', 'Identifier:', xPlayer and xPlayer.identifier or 'nil')
        debugPrint('hasKey check - Property:', propertyId, 'Owner in DB:', prop.owner)

        -- 1. Check Database Owner (Permanent Access) - HIGHEST PRIORITY
        if xPlayer and prop.owner == xPlayer.identifier then
            debugPrint('Player is OWNER! Returning hasKey=true, isVisit=false')
            cb(true, false)
            return
        end

        -- 2. Check for Active Visit Access (Temporary Access)
        if ActiveVisits[source] == propertyId then
            debugPrint('Player has active VISIT. Returning hasKey=true, isVisit=true')
            cb(true, true)
            return
        end

        -- 3. Check physical key items
        if items then
            local currentVersion = prop.key_version or 1
            for _, item in pairs(items) do
                if item.name == Config.KeyItem and item.metadata and item.metadata.propertyId == propertyId then
                    local itemVersion = item.metadata.key_version or 1
                    if itemVersion == currentVersion then
                        cb(true, false)
                        return
                    end
                end
            end
        end

        cb(false, false)
    end)
    return -- Return early to avoid calling cb(false) synchronously before async finishes
end)

-- ============================================
-- Load all properties
-- ============================================
ESX.RegisterServerCallback('md_realestate:getProperties', function(source, cb)
    MySQL.Async.fetchAll('SELECT * FROM md_realestate_properties ORDER BY id DESC', {}, function(result)
        cb(result)
    end)
end)

-- Multi-data Fetch for NUI (CPU/Network Optimization)
ESX.RegisterServerCallback('md_realestate:getMenuData', function(source, cb)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return cb({}) end
    
    local data = {
        properties = {},
        players = {},
        logs = {},
        bossData = nil
    }

    -- 1. Properties
    MySQL.Async.fetchAll('SELECT * FROM md_realestate_properties ORDER BY id DESC', {}, function(props)
        data.properties = props or {}

        -- 2. Nearby Players
        local srcPed = GetPlayerPed(source)
        local srcCoords = GetEntityCoords(srcPed)
        local xPlayers = ESX.GetExtendedPlayers()
        
        table.insert(data.players, {id = source, name = xPlayer.getName() .. ' (Moi)'})
        for _, tPlayer in pairs(xPlayers) do
            if tPlayer.source ~= source then
                local dist = #(srcCoords - GetEntityCoords(GetPlayerPed(tPlayer.source)))
                if dist < 30.0 then
                    table.insert(data.players, {id = tPlayer.source, name = tPlayer.getName()})
                end
            end
        end

        -- 3. Logs (Agent only)
        if xPlayer.job.name == Config.JobName then
            MySQL.Async.fetchAll('SELECT * FROM md_realestate_logs ORDER BY id DESC LIMIT 50', {}, function(logs)
                data.logs = logs or {}

                -- 4. Boss Data (Boss only)
                if xPlayer.job.grade_name == 'boss' and Config.EnableBossMenu then
                    local bData = { money = 0, employees = {} }
                    TriggerEvent('esx_addonaccount:getSharedAccount', Config.SocietyName, function(account)
                        if account then bData.money = account.money end
                        MySQL.Async.fetchAll('SELECT identifier, firstname, lastname, job_grade FROM users WHERE job = @job', {['@job'] = Config.JobName}, function(emps)
                            for _, v in ipairs(emps) do
                                table.insert(bData.employees, {identifier = v.identifier, name = (v.firstname or 'Agent') .. ' ' .. (v.lastname or v.identifier), grade = v.job_grade})
                            end
                            data.bossData = bData
                            cb(data)
                        end)
                    end)
                else
                    cb(data)
                end
            end)
        else
            cb(data)
        end
    end)
end)

-- ============================================
-- Manage Keys (Duplicate / Change Lock)
-- ============================================
RegisterNetEvent('md_realestate:manageKeys')
AddEventHandler('md_realestate:manageKeys', function(data)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)

    if xPlayer.job.name ~= Config.JobName then return end

    local propertyId = data.propertyId
    local action = data.action
    local targetId = data.targetId

    MySQL.Async.fetchAll('SELECT * FROM md_realestate_properties WHERE id = @id', {['@id'] = propertyId}, function(result)
        if #result == 0 then return end
        local property = result[1]

        if action == 'duplicate' then
            if targetId then
                local tPlayer = ESX.GetPlayerFromId(targetId)
                if tPlayer then
                    exports.ox_inventory:AddItem(targetId, Config.KeyItem, 1, {
                        propertyId = propertyId, 
                        propertyName = property.name,
                        key_version = property.key_version
                    })
                    TriggerClientEvent('ox_lib:notify', src, {title = 'Agence Immobilière', description = 'Double de clé remis à '..tPlayer.getName(), type = 'success'})
                    TriggerClientEvent('ox_lib:notify', targetId, {title = 'Agence Immobilière', description = 'Vous avez reçu un double de clé pour: '..property.name, type = 'success'})
                end
            end
        elseif action == 'changelock' then
            local newVersion = (property.key_version or 1) + 1
            MySQL.Async.execute('UPDATE md_realestate_properties SET key_version = @v WHERE id = @id', {
                ['@v'] = newVersion,
                ['@id'] = propertyId
            }, function()
                -- Give new key to the agent
                exports.ox_inventory:AddItem(src, Config.KeyItem, 1, {
                    propertyId = propertyId, 
                    propertyName = property.name,
                    key_version = newVersion
                })
                TriggerClientEvent('md_realestate:refreshProperties', -1)
                TriggerClientEvent('ox_lib:notify', src, {title = 'Agence Immobilière', description = 'Serrure changée. Anciennes clés invalidées.', type = 'success'})
            end)
        end
    end)
end)

-- ============================================
-- Revoke Property (Saisie)
-- ============================================
RegisterNetEvent('md_realestate:revokeProperty')
AddEventHandler('md_realestate:revokeProperty', function(propertyId)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)

    if xPlayer.job.name ~= Config.JobName then return end

    -- Set owner to null, for_sale to 1, and increment key version to lock out old owner
    MySQL.Async.fetchAll('SELECT key_version FROM md_realestate_properties WHERE id = @id', {['@id'] = propertyId}, function(result)
        local newVersion = 1
        if result[1] then newVersion = (result[1].key_version or 1) + 1 end
        
        MySQL.Async.execute('UPDATE md_realestate_properties SET owner = NULL, owner_name = NULL, for_sale = 1, key_version = @v WHERE id = @id', {
            ['@v'] = newVersion,
            ['@id'] = propertyId
        }, function()
            TriggerClientEvent('md_realestate:refreshProperties', -1)
            TriggerClientEvent('ox_lib:notify', src, {title = 'Agence Immobilière', description = 'Propriété saisie et remise en vente.', type = 'success'})
        end)
    end)
end)

-- Start Visit
-- ============================================

RegisterNetEvent('md_realestate:endVisit')
AddEventHandler('md_realestate:endVisit', function()
    local src = source
    if ActiveVisits[src] then
        ActiveVisits[src] = nil
    end
end)
RegisterNetEvent('md_realestate:startVisit')
AddEventHandler('md_realestate:startVisit', function(propertyId, targetId)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    
    -- Verification
    if src ~= targetId and (not xPlayer or xPlayer.job.name ~= Config.JobName) then 
        return debugPrint('Unauthorized group visit attempt by ' .. src)
    end

    if targetId then
        propertyId = tonumber(propertyId)
        targetId = tonumber(targetId)
        MySQL.Async.fetchAll('SELECT name, entrance_x, entrance_y, entrance_z FROM md_realestate_properties WHERE id = @id', {['@id'] = propertyId}, function(result)
            if #result > 0 then
                local prop = result[1]
                
                -- Trigger GPS for the initiator
                TriggerClientEvent('md_realestate:setVisitGPS', src, prop.entrance_x, prop.entrance_y, prop.name)

                -- If agent bringing a client, trigger for client too
                if targetId then
                    ActiveVisits[targetId] = propertyId
                    TriggerClientEvent('md_realestate:setVisitGPS', targetId, prop.entrance_x, prop.entrance_y, prop.name)
                    if src ~= targetId then
                        TriggerClientEvent('ox_lib:notify', targetId, {title = 'Agence', description = 'Itinéraire vers le bien "' .. prop.name .. '" ajouté. Vous avez un accès temporaire.', type = 'info'})
                    end
                end
                
                TriggerClientEvent('ox_lib:notify', src, {title = 'Agence', description = 'Itinéraire vers "' .. prop.name .. '" ajouté au GPS.', type = 'info'})
            end
        end)
    end
end)

-- ============================================
-- Announcements
-- ============================================
RegisterNetEvent('md_realestate:sendAnnounce')
AddEventHandler('md_realestate:sendAnnounce', function(message)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)

    if xPlayer.job.name ~= Config.JobName then
        return debugPrint('Unauthorized announce attempt by ' .. src)
    end

    local agentName = xPlayer.getName()
    local prefix = "~y~[Dynasty 8]~s~ "

    -- Send to all players
    TriggerClientEvent('esx:showNotification', -1, prefix .. message)
    debugPrint('Annonce de ' .. agentName .. ': ' .. message)
end)

-- ============================================
-- Rent Collection Cron
-- ============================================
CreateThread(function()
    while true do
        local interval = Config.RentIntervalHours or 24
        Wait(1000 * 60 * 60 * interval) -- Wait configuration hours

        debugPrint('Lancement de la collecte automatique des loyers...')

        MySQL.Async.fetchAll('SELECT id, name, owner, rental_price FROM md_realestate_properties WHERE is_rental = 1 AND owner IS NOT NULL', {}, function(properties)
            for _, prop in ipairs(properties) do
                local xPlayer = ESX.GetPlayerFromIdentifier(prop.owner)
                
                if xPlayer then
                    -- Player is online, try to take money
                    local paid = false
                    if xPlayer.getAccount('bank').money >= prop.rental_price then
                        xPlayer.removeAccountMoney('bank', prop.rental_price, "Loyer: " .. prop.name)
                        paid = true
                    end

                    if paid then
                        TriggerClientEvent('ox_lib:notify', xPlayer.source, {title = 'Prélèvement', description = 'Loyer payé pour ' .. prop.name .. ' (' .. prop.rental_price .. '$)', type = 'info'})
                        
                        -- Send rent to society account (with 100% since no agent action here, or split if needed. Easiest is all to society)
                        TriggerEvent('esx_addonaccount:getSharedAccount', Config.SocietyName, function(account)
                            if account then account.addMoney(prop.rental_price) end
                        end)

                        -- Update last paid
                        MySQL.Async.execute('UPDATE md_realestate_properties SET rent_last_paid = CURRENT_TIMESTAMP WHERE id = @id', {['@id'] = prop.id})
                    else
                        TriggerClientEvent('ox_lib:notify', xPlayer.source, {title = 'Immobilier', description = 'Fonds insuffisants pour payer le loyer de: ' .. prop.name..'. Saisie imminente.', type = 'error'})
                        -- Evict player
                        MySQL.Async.fetchAll('SELECT key_version FROM md_realestate_properties WHERE id = @id', {['@id'] = prop.id}, function(result)
                            local newVersion = (result[1] and result[1].key_version or 1) + 1
                            MySQL.Async.execute('UPDATE md_realestate_properties SET owner = NULL, owner_name = NULL, for_sale = 1, key_version = @v WHERE id = @id', {
                                ['@v'] = newVersion,
                                ['@id'] = prop.id
                            }, function()
                                TriggerClientEvent('md_realestate:refreshProperties', -1)
                            end)
                        end)
                        TriggerClientEvent('ox_lib:notify', xPlayer.source, {title = 'Immobilier', description = 'Saisie de la location: ' .. prop.name, type = 'error'})
                    end
                else
                    -- Player offline => handle purely via MySQL + Offline Money Logic or just evict if you don't use offline bank fetching.
                    -- Simple approach: use esx offline queries
                    MySQL.Async.fetchAll('SELECT accounts FROM users WHERE identifier = @identifier', {['@identifier'] = prop.owner}, function(users)
                        if users[1] then
                            local accounts = json.decode(users[1].accounts or "{}")
                            if accounts and accounts.bank and accounts.bank >= prop.rental_price then
                                accounts.bank = accounts.bank - prop.rental_price
                                MySQL.Async.execute('UPDATE users SET accounts = @accounts WHERE identifier = @identifier', {
                                    ['@accounts'] = json.encode(accounts),
                                    ['@identifier'] = prop.owner
                                })
                                -- Add to society
                                TriggerEvent('esx_addonaccount:getSharedAccount', Config.SocietyName, function(account)
                                    if account then account.addMoney(prop.rental_price) end
                                end)
                                -- Update TS
                                MySQL.Async.execute('UPDATE md_realestate_properties SET rent_last_paid = CURRENT_TIMESTAMP WHERE id = @id', {['@id'] = prop.id})
                            else
                                -- Evict
                                MySQL.Async.fetchAll('SELECT key_version FROM md_realestate_properties WHERE id = @id', {['@id'] = prop.id}, function(result)
                                    local newVersion = (result[1] and result[1].key_version or 1) + 1
                                    MySQL.Async.execute('UPDATE md_realestate_properties SET owner = NULL, owner_name = NULL, for_sale = 1, key_version = @v WHERE id = @id', {
                                        ['@v'] = newVersion,
                                        ['@id'] = prop.id
                                    })
                                end)
                            end
                        end
                    end)
                end
            end
        end)
    end
end)

-- Consolidated into getMenuData (Optimization)

RegisterNetEvent('md_realestate:bossAction')
AddEventHandler('md_realestate:bossAction', function(action, amount)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    if not xPlayer or xPlayer.job.name ~= Config.JobName or xPlayer.job.grade_name ~= 'boss' then return end

    amount = tonumber(amount)
    if not amount or amount <= 0 then return end

    TriggerEvent('esx_addonaccount:getSharedAccount', Config.SocietyName, function(account)
        if not account then return end

        if action == 'deposit' then
            if xPlayer.getMoney() >= amount then
                xPlayer.removeMoney(amount, "Dépôt entreprise")
                account.addMoney(amount)
                TriggerClientEvent('ox_lib:notify', src, {title = 'Direction', description = 'Dépôt de ' .. amount .. '$ effectué.', type = 'success'})
                LogAgencyAction(xPlayer.getName(), "Dépôt Société", "Fonds de l'agence", nil, amount)
            else
                TriggerClientEvent('ox_lib:notify', src, {title = 'Direction', description = 'Argent liquide insuffisant.', type = 'error'})
            end
        elseif action == 'withdraw' then
            if account.money >= amount then
                account.removeMoney(amount)
                xPlayer.addMoney(amount, "Retrait entreprise")
                TriggerClientEvent('ox_lib:notify', src, {title = 'Direction', description = 'Retrait de ' .. amount .. '$ effectué.', type = 'success'})
                LogAgencyAction(xPlayer.getName(), "Retrait Société", "Fonds de l'agence", nil, -amount)
            else
                TriggerClientEvent('ox_lib:notify', src, {title = 'Direction', description = 'Fonds de l\'entreprise insuffisants.', type = 'error'})
            end
        end
    end)
end)

RegisterNetEvent('md_realestate:recruitPlayer')
AddEventHandler('md_realestate:recruitPlayer', function(targetId)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    if not xPlayer or xPlayer.job.name ~= Config.JobName or xPlayer.job.grade_name ~= 'boss' then return end

    targetId = tonumber(targetId)
    local tPlayer = ESX.GetPlayerFromId(targetId)
    if not tPlayer then
        TriggerClientEvent('ox_lib:notify', src, {title = 'Direction', description = 'Joueur introuvable.', type = 'error'})
        return
    end

    if tPlayer.job.name == Config.JobName then
        TriggerClientEvent('ox_lib:notify', src, {title = 'Direction', description = 'Ce joueur fait déjà partie de l\'agence.', type = 'error'})
        return
    end

    tPlayer.setJob(Config.JobName, 0)
    TriggerClientEvent('ox_lib:notify', src, {title = 'Direction', description = tPlayer.getName() .. ' a été recruté avec succès.', type = 'success'})
    TriggerClientEvent('ox_lib:notify', tPlayer.source, {title = 'Dynasty 8', description = 'Félicitations ! Vous avez été recruté par ' .. xPlayer.getName() .. '.', type = 'success'})
    
    LogAgencyAction(xPlayer.getName(), "Recrutement", "Nouveau personnel", tPlayer.getName(), 0)
end)

RegisterNetEvent('md_realestate:setGrade')
AddEventHandler('md_realestate:setGrade', function(identifier, newGrade)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    if not xPlayer or xPlayer.job.name ~= Config.JobName or xPlayer.job.grade_name ~= 'boss' then return end

    local tPlayer = ESX.GetPlayerFromIdentifier(identifier)
    if tPlayer then
        tPlayer.setJob(Config.JobName, newGrade)
        TriggerClientEvent('ox_lib:notify', src, {title = 'Direction', description = 'Grade de ' .. tPlayer.getName() .. ' mis à jour : ' .. newGrade, type = 'success'})
        TriggerClientEvent('ox_lib:notify', tPlayer.source, {title = 'Dynasty 8', description = 'Votre grade a été modifié : ' .. newGrade, type = 'info'})
    else
        MySQL.Async.execute('UPDATE users SET job_grade = @grade WHERE identifier = @identifier', {
            ['@grade'] = newGrade,
            ['@identifier'] = identifier
        }, function(rowsChanged)
            if rowsChanged > 0 then
                TriggerClientEvent('ox_lib:notify', src, {title = 'Direction', description = 'Grade mis à jour (Joueur hors-ligne).', type = 'success'})
            end
        end)
    end
    LogAgencyAction(xPlayer.getName(), "Promotion", "Mise à jour grade", identifier, newGrade)
end)

RegisterNetEvent('md_realestate:fireEmployee')
AddEventHandler('md_realestate:fireEmployee', function(identifier)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    if not xPlayer or xPlayer.job.name ~= Config.JobName or xPlayer.job.grade_name ~= 'boss' then return end

    local tPlayer = ESX.GetPlayerFromIdentifier(identifier)
    if tPlayer then
        tPlayer.setJob('unemployed', 0)
        TriggerClientEvent('ox_lib:notify', src, {title = 'Direction', description = 'Employé licencié avec succès.', type = 'success'})
        TriggerClientEvent('ox_lib:notify', tPlayer.source, {title = 'Dynasty 8', description = 'Vous avez été licencié de l\'agence.', type = 'error'})
    else
        MySQL.Async.execute('UPDATE users SET job = "unemployed", job_grade = 0 WHERE identifier = @identifier', {
            ['@identifier'] = identifier
        }, function(rowsChanged)
            if rowsChanged > 0 then
                TriggerClientEvent('ox_lib:notify', src, {title = 'Direction', description = 'Employé licencié (Joueur hors-ligne).', type = 'success'})
            end
        end)
    end
    LogAgencyAction(xPlayer.getName(), "Licenciement", "Départ personnel", identifier, 0)
end)

-- ============================================
-- Get Home Data
-- ============================================
ESX.RegisterServerCallback('md_realestate:getHomeData', function(source, cb, propertyId)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return cb(nil) end

    MySQL.Async.fetchAll('SELECT * FROM md_realestate_properties WHERE id = @id', {['@id'] = propertyId}, function(result)
        if result[1] then
            local prop = result[1]
            local isOwner = (prop.owner == xPlayer.identifier)
            cb({
                isOwner = isOwner,
                name = prop.name,
                is_rental = prop.is_rental,
                rent_last_paid = prop.rent_last_paid,
                rental_price = prop.rental_price,
                exit_x = prop.exit_x,
                exit_y = prop.exit_y,
                exit_z = prop.exit_z
            })
        else
            cb(nil)
        end
    end)
end)

-- ============================================
-- Owner: Place markers (Wardrobe / Chest)
-- ============================================
RegisterNetEvent('md_realestate:placeMarker')
AddEventHandler('md_realestate:placeMarker', function(propertyId, markerType, coords)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    if not xPlayer then return end

    MySQL.Async.fetchAll('SELECT * FROM md_realestate_properties WHERE id = @id AND owner = @owner', {
        ['@id'] = propertyId,
        ['@owner'] = xPlayer.identifier
    }, function(result)
        if result[1] then
            if markerType == 'wardrobe' then
                MySQL.Async.execute('UPDATE md_realestate_properties SET wardrobe_x = @x, wardrobe_y = @y, wardrobe_z = @z WHERE id = @id', {
                    ['@x'] = coords.x, ['@y'] = coords.y, ['@z'] = coords.z, ['@id'] = propertyId
                }, function()
                    TriggerClientEvent('ox_lib:notify', src, {title = 'Propriété', description = 'Emplacement du vestiaire défini.', type = 'success'})
                    TriggerClientEvent('md_realestate:refreshProperties', -1)
                end)
            elseif markerType == 'chest' then
                MySQL.Async.execute('UPDATE md_realestate_properties SET chest_x = @x, chest_y = @y, chest_z = @z WHERE id = @id', {
                    ['@x'] = coords.x, ['@y'] = coords.y, ['@z'] = coords.z, ['@id'] = propertyId
                }, function()
                    TriggerClientEvent('ox_lib:notify', src, {title = 'Propriété', description = 'Emplacement du coffre défini.', type = 'success'})
                    TriggerClientEvent('md_realestate:refreshProperties', -1)
                end)
            end
        else
            TriggerClientEvent('ox_lib:notify', src, {title = 'Propriété', description = 'Vous n\'êtes pas le propriétaire.', type = 'error'})
        end
    end)
end)

-- ============================================
-- Owner: Rename Property
-- ============================================
RegisterNetEvent('md_realestate:renameProperty')
AddEventHandler('md_realestate:renameProperty', function(propertyId, newName)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    if not xPlayer then return end
    if not newName or newName == '' then return end

    MySQL.Async.fetchAll('SELECT * FROM md_realestate_properties WHERE id = @id AND owner = @owner', {
        ['@id'] = propertyId,
        ['@owner'] = xPlayer.identifier
    }, function(result)
        if result[1] then
            MySQL.Async.execute('UPDATE md_realestate_properties SET name = @name WHERE id = @id', {
                ['@name'] = newName,
                ['@id'] = propertyId
            }, function()
                TriggerClientEvent('ox_lib:notify', src, {title = 'Propriété', description = 'Propriété renommée en : ' .. newName, type = 'success'})
                TriggerClientEvent('md_realestate:refreshProperties', -1)
            end)
        else
            TriggerClientEvent('ox_lib:notify', src, {title = 'Propriété', description = 'Vous n\'êtes pas le propriétaire.', type = 'error'})
        end
    end)
end)

-- ============================================
-- Owner: Set Custom Exit Point
-- ============================================
RegisterNetEvent('md_realestate:updateExit')
AddEventHandler('md_realestate:updateExit', function(propertyId, coords)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    if not xPlayer then return end

    MySQL.Async.fetchAll('SELECT * FROM md_realestate_properties WHERE id = @id AND owner = @owner', {
        ['@id'] = propertyId,
        ['@owner'] = xPlayer.identifier
    }, function(result)
        if result[1] then
            MySQL.Async.execute('UPDATE md_realestate_properties SET exit_x = @x, exit_y = @y, exit_z = @z WHERE id = @id', {
                ['@x'] = coords.x,
                ['@y'] = coords.y,
                ['@z'] = coords.z,
                ['@id'] = propertyId
            }, function()
                TriggerClientEvent('ox_lib:notify', src, {title = 'Propriété', description = 'Point de sortie défini avec succès !', type = 'success'})
                TriggerClientEvent('md_realestate:refreshProperties', -1)
            end)
        else
            TriggerClientEvent('ox_lib:notify', src, {title = 'Propriété', description = 'Vous n\'êtes pas le propriétaire.', type = 'error'})
        end
    end)
end)

-- ============================================
-- Owner: Change Lock (Autonomously)
-- ============================================
RegisterNetEvent('md_realestate:ownerChangeLock')
AddEventHandler('md_realestate:ownerChangeLock', function(propertyId)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    if not xPlayer then return end

    MySQL.Async.fetchAll('SELECT * FROM md_realestate_properties WHERE id = @id AND owner = @owner', {
        ['@id'] = propertyId,
        ['@owner'] = xPlayer.identifier
    }, function(result)
        if result[1] then
            local property = result[1]
            local price = Config.ChangeLockPrice or 500

            if xPlayer.getMoney() >= price or xPlayer.getAccount('bank').money >= price then
                if xPlayer.getMoney() >= price then xPlayer.removeMoney(price, "Changement serrure")
                else xPlayer.removeAccountMoney('bank', price, "Changement serrure") end

                local newVersion = (property.key_version or 1) + 1
                MySQL.Async.execute('UPDATE md_realestate_properties SET key_version = @v WHERE id = @id', {
                    ['@v'] = newVersion,
                    ['@id'] = propertyId
                }, function()
                    -- Give new key to owner
                    exports.ox_inventory:AddItem(src, Config.KeyItem, 1, {
                        propertyId = propertyId, 
                        propertyName = property.name,
                        key_version = newVersion
                    })
                    TriggerClientEvent('ox_lib:notify', src, {title = 'Propriété', description = 'Serrure changée. Nouvelles clés générées.', type = 'success'})
                end)
            else
                TriggerClientEvent('ox_lib:notify', src, {title = 'Propriété', description = 'Fonds insuffisants ('..price..'$)', type = 'error'})
            end
        end
    end)
end)

-- ============================================
-- Open Stash
-- ============================================
RegisterNetEvent('md_realestate:openStash')
AddEventHandler('md_realestate:openStash', function(propertyId)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    if not xPlayer then return end

    -- Stash name registered at startup: property_ID
    local stashName = 'property_' .. propertyId
    -- Client script will handle the opening via ox_inventory:openInventory('stash', stashName)
end)

-- ============================================
-- Wardrobe Management (RageUI Support)
-- ============================================

ESX.RegisterServerCallback('md_realestate:getPlayerOutfits', function(source, cb)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return cb({}) end

    MySQL.Async.fetchAll('SELECT id, name, skin FROM user_outfits WHERE identifier = @identifier', {
        ['@identifier'] = xPlayer.identifier
    }, function(result)
        local outfits = {}
        for i=1, #result, 1 do
            table.insert(outfits, {
                id = result[i].id,
                name = result[i].name,
                skin = json.decode(result[i].skin)
            })
        end
        cb(outfits)
    end)
end)

RegisterNetEvent('md_realestate:setOutfit')
AddEventHandler('md_realestate:setOutfit', function(label, skin)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    if not xPlayer then return end

    TriggerClientEvent('skinchanger:loadSkin', src, skin)
    TriggerClientEvent('ox_lib:notify', src, {title = 'Garderobe', description = 'Vous avez mis la tenue : ' .. label, type = 'success'})
end)

RegisterNetEvent('md_realestate:deleteOutfit')
AddEventHandler('md_realestate:deleteOutfit', function(id, label)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    if not xPlayer then return end

    MySQL.Async.execute('DELETE FROM user_outfits WHERE id = @id AND identifier = @identifier', {
        ['@id'] = id,
        ['@identifier'] = xPlayer.identifier
    }, function(rowsChanged)
        if rowsChanged > 0 then
            TriggerClientEvent('ox_lib:notify', src, {title = 'Garderobe', description = 'Tenue supprimée : ' .. label, type = 'success'})
        end
    end)
end)

RegisterNetEvent('md_realestate:saveOutfit')
AddEventHandler('md_realestate:saveOutfit', function(label, skin)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    if not xPlayer then return end

    MySQL.Async.execute('INSERT INTO user_outfits (identifier, name, skin) VALUES (@identifier, @name, @skin)', {
        ['@identifier'] = xPlayer.identifier,
        ['@name'] = label,
        ['@skin'] = json.encode(skin)
    }, function(rowsChanged)
        if rowsChanged > 0 then
            TriggerClientEvent('ox_lib:notify', src, {title = 'Garderobe', description = 'Tenue sauvegardée : ' .. label, type = 'success'})
        else
            TriggerClientEvent('ox_lib:notify', src, {title = 'Garderobe', description = 'Erreur lors de la sauvegarde.', type = 'error'})
        end
    end)
end)

-- ============================================
-- Contract System
-- ============================================

RegisterNetEvent('md_realestate:prepareContract')
AddEventHandler('md_realestate:prepareContract', function(propertyId, price, targetId, requestId)
    local src = source
    local rid = requestId or 'N/A'
    propertyId = tonumber(propertyId)
    price = tonumber(price)
    targetId = tonumber(targetId)
    
    local xPlayer = ESX.GetPlayerFromId(src)
    if not xPlayer then 
        return 
    end

    if xPlayer.job.name ~= Config.JobName then 
        return 
    end

    local tPlayer = ESX.GetPlayerFromId(targetId)
    if not tPlayer then
        TriggerClientEvent('ox_lib:notify', src, {title = 'Agence', description = 'Joueur cible introuvable.', type = 'error'})
        return
    end

    -- Check if property exists and get its name
    local pId = tonumber(propertyId)
    MySQL.Async.fetchAll('SELECT name FROM md_realestate_properties WHERE id = @id', {
        ['@id'] = pId
    }, function(result)
        if result[1] then
            local propertyName = result[1].name
            local metadata = {
                label = 'Contrat: ' .. propertyName,
                type = 'Real Estate Contract',
                description = 'Bien: ' .. propertyName .. ' | Prix: ' .. price .. '$ \n\n (Clic droit pour ouvrir)',
                propertyId = propertyId,
                propertyName = propertyName,
                price = price,
                agentName = xPlayer.getName(),
                agentIdentifier = xPlayer.identifier
            }

            print(('[md_realestate] [REQ:%s] Tentative ADD ITEM: %s pour %s (ID: %s)'):format(rid, Config.ContractItem, tPlayer.getName(), targetId))
            local invState = GetResourceState('ox_inventory')
            
            if invState == 'started' then
                local success = exports.ox_inventory:AddItem(targetId, Config.ContractItem, 1, metadata)
                if success then
                    print(('[md_realestate] [REQ:%s] Succès: Item envoyé au client !'):format(rid))
                    TriggerClientEvent('ox_lib:notify', src, {title = 'Agence', description = 'Contrat envoyé à ' .. tPlayer.getName(), type = 'success'})
                    TriggerClientEvent('ox_lib:notify', targetId, {title = 'Agence', description = 'Vous avez reçu un contrat de vente pour ' .. propertyName, type = 'info'})
                else
                    print(('[md_realestate] [REQ:%s] ERROR: exports.ox_inventory:AddItem a retourné FALSE !'):format(rid))
                    TriggerClientEvent('ox_lib:notify', src, {title = 'Agence', description = 'Inventaire du client plein ou erreur item !', type = 'error'})
                end
            else
                print(('[md_realestate] [REQ:%s] ERROR: ox_inventory non prêt (%s)'):format(rid, tostring(invState)))
                TriggerClientEvent('ox_lib:notify', src, {title = 'Erreur', description = 'Système d\'inventaire non prêt.', type = 'error'})
            end
        else
            print(('[md_realestate] [REQ:%s] ERROR: Propriété %s introuvable'):format(rid, propertyId or 'nil'))
        end
    end)
end)

-- Utiliser le contrat via touche F7 / commande /contrat
RegisterNetEvent('md_realestate:useContract')
AddEventHandler('md_realestate:useContract', function()
    local src = source
    local items = exports.ox_inventory:GetInventoryItems(src)
    
    if not items then
        TriggerClientEvent('ox_lib:notify', src, {title = 'Contrat', description = 'Inventaire inaccessible.', type = 'error'})
        return
    end
    
    -- Chercher le contrat dans l'inventaire
    local contractItem = nil
    for _, item in pairs(items) do
        if item.name == Config.ContractItem and item.metadata then
            contractItem = item
            break
        end
    end
    
    if contractItem then
        print(('[md_realestate] Contrat trouvé pour %s - Property: %s'):format(src, contractItem.metadata.propertyName or 'nil'))
        TriggerClientEvent('md_realestate:openContract', src, contractItem.metadata)
    else
        TriggerClientEvent('ox_lib:notify', src, {title = 'Contrat', description = 'Vous n\'avez aucun contrat dans votre inventaire.', type = 'error'})
    end
end)

-- Signature du contrat
RegisterNetEvent('md_realestate:signContract')
AddEventHandler('md_realestate:signContract', function(propertyId, price, agentIdentifier)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    if not xPlayer then return end

    propertyId = tonumber(propertyId)
    price = tonumber(price)

    -- Check money (cash first, then bank)
    local paid = false
    if xPlayer.getMoney() >= price then
        xPlayer.removeMoney(price, 'Achat immobilier')
        paid = true
    elseif xPlayer.getAccount('bank').money >= price then
        xPlayer.removeAccountMoney('bank', price, 'Achat immobilier')
        paid = true
    end

    if not paid then
        TriggerClientEvent('ox_lib:notify', src, {title = 'Agence', description = 'Vous n\'avez pas assez d\'argent.', type = 'error'})
        return
    end

    -- Pay the agent commission
    TriggerEvent('esx_addonaccount:getSharedAccount', Config.SocietyName, function(account)
        if account then
            local commission = math.floor(price * (Config.Commission or 0.10))
            local societyPart = price - commission
            account.addMoney(societyPart)
            
            local xAgent = ESX.GetPlayerFromIdentifier(agentIdentifier)
            if xAgent then
                xAgent.addMoney(commission, 'Commission immobilière')
                TriggerClientEvent('ox_lib:notify', xAgent.source, {title = 'Agence', description = 'Commission reçue: ' .. commission .. '$', type = 'success'})
            end
        end
    end)

    -- Transfer ownership and give key
    MySQL.Async.execute('UPDATE md_realestate_properties SET owner = @owner, owner_name = @name, for_sale = 0, key_version = 1 WHERE id = @id', {
        ['@owner'] = xPlayer.identifier,
        ['@name'] = xPlayer.getName(),
        ['@id'] = propertyId
    }, function(rowsChanged)
        if rowsChanged > 0 then
            -- Remove the contract item
            exports.ox_inventory:RemoveItem(src, Config.ContractItem, 1)
            
            -- Clear active visit if any to force refresh to Owner status
            if ActiveVisits[src] == propertyId then
                ActiveVisits[src] = nil
                print('[md_realestate] Active visit cleared for ' .. src .. ' after purchase.')
            end
            -- Give key to new owner
            MySQL.Async.fetchAll('SELECT name FROM md_realestate_properties WHERE id = @id', {['@id'] = propertyId}, function(result)
                local propName = result[1] and result[1].name or 'Propriété'
                exports.ox_inventory:AddItem(src, Config.KeyItem, 1, {
                    propertyId = propertyId,
                    propertyName = propName,
                    key_version = 1
                })
                
                TriggerClientEvent('ox_lib:notify', src, {title = 'Agence', description = 'Félicitations ! Vous êtes le nouveau propriétaire de ' .. propName .. '. Clé ajoutée !', type = 'success'})
                TriggerClientEvent('md_realestate:refreshProperties', -1)
                LogAgencyAction('Système', 'Signature Contrat', propName, xPlayer.getName(), price)
            end)
        end
    end)
end)

-- Item Usability (Trigger NUI on Client)
-- Protected with pcall in case ox_inventory isn't fully loaded yet
local hookOk, hookErr = pcall(function()
    exports.ox_inventory:registerHook('createItem', function(payload)
        -- This can be used to set custom labels if needed
    end, {
        itemFilter = {
            [Config.ContractItem] = true
        }
    })
end)

if not hookOk then
    print('[md_realestate] WARNING: registerHook failed (ox_inventory not ready?): ' .. tostring(hookErr))
end

local usableOk, usableErr = pcall(function()
    ESX.RegisterUsableItem(Config.ContractItem, function(source, item)
        local src = source
        TriggerClientEvent('md_realestate:openContract', src, item.metadata)
    end)
end)

if not usableOk then
    print('[md_realestate] WARNING: RegisterUsableItem failed: ' .. tostring(usableErr))
end

-- ============================================
-- Housing System
-- ============================================

RegisterNetEvent('md_realestate:saveFurniture')
AddEventHandler('md_realestate:saveFurniture', function(propertyId, model, coords, rot, price, furnitureId)
    local src = source
    print(("[DEBUG] saveFurniture request from %s - Model: %s, Coords: %s, Rot: %s, ID: %s"):format(src, model, coords, rot, furnitureId or 'NEW'))
    local xPlayer = ESX.GetPlayerFromId(src)
    if not xPlayer then return end

    -- Si c'est un nouveau meuble (pas de furnitureId), on vérifie l'argent
    if not furnitureId then
        if xPlayer.getMoney() >= price then
            xPlayer.removeMoney(price)
            
            MySQL.Async.execute('INSERT INTO md_realestate_furniture (property_id, model, x, y, z, rot_x, rot_y, rot_z) VALUES (@pid, @model, @x, @y, @z, @rx, @ry, @rz)', {
                ['@pid'] = propertyId,
                ['@model'] = model,
                ['@x'] = coords.x,
                ['@y'] = coords.y,
                ['@z'] = coords.z,
                ['@rx'] = rot.x,
                ['@ry'] = rot.y,
                ['@rz'] = rot.z
            }, function(rowsChanged)
                if rowsChanged > 0 then
                    TriggerClientEvent('ox_lib:notify', src, {title = 'Aménagement', description = 'Meuble installé !', type = 'success'})
                    TriggerClientEvent('md_realestate:refreshFurniture', -1, propertyId)
                end
            end)
        else
            TriggerClientEvent('ox_lib:notify', src, {title = 'Aménagement', description = 'Pas assez d\'argent.', type = 'error'})
        end
    else
        -- Mise à jour d'un meuble existant (gratuit)
        MySQL.Async.execute('UPDATE md_realestate_furniture SET x = @x, y = @y, z = @z, rot_x = @rx, rot_y = @ry, rot_z = @rz WHERE id = @id', {
            ['@x'] = coords.x,
            ['@y'] = coords.y,
            ['@z'] = coords.z,
            ['@rx'] = rot.x,
            ['@ry'] = rot.y,
            ['@rz'] = rot.z,
            ['@id'] = furnitureId
        }, function(rowsChanged)
            if rowsChanged > 0 then
                TriggerClientEvent('ox_lib:notify', src, {title = 'Aménagement', description = 'Position mise à jour !', type = 'success'})
                TriggerClientEvent('md_realestate:refreshFurniture', -1, propertyId)
            end
        end)
    end
end)

RegisterNetEvent('md_realestate:deleteFurniture')
AddEventHandler('md_realestate:deleteFurniture', function(propertyId, furnitureId)
    local src = source
    MySQL.Async.execute('DELETE FROM md_realestate_furniture WHERE id = @id', {
        ['@id'] = furnitureId
    }, function(rowsChanged)
        if rowsChanged > 0 then
            TriggerClientEvent('ox_lib:notify', src, {title = 'Aménagement', description = 'Meuble supprimé.', type = 'success'})
            TriggerClientEvent('md_realestate:refreshFurniture', -1, propertyId)
        end
    end)
end)

ESX.RegisterServerCallback('md_realestate:getFurniture', function(source, cb, propertyId)
    MySQL.Async.fetchAll('SELECT * FROM md_realestate_furniture WHERE property_id = @pid', {
        ['@pid'] = propertyId
    }, function(result)
        cb(result)
    end)
end)

-- ============================================
-- Reception: Request Employee
-- ============================================
RegisterNetEvent('md_realestate:requestReception')
AddEventHandler('md_realestate:requestReception', function()
    local xPlayers = ESX.GetExtendedPlayers('job', Config.JobName)
    local customerName = GetPlayerName(source)

    for _, xPlayer in ipairs(xPlayers) do
        TriggerClientEvent('ox_lib:notify', xPlayer.source, {
            title = 'Accueil de l\'agence',
            description = ('Un client (%s) attend à l\'accueil.'):format(customerName),
            type = 'inform',
            duration = 10000,
            icon = 'user'
        })
    end
end)
