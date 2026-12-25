--[[ Wargames Pally Power 2 - Core/Core.lua
     Núcleo: eventos, relojes, ajustes guardados, grupo y órdenes. Entiende y habla el protocolo de PallyPower, pero el
     código, la interfaz y el arte son propios.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local ADDON, ns = ...
local W = {}
ns.W = W
_G.WargamesPallyPower = W
W.name, W.player = ADDON, UnitName("player")
W.version = GetAddOnMetadata(ADDON, "Version") or "2.0.0"
W.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
W.CREDITO = "Creado por Don Arequipa\nLíder de la Comunidad Wargames"

-- Paleta de la Luz: noche azul y oro
ns.PALETA = {
  bg = { 0.035, 0.042, 0.070 }, rail = { 0.022, 0.028, 0.050 }, card = { 0.065, 0.078, 0.120 }, cardHi = { 0.110, 0.130, 0.195 },
  line = { 0.140, 0.165, 0.240 }, lineHi = { 0.290, 0.320, 0.430 }, accent = { 0.86, 0.60, 0.16 }, gold = { 1.00, 0.84, 0.45 },
}

function W:Print(...)
  local t = {}
  for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end
  DEFAULT_CHAT_FRAME:AddMessage("|cffffcc5cWargames Pally Power|r: " .. table.concat(t, " "))
end
local function safe(fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then geterrorhandler()(err) end
  return ok
end

local ev, handlers, bus = CreateFrame("Frame"), {}, {}
function W:On(event, fn)
  if not handlers[event] then handlers[event] = {}; ev:RegisterEvent(event) end
  table.insert(handlers[event], fn)
end
ev:SetScript("OnEvent", function(_, event, ...)
  if W.ready or event == "ADDON_LOADED" or event == "PLAYER_LOGIN" then for _, fn in ipairs(handlers[event]) do safe(fn, ...) end end
end)
function W:Listen(msg, fn) bus[msg] = bus[msg] or {}; table.insert(bus[msg], fn) end
function W:Fire(msg, ...) for _, fn in ipairs(bus[msg] or {}) do safe(fn, ...) end end

local timers, tf = {}, CreateFrame("Frame")
tf:Hide()
tf:SetScript("OnUpdate", function(self)
  local now = GetTime()
  for i = #timers, 1, -1 do
    local x = timers[i]
    if x.dead then table.remove(timers, i)
    elseif now >= x.t then
      if x.every then x.t = now + x.every else x.dead = true end
      safe(x.fn)
    end
  end
  if #timers == 0 then self:Hide() end
end)
function W:After(sec, fn, every)
  local x = { t = GetTime() + (sec or 0), fn = fn, every = every }
  timers[#timers + 1] = x
  tf:Show()
  return x
end
function W:Every(sec, fn) return self:After(sec, fn, sec) end

-- Mismos nombres que la 1.x: tus asignaciones y perfiles siguen ahí
W.DEFAULTS = {
  assign = {}, normal = {}, auras = {}, presets = {},
  smartBuffs = true, smartPets = true, skipExtra = false, freeAssign = false, waitForPeople = false,
  cheap = false,        -- en grupos de 5, bendiciones normales para no gastar símbolos
  bossAura = true, readyWarn = true, buy = 0,
  sets = { [1] = { seal = 0, aura = 0, rf = false, buffs = {} }, [2] = { seal = 0, aura = 0, rf = false, buffs = {} } },
  bar = { shown = true, locked = false, scale = 1, columns = 1, vertical = true, size = 38, gap = 4, showSolo = true, showParty = true,
    showSeal = true, showRF = true, showAura = true, showAuto = true, popout = true, timers = true, counts = true, flash = true, onlyMine = true,
    discreet = false, point = { "LEFT", "LEFT", 220, 80 } },
  keys = { auto1 = "", auto2 = "" }, alert = { sound = true, minutes = 3, symbols = 20 },
  win = { section = "ahora", scale = 1 }, minimap = { hide = false, angle = 210 }, letra = {},
}
local function merge(dst, src)
  for k, v in pairs(src) do
    if dst[k] == nil then
      if type(v) == "table" then dst[k] = {}; merge(dst[k], v) else dst[k] = v end
    elseif type(v) == "table" and type(dst[k]) == "table" then merge(dst[k], v) end
  end
end
W.onLoad, W.onLogin = {}, {}
function W:OnLoad(fn) table.insert(self.onLoad, fn) end
function W:OnLogin(fn) table.insert(self.onLogin, fn) end
W:On("ADDON_LOADED", function(name)
  if name ~= ADDON then return end
  WargamesPallyPowerDB = WargamesPallyPowerDB or {}
  merge(WargamesPallyPowerDB, W.DEFAULTS)
  W.db = WargamesPallyPowerDB
  for _, fn in ipairs(W.onLoad) do safe(fn) end
end)
W:On("PLAYER_LOGIN", function()
  W.player, W.isPaladin, W.ready = UnitName("player"), select(2, UnitClass("player")) == "PALADIN", true
  for _, fn in ipairs(W.onLogin) do safe(fn) end
end)

-------------------------------------------------------------------------------
-- Grupo y chat
-------------------------------------------------------------------------------
function W:InRaid() return GetNumRaidMembers() > 0 end
function W:InGroup() return GetNumRaidMembers() > 0 or GetNumPartyMembers() > 0 end
function W:Units()
  local t, n = {}, GetNumRaidMembers()
  if n > 0 then for i = 1, n do t[i] = "raid" .. i end return t end
  t[1] = "player"
  for i = 1, GetNumPartyMembers() do t[#t + 1] = "party" .. i end
  return t
end
function W:Channel()
  if select(2, IsInInstance()) == "pvp" then return "BATTLEGROUND" end
  if GetNumRaidMembers() > 0 then return "RAID" end
  if GetNumPartyMembers() > 0 then return "PARTY" end
end
function W:IsLeader(name)
  name = name or self.player
  local n = GetNumRaidMembers()
  if n > 0 then
    for i = 1, n do local rn, rank = GetRaidRosterInfo(i); if rn == name then return (rank or 0) > 0 end end
    return false
  end
  if name == self.player then return GetNumPartyMembers() == 0 or (IsPartyLeader() and true or false) end
  for i = 1, GetNumPartyMembers() do if UnitName("party" .. i) == name then return UnitIsPartyLeader("party" .. i) and true or false end end
  return false
end
function W:Colored(name, class)
  local c = class and RAID_CLASS_COLORS[class]
  return (c and ("|cff%02x%02x%02x"):format(c.r * 255, c.g * 255, c.b * 255) or "|cffffffff") .. (name or "?") .. "|r"
end
local out, busy = {}, false
local function pump()
  local m = table.remove(out, 1)
  if not m then busy = false return end
  SendChatMessage(m[1], m[2], nil, m[3])
  W:After(0.35, pump)
end
--- Al grupo o banda (o por susurro si hay destino). Sin grupo, solo lo ves tú.
function W:Say(msg, target)
  local chan = target and "WHISPER" or self:Channel()
  if not chan then self:Print(msg) return end
  out[#out + 1] = { msg:sub(1, 255), chan, target }
  if not busy then busy = true; pump() end
end
function W:Toast(t) if self.Window then self.Window:Toast(t) else self:Print(t) end end
function W:Refresh() if self.Window then self.Window:Refresh() end end

-------------------------------------------------------------------------------
-- Órdenes /wpp
-------------------------------------------------------------------------------
W.slash, W.help = {}, {}
function W:Slash(words, desc, fn)
  for w in words:gmatch("%S+") do self.slash[w] = fn end
  self.help[#self.help + 1] = { words:match("%S+"), desc }
end
SLASH_WARGAMESPP1, SLASH_WARGAMESPP2 = "/wpp", "/wargamespp"
SlashCmdList.WARGAMESPP = function(msg)
  local cmd, rest = (msg or ""):match("^%s*(%S+)%s*(.-)%s*$")
  if not cmd then W.Window:Toggle() return end
  local fn = W.slash[cmd:lower()]
  if fn then fn(rest) else W:Print("no conozco «" .. cmd .. "». Prueba /wpp ayuda.") end
end
W:Slash("ayuda help", "esta lista", function()
  for _, h in ipairs(W.help) do DEFAULT_CHAT_FRAME:AddMessage("  |cffffcc5c/wpp " .. h[1] .. "|r  " .. h[2]) end
end)
BINDING_HEADER_WARGAMESPP = "Wargames Pally Power"
BINDING_NAME_WARGAMESPP_TOGGLE = "Abrir o cerrar la ventana de bendiciones"
BINDING_NAME_WARGAMESPP_BAR = "Mostrar u ocultar la barra de bendiciones"
