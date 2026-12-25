--[[ Wargames Pally Power 2 - UI/Barra.lua
     La barra del paladín, con botones seguros del juego:
       · Automático: clic = la bendición que más falta; clic derecho = las excepciones. Con atajos de teclado.
       · Sello, Furia recta y aura, que se encienden si no los llevas.
       · Una casilla por clase: clic = mayor a la clase, clic derecho = normal a quien le falte.
       · Al pasar el ratón: los jugadores de esa clase y su tiempo.
     El juego solo deja cambiar los botones fuera de combate; al entrar en combate quedan preparados con lo tuyo.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local W, UI = ns.W, ns.UI
local D, C = W.Data, UI.C
local Bar = {}
W.Bar = Bar
local f, pending
local tiles, special, pop = {}, {}, { btns = {} }
local function cfg() return W.db.bar end
local function mine(c) return (W.db.assign[W.player] or {})[c] or 0 end
local function reach(e, spell) return spell and W:Here(e) and IsSpellInRange(spell, e.unit) == 1 end

-------------------------------------------------------------------------------
-- A quién le toca
-------------------------------------------------------------------------------
--- ¿Gasto símbolos? No si no me quedan, o si el ajuste de ahorro está puesto y somos un grupo pequeño.
local function useGreater(b)
  if not D.BlessName(b, true) or not GetSpellInfo(D.BlessName(b, true)) then return false end
  if GetItemCount(D.SYMBOL) == 0 then return false end
  return not (W.db.cheap and not W:InRaid())
end
local function greaterFor(c)
  local b = mine(c)
  if b == 0 then return end
  local big = useGreater(b)
  local spell = D.BlessName(b, big)
  local best, min
  for _, e in ipairs(W.byClass[c] or {}) do
    local _, own = W:Owed(e)
    if not own and reach(e, spell) then
      local left = W:Left(e, b) or 0
      if not min or left < min then best, min = e, left end
    end
  end
  -- si toda la clase son excepciones, la mayor se la quitaría: no se lanza
  if best then return best.unit, spell, min, big end
end
local function normalFor(c)
  local best, bs, min
  for _, e in ipairs(W.byClass[c] or {}) do
    local b, own = W:Owed(e)
    local spell = b > 0 and D.BlessName(b, false)
    if spell and reach(e, spell) then
      local left = W:Left(e, b) or 0
      if left < 300 and (not min or left < min or (own and min > 0)) then best, bs, min = e, spell, left end
    end
  end
  if best then return best.unit, bs, min end
end

local recent = {}
--- La siguiente bendición que conviene lanzar. exceptions: solo las individuales.
function Bar:Pick(exceptions)
  W:Roster()
  local bu, bs, bt, key
  local function offer(unit, spell, left, k)
    local t = left + ((recent[k] and GetTime() - recent[k] < 4) and 5000 or 0)
    if not bt or t < bt then bu, bs, bt, key = unit, spell, t, k end
  end
  if not exceptions then
    for c = 1, D.NCLASS do
      local u, s, left, big = greaterFor(c)
      if u and left < (big and D.GREATER_TIME - 300 or D.NORMAL_TIME - 120) then
        local ready = true
        if W.db.waitForPeople and big then
          for _, e in ipairs(W.byClass[c]) do if not e.pet and UnitIsConnected(e.unit) and not reach(e, s) then ready = false end end
        end
        if ready then offer(u, s, left, c) end
      end
    end
  end
  -- las excepciones, después de las mayores: si no, la mayor las borraría
  if exceptions or not bu then
    for _, e in ipairs(W.roster) do
      local b, own = W:Owed(e)
      if own then
        local s = D.BlessName(b, false)
        local left = W:Left(e, b) or 0
        if left < D.NORMAL_TIME - 120 and reach(e, s) then offer(e.unit, s, left, e.name) end
      end
    end
  end
  if key then recent[key] = GetTime() end
  return bu, bs
end

-------------------------------------------------------------------------------
-- Casillas
-------------------------------------------------------------------------------
local function tile(name, label)
  local b = CreateFrame("Button", name, f, "SecureActionButtonTemplate")
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.bg = UI.Tex(b, "BACKGROUND", C.bg, 0.92); b.bg:SetAllPoints()
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetPoint("TOPLEFT", 3, -3); b.icon:SetPoint("BOTTOMLEFT", 3, 5)
  b.glow = UI.Tex(b, "BORDER", C.accent, 0.3); b.glow:SetAllPoints(); b.glow:SetBlendMode("ADD"); b.glow:Hide()
  b.edge = UI.Border(b, C.line)
  local top = CreateFrame("Frame", nil, b); top:SetAllPoints()
  b.bless = top:CreateTexture(nil, "ARTWORK"); b.bless:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.count = UI.Text(top, 12, C.text, "OUTLINE"); b.time = UI.Text(top, 10, C.dim, "OUTLINE")
  b.label = UI.Line(top, 11); b.label:SetText(label)
  b.dur = UI.Tex(top, "ARTWORK", C.good); if ns.Letra and ns.Letra.Barra then ns.Letra:Barra(b.dur) end; b.dur:SetHeight(2); b.dur:SetPoint("BOTTOMLEFT", 2, 2)
  b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetTexture(UI.WHITE); b.hl:SetAllPoints(); b.hl:SetVertexColor(1, 0.9, 0.6, 0.12)
  return b
end
local function layout(b, s, wide)
  b.w = wide and math.floor(s * 2.7) or s
  b:SetWidth(b.w); b:SetHeight(s); b.icon:SetWidth(s - 8)
  b.bless:SetWidth(s * 0.42); b.bless:SetHeight(s * 0.42); b.bless:ClearAllPoints(); b.bless:SetPoint("TOPRIGHT", b.icon, "TOPRIGHT", 3, 2)
  b.count:ClearAllPoints(); b.time:ClearAllPoints(); b.label:ClearAllPoints(); UI.Shown(b.label, wide)
  if wide then
    b.label:SetPoint("TOPLEFT", s, -4); b.label:SetPoint("RIGHT", -4, 0)
    b.count:SetPoint("BOTTOMLEFT", s, 6); b.time:SetPoint("BOTTOMRIGHT", -5, 6)
  else b.count:SetPoint("BOTTOMRIGHT", -3, 6); b.time:SetPoint("BOTTOMLEFT", 3, 6) end
  b.count:SetFont(UI.FONT, math.max(9, math.floor(s * 0.31)), "OUTLINE"); b.time:SetFont(UI.FONT, math.max(8, math.floor(s * 0.26)), "OUTLINE")
end
--- state: "ok", "some", "bad", "off"
local function paint(b, state, frac, count, time)
  local k = state == "ok" and C.good or state == "some" and C.warn or state == "bad" and C.bad or C.line
  b.edge:Color(k, state == "off" and 0.6 or 1)
  b.bg:SetVertexColor(C.bg[1] + k[1] * 0.12, C.bg[2] + k[2] * 0.12, C.bg[3] + k[3] * 0.12, 0.92)
  b.count:SetText(cfg().counts and count or ""); b.time:SetText(cfg().timers and time or "")
  UI.Shown(b.dur, (frac or 0) > 0); b.dur:SetWidth(math.max(1, (b.w or 38) * math.min(1, frac or 0) - 4)); b.dur:SetVertexColor(k[1], k[2], k[3], 1)
  local warn = cfg().flash and (state == "bad" or state == "some") and not InCombatLockdown()
  UI.Shown(b.glow, warn)
  if warn then b.glow:SetVertexColor(k[1], k[2], k[3], 0.10 + 0.14 * math.abs(math.sin(GetTime() * 2.5))) end
  -- modo discreto: lo que está bien casi no se ve
  b:SetAlpha(cfg().discreet and (state == "ok" or state == "off") and not MouseIsOver(b) and 0.25 or 1)
end

local function prepare(c)
  local b = tiles[c]
  local u1, s1 = greaterFor(c)
  local u2, s2 = normalFor(c)
  b:SetAttribute("unit1", u1); b:SetAttribute("spell1", s1); b:SetAttribute("unit2", u2); b:SetAttribute("spell2", s2)
end

local function build()
  f = CreateFrame("Frame", "WargamesPP_Barra", UIParent)
  f:SetClampedToScreen(true); f:SetMovable(true); f:SetFrameStrata("MEDIUM"); f:Hide()
  local h = CreateFrame("Button", nil, f)
  h:SetHeight(18); h:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, 3); h:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", 0, 3)
  h.bg = UI.Tex(h, "BACKGROUND", C.rail, 0.9); h.bg:SetAllPoints()
  h.ln = UI.Tex(h, "BORDER", C.accent); h.ln:SetHeight(1); h.ln:SetPoint("BOTTOMLEFT"); h.ln:SetPoint("BOTTOMRIGHT")
  h.logo = h:CreateTexture(nil, "ARTWORK"); h.logo:SetTexture(W.MEDIA .. "LogoIcono"); h.logo:SetWidth(16); h.logo:SetHeight(16); h.logo:SetPoint("LEFT", 1, 0)
  h.t = UI.Line(h, 10, C.gold); h.t:SetPoint("LEFT", 20, 0); h.t:SetPoint("RIGHT", -2, 0)
  h:RegisterForClicks("LeftButtonUp", "RightButtonUp"); h:RegisterForDrag("LeftButton")
  h:SetScript("OnDragStart", function() if not cfg().locked and not InCombatLockdown() then f:StartMoving() end end)
  h:SetScript("OnDragStop", function()
    f:StopMovingOrSizing()
    local p, _, rp, x, y = f:GetPoint(); cfg().point = { p, rp, math.floor(x + 0.5), math.floor(y + 0.5) }
  end)
  h:SetScript("OnClick", function(_, m) if m == "RightButton" then cfg().locked = not cfg().locked; W:Print(cfg().locked and "barra fijada." or "barra suelta: arrástrala.") else W.Window:Toggle() end end)
  UI.Tip(h, "Wargames Pally Power", "Clic: abrir la ventana", "Clic derecho: fijar o soltar", "Arrastra para moverla")
  f.h = h

  local a = tile("WargamesPP_Auto", "Automático"); special.auto = a
  a:SetAttribute("type", "spell"); a.icon:SetTexture(W.MEDIA .. "LogoIcono")
  a:SetScript("PreClick", function(s, m)
    if InCombatLockdown() then return end
    local u, sp = Bar:Pick(m == "RightButton"); s:SetAttribute("unit", u); s:SetAttribute("spell", sp)
  end)
  a:SetScript("PostClick", function(s) if not InCombatLockdown() then s:SetAttribute("unit", nil); s:SetAttribute("spell", nil) end end)
  UI.Tip(a, "Bendición automática", "Clic: lanza la que más falta. Repite hasta que se ponga verde.", "Clic derecho: solo las excepciones (bendiciones sueltas).", "Puedes ponerle una tecla en «Mi barra».")
  for key, label in pairs({ seal = "Sello", rf = "Furia recta", aura = "Aura" }) do
    local b = tile("WargamesPP_" .. key, label); special[key] = b
    b:SetAttribute("type", "spell"); b:SetAttribute("unit", "player"); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    UI.Tip(b, label, function(s) return s.spell and ("Clic: " .. s.spell) or "Elige cuál en «Mi barra»." end)
  end
  for c = 1, D.NCLASS do
    local b = tile("WargamesPP_Clase" .. c, D.ClassName(c)); tiles[c] = b
    b.class = c; b:SetAttribute("type1", "spell"); b:SetAttribute("type2", "spell"); D.ClassIcon(b.icon, c)
    b:SetScript("PreClick", function() if not InCombatLockdown() then W:Roster(); prepare(c) end end)
    b.tipAnchor = "ANCHOR_LEFT"
    UI.Tip(b, D.ClassName(c), function() local x = mine(c); return x > 0 and ("Les das " .. D.BLESS[x][3]) or "No les das nada, salvo excepciones" end, "Clic: a toda la clase. Clic derecho: a quien le falte.")
    b:HookScript("OnEnter", function(s) Bar:ShowPop(s) end)
  end
  local p = CreateFrame("Frame", "WargamesPP_Jugadores", f); pop.frame = p
  p:SetFrameStrata("HIGH"); p:SetWidth(170); p:Hide()
  p.bg = UI.Tex(p, "BACKGROUND", C.rail, 0.95); p.bg:SetAllPoints(); UI.Border(p, C.lineHi)
  for i = 1, 12 do
    local b = CreateFrame("Button", "WargamesPP_Jugador" .. i, p, "SecureActionButtonTemplate"); pop.btns[i] = b
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp"); b:SetWidth(162); b:SetHeight(19); b:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 20)
    b.bar = UI.Tex(b, "BACKGROUND", C.good, 0.35); if ns.Letra and ns.Letra.Barra then ns.Letra:Barra(b.bar) end; b.bar:SetPoint("TOPLEFT"); b.bar:SetPoint("BOTTOMLEFT")
    b.ic = UI.Icon(b, 15); b.ic:SetPoint("LEFT", 2, 0)
    b.n = UI.Line(b, 11); b.n:SetPoint("LEFT", 21, 0); b.n:SetPoint("RIGHT", -44, 0); b.t = UI.Line(b, 11); b.t:SetPoint("RIGHT", -4, 0)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetTexture(UI.WHITE); b.hl:SetAllPoints(); b.hl:SetVertexColor(1, 0.9, 0.6, 0.15)
    b:SetAttribute("type1", "spell"); b:SetAttribute("type2", "spell")
  end
  p:SetScript("OnUpdate", function(s, el)
    s.e = (s.e or 0) + el
    if s.e < 0.15 then return end
    s.e = 0
    if not InCombatLockdown() and not (MouseIsOver(s) or (s.owner and MouseIsOver(s.owner))) then s:Hide() else Bar:PaintPop() end
  end)
  f:SetScript("OnUpdate", function(s, el) s.e = (s.e or 0) + el; if s.e >= 0.25 then s.e = 0; Bar:Update() end end)
end

function Bar:ShowPop(t)
  if InCombatLockdown() or not cfg().popout then return end
  local n = 0
  for _, e in ipairs(W.byClass[t.class] or {}) do
    if n >= #pop.btns then break end
    n = n + 1
    local b, x = pop.btns[n], W:Owed(e)
    b.e = e
    b:SetAttribute("unit", e.unit); b:SetAttribute("spell1", x > 0 and D.BlessName(x, false) or nil); b:SetAttribute("spell2", x > 0 and D.BlessName(x, true) or nil)
    b:Show()
  end
  for i = n + 1, #pop.btns do pop.btns[i]:Hide() end
  local p = pop.frame
  if n == 0 then p:Hide() return end
  p:SetHeight(n * 20 + 7); p:ClearAllPoints()
  -- hacia el lado que tenga sitio
  if (t:GetCenter() or 0) * t:GetEffectiveScale() > UIParent:GetWidth() * UIParent:GetEffectiveScale() / 2 then p:SetPoint("TOPRIGHT", t, "TOPLEFT", -2, 0) else p:SetPoint("TOPLEFT", t, "TOPRIGHT", 2, 0) end
  p.owner = t; p:Show(); self:PaintPop()
end
function Bar:PaintPop()
  for _, b in ipairs(pop.btns) do
    local e = b:IsShown() and b.e
    if e then
      local x, own = W:Owed(e)
      b.ic:SetTexture(D.BlessIcon(x, false)); UI.Shown(b.ic, x > 0)
      b.n:SetText(W:Colored(e.name, e.token) .. (own and " *" or ""))
      local left, dur = nil, nil
      if x > 0 then left, dur = W:Left(e, x) end
      b.t:SetText(not W:Here(e) and "|cff888888no|r" or x == 0 and "" or left and UI.Clock(left) or "|cffff5c57falta|r")
      b.bar:SetWidth(math.max(1, 162 * (left and dur and dur > 0 and math.min(1, left / dur) or 0))); b.bar:SetAlpha(left and 0.35 or 0)
    end
  end
end

-------------------------------------------------------------------------------
-- Forma (fuera de combate) y estado (siempre)
-------------------------------------------------------------------------------
function Bar:Wanted()
  local d = cfg()
  if not W.isPaladin or not d.shown then return false end
  return W:InRaid() or (W:InGroup() and d.showParty) or (not W:InGroup() and d.showSolo) or false
end
function Bar:Refresh()
  if not W.ready then return end
  if InCombatLockdown() then pending = true return end
  if not f then if not self:Wanted() then return end build() end
  if not self:Wanted() then f:Hide(); self:Keys() return end
  local d, list = cfg(), {}
  W:Roster()
  f:SetScale(d.scale or 1); f:ClearAllPoints(); f:SetPoint(d.point[1], UIParent, d.point[2], d.point[3], d.point[4])
  for _, k in ipairs({ { "auto", d.showAuto }, { "seal", d.showSeal }, { "rf", d.showRF }, { "aura", d.showAura } }) do special[k[1]]:Hide(); if k[2] then list[#list + 1] = special[k[1]] end end
  for c = 1, D.NCLASS do
    local any = mine(c) > 0
    if not any then for _, e in ipairs(W.byClass[c] or {}) do if select(2, W:Owed(e)) then any = true end end end
    tiles[c]:Hide()
    if #(W.byClass[c] or {}) > 0 and (any or not d.onlyMine) then list[#list + 1] = tiles[c] end
  end
  local s, gap, cols = d.size or 38, d.gap or 4, math.max(1, d.columns or 1)
  local wide = d.vertical and cols == 1
  local per = math.max(1, math.ceil(#list / cols))
  local bw = wide and math.floor(s * 2.7) or s
  for i, b in ipairs(list) do
    layout(b, s, wide)
    local x, y = math.floor((i - 1) / per), (i - 1) % per
    if not d.vertical then x, y = y, x end
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", x * (bw + gap), -y * (s + gap)); b:Show()
  end
  local nx, ny = d.vertical and cols or per, d.vertical and per or cols
  f:SetWidth(math.max(20, nx * (bw + gap) - gap)); f:SetHeight(math.max(20, ny * (s + gap) - gap))
  local set, aura = W:Set(), W.db.auras[W.player] or 0
  local function own(key, spell, icon) local b = special[key]; b.spell = spell; b:SetAttribute("spell", spell); b.icon:SetTexture(icon) end
  own("seal", (set.seal or 0) > 0 and D.SealName(set.seal) or nil, D.SealIcon(set.seal or 0))
  own("rf", set.rf and GetSpellInfo(D.RF) or nil, select(3, GetSpellInfo(D.RF)))
  own("aura", aura > 0 and D.AuraName(aura) or nil, D.AuraIcon(aura))
  self:Keys(); f:Show(); self:Update()
end

local warned = {}
function Bar:Update()
  if not f or not f:IsShown() then return end
  local need, limit = 0, (W.db.alert.minutes or 3) * 60
  for c, b in pairs(tiles) do
    if b:IsShown() then
      local x = mine(c)
      UI.Shown(b.bless, x > 0); if x > 0 then b.bless:SetTexture(D.BlessIcon(x, true)) end
      local miss, total, min = W:Status(c)
      need = need + miss
      if total == 0 then paint(b, "off")
      else
        local low = min and min < limit
        paint(b, miss == total and "bad" or (miss > 0 or low) and "some" or "ok", min and min / D.GREATER_TIME or 0, miss > 0 and (miss .. "/" .. total) or "", min and UI.Clock(min) or "")
        if low and miss == 0 and not warned[c] and not InCombatLockdown() then
          warned[c] = true
          W:Print(("a %s se le acaba tu bendición en %s."):format(D.ClassName(c), UI.Clock(min)))
          if W.db.alert.sound then PlaySound("RaidWarning") end
        elseif not low then warned[c] = nil end
      end
    end
  end
  for _, k in ipairs({ "seal", "rf", "aura" }) do
    local b = special[k]
    if b:IsShown() then
      if not b.spell then paint(b, "off")
      else
        local n, _, _, _, _, dur, exp = UnitBuff("player", b.spell)
        local left = n and exp and exp > 0 and exp - GetTime() or nil
        paint(b, n and "ok" or "bad", left and dur > 0 and left / dur or 0, "", left and UI.Clock(left) or "")
      end
    end
  end
  if special.auto:IsShown() then paint(special.auto, need > 0 and "some" or "ok", 0, need > 0 and need or "") end
  f.h.t:SetText(need > 0 and ("Faltan " .. need) or "Todo al día")
  local k = need > 0 and C.warn or C.good; f.h.t:SetTextColor(k[1], k[2], k[3])
end

function Bar:Keys()
  if InCombatLockdown() or not f then return end
  ClearOverrideBindings(f)
  local k = W.db.keys
  if not self:Wanted() then return end
  if (k.auto1 or "") ~= "" then SetOverrideBindingClick(f, false, k.auto1, "WargamesPP_Auto", "LeftButton") end
  if (k.auto2 or "") ~= "" then SetOverrideBindingClick(f, false, k.auto2, "WargamesPP_Auto", "RightButton") end
end
function Bar:Toggle() cfg().shown = not cfg().shown; self:Refresh(); W:Refresh() end

W:On("PLAYER_REGEN_DISABLED", function()
  if not f or not f:IsShown() then return end
  if pop.frame then pop.frame:Hide() end
  for c, b in pairs(tiles) do if b:IsShown() then prepare(c) end end       -- justo antes de que el juego los bloquee
  local u, s = Bar:Pick(); special.auto:SetAttribute("unit", u); special.auto:SetAttribute("spell", s)
end)
W:On("PLAYER_REGEN_ENABLED", function()
  if special.auto then special.auto:SetAttribute("unit", nil); special.auto:SetAttribute("spell", nil) end
  if pending then pending = nil; Bar:Refresh() end
end)
local soon
local function later() if not soon then soon = true; W:After(0.1, function() soon = nil; Bar:Refresh() end) end end
W:Listen("ASSIGN", later); W:Listen("SCANNED", later)
W:OnLogin(function() W:After(1, later) end)
W:Slash("barra", "muestra u oculta la barra", function() Bar:Toggle() end)

-- Sitios de las ventanas flotantes: JaidenUI+ los lee y los reparte para que nada se pise.
-- Cada uno: { id, nombre, ctx = "siempre"|"banda"|"jcj"|"mundo", w, h, marco(), esc(), leer(), poner(pos) }; pos = { punto, relativo, x, y } o nil (de serie)
do
	local E = _G.WargamesEstilo or {}; _G.WargamesEstilo = E; E.sitios = E.sitios or {}
	E.sitios.WargamesPallyPower = function()
		if not (W.db and W.isPaladin) then return {} end
		local d = W.db.bar
		local s, n = d.size or 38, 10
		local ancho = d.vertical and (d.columns or 1) <= 1 and math.floor(s * 2.7) or s * (d.vertical and d.columns or n)
		return { { id = "barra", nombre = "Barra de bendiciones", ctx = "banda", seguro = true, w = ancho, h = d.vertical and n * (s + 4) or s * (d.columns or 1), cabecera = 21, marco = function() return f end, esc = function() return d.scale or 1 end,
			leer = function() return d.point end, poner = function(p) d.point = p or { "LEFT", "LEFT", 220, 80 }; Bar:Refresh() end } }
	end
end
