--[[ Wargames Pally Power 2 - Core/Reparto.lua
     El reparto. No va por una lista fija: prueba las combinaciones y se queda con la que más vale para la gente que hay,
     contando talentos, quién sabe Salvaguardia y que cada paladín repita bendición (menos botones que recordar).
     Después busca EXCEPCIONES: el tanque que quiere Salvaguardia, el paladín sanador que quiere Sabiduría...
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local W = ns.W
local D = W.Data

-------------------------------------------------------------------------------
-- Papel de cada jugador
-------------------------------------------------------------------------------
--- Con Dominion usa sus roles; si no, el del buscador de mazmorras; si no, la forma y el maná que tiene.
function W:Kind(e)
  if e.pet then return "pet" end
  local base = D.KIND[e.token] or "melee"
  local role
  local dom = WargamesDominion
  if dom and dom.Member and dom.db then
    local ok, m = pcall(dom.Member, dom, e.name)
    if ok and m and (dom.db.roles[dom:Key(e.name)] or dom:BandPlayer(e.name) or m.role ~= "D") then role = m.kind end
  end
  if not role and UnitGroupRolesAssigned then
    local t, h = UnitGroupRolesAssigned(e.unit)
    if t == true then role = "T" elseif h == true then role = "H" end
  end
  if not role and GetPartyAssignment and GetPartyAssignment("MAINTANK", e.unit) then role = "T" end
  if role == "T" then return e.token == "PALADIN" and "tankM" or "tank" end
  if e.token == "PALADIN" or e.token == "SHAMAN" or e.token == "DRUID" then
    if role == "H" then return "caster" end
    if e.token == "DRUID" then
      local p = UnitPowerType(e.unit)
      if p == 1 then return "tank" elseif p == 3 then return "hybrid" end
    end
    if role == "M" then return "hybrid" end
    -- sin saber el rol: quien lleva mucho maná lanza hechizos
    local mana = UnitPowerType(e.unit) == 0 and UnitManaMax(e.unit) or 0
    if mana > 0 and UnitLevel(e.unit) == 80 then return mana >= 15500 and "caster" or "hybrid" end
  end
  return base
end

-------------------------------------------------------------------------------
-- Reparto por clases (lógica pura: se prueba fuera del juego)
--   pals = { { name, bless = { [b] = { rank, talent } }, noaddon } } · values[c] = { v1, v2, v3, v4 }
--   devuelve { [nombre] = { [c] = b } } y { [nombre] = bendición principal }
-------------------------------------------------------------------------------
local function knows(p, b)
  if p.noaddon then return b ~= 4 and 0.96 or nil end           -- no sabemos si tiene el talento de Salvaguardia
  local x = p.bless[b]
  return x and (1 + 0.05 * (x.talent or 0) + 0.002 * (x.rank or 0)) or nil
end
W.Knows = knows

--- Mejor pareja paladín-bendición para unos valores. bonus(p, b) suma preferencia. Devuelve { [i] = b }.
function W.Match(pals, value, bonus)
  local best, bs, cur, used = {}, -1, {}, {}
  local function try(b, score)
    if b > D.NBLESS then
      if score > bs + 1e-6 then bs = score; best = {}; for i, x in pairs(cur) do best[i] = x end end
      return
    end
    try(b + 1, score)
    if (value[b] or 0) <= 0 then return end
    for i, p in ipairs(pals) do
      local k = not used[i] and knows(p, b)
      if k then
        used[i], cur[i] = true, b
        try(b + 1, score + value[b] * k + (bonus and bonus(i, b) or 0))
        used[i], cur[i] = nil, nil
      end
    end
  end
  try(1, 0)
  return best, bs
end

function W.Solve(pals, values)
  -- los que más saben primero; con más de cinco, el resto no aporta (solo hay cuatro bendiciones)
  local list = {}
  for _, p in ipairs(pals) do list[#list + 1] = p end
  local function skill(p) local s = 0; for b = 1, D.NBLESS do s = s + (knows(p, b) or 0) end return s end
  table.sort(list, function(a, b) local x, y = skill(a), skill(b); if x ~= y then return x > y end return a.name < b.name end)
  while #list > 5 do table.remove(list) end
  -- principal: la mejor pareja para el total de la banda
  local sum = { 0, 0, 0, 0 }
  for _, v in pairs(values) do for b = 1, D.NBLESS do sum[b] = sum[b] + v[b] end end
  local main = W.Match(list, sum)
  local assign, mains = {}, {}
  for _, p in ipairs(pals) do assign[p.name] = {}; for c = 1, D.NCLASS do assign[p.name][c] = 0 end end
  for c = 1, D.NCLASS do
    local m = W.Match(list, values[c], function(i, b) return main[i] == b and 6 or 0 end)
    for i, b in pairs(m) do assign[list[i].name][c] = b end
  end
  for i, b in pairs(main) do mains[list[i].name] = b end
  return assign, mains
end

--- Excepciones para la gente que hay: { { pal, class, name, from, to, kind } }
--   people = { { name, class, kind } } · assign = { [pal] = { [c] = b } }
function W.FindExceptions(people, assign, pals)
  local out = {}
  for _, e in ipairs(people) do
    local v, have, best = D.VALUE[e.kind], {}, nil
    for _, p in ipairs(pals) do local b = assign[p.name] and assign[p.name][e.class] or 0; if b > 0 then have[#have + 1] = { p = p, b = b } end end
    if v and #have > 0 then
      local list, now = {}, 0
      for i, h in ipairs(have) do list[i] = h.p; now = now + v[h.b] end
      -- la misma gente que ya le bendice, pero cada uno con lo que mejor le va; cambiar cuesta un poco
      best = W.Match(list, v, function(i, b) return have[i].b == b and 6 or 0 end)
      local new = 0
      for _, b in pairs(best) do new = new + v[b] end
      if new > now + 8 then
        for i, h in ipairs(have) do if best[i] and best[i] ~= h.b then out[#out + 1] = { pal = h.p.name, class = e.class, name = e.name, from = h.b, to = best[i], kind = e.kind } end end
      end
    end
  end
  return out
end

-------------------------------------------------------------------------------
-- En el juego
-------------------------------------------------------------------------------
--- Qué vale cada bendición para cada clase, según quién hay de verdad (media de sus papeles).
function W:ClassValues()
  self:Roster()
  local out = {}
  for c = 1, D.NCLASS do
    local v, n = { 0, 0, 0, 0 }, 0
    for _, e in ipairs(self.byClass[c] or {}) do
      -- en «clase guerrero» las mascotas opinan menos que las personas
      local k = D.VALUE[self:Kind(e)]
      local w = e.pet and 0.25 or 1
      for b = 1, 4 do v[b] = v[b] + k[b] * w end
      n = n + w
    end
    if n > 0 then for b = 1, 4 do v[b] = v[b] / n end else v = { unpack(D.VALUE[D.KIND[D.CLASSES[c]]]) } end
    if self.db.smartBuffs then for b in pairs(D.USELESS[D.CLASSES[c]] or {}) do v[b] = 0 end end
    out[c] = v
  end
  return out
end
local function controlled()
  local t = {}
  for _, name in ipairs(W:Paladins()) do if W:CanControl(name) then local p = W.pals[name]; t[#t + 1] = { name = name, bless = p.bless or {}, noaddon = p.noaddon, auras = p.auras or {} } end end
  return t
end

function W:AutoAssign(quiet)
  local pals = controlled()
  if #pals == 0 then self:Toast("No hay paladines a los que puedas dar trabajo.") return end
  if not self:IsLeader() and #self:Paladins() > 1 and not quiet then self:Toast("Reparto solo a los que te dejan: no eres líder ni ayudante.") end
  self:Keep()
  local assign = W.Solve(pals, self:ClassValues())
  for name, a in pairs(assign) do
    self.db.assign[name] = a
    self.db.normal[name] = self.db.normal[name] or {}
    for c, t in pairs(self.db.normal[name]) do for who in pairs(t) do self:Send(("NASSIGN %s %d %s 0"):format(name, c, who)) end end
    wipe(self.db.normal[name])
    for c = 1, D.NCLASS do self:Send(("ASSIGN %s %d %d"):format(name, c, a[c])) end
  end
  for _, x in ipairs(self:Exceptions()) do self:SetNormal(x.pal, x.class, x.name, x.to) end
  self:AutoAuras(pals)
  self:Fire("ASSIGN")
  if not quiet then self:Toast(("Repartido entre %d paladines."):format(#pals)) end
end

--- Auras: una distinta por paladín; primero quien la tiene mejorada.
function W:AutoAuras(pals)
  pals = pals or controlled()
  local free = {}
  for _, p in ipairs(pals) do free[p.name] = p end
  for _, a in ipairs(D.AURA_ORDER) do
    local best, bs = nil, -1
    for _, p in ipairs(pals) do
      if free[p.name] then
        local x = p.auras[a]
        local s = x and (x.rank or 0) + (x.talent or 0) * 3 or (p.noaddon and a <= 3 and 0 or -1)
        if s > bs then best, bs = p.name, s end
      end
    end
    if best then free[best] = nil; self:SetAura(best, a) end
    if not next(free) then return end
  end
end

--- Excepciones que convienen y aún no están puestas.
function W:Exceptions()
  self:Roster()
  local pals, people = controlled(), {}
  if #pals == 0 then return {} end
  for _, e in ipairs(self.roster) do if not e.pet then people[#people + 1] = { name = e.name, class = e.class, kind = self:Kind(e) } end end
  local out = {}
  for _, x in ipairs(W.FindExceptions(people, self.db.assign, pals)) do
    local n = self.db.normal[x.pal]
    local now = n and n[x.class] and n[x.class][x.name]
    if now ~= x.to then out[#out + 1] = x end
  end
  return out
end

-------------------------------------------------------------------------------
-- Deshacer y perfiles
-------------------------------------------------------------------------------
local function snapshot(d)
  local p = { assign = {}, auras = {}, normal = {} }
  for pal, t in pairs(d.assign) do
    p.assign[pal] = {}
    for c = 1, D.NCLASS do p.assign[pal][c] = t[c] or 0 end
    p.auras[pal] = d.auras[pal] or 0
  end
  for pal, t in pairs(d.normal) do for c, list in pairs(t) do for who, b in pairs(list) do
    p.normal[pal] = p.normal[pal] or {}; p.normal[pal][c] = p.normal[pal][c] or {}; p.normal[pal][c][who] = b
  end end end
  return p
end
function W:Keep() self.undo = snapshot(self.db) end
function W:Load(p)
  for pal, t in pairs(p.assign) do
    if self:CanControl(pal) then
      self.db.assign[pal] = {}
      for c = 1, D.NCLASS do self.db.assign[pal][c] = t[c] or 0; self:Send(("ASSIGN %s %d %d"):format(pal, c, t[c] or 0)) end
      for c, list in pairs(self.db.normal[pal] or {}) do for who in pairs(list) do self:Send(("NASSIGN %s %d %s 0"):format(pal, c, who)) end end
      self.db.normal[pal] = {}
      for c, list in pairs(p.normal and p.normal[pal] or {}) do for who, b in pairs(list) do self:SetNormal(pal, c, who, b) end end
      if p.auras[pal] then self:SetAura(pal, p.auras[pal]) end
    end
  end
  self:Fire("ASSIGN")
end
function W:Undo() if self.undo then local p = self.undo; self:Keep(); self:Load(p); self:Toast("Deshecho. Otra vez para volver.") else self:Toast("No hay nada que deshacer.") end end
function W:SavePreset(name) self.db.presets[name] = snapshot(self.db); self:Refresh() end
--- Carga un perfil aunque hayan venido otros paladines: quien falta cede su sitio a uno nuevo.
function W.Adapt(preset, present)
  local here, gone, new, map = {}, {}, {}, {}
  for _, n in ipairs(present) do here[n] = true end
  for pal in pairs(preset.assign) do if here[pal] then map[pal] = pal else gone[#gone + 1] = pal end end
  for _, n in ipairs(present) do if not preset.assign[n] then new[#new + 1] = n end end
  table.sort(gone)
  for i, pal in ipairs(gone) do map[pal] = new[i] end
  local out = { assign = {}, auras = {}, normal = {} }
  for from, to in pairs(map) do out.assign[to] = preset.assign[from]; out.auras[to] = preset.auras and preset.auras[from]; out.normal[to] = preset.normal and preset.normal[from] end
  return out, math.min(#gone, #new), math.max(0, #gone - #new)
end
function W:LoadPreset(name)
  local p = self.db.presets[name]
  if not p then return end
  self:Keep()
  local out, swapped, lost = W.Adapt(p, self:Paladins())
  self:Load(out)
  self:Toast("Perfil cargado: " .. name .. (swapped > 0 and (" · " .. swapped .. " sustituidos") or "") .. (lost > 0 and (" · faltan " .. lost .. " paladines") or ""))
end

-------------------------------------------------------------------------------
-- Resumen, avisos y problemas
-------------------------------------------------------------------------------
function W:Summary(pal)
  local by, parts, a = {}, {}, self.db.assign[pal] or {}
  for c = 1, D.NCLASS do local b = a[c]; if b and b > 0 then by[b] = by[b] or {}; table.insert(by[b], D.ClassName(c)) end end
  for b = 1, D.NBLESS do if by[b] then parts[#parts + 1] = D.BLESS[b][3] .. " a " .. (#by[b] >= 9 and "todos" or table.concat(by[b], ", ")) end end
  local ex = {}
  for _, t in pairs(self.db.normal[pal] or {}) do for who, b in pairs(t) do ex[#ex + 1] = who .. " " .. D.BLESS[b][3] end end
  table.sort(ex)
  if #ex > 0 then parts[#parts + 1] = "aparte: " .. table.concat(ex, ", ") end
  local au = self.db.auras[pal]
  if au and au > 0 then parts[#parts + 1] = "aura " .. D.AURAS[au][2] end
  return table.concat(parts, " · ")
end
function W:Report()
  local n = 0
  for _, pal in ipairs(self:Paladins()) do local s = self:Summary(pal); if s ~= "" then n = n + 1; self:Say((n == 1 and "BENDICIONES · " or "") .. pal .. ": " .. s) end end
  if n == 0 then self:Toast("Todavía no hay nada repartido.") end
end
--- Susurra su trabajo a los demás paladines (onlyMissing: solo a quien le falta gente por bendecir).
function W:Remind(onlyMissing, one)
  local n = 0
  for _, pal in ipairs(one and { one } or self:Paladins()) do
    if pal ~= self.player then
      local s = self:Summary(pal)
      local miss = self:Work(pal)
      if s ~= "" and (not onlyMissing or miss > 0) then
        self:Say(miss > 0 and onlyMissing and ("Te faltan %d por bendecir. Te toca: %s"):format(miss, s) or ("Bendiciones. Te toca: " .. s), pal); n = n + 1
      end
    end
  end
  self:Toast(n > 0 and (n .. " paladines avisados por susurro.") or "No hay a quién avisar.")
end

--- { texto, arreglo } con arreglo = función o nil
function W:Problems()
  local out, pals = {}, self:Paladins()
  if #pals == 0 then return out end
  self:Roster()
  local any = false
  for _, p in ipairs(pals) do for c = 1, D.NCLASS do if ((self.db.assign[p] or {})[c] or 0) > 0 then any = true end end end
  if not any then return { { "Todavía no hay nada repartido.", function() W:AutoAssign() end } } end
  for c = 1, D.NCLASS do
    local seen, n = {}, #(self.byClass[c] or {})
    if n > 0 then
      for _, pal in ipairs(pals) do
        local b = (self.db.assign[pal] or {})[c] or 0
        if b > 0 then
          if seen[b] then out[#out + 1] = { ("%s: %s la dan %s y %s"):format(D.ClassName(c), D.BLESS[b][3], seen[b], pal) } end
          seen[b] = pal
          local cls = D.CLASSES[c]
          if self.db.smartBuffs and D.USELESS[cls] and D.USELESS[cls][b] then out[#out + 1] = { ("%s: %s no les sirve"):format(D.ClassName(c), D.BLESS[b][3]) } end
        end
      end
      if not seen[3] then out[#out + 1] = { D.ClassName(c) .. ": nadie les da Reyes" } end
    end
  end
  local ex = self:Exceptions()
  if #ex > 0 then out[#out + 1] = { ("%d jugadores irían mejor con otra bendición"):format(#ex), function() for _, x in ipairs(ex) do W:SetNormal(x.pal, x.class, x.name, x.to) end end } end
  local used = {}
  for _, pal in ipairs(pals) do
    local p, a = self.pals[pal], self.db.auras[pal] or 0
    if a > 0 and used[a] then out[#out + 1] = { ("Aura %s repetida: %s y %s"):format(D.AURAS[a][2], used[a], pal), function() W:AutoAuras() end } end
    if a > 0 then used[a] = pal end
    if p.symbols and not p.noaddon and p.symbols < (self.db.alert.symbols or 20) then out[#out + 1] = { ("%s: solo %d Símbolos de reyes"):format(pal, p.symbols) } end
  end
  return out
end

-------------------------------------------------------------------------------
-- Ayudas: aura para el jefe, repaso con «¿Listos?» y símbolos en el vendedor
-------------------------------------------------------------------------------
local told
W:On("PLAYER_TARGET_CHANGED", function()
  if not W.db.bossAura or not W.isPaladin or not UnitExists("target") or UnitIsPlayer("target") or UnitIsDead("target") then return end
  local a = D.BOSS_AURA[tonumber((UnitGUID("target") or ""):sub(9, 12), 16) or 0]
  if not a or told == UnitGUID("target") then return end
  told = UnitGUID("target")
  for _, pal in ipairs(W:Paladins()) do if W.db.auras[pal] == a then return end end
  W.hintAura = a
  W:Print(("contra %s viene bien el aura de %s y no la lleva nadie. |cffffcc5c/wpp aura|r para ponértela."):format(UnitName("target"), D.AURAS[a][2]))
end)
W:Slash("aura", "te asigna el aura recomendada para el último jefe", function()
  if W.hintAura and W.isPaladin then W:SetAura(W.player, W.hintAura) else W:Print("no hay ninguna aura recomendada ahora.") end
end)
W:On("READY_CHECK", function()
  if not W.db.readyWarn or not W.isPaladin or not W:InGroup() then return end
  local miss, _, min = W:Work(W.player)
  if miss > 0 then
    RaidNotice_AddMessage(RaidWarningFrame, ("Te faltan %d por bendecir"):format(miss), ChatTypeInfo.RAID_WARNING)
    if W.db.alert.sound then PlaySound("RaidWarning") end
  elseif min and min < 420 then W:Print(("tus bendiciones se acaban en %d min: mejor renovarlas antes del jefe."):format(math.ceil(min / 60))) end
end)
W:On("MERCHANT_SHOW", function()
  local want = W.isPaladin and W.db.buy or 0
  if want <= 0 then return end
  local need = want - GetItemCount(D.SYMBOL)
  if need <= 0 then return end
  for i = 1, GetMerchantNumItems() do
    if tonumber((GetMerchantItemLink(i) or ""):match("item:(%d+)")) == D.SYMBOL then
      local _, _, price, per = GetMerchantItemInfo(i)
      per = math.max(1, per or 1)
      local lots = math.min(math.ceil(need / per), price > 0 and math.floor(GetMoney() / price) or 0)
      local max = math.max(1, math.floor((GetMerchantItemMaxStack(i) or per) / per))
      local left = lots
      while left > 0 do local n = math.min(left, max); BuyMerchantItem(i, n * (per > 1 and per or 1)); left = left - n end
      if lots > 0 then W:Print(("comprados %d Símbolos de reyes."):format(lots * per)) end
      return
    end
  end
end)
W:Slash("repartir auto", "reparte bendiciones y auras", function() W:AutoAssign() end)
W:Slash("informe", "dice el reparto en la banda", function() W:Report() end)
W:Slash("avisar", "susurra a cada paladín lo que le toca", function() W:Remind() end)
W:Slash("deshacer", "vuelve al reparto anterior", function() W:Undo() end)
