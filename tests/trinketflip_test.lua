-- Tests de TrinketFlip: barra, lista, cola de combate y rotación.
-- Cada test empieza con Setup, que deja el mundo como lo pide (equipo y bolsas).
local T = {}

local A, B, C, E, RING = 5001, 5002, 5003, 5005, 5009

local function Items(WOW)
    WOW.items[A] = { name = "Alpha", spell = 777 }
    WOW.items[B] = { name = "Beta" }
    WOW.items[C] = { name = "Gamma" }
    WOW.items[E] = { name = "Epsilon" }
    WOW.items[RING] = { name = "Ring", loc = "INVTYPE_FINGER" }
end

local function Setup(ns, WOW, worn, bag, rot)
    Items(WOW)
    -- El juego confirma los cambios que dejó pedidos el test anterior.
    WOW.fire("PLAYER_EQUIPMENT_CHANGED", 13)
    WOW.fire("PLAYER_EQUIPMENT_CHANGED", 14)
    WOW.combat, WOW.dead, WOW.castEnd, WOW.alt, WOW.refuseEquip, WOW.secretCooldowns = false, false, nil, false, false, false
    wipe(WOW.worn)
    WOW.bags[0] = {}
    wipe(WOW.cd)
    wipe(WOW.auras)
    wipe(ns.db.rot[13])
    wipe(ns.db.rot[14])
    wipe(ns.queue)
    ns.db.hidden, ns.db.auto, ns.db.hover = nil, true, true
    WOW.advance(60) -- acaba lo que quedara pendiente del test anterior
    for slot, id in pairs(worn or {}) do WOW.worn[slot] = id end
    for i, id in ipairs(bag or {}) do WOW.bags[0][i] = id end
    WOW.fire("PLAYER_EQUIPMENT_CHANGED", 13)
    WOW.fire("PLAYER_EQUIPMENT_CHANGED", 14)
    WOW.fire("BAG_UPDATE_DELAYED")
    WOW.advance(60)
    for i, id in ipairs(rot or {}) do ns.db.rot[13][i] = id end
    wipe(WOW.equips)
    wipe(WOW.printed)
end

local function Use(WOW, id) WOW.cd[id] = { WOW.now, 120 } end

