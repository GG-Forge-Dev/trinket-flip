-- TrinketFlip - by GG Forge
-- Cambia de abalorio en un clic, guarda el cambio para cuando sales de combate
-- y rota los abalorios que usas. Este archivo tiene la ventana (cómo se usa y
-- qué hay en cada rotación), el icono del minimapa, los eventos y los comandos.
--
-- Rendimiento: sin OnUpdate ni temporizadores repetitivos; la ventana y la
-- lista se crean al abrirlas por primera vez; los eventos, después de cargar.
local ADDON, ns = ...
local L = ns.L
local Brand = ns.Brand

local PREFIX = "|cffe6b84d" .. ADDON .. "|r: "

local db
local frame -- ventana (se crea al abrirla por primera vez)

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. msg)
end
ns.Print = Print

-- En combate y en algunas instancias el cliente da valores "secretos" que un
-- addon no puede comparar ni usar como clave. Esos datos se ignoran.
local issecretvalue = _G.issecretvalue
function ns.Secret(v)
    return issecretvalue ~= nil and issecretvalue(v)
end

------------------------------------------------------------------------
-- Ventana: cómo se usa y qué hay en cada rotación.
------------------------------------------------------------------------

local function SavePlace(self)
    local point, _, relPoint, x, y = self:GetPoint()
    db.panelPos = { point, relPoint, x, y }
    db.panelSize = { self:GetWidth(), self:GetHeight() }
end

