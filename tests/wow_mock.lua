-- Imitación mínima del API de WoW para probar el addon fuera del juego.
-- No dibuja nada: guarda lo que el addon pide (textos, tamaños, scripts,
-- eventos) para que los tests lo comprueben. Un método que no está aquí no
-- hace nada y devuelve nil, así que el addon carga aunque use más API.
WOW = { printed = {}, timers = {}, locale = WOW_LOCALE or "enUS", now = 1700000000 }

unpack = unpack or table.unpack
tinsert, tremove = table.insert, table.remove
strlower, strupper, strfind, strsub, format = string.lower, string.upper, string.find, string.sub, string.format
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function strsplit(sep, s)
    local out = {}
    for piece in (s .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do out[#out + 1] = piece end
    return unpack(out)
end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function GetLocale() return WOW.locale end
function GetServerTime() return WOW.now end
function InCombatLockdown() return WOW.combat == true end
function GetTime() return WOW.now end
BackdropTemplateMixin = {}
UISpecialFrames = {}
SlashCmdList = {}
C_Timer = {
    After = function(seconds, fn) table.insert(WOW.timers, { at = WOW.now + seconds, fn = fn }) end,
}

-- Avanza el reloj y ejecuta los temporizadores que toquen (sobre una copia de
-- la lista, porque un temporizador puede programar otro).
function WOW.advance(seconds)
    WOW.now = WOW.now + (seconds or 0)
    local due, keep = {}, {}
    for _, t in ipairs(WOW.timers) do
        if t.at <= WOW.now then due[#due + 1] = t else keep[#keep + 1] = t end
    end
    WOW.timers = keep
    for _, t in ipairs(due) do t.fn() end
end

------------------------------------------------------------------------
-- Marcos, texturas y textos
------------------------------------------------------------------------

local Object = {}
local function noop() end
-- Los métodos (empiezan por mayúscula) que no están aquí no hacen nada; los
-- campos que no existen son nil, como en una tabla normal.
local mt = { __index = function(_, k)
    return Object[k] or (type(k) == "string" and k:match("^%u") and noop) or nil
end }
local registry = {} -- evento -> marcos que lo escuchan

local function New(kind, parent)
    local o = setmetatable({ kind = kind, parent = parent, children = {}, scripts = {}, hooks = {}, shown = true,
        width = 0, height = 0, points = {}, events = {}, level = parent and (parent.level or 0) + 1 or 0 }, mt)
    if parent and parent.children then table.insert(parent.children, o) end
    return o
end

function Object:SetScript(name, fn) self.scripts[name] = fn end
function Object:GetScript(name) return self.scripts[name] end
function Object:HookScript(name, fn)
    self.hooks[name] = self.hooks[name] or {}
    table.insert(self.hooks[name], fn)
end
function Object:Fire(name, ...)
    if self.scripts[name] then self.scripts[name](self, ...) end
    for _, fn in ipairs(self.hooks[name] or {}) do fn(self, ...) end
end
function Object:Show()
    if self.shown then return end
    self.shown = true
    self:Fire("OnShow")
end
function Object:Hide()
    if not self.shown then return end
    self.shown = false
    self:Fire("OnHide")
end
function Object:SetShown(v) if v then self:Show() else self:Hide() end end
function Object:IsShown() return self.shown end
function Object:IsVisible()
    local o = self
    while o do
        if not o.shown then return false end
        o = o.parent
    end
    return true
end
function Object:SetSize(w, h)
    self.width, self.height = w, h
    self:Fire("OnSizeChanged", w, h)
end
function Object:SetWidth(w) self:SetSize(w, self.height) end
function Object:SetHeight(h) self:SetSize(self.width, h) end
function Object:GetWidth() return self.width end
function Object:GetHeight() return self.height end
function Object:GetSize() return self.width, self.height end
function Object:SetPoint(...) table.insert(self.points, { ... }) end
function Object:ClearAllPoints() self.points = {} end
function Object:GetPoint()
    local p = self.points[1] or { "CENTER" }
    return p[1], UIParent, p[1], 0, 0
end
function Object:GetParent() return self.parent end
function Object:GetFrameLevel() return self.level end
function Object:SetFrameLevel(l) self.level = l end
function Object:SetText(t) self.text = t end
function Object:GetText() return self.text end
function Object:GetStringWidth() return #(self.text or "") * 6 end
function Object:SetTexture(t) self.texture = t end
function Object:GetTexture() return self.texture end
function Object:SetAttribute(k, v)
    self.attributes = self.attributes or {}
    self.attributes[k] = v
end
function Object:GetAttribute(k) return self.attributes and self.attributes[k] end
function Object:SetChecked(v) self.checked = v and true or false end
function Object:GetChecked() return self.checked end
function Object:SetFocus() self.focused = true end
function Object:ClearFocus()
    if not self.focused then return end
    self.focused = false
    self:Fire("OnEditFocusLost")
end
function Object:HasFocus() return self.focused end
function Object:Click(button) self:Fire("OnClick", button or "LeftButton") end
function Object:CreateTexture() return New("Texture", self) end
function Object:CreateFontString() return New("FontString", self) end
function Object:CreateAnimationGroup()
    local g = New("AnimationGroup", self)
    g.CreateAnimation = function() return New("Animation", g) end
    g.Play = function() g.playing = true end
    g.Stop = function() g.playing = false end
    g.IsPlaying = function() return g.playing end
    return g
end
for _, which in ipairs({ "Normal", "Highlight", "Pushed", "Disabled" }) do
    Object["Set" .. which .. "Texture"] = function(self, t)
        self["tex" .. which] = self["tex" .. which] or New("Texture", self)
        self["tex" .. which].texture = t
    end
    Object["Get" .. which .. "Texture"] = function(self) return self["tex" .. which] end
end
function Object:RegisterEvent(e)
    self.events[e] = true
    registry[e] = registry[e] or {}
    registry[e][self] = true
end
function Object:UnregisterEvent(e)
    self.events[e] = nil
    if registry[e] then registry[e][self] = nil end
end
function Object:UnregisterAllEvents()
    for e in pairs(self.events) do self:UnregisterEvent(e) end
end
function Object:IsEventRegistered(e) return self.events[e] == true end

UIParent = New("Frame")
Minimap = New("Frame", UIParent)
GameTooltip = New("GameTooltip", UIParent)

function CreateFrame(kind, name, parent)
    local f = New(kind, parent)
    if name then _G[name] = f end
    return f
end

DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) table.insert(WOW.printed, msg) end }

------------------------------------------------------------------------
-- Ayudas para los tests
------------------------------------------------------------------------

-- Lanza un evento a todos los marcos que lo escuchan.
function WOW.fire(event, ...)
    local list = {}
    for f in pairs(registry[event] or {}) do list[#list + 1] = f end
    for _, f in ipairs(list) do
        if f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
    end
end

-- Ejecuta un comando de chat ("/comando", "argumentos").
function WOW.slash(command, msg)
    for key, fn in pairs(SlashCmdList) do
        local i = 1
        while _G["SLASH_" .. key .. i] do
            if _G["SLASH_" .. key .. i] == command then return fn(msg or "") end
            i = i + 1
        end
    end
    error("no hay ningún comando " .. command)
end

-- Último mensaje del chat, sin colores.
function WOW.lastPrint()
    local msg = WOW.printed[#WOW.printed]
    return msg and (msg:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- Busca entre los descendientes de un marco (texturas y textos incluidos) el
-- primero que cumple la condición.
function WOW.find(root, test)
    for _, child in ipairs(root.children or {}) do
        if test(child) then return child end
        local found = WOW.find(child, test)
        if found then return found end
    end
end

------------------------------------------------------------------------
-- Equipo, bolsas y cooldowns (para los addons que cambian objetos)
------------------------------------------------------------------------

-- WOW.items[id] = { name =, loc = "INVTYPE_TRINKET", spell = spellID }
-- WOW.worn[ranura] = id; WOW.bags[bolsa][hueco] = id; WOW.cd[id] = { inicio, duración }
-- WOW.auras[spellID] = fin del efecto; WOW.castEnd = fin del hechizo en curso (s)
-- WOW.equips: llamadas a EquipItemByName; con WOW.refuseEquip el juego no lo pone.
-- WOW.SECRET hace de valor secreto: compararlo con un número da error, como en el juego.
WOW.items, WOW.worn, WOW.bags, WOW.cd, WOW.auras, WOW.equips = {}, {}, { [0] = {} }, {}, {}, {}
WOW.SECRET = {}
NUM_BAG_SLOTS = 4
function issecretvalue(v) return v == WOW.SECRET end

local function Cooldown(id)
    if WOW.secretCooldowns then return WOW.SECRET, WOW.SECRET, 1 end
    local c = id and WOW.cd[id]
    if not c then return 0, 0, 1 end
    return c[1], c[2], 1
end

C_Container = {
    GetContainerNumSlots = function(bag) return WOW.bags[bag] and 16 or 0 end,
    GetContainerItemID = function(bag, slot) return WOW.bags[bag] and WOW.bags[bag][slot] end,
    GetContainerItemCooldown = function(bag, slot) return Cooldown(WOW.bags[bag] and WOW.bags[bag][slot]) end,
}
C_Item = {
    GetItemInfoInstant = function(id)
        local it = WOW.items[id]
        if not it then return nil end
        return id, "Armor", "Miscellaneous", it.loc or "INVTYPE_TRINKET", "icon-" .. id
    end,
    GetItemCooldown = function(id) return Cooldown(id) end,
    GetItemNameByID = function(id) return WOW.items[id] and WOW.items[id].name end,
    GetItemSpell = function(id)
        local it = WOW.items[id]
        if it and it.spell then return "Spell " .. it.spell, it.spell end
    end,
}
C_UnitAuras = {
    GetPlayerAuraBySpellID = function(id)
        local ends = WOW.auras[id]
        return ends and { expirationTime = ends } or nil
    end,
}
function GetInventoryItemID(_, slot) return WOW.worn[slot] end
function GetInventoryItemTexture(_, slot) return WOW.worn[slot] and "icon-" .. WOW.worn[slot] end
function GetInventoryItemCooldown(_, slot) return Cooldown(WOW.worn[slot]) end
function UnitIsDeadOrGhost() return WOW.dead == true end
function UnitCastingInfo()
    if WOW.castEnd then return "Spell", "", "", 0, WOW.castEnd * 1000 end
end
function UnitChannelInfo() end
function CursorHasItem() return false end
function IsAltKeyDown() return WOW.alt == true end
function IsShiftKeyDown() return WOW.shift == true end

-- Pone el objeto: el que había vuelve al hueco de la bolsa. Empieza un cooldown
-- de 30 s si le quedaba menos. El evento lo lanza el test (el juego tarda).
function EquipItemByName(id, slot)
    table.insert(WOW.equips, { id = id, slot = slot })
    if WOW.refuseEquip then return end
    for _, bag in pairs(WOW.bags) do
        for i, v in pairs(bag) do
            if v == id then
                bag[i] = WOW.worn[slot]
                WOW.worn[slot] = id
                local c = WOW.cd[id]
                if not c or c[1] + c[2] - WOW.now < 30 then WOW.cd[id] = { WOW.now, 30 } end
                return
            end
        end
    end
end
