-- TrinketFlip - by GG Forge
-- La barra con tus dos abalorios y la lista de los de tus bolsas.
--
-- Los dos botones son seguros (SecureActionButtonTemplate con "/use 13" y
-- "/use 14", como Forever Trinket Menu): usar un objeto exige el clic del
-- jugador. Por eso la barra no se puede mover, crear, mostrar ni ocultar en
-- combate: esos cambios esperan a PLAYER_REGEN_ENABLED. La lista no es segura
-- (solo pide cambios, que en combate esperan en la cola), así que se abre y se
-- cierra en cualquier momento y se crea la primera vez que se abre.
local _, ns = ...
local L = ns.L

local SIZE, GAP = 36, 4
local ITEM, COLS = 30, 4
local EMPTY = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Trinket"
local BORDER = "Interface\\Buttons\\UI-ActionButton-Border"
local HIGHLIGHT = "Interface\\Buttons\\ButtonHilight-Square"
local BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 10,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
}

local bar, menu
local buttons = {} -- [ranura] = botón de la barra
local pending      -- un cambio de la barra espera a salir de combate

local function SetCooldown(cd, start, duration, enable)
    -- En combate los valores pueden llegar secretos: el marco de cooldown los
    -- acepta, pero si el cliente se queja no se rompe nada.
    if CooldownFrame_Set then
        pcall(CooldownFrame_Set, cd, start, duration, enable)
    else
        pcall(cd.SetCooldown, cd, start or 0, duration or 0)
    end
end

local function GoldBorder(button, size)
    local t = button:CreateTexture(nil, "OVERLAY")
    t:SetTexture(BORDER)
    t:SetBlendMode("ADD")
    t:SetVertexColor(1, 0.8, 0.2)
    t:SetSize(size * 1.8, size * 1.8)
    t:SetPoint("CENTER")
    t:Hide()
    return t
end

------------------------------------------------------------------------
-- Lista de abalorios de las bolsas
------------------------------------------------------------------------

local function CloseSoon()
    C_Timer.After(0.3, function()
        if menu and menu:IsShown() and not menu:IsMouseOver()
            and not (menu.anchor and menu.anchor:IsMouseOver()) then
            menu:Hide()
        end
    end)
end

local function Fill()
    local slot = menu.slot
    local items = ns.BagTrinkets()
    local rank = {}
    for i, id in ipairs(ns.db.rot[slot]) do rank[id] = i end
    for i, item in ipairs(items) do
        local b = menu.buttons[i] or menu.NewButton(i)
        b.item = item
        b.icon:SetTexture(item.icon)
        b.rank:SetText(rank[item.id] or "")
        b.queued:SetShown(ns.queue[slot] == item.id)
        SetCooldown(b.cooldown, C_Container.GetContainerItemCooldown(item.bag, item.slot))
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", 4 + ((i - 1) % COLS) * (ITEM + 2), -4 - math.floor((i - 1) / COLS) * (ITEM + 2))
        b:Show()
    end
    for i = #items + 1, #menu.buttons do menu.buttons[i]:Hide() end
    local n = #items
    menu.empty:SetShown(n == 0)
    if n == 0 then
        menu:SetSize(menu.empty:GetStringWidth() + 20, 26)
    else
        menu:SetSize(6 + math.min(n, COLS) * (ITEM + 2), 6 + math.ceil(n / COLS) * (ITEM + 2))
    end
end

local function ItemClick(self)
    local id, slot = self.item.id, menu.slot
    if IsAltKeyDown() then
        local pos = ns.ToggleRotation(id, slot)
        local where = slot == 13 and L.SLOT1 or L.SLOT2
        if pos then
            ns.Print(format(L.ROT_ADDED, ns.ItemName(id), pos, where))
        else
            ns.Print(format(L.ROT_REMOVED, ns.ItemName(id), where))
        end
        ns.Refresh()
        ns.Check()
        Fill()
        return
    end
    ns.Choose(id, slot)
    if InCombatLockdown() then Fill() else menu:Hide() end
