--[[ Wargames Pally Power 2 - Core/Grupo.lua
     Quién hay, en qué clase de bendición cuenta y qué lleva puesto. Los bufos se leen solo cuando cambian
     (UNIT_AURA), no en cada repaso: así no pesa ni en bandas de 40.
       W.roster = { { unit, name, class (1-11), token, sub, pet, has = { [bendición] = { fin, duración, mayor } } } } ]]
local _, ns = ...
local W = ns.W
local D = W.Data

W.roster, W.byClass, W.byUnit = {}, {}, {}
local dirty = true
local nameToBless
local function readBuffs(e)
  if not nameToBless then
    nameToBless = {}
    for b = 1, D.NBLESS do
      local big, small = D.BlessName(b, true), D.BlessName(b, false)
      if small then nameToBless[small] = { b, false } end
      if big then nameToBless[big] = { b, true } end
    end
  end
  local has = {}
  for i = 1, 40 do
    local name, _, _, _, _, dur, exp = UnitBuff(e.unit, i)
    if not name then break end
    local x = nameToBless[name]
    if x then has[x[1]] = { exp or 0, dur or 0, x[2] } end
  end
  e.has, e.stale = has, nil
end
W:On("UNIT_AURA", function(unit) local e = W.byUnit[unit]; if e then e.stale = true; W.changed = true end end)

local function classOf(unit, pet)
  local _, c = UnitClass(unit)
  if not pet then return D.CLASS_ID[c] end
  -- una mascota recibe la bendición mayor de la clase que el juego le da
  return W.db.smartPets and D.CLASS_ID[c] or D.CLASS_ID.PET
end
function W:Scan()
  dirty = false
  wipe(self.roster); wipe(self.byUnit)
  for c = 1, D.NCLASS do self.byClass[c] = {} end
  local function add(unit, sub, pet)
    local name = UnitExists(unit) and UnitName(unit)
    if not name or (W.db.skipExtra and sub > 5) then return end
    local c = classOf(unit, pet)
    if not c then return end
    local e = { unit = unit, name = name, class = c, token = select(2, UnitClass(unit)), sub = sub, pet = pet, stale = true }
    self.roster[#self.roster + 1] = e
    self.byUnit[unit] = e
    table.insert(self.byClass[c], e)
  end
  local n = GetNumRaidMembers()
  if n > 0 then
    for i = 1, n do local _, _, sub = GetRaidRosterInfo(i); add("raid" .. i, sub or 1); add("raidpet" .. i, sub or 1, true) end
  else
    add("player", 1); add("pet", 1, true)
    for i = 1, GetNumPartyMembers() do add("party" .. i, 1); add("partypet" .. i, 1, true) end
  end
  -- paladines sin addon de bendiciones: también se les puede dar trabajo (y avisar por susurro)
  for _, e in ipairs(self.roster) do
    if not e.pet and e.token == "PALADIN" and not self.pals[e.name] then
      self.pals[e.name] = { bless = {}, auras = {}, noaddon = true }
      self.db.assign[e.name] = self.db.assign[e.name] or {}
    end
  end
  self:Fire("SCANNED")
end
function W:Roster() if dirty then self:Scan() end return self.roster end
local soon
local function rescan()
  dirty = true
  if soon then return end
  soon = true
  W:After(0.4, function() soon = nil; W:Roster() end)
end
W:Listen("ROSTER", rescan)
W:On("UNIT_PET", rescan)
W:On("PLAYER_ENTERING_WORLD", rescan)

function W:Here(e) return (e.pet or UnitIsConnected(e.unit)) and not UnitIsDeadOrGhost(e.unit) end
--- Segundos que le quedan de una bendición (nil = no la tiene), duración y si es la mayor.
function W:Left(e, b)
  if e.stale or not e.has then readBuffs(e) end
  local x = e.has[b]
  if not x then return end
  if x[1] == 0 then return 3600, 3600, x[3] end
  local left = x[1] - GetTime()
  if left <= 0 then return end
  return left, x[2], x[3]
end

--- Lo que un paladín le debe a un jugador: la excepción manda sobre lo de su clase.
function W:Owed(e, pal)
  pal = pal or self.player
  local n = self.db.normal[pal]
  local own = n and n[e.class] and n[e.class][e.name]
  if own and own > 0 then return own, true end
  local a = self.db.assign[pal]
  return a and a[e.class] or 0, false
end

--- Estado de una clase para mi trabajo: faltan, total, tiempo menor, ¿con excepciones?
function W:Status(c, pal)
  self:Roster()
  local miss, total, min, special = 0, 0, nil, false
  for _, e in ipairs(self.byClass[c] or {}) do
    local b, own = self:Owed(e, pal)
    if b > 0 and self:Here(e) then
      total = total + 1
      special = special or own
      local left = self:Left(e, b)
      if left then min = math.min(min or left, left) else miss = miss + 1 end
    end
  end
  return miss, total, min, special
end
--- Trabajo completo de un paladín: faltan, total, tiempo menor.
function W:Work(pal)
  local miss, total, min = 0, 0, nil
  for c = 1, D.NCLASS do
    local m, t, l = self:Status(c, pal)
    miss, total = miss + m, total + t
    if l then min = math.min(min or l, l) end
  end
  return miss, total, min
end
--- Lo que me falta a mí (sea paladín o no): { { bendición, paladín, segundos } }
function W:Mine()
  self:Roster()
  local e = self.byUnit.player
  for _, x in ipairs(self.roster) do if not x.pet and x.name == self.player then e = x end end
  local out = {}
  if not e then return out end
  for _, pal in ipairs(self:Paladins()) do
    local b = self:Owed(e, pal)
    if b > 0 then out[#out + 1] = { b = b, pal = pal, left = self:Left(e, b) } end
  end
  return out
end