local function Menu(WOW)
    local menu = _G.TrinketFlipMenu
    local shown = {}
    for _, b in ipairs(menu and menu.buttons or {}) do
        if b:IsShown() then shown[#shown + 1] = b end
    end
    return menu, shown
end

local function ButtonFor(WOW, id)
    local _, shown = Menu(WOW)
    for _, b in ipairs(shown) do
        if b.item.id == id then return b end
    end
end

local function OpenList(slot)
    _G["TrinketFlipSlot" .. slot]:Fire("OnEnter")
end

T["barra: aparece con un abalorio y usa /use 13 y /use 14"] = function(ns, WOW)
    Setup(ns, WOW, { [13] = A })
    assert(_G.TrinketFlipBar:IsShown(), "la barra debería verse")
    for _, slot in ipairs({ 13, 14 }) do
        local b = _G["TrinketFlipSlot" .. slot]
        assert(b:GetAttribute("*type1") == "macro", "tipo del botón " .. slot)
        assert(b:GetAttribute("*macrotext1") == "/use " .. slot, "macro del botón " .. slot)
    end
    assert(_G.TrinketFlipSlot13.icon:GetTexture() == "icon-" .. A, "icono del abalorio puesto")
end

T["barra: sin abalorios no sale y /tflip bar lo explica"] = function(ns, WOW)
    Setup(ns, WOW, {}, { RING })
    assert(not _G.TrinketFlipBar:IsShown(), "sin abalorios no debe verse")
    WOW.slash("/tflip", "bar") -- la oculta a mano
    assert(WOW.lastPrint():find(ns.L.BAR_HIDDEN, 1, true), WOW.lastPrint())
    WOW.slash("/tflip", "bar")
    assert(WOW.lastPrint():find(ns.L.NO_TRINKETS, 1, true), WOW.lastPrint())
end

T["barra: ocultarla avisa cómo volver y en combate espera"] = function(ns, WOW)
    Setup(ns, WOW, { [13] = A })
    WOW.combat = true
    WOW.slash("/tflip", "bar")
    assert(_G.TrinketFlipBar:IsShown(), "en combate no se oculta")
    assert(WOW.lastPrint():find(ns.L.COMBAT_LATER, 1, true), WOW.lastPrint())
    WOW.combat = false
    WOW.fire("PLAYER_REGEN_ENABLED")
    assert(not _G.TrinketFlipBar:IsShown(), "se oculta al salir de combate")
    WOW.slash("/tflip", "bar")
    assert(_G.TrinketFlipBar:IsShown(), "vuelve a verse")
    assert(WOW.lastPrint():find(ns.L.BAR_SHOWN, 1, true), WOW.lastPrint())
end

T["lista: salen los abalorios de las bolsas y un clic lo pone"] = function(ns, WOW)
    Setup(ns, WOW, { [13] = A }, { B, RING, C })
    OpenList(13)
    local menu, shown = Menu(WOW)
    assert(menu:IsShown(), "la lista debería abrirse al pasar el ratón")
    assert(#shown == 2, "solo los abalorios: " .. #shown)
    ButtonFor(WOW, B):Click()
    assert(#WOW.equips == 1 and WOW.equips[1].id == B and WOW.equips[1].slot == 13, "debería pedir ponerse Beta")
    assert(not menu:IsShown(), "la lista se cierra tras elegir")
end

T["lista: sin ratón encima se cierra sola"] = function(ns, WOW)
    Setup(ns, WOW, { [13] = A }, { B })
    OpenList(13)
    _G.TrinketFlipSlot13:Fire("OnLeave")
    WOW.advance(1)
    assert(not _G.TrinketFlipMenu:IsShown(), "debería cerrarse")
end

T["cola: en combate el cambio espera y se hace al salir"] = function(ns, WOW)
    Setup(ns, WOW, { [13] = A }, { B })
    WOW.combat = true
    OpenList(13)
    ButtonFor(WOW, B):Click()
    assert(#WOW.equips == 0, "en combate no se pide al juego")
    assert(_G.TrinketFlipSlot13.queued:IsShown(), "borde dorado de cambio en espera")
    assert(WOW.lastPrint():find("Beta", 1, true), WOW.lastPrint())
    WOW.combat = false
    WOW.fire("PLAYER_REGEN_ENABLED")
    assert(#WOW.equips == 1 and WOW.equips[1].id == B, "al salir de combate se pone")
    assert(not _G.TrinketFlipSlot13.queued:IsShown(), "sin cambio en espera")
end

T["cola: elegir otra vez el que espera lo cancela"] = function(ns, WOW)
    Setup(ns, WOW, { [13] = A }, { B })
    WOW.combat = true
    OpenList(13)
    ButtonFor(WOW, B):Click()
    ButtonFor(WOW, B):Click()
    assert(WOW.lastPrint():find(ns.L.CANCELED, 1, true), WOW.lastPrint())
    WOW.combat = false
    WOW.fire("PLAYER_REGEN_ENABLED")
    assert(#WOW.equips == 0, "no debería ponerse")
end

T["cola: lanzando un hechizo espera a que acabe"] = function(ns, WOW)
    Setup(ns, WOW, { [13] = A }, { B })
    WOW.castEnd = WOW.now + 2
    OpenList(13)
    ButtonFor(WOW, B):Click()
    assert(#WOW.equips == 0, "no se cambia a mitad del hechizo")
    WOW.castEnd = nil
    WOW.advance(3)
    assert(#WOW.equips == 1 and WOW.equips[1].id == B, "se pone al acabar el hechizo")
end

T["rotación: al usar el abalorio se pone el siguiente listo"] = function(ns, WOW)
    Setup(ns, WOW, { [13] = A }, { B, C }, { B, C })
    Use(WOW, A)
    WOW.fire("BAG_UPDATE_COOLDOWN")
    assert(#WOW.equips == 1 and WOW.equips[1].id == B, "debería ponerse Beta")
    WOW.fire("PLAYER_EQUIPMENT_CHANGED", 13)
    -- Beta recién puesta (cooldown de 30 s) se queda: no se ha usado.
    WOW.fire("BAG_UPDATE_COOLDOWN")
    assert(#WOW.equips == 1, "Beta se queda hasta que la uses")
    -- Se usa Beta; Gamma estará lista (30 s o menos) dentro de 70 s.
    WOW.advance(40)
    Use(WOW, B)
    WOW.cd[C] = { WOW.now - 20, 120 }
    WOW.fire("BAG_UPDATE_COOLDOWN")
    assert(#WOW.equips == 1, "Gamma aún no está lista")
    WOW.advance(71)
    assert(#WOW.equips == 2 and WOW.equips[2].id == C, "Gamma se pone cuando está lista, sin OnUpdate")
end

T["rotación: respeta el abalorio que te pones tú hasta que lo uses"] = function(ns, WOW)
    Setup(ns, WOW, { [13] = A }, { C }, { C })
    WOW.cd[A] = { WOW.now - 10, 120 } -- te lo pones con el cooldown corriendo
    WOW.fire("PLAYER_EQUIPMENT_CHANGED", 13)
    WOW.fire("BAG_UPDATE_COOLDOWN")
    assert(#WOW.equips == 0, "el que te pones tú se queda")
    WOW.advance(200)
    Use(WOW, A)
    WOW.fire("BAG_UPDATE_COOLDOWN")
    assert(#WOW.equips == 1 and WOW.equips[1].id == C, "después de usarlo, rota")
end

T["rotación: espera a que acabe el efecto del abalorio usado"] = function(ns, WOW)
    Setup(ns, WOW, { [13] = A }, { B }, { B })
    Use(WOW, A)
    WOW.auras[777] = WOW.now + 15
    WOW.fire("BAG_UPDATE_COOLDOWN")
    assert(#WOW.equips == 0, "no se quita con el efecto activo")
    WOW.advance(16)
    assert(#WOW.equips == 1 and WOW.equips[1].id == B, "se cambia al acabar el efecto")
end

T["rotación: en combate espera a que acabe"] = function(ns, WOW)
    Setup(ns, WOW, { [13] = A }, { B }, { B })
    WOW.combat = true
    Use(WOW, A)
    WOW.fire("BAG_UPDATE_COOLDOWN")
    assert(#WOW.equips == 0, "nada en combate")
    WOW.combat = false
    WOW.fire("PLAYER_REGEN_ENABLED")
    assert(#WOW.equips == 1 and WOW.equips[1].id == B, "al salir de combate rota")
end

T["rotación: si el juego no lo pone, no lo repite"] = function(ns, WOW)
    Setup(ns, WOW, { [13] = A }, { E }, { E })
    WOW.refuseEquip = true
    Use(WOW, A)
    WOW.fire("BAG_UPDATE_COOLDOWN")
    assert(#WOW.equips == 1, "lo intenta una vez")
    WOW.advance(4)
    assert(WOW.lastPrint():find("Epsilon", 1, true), WOW.lastPrint())
    WOW.fire("BAG_UPDATE_COOLDOWN")
    assert(#WOW.equips == 1, "no lo vuelve a intentar")
end

T["rotación: /tflip auto la apaga"] = function(ns, WOW)
    Setup(ns, WOW, { [13] = A }, { B }, { B })
    WOW.slash("/tflip", "auto")
    assert(WOW.lastPrint():find(ns.L.AUTO_OFF, 1, true), WOW.lastPrint())
    Use(WOW, A)
    WOW.fire("BAG_UPDATE_COOLDOWN")
    assert(#WOW.equips == 0, "apagada no cambia")
end

T["rotación: Alt+clic añade y quita, con su puesto en la lista y la ventana"] = function(ns, WOW)
    Setup(ns, WOW, { [13] = A }, { B, C })
    OpenList(13)
    WOW.alt = true
    ButtonFor(WOW, C):Click()
    assert(ns.db.rot[13][1] == C, "Gamma en la rotación")
    assert(ButtonFor(WOW, C).rank:GetText() == 1, "puesto 1 en la lista")
    assert(#WOW.equips == 0, "Alt+clic no lo pone")
    WOW.slash("/tflip")
    local frame = _G.TrinketFlipFrame
    assert(frame.body:GetText():find("Gamma", 1, true), "la ventana enseña la rotación")
    frame:Hide()
    ButtonFor(WOW, C):Click()
    assert(#ns.db.rot[13] == 0, "otra vez la quita")
    assert(ButtonFor(WOW, C).rank:GetText() == "", "sin puesto")
end

T["valores secretos: ni falla ni cambia"] = function(ns, WOW)
    Setup(ns, WOW, { [13] = A }, { B }, { B })
    WOW.secretCooldowns = true
    WOW.fire("BAG_UPDATE_COOLDOWN")
    OpenList(13)
    assert(#WOW.equips == 0, "con valores secretos no se decide nada")
end

return T