end

local function ItemEnter(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetBagItem(self.item.bag, self.item.slot)
    GameTooltip:AddLine(L.TIP_ITEM, 0.6, 0.8, 1)
    GameTooltip:Show()
end

local function ItemLeave()
    GameTooltip:Hide()
    CloseSoon()
end

local function CreateMenu()
    local f = CreateFrame("Frame", "TrinketFlipMenu", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetBackdrop(BACKDROP)
    f:SetBackdropColor(0, 0, 0, 0.85)
    f:SetBackdropBorderColor(0.5, 0.5, 0.5, 0.9)
    f:SetScript("OnLeave", CloseSoon)
    f.empty = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.empty:SetPoint("CENTER")
    f.empty:SetText(L.EMPTY_BAGS)
    f.buttons = {}
    function f.NewButton(i)
        local b = CreateFrame("Button", nil, f)
        b:SetSize(ITEM, ITEM)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetAllPoints()
        b:SetHighlightTexture(HIGHLIGHT, "ADD")
        b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
        b.cooldown:SetAllPoints()
        b.rank = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal") -- puesto en la rotación
        b.rank:SetPoint("TOPLEFT", 2, -2)
        b.queued = GoldBorder(b, ITEM)
        b:SetScript("OnClick", ItemClick)
        b:SetScript("OnEnter", ItemEnter)
        b:SetScript("OnLeave", ItemLeave)
        f.buttons[i] = b
        return b
    end
    tinsert(UISpecialFrames, "TrinketFlipMenu") -- se cierra con Escape
    f:Hide()
    return f
end

local function OpenMenu(button)
    menu = menu or CreateMenu()
    menu.slot, menu.anchor = button.slot, button
    menu:ClearAllPoints()
    local _, y = button:GetCenter()
    if y and y > UIParent:GetHeight() / 2 then
        menu:SetPoint("TOP", button, "BOTTOM", 0, -4)
    else
        menu:SetPoint("BOTTOM", button, "TOP", 0, 4)
    end
    Fill()
    menu:Show()
end

function ns.RefreshMenu()
    if menu and menu:IsShown() then Fill() end
end

------------------------------------------------------------------------
-- Barra
------------------------------------------------------------------------

local function UpdateCooldown(b)
    SetCooldown(b.cooldown, GetInventoryItemCooldown("player", b.slot))
end

function ns.UpdateCooldowns()
    for _, b in pairs(buttons) do UpdateCooldown(b) end
    ns.RefreshMenu()
end

function ns.OnSlotChanged(slot)
    local b = buttons[slot]
    if b then
        b.icon:SetTexture(GetInventoryItemTexture("player", slot) or EMPTY)
        UpdateCooldown(b)
        local q = ns.queue[slot]
        b.queued:SetShown(q ~= nil)
        b.next:SetShown(q ~= nil)
        if q then b.next:SetTexture(ns.ItemIcon(q)) end
    end
    if menu and menu:IsShown() and menu.slot == slot then Fill() end
end

local function SlotEnter(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if GetInventoryItemID("player", self.slot) then
        GameTooltip:SetInventoryItem("player", self.slot)
    else
        GameTooltip:AddLine(self.slot == 13 and L.SLOT1 or L.SLOT2)
    end
    local q = ns.queue[self.slot]
    if q then GameTooltip:AddLine(format(L.NEXT, ns.ItemName(q)), 1, 0.8, 0.2) end
    GameTooltip:AddLine(L.TIP_SLOT, 0.6, 0.8, 1)
    GameTooltip:Show()
    if ns.db.hover then OpenMenu(self) end
end

local function SlotLeave()
    GameTooltip:Hide()
    CloseSoon()
end

local function SavePosition()
    local point, _, relPoint, x, y = bar:GetPoint()
    ns.db.pos = { point, relPoint, x, y }
end

local function PlaceBar()
    bar:ClearAllPoints()
    local p = ns.db.pos
    if p then
        bar:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else
        bar:SetPoint("CENTER", UIParent, "CENTER", 0, -160)
    end
end

local function CreateSlotButton(slot, index)
    local b = CreateFrame("Button", "TrinketFlipSlot" .. slot, bar, "SecureActionButtonTemplate")
    b.slot = slot
    b:SetSize(SIZE, SIZE)
    b:SetPoint("LEFT", bar, "LEFT", 4 + (index - 1) * (SIZE + GAP), 0)
    -- Clic izquierdo (o su tecla) usa el abalorio. Abajo y arriba: el botón
    -- seguro actúa en el que pida la opción "Lanzar al pulsar la tecla" y las
    -- teclas de Bindings.xml (runOnUp) funcionan con ella activada o no.
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("*type1", "macro")
    b:SetAttribute("*macrotext1", "/use " .. slot)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b:SetHighlightTexture(HIGHLIGHT, "ADD")
    b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cooldown:SetAllPoints()
    b.queued = GoldBorder(b, SIZE) -- hay un cambio esperando a salir de combate
    b.next = b:CreateTexture(nil, "OVERLAY") -- el abalorio que espera
    b.next:SetSize(SIZE * 0.45, SIZE * 0.45)
    b.next:SetPoint("BOTTOMRIGHT", 2, -2)
    b.next:Hide()
    b:SetScript("OnEnter", SlotEnter)
    b:SetScript("OnLeave", SlotLeave)
    -- Clic derecho abre o cierra la lista (el botón seguro no hace nada con él).
    b:SetScript("PostClick", function(self, button, down)
        if button ~= "RightButton" or down then return end
        if menu and menu:IsShown() and menu.slot == self.slot then menu:Hide() else OpenMenu(self) end
    end)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", function()
        if IsShiftKeyDown() and not ns.db.locked and not InCombatLockdown() then bar:StartMoving() end
    end)
    b:SetScript("OnDragStop", function()
        bar:StopMovingOrSizing()
        SavePosition()
    end)
    buttons[slot] = b
end

local function CreateBar()
    bar = CreateFrame("Frame", "TrinketFlipBar", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    bar:SetSize(8 + #ns.SLOTS * SIZE + (#ns.SLOTS - 1) * GAP, SIZE + 8)
    bar:SetFrameStrata("MEDIUM")
    bar:SetMovable(true)
    bar:SetClampedToScreen(true)
    bar:SetBackdrop(BACKDROP)
    bar:SetBackdropColor(0, 0, 0, 0.6)
    bar:SetBackdropBorderColor(0.5, 0.5, 0.5, 0.8)
    PlaceBar()
    for i, slot in ipairs(ns.SLOTS) do CreateSlotButton(slot, i) end
    bar:Hide()
end

-- Muestra la barra si tienes algún abalorio y no la has ocultado tú.
function ns.UpdateBar()
    if InCombatLockdown() then
        pending = true
        return
    end
    pending = nil
    if not bar then CreateBar() end
    local show = not ns.db.hidden and ns.OwnsTrinket()
    if show and not bar:IsShown() then
        for _, slot in ipairs(ns.SLOTS) do ns.OnSlotChanged(slot) end
    elseif not show and menu then
        menu:Hide()
    end
    bar:SetShown(show)
end

-- Al salir de combate: lo que la barra no pudo hacer antes.
function ns.CombatEnded()
    if pending then ns.UpdateBar() end
    for _, slot in ipairs(ns.SLOTS) do ns.OnSlotChanged(slot) end
end

function ns.BarShown()
    return bar ~= nil and bar:IsShown()
end

-- Devuelve false en combate, cuando la barra no se puede mover.
function ns.ResetBar()
    if InCombatLockdown() then return false end
    ns.db.pos = nil
    if bar then PlaceBar() end
    return true
end
