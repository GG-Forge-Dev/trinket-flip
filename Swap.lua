-- TrinketFlip - by GG Forge
-- Cambios de abalorio: ponerlo al momento, la cola de combate y la rotación.
-- Las reglas de la rotación siguen a Forever Trinket Menu (MIT, sk0lu; ver
-- THIRD_PARTY_NOTICES.md): un abalorio con 30 s o menos cuenta como listo, el
-- que está listo se queda hasta que lo uses y uno que te pones tú se respeta.
--
-- Sin OnUpdate: todo va por eventos. Cuando hay que esperar (un abalorio que
-- estará listo dentro de un rato, un hechizo en curso) se programa un único
-- C_Timer.After, y solo si hace falta.
local _, ns = ...
local L = ns.L

local SLOTS = { 13, 14 }
ns.SLOTS = SLOTS
-- Al ponerte un abalorio empieza igualmente un cooldown de 30 s: uno al que le
-- quedan 30 s o menos ya cuenta como listo.
local READY = 30
local SEND_WAIT = 3 -- segundos que se espera a que el juego confirme un cambio
local MAX_ITEMS = 40 -- tope de la lista de abalorios y de cada rotación

local queue = {}   -- [ranura] = itemID que se pondrá al salir de combate (elegido por el jugador)
local sending = {} -- [ranura] = { id =, auto = } cambio pedido al juego y aún sin confirmar
local manual = {}  -- [ranura] = { id =, at = } abalorio que te pusiste tú: se respeta hasta que lo uses
local skipped = {} -- [itemID] = true: el juego no lo puso; la rotación ya no lo intenta
ns.queue = queue

local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
local GetItemCooldown = (C_Item and C_Item.GetItemCooldown) or _G.GetItemCooldown
local GetItemSpell = (C_Item and C_Item.GetItemSpell) or _G.GetItemSpell
-- El cliente de Forever no tiene el global EquipItemByName: está en C_Item.
local EquipItemByName = (C_Item and C_Item.EquipItemByName) or _G.EquipItemByName

-- Cooldown de un objeto por su ID (la misma función que usa Forever Trinket Menu).
function ns.ItemCooldown(id)
    if GetItemCooldown then return GetItemCooldown(id) end
end

local function Changed(slot)
    if ns.OnSlotChanged then ns.OnSlotChanged(slot) end
end

function ns.ItemName(id)
    local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
    if not name and GetItemInfo then name = GetItemInfo(id) end
    if not name and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
    return name or ("item:" .. id)
end

function ns.ItemIcon(id)
    local _, _, _, _, icon = GetItemInfoInstant(id)
    return icon
end

-- Segundos que le quedan a un cooldown (0 = listo). nil si no se sabe: un valor
-- secreto, o un cooldown que no empieza hasta que se acabe el efecto.
local function Left(start, duration, enable)
    if ns.Secret(start) or ns.Secret(duration) or ns.Secret(enable) then return nil end
    if enable == 0 or enable == false then return nil end
    if not start or start <= 0 or not duration or duration <= 0 then return 0 end
    local left = start + duration - GetTime()
    return left > 0 and left or 0
end

------------------------------------------------------------------------
-- Bolsas
------------------------------------------------------------------------

