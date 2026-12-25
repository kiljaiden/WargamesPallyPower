--[[ Wargames Pally Power 2 - Core/Sync.lua
     Paladines del grupo y sincronía. Habla el protocolo PLPWR (el mismo que usa PallyPower), así que se entiende
     con los paladines que lleven el addon original y con los que lleven este:
       REQ · SELF · ASELF · ASSIGN · NASSIGN · MASSIGN · AASSIGN · SYMCOUNT · CLEAR · FREEASSIGN YES|NO
     Además manda «WPP <versión>» (el original lo ignora) para saber quién lleva Wargames Pally Power. ]]
local _, ns = ...
local W = ns.W
local D = W.Data

W.PREFIX = "PLPWR"
W.pals = {}        -- [nombre] = { bless = {[b]={rank,talent}}, auras = {[a]={rank,talent}}, symbols, free, wpp, seen }

local function db() return W.db end

-------------------------------------------------------------------------------
-- Lo que sé hacer yo
-------------------------------------------------------------------------------
local function rankOf(id)
  local name = GetSpellInfo(id)
  if not name then return end
  local known, rank = GetSpellInfo(name)        -- por nombre: solo si está en el libro
  if not known then return end
  return tonumber((rank or ""):match("(%d+)")) or 1
end
local function talent(t) if not t then return 0 end return select(5, GetTalentInfo(t[1], t[2])) or 0 end

function W:ScanSelf()
  if not self.isPaladin then return end
  local me = { bless = {}, auras = {}, free = db().freeAssign, wpp = self.version, seen = time() }
  for b = 1, D.NBLESS do
    local r = rankOf(D.BLESS[b][2]) or rankOf(D.BLESS[b][1])
    if r then me.bless[b] = { rank = r, talent = talent(D.TALENT_BLESS[b]) } end
  end
  for a = 1, D.NAURA do
    local r = rankOf(D.AURAS[a][1])
    if r then me.auras[a] = { rank = r, talent = talent(D.TALENT_AURA[a]) } end
  end
  me.symbols = GetItemCount(D.SYMBOL)
  self.pals[self.player] = me
  db().assign[self.player] = db().assign[self.player] or {}
end

-------------------------------------------------------------------------------
-- Enviar
-------------------------------------------------------------------------------
local queue, sending = {}, false
local function pump()
  local m = table.remove(queue, 1)
  if not m then sending = false return end
  SendAddonMessage(W.PREFIX, m[1], m[2])
  W:After(0.1, pump)