local function RotationLine(slot)
    local names = {}
    for _, id in ipairs(db.rot[slot]) do names[#names + 1] = ns.ItemName(id) end
    return (slot == 13 and L.SLOT1 or L.SLOT2) .. ": "
        .. (#names > 0 and table.concat(names, ", ") or L.ROT_EMPTY)
end

local function Refresh()
    if not frame or not frame:IsShown() then return end
    local lines = {
        L.HOWTO,
        "",
        "|cffe6b84d" .. L.ROTATION .. " (" .. (db.auto and L.ON or L.OFF) .. ")|r",
        RotationLine(13),
        RotationLine(14),
    }
    if db.hidden then lines[#lines + 1] = "\n" .. L.BAR .. ": " .. L.HIDDEN end
    frame.body:SetText(table.concat(lines, "\n"))
end
ns.Refresh = Refresh

local function CreateMainFrame()
    local name = ADDON .. "Frame"
    local f = CreateFrame("Frame", name, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(db.panelSize and db.panelSize[1] or 300, db.panelSize and db.panelSize[2] or 250)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetResizable(true)
    if f.SetResizeBounds then
        f:SetResizeBounds(240, 200, 520, 600)
    else
        f:SetMinResize(240, 200)
        f:SetMaxResize(520, 600)
    end
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePlace(self)
    end)
    if db.panelPos then
        f:SetPoint(db.panelPos[1], UIParent, db.panelPos[2], db.panelPos[3], db.panelPos[4])
    else
        f:SetPoint("CENTER")
    end
    f:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    f:SetBackdropColor(0, 0, 0, 0.8)
    f:SetBackdropBorderColor(0.6, 0.6, 0.6, 0.9)

    local icon = f:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(Brand.MEDIA .. "Icon")
    icon:SetSize(14, 14)
    icon:SetPoint("TOPLEFT", 6, -5)

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    title:SetPoint("LEFT", icon, "RIGHT", 4, 0)
    title:SetText(ADDON)

    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetSize(20, 20)
    close:SetPoint("TOPRIGHT", 1, 1)

    f.body = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.body:SetPoint("TOPLEFT", 8, -24)
    f.body:SetPoint("BOTTOMRIGHT", -8, 28)
    f.body:SetJustifyH("LEFT")
    f.body:SetJustifyV("TOP")

    local grip = CreateFrame("Button", nil, f)
    grip:SetSize(14, 14)
    grip:SetPoint("BOTTOMLEFT", 2, 2)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:GetNormalTexture():SetTexCoord(1, 0, 0, 1) -- esquina izquierda: la derecha es para la marca
    grip:GetHighlightTexture():SetTexCoord(1, 0, 0, 1)
    grip:GetPushedTexture():SetTexCoord(1, 0, 0, 1)
    grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMLEFT") end)
    grip:SetScript("OnMouseUp", function()
        f:StopMovingOrSizing()
        SavePlace(f)
    end)

    Brand.AddLogo(f)
    Brand.AddCredit(f)

    -- Los nombres de los abalorios pueden tardar en llegar: solo con la
    -- ventana abierta se escucha cuando llegan.
    f:SetScript("OnShow", function(self)
        self:RegisterEvent("GET_ITEM_INFO_RECEIVED")
        Refresh()
    end)
    f:SetScript("OnHide", function(self) self:UnregisterEvent("GET_ITEM_INFO_RECEIVED") end)
    f:SetScript("OnEvent", Refresh)
    tinsert(UISpecialFrames, name) -- se cierra con Escape
    f:Hide()
    return f
end

local function Toggle()
    frame = frame or CreateMainFrame()
    frame:SetShown(not frame:IsShown())
end
ns.Toggle = Toggle

------------------------------------------------------------------------
-- Icono del minimapa (LibDBIcon: lo recogen los addons que agrupan iconos)
------------------------------------------------------------------------

local function MinimapLibs()
    local stub = _G.LibStub
    if not stub then return nil, nil end
    return stub:GetLibrary("LibDataBroker-1.1", true), stub:GetLibrary("LibDBIcon-1.0", true)
end

local function CreateMinimapIcon()
    local ldb, dbicon = MinimapLibs()
    if not ldb or not dbicon then return end
    local launcher = ldb:NewDataObject(ADDON, {
        type = "launcher",
        text = ADDON,
        icon = Brand.MEDIA .. "Icon",
        OnClick = Toggle,
        OnTooltipShow = function(tip)
            tip:AddLine(ADDON)
            tip:AddLine(L.TIP, 0.8, 0.8, 0.8, true)
            if db.hidden then tip:AddLine(L.BAR_HIDDEN, 1, 0.8, 0.2, true) end
            Brand.TooltipLine(tip)
        end,
    })
    dbicon:Register(ADDON, launcher, db.minimap)
end

local function ToggleMinimapIcon()
    local _, dbicon = MinimapLibs()
    if not dbicon then return end
    db.minimap.hide = not db.minimap.hide or nil
    if db.minimap.hide then
        dbicon:Hide(ADDON)
        Print(L.MINIMAP_OFF)
    else
        dbicon:Show(ADDON)
        Print(L.MINIMAP_ON)
    end
end

------------------------------------------------------------------------
-- Eventos: solo ADDON_LOADED al principio; el resto después de cargar.
------------------------------------------------------------------------

local EVENTS = {
    "PLAYER_ENTERING_WORLD", "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_COOLDOWN", "BAG_UPDATE_DELAYED",
    "PLAYER_REGEN_ENABLED", "PLAYER_ALIVE", "PLAYER_UNGHOST",
}

local function OnEvent(self, event, arg)
    if event == "PLAYER_EQUIPMENT_CHANGED" then
        if arg ~= 13 and arg ~= 14 then return end
        ns.EquipmentChanged(arg)
        ns.UpdateBar()
        ns.Check()
    elseif event == "BAG_UPDATE_COOLDOWN" then
        ns.UpdateCooldowns()
        ns.Check()
    elseif event == "BAG_UPDATE_DELAYED" then
        ns.UpdateBar()
        ns.RefreshMenu()
        ns.Check()
    elseif event == "PLAYER_REGEN_ENABLED" then
        ns.CombatEnded()
        ns.Check()
    elseif event == "PLAYER_ENTERING_WORLD" then
        ns.UpdateBar()
        ns.Check()
    elseif event == "ADDON_LOADED" then
        if arg ~= ADDON then return end
        TrinketFlipDB = TrinketFlipDB or {}
        db = TrinketFlipDB
        db.minimap = db.minimap or {}
        db.rot = db.rot or {}
        db.rot[13] = db.rot[13] or {}
        db.rot[14] = db.rot[14] or {}
        if db.auto == nil then db.auto = true end
        if db.hover == nil then db.hover = true end
        ns.db = db
        CreateMinimapIcon()
        self:UnregisterEvent("ADDON_LOADED")
        for _, e in ipairs(EVENTS) do
            pcall(self.RegisterEvent, self, e) -- por si el cliente no tiene alguno
        end
    else -- PLAYER_ALIVE, PLAYER_UNGHOST: lo que esperaba a que revivieras
        ns.Check()
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", OnEvent)

------------------------------------------------------------------------
-- Comandos
------------------------------------------------------------------------

local function Flag(key, onText, offText)
    db[key] = not db[key]
    Print(db[key] and onText or offText)
    Refresh()
end

local COMMANDS = {
    bar = function()
        db.hidden = not db.hidden or nil
        ns.UpdateBar()
        if InCombatLockdown() then
            Print(L.COMBAT_LATER)
        elseif db.hidden then
            Print(L.BAR_HIDDEN)
        else
            Print(ns.OwnsTrinket() and L.BAR_SHOWN or L.NO_TRINKETS)
        end
        Refresh()
    end,
    lock = function() Flag("locked", L.LOCKED, L.UNLOCKED) end,
    auto = function()
        Flag("auto", L.AUTO_ON, L.AUTO_OFF)
        ns.Check()
    end,
    hover = function() Flag("hover", L.HOVER_ON, L.HOVER_OFF) end,
    clear = function()
        wipe(db.rot[13])
        wipe(db.rot[14])
        Print(L.CLEARED)
        ns.RefreshMenu()
        Refresh()
    end,
    reset = function() Print(ns.ResetBar() and L.RESET or L.COMBAT_LATER) end,
    minimap = ToggleMinimapIcon,
}

SLASH_TRINKETFLIP1 = "/tflip"
SlashCmdList.TRINKETFLIP = function(msg)
    if not db then return end
    msg = strlower(strtrim(msg or ""))
    if COMMANDS[msg] then
        COMMANDS[msg]()
    elseif msg == "?" or msg == "help" or msg == "ayuda" or msg == "ajuda" then
        Print(L.HELP)
    else
        Toggle()
    end
end