-- Abalorios de las bolsas, uno por objeto, en el orden de las bolsas.
function ns.BagTrinkets()
    local list, seen = {}, {}
    for bag = 0, NUM_BAG_SLOTS or 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local id = C_Container.GetContainerItemID(bag, slot)
            if id and not ns.Secret(id) and not seen[id] then
                local _, _, _, equipLoc, icon = GetItemInfoInstant(id)
                if equipLoc == "INVTYPE_TRINKET" then
                    seen[id] = true
                    list[#list + 1] = { id = id, bag = bag, slot = slot, icon = icon }
                    if #list >= MAX_ITEMS then return list end
                end
            end
        end
    end
    return list
end

local function InBags(id)
    for bag = 0, NUM_BAG_SLOTS or 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            if C_Container.GetContainerItemID(bag, slot) == id then return true end
        end
    end
    return false
end

function ns.OwnsTrinket()
    for _, slot in ipairs(SLOTS) do
        if GetInventoryItemID("player", slot) then return true end
    end
    return #ns.BagTrinkets() > 0
end

------------------------------------------------------------------------
-- Ponerse un abalorio
------------------------------------------------------------------------

-- Un único temporizador: si ya hay uno que llega antes, no se programa otro.
local timerAt, timerGen = nil, 0
function ns.Schedule(seconds)
    local at = GetTime() + seconds
    if timerAt and timerAt <= at then return end
    timerAt, timerGen = at, timerGen + 1
    local gen = timerGen
    C_Timer.After(seconds, function()
        if gen ~= timerGen then return end
        timerAt = nil
        ns.Check()
    end)
end

-- El juego no deja cambiar abalorios en combate ni muerto.
local function Blocked()
    return InCombatLockdown() or UnitIsDeadOrGhost("player")
end

-- Segundos hasta que acabe el hechizo que lanzas (0 si no lanzas nada).
local function CastLeft()
    local name, _, _, _, endMS = UnitCastingInfo("player")
    if not name and UnitChannelInfo then name, _, _, _, endMS = UnitChannelInfo("player") end
    if not name then return 0 end
    if ns.Secret(endMS) or not endMS then return 1 end
    return math.max(0.1, endMS / 1000 - GetTime() + 0.1)
end

-- Pide al juego el cambio. auto = lo pide la rotación (si no sale, no se repite).
local function Send(id, slot, auto)
    local record = { id = id, auto = auto }
    sending[slot] = record
    -- Si el juego lo rechaza, no se rompe nada: a los SEND_WAIT segundos cuenta
    -- como no puesto.
    if EquipItemByName then pcall(EquipItemByName, id, slot) end
    Changed(slot)
    C_Timer.After(SEND_WAIT, function()
        if sending[slot] ~= record then return end
        sending[slot] = nil
        if auto then
            skipped[id] = true
            ns.Print(format(L.SKIPPED, ns.ItemName(id)))
        end
        Changed(slot)
    end)
end

-- Lo que elige el jugador: se pone ahora o, si no se puede, al salir de combate.
-- Elegir otra vez el que está esperando cancela el cambio.
function ns.Choose(id, slot)
    if queue[slot] == id then
        queue[slot] = nil
        Changed(slot)
        ns.Print(L.CANCELED)
        return
    end
    skipped[id] = nil
    if GetInventoryItemID("player", slot) == id then return end
    queue[slot] = id
    Changed(slot)
    if InCombatLockdown() then ns.Print(format(L.QUEUED, ns.ItemName(id))) end
    ns.Flush()
end

-- Pone lo que espera en la cola, si ya se puede.
function ns.Flush()
    if Blocked() then return end
    for _, slot in ipairs(SLOTS) do
        local id = queue[slot]
        if id then
            local wait = CastLeft()
            if GetInventoryItemID("player", slot) == id or not InBags(id) then
                queue[slot] = nil
                Changed(slot)
            elseif wait > 0 or (CursorHasItem and CursorHasItem()) then
                ns.Schedule(wait > 0 and wait or 1)
                Changed(slot)
            else
                queue[slot] = nil
                Send(id, slot, false)
            end
        end
    end
end

-- El juego cambió lo que llevas en una ranura de abalorio.
function ns.EquipmentChanged(slot)
    local worn = GetInventoryItemID("player", slot)
    local s = sending[slot]
    sending[slot] = nil
    if s and s.auto and s.id == worn then
        manual[slot] = nil
    else
        -- Te lo pusiste tú (con esta barra o con la ventana de personaje).
        manual[slot] = worn and { id = worn, at = GetTime() } or nil
    end
    Changed(slot)
end

------------------------------------------------------------------------
-- Rotación
------------------------------------------------------------------------

-- Segundos que le quedan al efecto del abalorio (al quitártelo podrías
-- perderlo). nil si no hay efecto activo.
local function EffectLeft(id)
    local getAura = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
    if not getAura or not GetItemSpell then return nil end
    local _, spellID = GetItemSpell(id)
    if not spellID or ns.Secret(spellID) then return nil end
    local ok, aura = pcall(getAura, spellID)
    if not ok or aura == nil or ns.Secret(aura) then return nil end
    local expires = aura.expirationTime
    if not expires or ns.Secret(expires) or expires == 0 then return nil end
    local left = expires - GetTime()
    return left > 0 and left + 0.2 or nil
end

-- El primero de la lista que está en las bolsas y listo. Si ninguno lo está,
-- devuelve en cuántos segundos lo estará el primero.
local function Pick(list, worn, other)
    local otherID = GetInventoryItemID("player", other)
    local otherSending = sending[other] and sending[other].id
    local later
    for _, id in ipairs(list) do
        if id ~= worn and id ~= otherID and id ~= otherSending and id ~= queue[other]
            and not skipped[id] and InBags(id) then
            local left = Left(GetItemCooldown(id))
            if left and left <= READY then return id end
            if left then later = math.min(later or left, left) end
        end
    end
    return nil, later and later - READY
end

-- ¿Has usado el abalorio que llevas? (su cooldown pasa de los 30 s)
local function Used(slot, worn)
    local start, duration, enable = GetInventoryItemCooldown("player", slot)
    local left = Left(start, duration, enable)
    if not left or left <= READY then return false end
    -- Uno que te pusiste tú se respeta hasta que lo uses después de ponértelo
    -- (antes no se puede: al ponértelo empieza un cooldown de 30 s).
    local m = manual[slot]
    if m and m.id == worn and start <= m.at + 20 then return false end
    return true
end

function ns.Check()
    if Blocked() then return end
    ns.Flush()
    if not ns.db or not ns.db.auto then return end
    local soonest
    for _, slot in ipairs(SLOTS) do
        local list = ns.db.rot[slot]
        if #list > 0 and not queue[slot] and not sending[slot] then
            local worn = GetInventoryItemID("player", slot)
            if not worn or Used(slot, worn) then
                local wait = worn and EffectLeft(worn)
                local pick, later
                if not wait then pick, later = Pick(list, worn, slot == 13 and 14 or 13) end
                wait = wait or later
                if pick then
                    if CastLeft() > 0 or (CursorHasItem and CursorHasItem()) then
                        wait = math.max(CastLeft(), 1)
                    else
                        Send(pick, slot, true)
                    end
                end
                if wait then soonest = math.min(soonest or wait, wait) end
            end
        end
    end
    if soonest then ns.Schedule(math.max(soonest, 0.5)) end
end

-- Alt+clic en la lista: añade el abalorio a la rotación de la ranura o lo
-- quita. Devuelve su puesto, o nil si se ha quitado.
function ns.ToggleRotation(id, slot)
    local list = ns.db.rot[slot]
    for i, v in ipairs(list) do
        if v == id then
            table.remove(list, i)
            return nil
        end
    end
    if #list >= MAX_ITEMS then return nil end
    list[#list + 1] = id
    return #list
end