end
function W:Send(msg)
  local chan = self:Channel()
  if not chan then return end
  queue[#queue + 1] = { msg, chan }
  if not sending then sending = true; pump() end
end

local function digit(n) n = tonumber(n) or 0; return tostring(math.min(9, math.max(0, n))) end

function W:SendSelf()
  if not self.isPaladin or not self:InGroup() then return end
  self:ScanSelf()
  local me = self.pals[self.player]
  local s = ""
  for b = 1, D.NBLESS do
    local x = me.bless[b]
    s = s .. (x and (digit(x.rank) .. digit(x.talent)) or "nn")
  end
  s = s .. "@"
  local a = db().assign[self.player]
  for c = 1, D.NCLASS do local v = a[c]; s = s .. ((v and v > 0) and v or "n") end
  self:Send("SELF " .. s)
  local as = ""
  for i = 1, D.NAURA do
    local x = me.auras[i]
    as = as .. (x and ("%x%x"):format(math.min(15, x.rank), math.min(15, x.talent)) or "nn")
  end
  self:Send("ASELF " .. as .. "@" .. (db().auras[self.player] or 0))
  local list = {}
  for c, t in pairs(db().normal[self.player] or {}) do
    for tname, b in pairs(t) do list[#list + 1] = ("%s %d %s %d"):format(self.player, c, tname, b) end
  end
  for i = 1, #list, 5 do self:Send("NASSIGN " .. table.concat(list, "@", i, math.min(i + 4, #list))) end
  self:Send("SYMCOUNT " .. (me.symbols or 0))
  self:Send("FREEASSIGN " .. (db().freeAssign and "YES" or "NO"))
  self:Send("WPP " .. self.version)
end

function W:Request() self:Send("REQ") end

--- ¿Puedo cambiar las bendiciones de ese paladín?
function W:CanControl(pal)
  if pal == self.player then return true end
  if self:IsLeader() then return true end
  local p = self.pals[pal]
  return p and p.free and true or false
end

function W:SetAssign(pal, class, b)
  db().assign[pal] = db().assign[pal] or {}
  db().assign[pal][class] = b
  self:Send(("ASSIGN %s %d %d"):format(pal, class, b or 0))
  self:Fire("ASSIGN")
end
function W:SetAll(pal, b)
  db().assign[pal] = db().assign[pal] or {}
  for c = 1, D.NCLASS do db().assign[pal][c] = b end
  self:Send(("MASSIGN %s %d"):format(pal, b))
  self:Fire("ASSIGN")
end
function W:SetNormal(pal, class, target, b)
  db().normal[pal] = db().normal[pal] or {}
  db().normal[pal][class] = db().normal[pal][class] or {}
  db().normal[pal][class][target] = (b and b > 0) and b or nil
  self:Send(("NASSIGN %s %d %s %d"):format(pal, class, target, b or 0))
  if not next(db().normal[pal][class]) then db().normal[pal][class] = nil end
  self:Fire("ASSIGN")
end
function W:SetAura(pal, a)
  db().auras[pal] = a
  self:Send(("AASSIGN %s %d"):format(pal, a or 0))
  self:Fire("ASSIGN")
end
function W:ClearAll()
  for pal in pairs(db().assign) do if self:CanControl(pal) then wipe(db().assign[pal]) end end
  for pal in pairs(db().normal) do if self:CanControl(pal) then wipe(db().normal[pal]) end end
  for pal in pairs(db().auras) do if self:CanControl(pal) then db().auras[pal] = 0 end end
  self:Send("CLEAR")
  self:Fire("ASSIGN")
end

-------------------------------------------------------------------------------
-- Recibir
-------------------------------------------------------------------------------
local lastReq = {}
local function allowed(sender, target) return target == sender or W:IsLeader(sender) or db().freeAssign and target == W.player end

local function parse(sender, msg)
  local d = db()
  if msg == "REQ" then
    if GetTime() - (lastReq[sender] or 0) < 10 then return end
    lastReq[sender] = GetTime()
    W:SendSelf()
    return
  end
  local cmd, rest = msg:match("^(%S+)%s*(.*)$")
  if cmd == "SELF" then
    local nums, asg = rest:match("^([0-9n]*)@([0-9n]*)")
    local p = W.pals[sender] or {}
    W.pals[sender] = p
    p.bless, p.seen, p.noaddon = {}, time(), nil
    p.auras = p.auras or {}
    for b = 1, D.NBLESS do
      local r, t = (nums or ""):sub(b * 2 - 1, b * 2 - 1), (nums or ""):sub(b * 2, b * 2)
      if r ~= "n" and r ~= "" then p.bless[b] = { rank = tonumber(r) or 0, talent = tonumber(t) or 0 } end
    end
    d.assign[sender] = {}
    for c = 1, D.NCLASS do
      local v = (asg or ""):sub(c, c)
      d.assign[sender][c] = tonumber(v) or 0
    end
    d.normal[sender] = d.normal[sender] or {}
  elseif cmd == "ASELF" then
    local nums, a = rest:match("^([0-9a-fn]*)@([0-9n]*)")
    local p = W.pals[sender] or { bless = {} }
    W.pals[sender] = p
    p.auras = {}
    for i = 1, D.NAURA do
      local r, t = (nums or ""):sub(i * 2 - 1, i * 2 - 1), (nums or ""):sub(i * 2, i * 2)
      if r ~= "n" and r ~= "" then p.auras[i] = { rank = tonumber(r, 16) or 0, talent = tonumber(t, 16) or 0 } end
    end
    d.auras[sender] = tonumber(a) or 0
  elseif cmd == "ASSIGN" then
    local pal, c, b = rest:match("^(%S+) (%d+) (%d+)")
    if pal and allowed(sender, pal) then d.assign[pal] = d.assign[pal] or {}; d.assign[pal][tonumber(c)] = tonumber(b) end
  elseif cmd == "MASSIGN" then
    local pal, b = rest:match("^(%S+) (%d+)")
    if pal and allowed(sender, pal) then d.assign[pal] = d.assign[pal] or {}; for c = 1, D.NCLASS do d.assign[pal][c] = tonumber(b) end end
  elseif cmd == "NASSIGN" then
    for part in (rest .. "@"):gmatch("([^@]*)@") do
      local pal, c, tname, b = part:match("^(%S+) (%d+) (%S+) (%d+)")
      if pal and allowed(sender, pal) then
        c, b = tonumber(c), tonumber(b)
        d.normal[pal] = d.normal[pal] or {}
        d.normal[pal][c] = d.normal[pal][c] or {}
        d.normal[pal][c][tname] = b > 0 and b or nil
      end
    end
  elseif cmd == "AASSIGN" then
    local pal, a = rest:match("^(%S+) (%d+)")
    if pal and allowed(sender, pal) then d.auras[pal] = tonumber(a) end
  elseif cmd == "SYMCOUNT" then
    if W.pals[sender] then W.pals[sender].symbols = tonumber(rest) else W:Request() end
  elseif cmd == "FREEASSIGN" then
    if W.pals[sender] then W.pals[sender].free = rest == "YES" end
  elseif cmd == "CLEAR" then
    if W:IsLeader(sender) then
      for pal in pairs(d.assign) do wipe(d.assign[pal]) end
      for pal in pairs(d.normal) do wipe(d.normal[pal]) end
      for pal in pairs(d.auras) do d.auras[pal] = 0 end
    elseif d.assign[sender] then wipe(d.assign[sender]); d.auras[sender] = 0 end
  elseif cmd == "WPP" then
    W.pals[sender] = W.pals[sender] or { bless = {}, auras = {} }
    W.pals[sender].wpp = rest
    W.pals[sender].noaddon = nil
  end
  W:Fire("ASSIGN")
end

W.Parse = parse
W:On("CHAT_MSG_ADDON", function(prefix, msg, dist, sender)
  if prefix ~= W.PREFIX or sender == W.player then return end
  if dist ~= "RAID" and dist ~= "PARTY" and dist ~= "BATTLEGROUND" then return end
  parse(sender, msg)
end)

-------------------------------------------------------------------------------
-- Cuándo hablar
-------------------------------------------------------------------------------
local wasGroup
function W:InRoster() local t = {}; for _, u in ipairs(self:Units()) do local n = UnitName(u); if n then t[n] = true end end return t end
local function rosterChanged()
  local now, here = W:InGroup(), W:InRoster()
  for name in pairs(W.pals) do if name ~= W.player and not here[name] then W.pals[name] = nil end end
  if now and not wasGroup then W:After(2, function() W:SendSelf(); W:Request() end) end
  wasGroup = now
  W:Fire("ROSTER")
end
W:On("RAID_ROSTER_UPDATE", rosterChanged)
W:On("PARTY_MEMBERS_CHANGED", rosterChanged)
W:On("SPELLS_CHANGED", function() W:ScanSelf(); W:Fire("ASSIGN") end)
W:On("BAG_UPDATE", function()
  local me = W.pals[W.player]
  if not me then return end
  local n = GetItemCount(D.SYMBOL)
  if n == me.symbols then return end
  me.symbols = n
  -- comprar cien de golpe da muchos avisos seguidos: se manda uno solo
  if not W.symSoon then W.symSoon = true; W:After(2, function() W.symSoon = nil; if W:InGroup() then W:Send("SYMCOUNT " .. (me.symbols or 0)) end end) end
  W:Fire("SYMBOLS")
end)
W:OnLogin(function()
  W:ScanSelf()
  wasGroup = W:InGroup()
  if wasGroup then W:After(4, function() W:SendSelf(); W:Request() end) end
end)

-- Cada especialización guarda sus bendiciones, aura, sello y Furia recta
function W:Set() return db().sets[GetActiveTalentGroup() or 1] end
W:On("ACTIVE_TALENT_GROUP_CHANGED", function(new, old)
  if not W.isPaladin then return end
  new = new or GetActiveTalentGroup(); old = old or (new == 1 and 2 or 1)
  local d = db()
  local mine = d.assign[W.player] or {}
  if new ~= old then
    d.sets[old].buffs = {}
    for c = 1, D.NCLASS do d.sets[old].buffs[c] = mine[c] or 0 end
    d.sets[old].aura = d.auras[W.player] or 0
    local s = d.sets[new]
    if s.buffs and next(s.buffs) then for c = 1, D.NCLASS do mine[c] = s.buffs[c] or 0 end end
    if (s.aura or 0) > 0 then d.auras[W.player] = s.aura end
  end
  d.assign[W.player] = mine
  W:ScanSelf(); W:SendSelf(); W:Fire("ASSIGN")
end)

--- Paladines del grupo; yo, el primero.
function W:Paladins()
  local list = {}
  for name in pairs(self.pals) do list[#list + 1] = name end
  table.sort(list, function(a, b) if a == W.player then return b ~= a elseif b == W.player then return false end return a < b end)
  return list
end
