--[[ Wargames Pally Power 2 - UI/Ventana.lua
     La ventana: Ahora (cómo va todo y qué te falta a ti), Reparto, Excepciones, En vivo, Mi barra, Perfiles, Ajustes.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local W, UI = ns.W, ns.UI
local D, C = W.Data, UI.C
W.Window = UI.Window({ name = "WargamesPallyPowerFrame", title = "Pally Power", sub = "Bendiciones de la banda", logo = W.MEDIA .. "Logo", w = 1040, h = 620,
  saved = function() return W.db.win end, credit = "v" .. W.version .. "\n" .. W.CREDITO, print = function(t) W:Print(t) end })
local Win = W.Window

local function palName(pal)
  local p = W.pals[pal]
  return W:Colored(pal, "PALADIN"), p and (p.noaddon and "sin addon" or p.wpp and "Wargames " .. p.wpp or "PallyPower") or ""
end
local function blessMenu(anchor, title, cur, pal, set, extra)
  local items, p = { { text = title, title = true } }, W.pals[pal]
  for b = 1, D.NBLESS do
    local can = not p or p.noaddon or p.bless[b]
    items[#items + 1] = { text = D.BLESS[b][3] .. (can and "" or "  (no la sabe)"), icon = D.BlessIcon(b, true), color = not can and C.faint or nil, func = function() set(b) end }
    if cur == b then items[#items].color = C.gold end
  end
  items[#items + 1] = { text = extra or "Ninguna", color = C.dim, func = function() set(0) end }
  UI.Menu(anchor, items)
end
local function allowed(pal) if W:CanControl(pal) then return true end W:Toast("Solo el líder, un ayudante o el propio " .. pal .. " puede cambiarlo.") end

-- Casilla de bendición: clic = menú, rueda = siguiente, clic derecho = quitar
local function cell(parent, size)
  local b = CreateFrame("Button", nil, parent)
  b:SetWidth(size); b:SetHeight(size)
  b.bg = UI.Tex(b, "BACKGROUND", C.rail); b.bg:SetAllPoints(); b.ic = UI.Icon(b, size - 4); b.ic:SetPoint("CENTER"); b.edge = UI.Border(b, C.line)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp"); b:EnableMouseWheel(true)
  b:SetScript("OnEnter", function(s) s.edge:Color(C.gold) end); b:SetScript("OnLeave", function(s) s.edge:Color(s.k or C.line) end)
  function b:Put(tex, k, a) UI.Shown(self.ic, tex); if tex then self.ic:SetTexture(tex) end self.ic:SetAlpha(a or 1); self.k = k; self.edge:Color(k or C.line) end
  return b
end

-------------------------------------------------------------------------------
-- Ahora
-------------------------------------------------------------------------------
local function buildNow(pg)
  local a = UI.Card(pg); a:SetPoint("TOPLEFT", 12, -12); a:SetWidth(520); a:SetHeight(88)
  pg.big = UI.Line(a, 30, C.gold); pg.big:SetPoint("TOPLEFT", 16, -14); pg.txt = UI.Line(a, 12, C.dim); pg.txt:SetPoint("TOPLEFT", 110, -24); pg.txt:SetPoint("RIGHT", -12, 0)
  pg.bg = UI.Tex(a, "ARTWORK", C.rail); pg.bg:SetPoint("BOTTOMLEFT", 16, 16); pg.bg:SetWidth(488); pg.bg:SetHeight(10); pg.fill = UI.Tex(a, "OVERLAY", C.good); if ns.Letra and ns.Letra.Barra then ns.Letra:Barra(pg.fill) end; pg.fill:SetPoint("LEFT", pg.bg, "LEFT"); pg.fill:SetHeight(10)
  local b = UI.Card(pg, "Los paladines", "Interface\\Icons\\Spell_Holy_GreaterBlessingofKings"); b:SetPoint("TOPLEFT", a, "BOTTOMLEFT", 0, -8); b:SetWidth(520); b:SetPoint("BOTTOM", 0, 54)
  pg.pals = UI.List(b, 46, function(r)
    r.n = UI.Line(r, 13); r.n:SetPoint("TOPLEFT", 10, -6); r.n:SetWidth(150); r.s = UI.Line(r, 10, C.dim); r.s:SetPoint("TOPLEFT", 10, -25); r.s:SetPoint("RIGHT", -100, 0)
    r.f = UI.Tex(r, "ARTWORK", C.good); r.f:SetPoint("BOTTOMLEFT", 0, 0); r.f:SetHeight(2)
    r.v = UI.Line(r, 12); r.v:SetPoint("TOPLEFT", 170, -7); r.v:SetWidth(210)
    r.b = UI.Button(r, "Avisar", 80, 24, "soft", function() W:Remind(false, r.item.name) end); r.b:SetPoint("RIGHT", -8, 0)
  end, function(r, x)
    local n, tag = palName(x.name)
    r.n:SetText(n); r.s:SetText(x.sum ~= "" and x.sum or "Sin trabajo todavía")
    r.v:SetText(x.total == 0 and "|cff888888" .. tag .. "|r" or x.miss == 0 and ("|cff61d675al día|r" .. (x.min and (" · " .. UI.Clock(x.min)) or "")) or ("|cffffb84dle faltan " .. x.miss .. " de " .. x.total .. "|r"))
    r.f:SetWidth(math.max(1, 480 * (x.total > 0 and (x.total - x.miss) / x.total or 0))); UI.Shown(r.b, x.name ~= W.player and x.sum ~= "")
  end)
  pg.pals:SetPoint("TOPLEFT", 6, -34); pg.pals:SetPoint("BOTTOMRIGHT", -14, 6)
  pg.none = UI.Text(b, 12, C.dim); pg.none:SetPoint("CENTER"); pg.none:SetWidth(360); pg.none:SetJustifyH("CENTER"); pg.none:SetText("No hay paladines. En cuanto entres en un grupo con alguno saldrá aquí, lleve el addon que lleve.")
  local m = UI.Card(pg, "Lo que te toca recibir", "Interface\\Icons\\Spell_Holy_PrayerOfFortitude"); m:SetPoint("TOPLEFT", a, "TOPRIGHT", 8, 0); m:SetPoint("RIGHT", -12, 0); m:SetHeight(186)
  pg.me = {}
  for i = 1, 4 do
    local l = CreateFrame("Frame", nil, m); pg.me[i] = l; l:SetHeight(32); l:SetPoint("TOPLEFT", 10, -36 - (i - 1) * 35); l:SetPoint("RIGHT", -8, 0)
    l.ic = UI.Icon(l, 28); l.ic:SetPoint("LEFT"); l.n = UI.Line(l, 12); l.n:SetPoint("TOPLEFT", 36, -3); l.s = UI.Line(l, 10, C.dim); l.s:SetPoint("TOPLEFT", 36, -18)
    l.b = UI.Button(l, "Pedir", 60, 22, "main", function() W:Say(("¿Me das %s, por favor?"):format(D.BLESS[l.x.b][3]), l.x.pal) end); l.b:SetPoint("RIGHT", -2, 0)
  end
  pg.meNone = UI.Text(m, 12, C.dim); pg.meNone:SetPoint("TOPLEFT", 14, -42); pg.meNone:SetPoint("RIGHT", -12, 0); pg.meNone:SetText("Todavía nadie tiene asignada tu clase.")
  local p = UI.Card(pg, "Para mejorar", "Interface\\Icons\\INV_Misc_Bell_01"); p:SetPoint("TOPLEFT", m, "BOTTOMLEFT", 0, -8); p:SetPoint("BOTTOMRIGHT", -12, 54)
  pg.prob = UI.List(p, 30, function(r) r.n = UI.Line(r, 11); r.n:SetPoint("LEFT", 8, 0); r.b = UI.Button(r, "Arreglar", 72, 22, "main", function() W:Keep(); r.item[2](); W:Refresh() end); r.b:SetPoint("RIGHT", -4, 0) end,
    function(r, x) r.n:SetPoint("RIGHT", x[2] and -80 or -6, 0); r.n:SetText(x[1]); UI.Shown(r.b, x[2]) end)
  pg.prob:SetPoint("TOPLEFT", 6, -34); pg.prob:SetPoint("BOTTOMRIGHT", -14, 6)
  pg.good = UI.Line(p, 12, C.good); pg.good:SetPoint("TOPLEFT", 14, -42); pg.good:SetText("El reparto está perfecto.")
  local r = UI.Button(pg, "Repartir solo", 160, 32, "main", function() W:AutoAssign() end); r:SetPoint("BOTTOMLEFT", 12, 12)
  UI.Tip(r, "Repartir solo", "Prueba las combinaciones y elige la mejor para la gente que hay: talentos, clases, tanques y sanadores. También reparte auras. Se puede deshacer.")
  local u = UI.Button(pg, "Deshacer", 90, 32, "ghost", function() W:Undo() end); u:SetPoint("LEFT", r, "RIGHT", 6, 0)
  local i = UI.Button(pg, "Decirlo en la banda", 150, 32, "soft", function() W:Report() end); i:SetPoint("BOTTOMRIGHT", -12, 12)
  local w = UI.Button(pg, "Avisar a quien le falte", 170, 32, "soft", function() W:Remind(true) end); w:SetPoint("RIGHT", i, "LEFT", -6, 0)
end
local probs, probAt = {}, 0
W:Listen("ASSIGN", function() probAt = 0 end); W:Listen("SCANNED", function() probAt = 0 end)
local function showNow(pg)
  local rows, miss, total = {}, 0, 0
  for _, pal in ipairs(W:Paladins()) do local m, t, l = W:Work(pal); miss, total = miss + m, total + t; rows[#rows + 1] = { name = pal, miss = m, total = t, min = l, sum = W:Summary(pal) } end
  pg.pals:SetData(rows); UI.Shown(pg.none, #rows == 0)
  local fr = total > 0 and (total - miss) / total or 0
  pg.big:SetText(math.floor(fr * 100) .. "%"); pg.fill:SetWidth(math.max(1, 488 * fr)); local k = fr >= 1 and C.good or fr > 0.6 and C.warn or C.bad; pg.fill:SetVertexColor(k[1], k[2], k[3], 1)
  pg.txt:SetText(total == 0 and "Nada repartido todavía. Pulsa «Repartir solo»." or miss == 0 and "Toda la banda está bendecida." or ("Faltan %d bendiciones de %d."):format(miss, total))
  local me = W:Mine()
  for i, l in ipairs(pg.me) do
    local x = me[i]; UI.Shown(l, x)
    if x then l.x = x; l.ic:SetTexture(D.BlessIcon(x.b, true)); l.ic:SetAlpha(x.left and 1 or 0.45); l.n:SetText(D.BLESS[x.b][3]); l.s:SetText("de " .. x.pal .. (x.left and (" · " .. UI.Clock(x.left)) or " · |cffff5c57te falta|r")); UI.Shown(l.b, not x.left and x.pal ~= W.player) end
  end
  UI.Shown(pg.meNone, #me == 0)
  if GetTime() - probAt > 5 then probs, probAt = W:Problems(), GetTime() end      -- buscar mejoras cuesta: cada 5 s
  pg.prob:SetData(probs); UI.Shown(pg.good, #probs == 0 and #rows > 0)
end
Win:Add({ key = "ahora", order = 1, name = "Ahora", icon = "Interface\\Icons\\Spell_Holy_HolyGuidance", desc = "Cómo va la banda, qué te falta a ti y qué se puede mejorar.", build = buildNow, show = showNow })

-------------------------------------------------------------------------------
-- Reparto
-------------------------------------------------------------------------------
local CELL = 40
local function buildGrid(pg)
  local g = UI.Card(pg); g:SetPoint("TOPLEFT", 12, -12); g:SetPoint("BOTTOMRIGHT", -12, 54)
  pg.heads = {}
  for c = 1, D.NCLASS do
    local h = CreateFrame("Frame", nil, g); h:SetWidth(CELL); h:SetHeight(CELL); h:SetPoint("TOPLEFT", 226 + (c - 1) * (CELL + 6), -8); h:EnableMouse(true)
    h.t = UI.Icon(h, 28); h.t:SetPoint("CENTER"); D.ClassIcon(h.t, c); h.n = UI.Text(h, 11, C.gold, "OUTLINE"); h.n:SetPoint("BOTTOMRIGHT", 0, 0)
    UI.Tip(h, D.ClassName(c), function() local t = {}; for _, e in ipairs(W.byClass[c] or {}) do t[#t + 1] = e.name end return #t > 0 and table.concat(t, ", ") or "No hay nadie." end); pg.heads[c] = h
  end
  local at = UI.Line(g, 11, C.dim); at:SetPoint("TOPLEFT", 226 + D.NCLASS * (CELL + 6) + 8, -22); at:SetText("Aura")
  pg.list = UI.List(g, 52, function(r)
    r.n = UI.Line(r, 13); r.n:SetPoint("TOPLEFT", 10, -7); r.n:SetWidth(140); r.s = UI.Line(r, 10, C.dim); r.s:SetPoint("TOPLEFT", 10, -26); r.s:SetWidth(150)
    r.all = cell(r, 30); r.all:SetPoint("LEFT", 176, 0); r.all:Put("Interface\\Icons\\INV_Misc_GroupLooking", nil, 0.6)
    UI.Tip(r.all, "A todas las clases", "La misma bendición para todos")
    r.all:SetScript("OnClick", function(s) local p = r.item; if allowed(p) then blessMenu(s, "A todos", nil, p, function(b) W:Keep(); W:SetAll(p, b) end) end end)
    r.c = {}
    for c = 1, D.NCLASS do
      local x = cell(r, CELL); r.c[c] = x; x:SetPoint("LEFT", 220 + (c - 1) * (CELL + 6), 0)
      local function cur() return (W.db.assign[r.item] or {})[c] or 0 end
      UI.Tip(x, D.ClassName(c), function() local b = cur(); return b > 0 and D.BLESS[b][3] or "Ninguna" end, function() return x.why end, "Clic: elegir. Rueda: cambiar. Clic derecho: quitar.")
      x:SetScript("OnClick", function(s, m) local p = r.item; if not allowed(p) then return end if m == "RightButton" then W:SetAssign(p, c, 0) else blessMenu(s, D.ClassName(c), cur(), p, function(b) W:SetAssign(p, c, b) end) end end)
      x:SetScript("OnMouseWheel", function(_, d)
        local p, b = r.item, cur(); if not allowed(p) then return end
        local info = W.pals[p]
        for _ = 1, 5 do b = (b - d) % 5; if b == 0 or not info or info.noaddon or info.bless[b] then break end end
        W:SetAssign(p, c, b)
      end)
    end
    r.a = cell(r, CELL); r.a:SetPoint("LEFT", 220 + D.NCLASS * (CELL + 6) + 6, 0)
    UI.Tip(r.a, "Aura", function() local a = W.db.auras[r.item] or 0; return a > 0 and D.AURAS[a][2] or "Ninguna" end)
    r.a:SetScript("OnClick", function(s, m)
      local p = r.item; if not allowed(p) then return end
      if m == "RightButton" then W:SetAura(p, 0) return end
      local items = { { text = "Aura de " .. p, title = true } }
      for a = 1, D.NAURA do items[#items + 1] = { text = D.AURAS[a][2], icon = D.AuraIcon(a), color = W.db.auras[p] == a and C.gold or nil, func = function() W:SetAura(p, a) end } end
      UI.Menu(s, items)
    end)
  end, function(r, pal)
    local n, tag = palName(pal); local p = W.pals[pal]
    r.n:SetText(n); r.s:SetText(tag .. ((p and p.symbols) and (" · " .. p.symbols .. " símb.") or ""))
    local ok = W:CanControl(pal)
    for c = 1, D.NCLASS do
      local b, x = (W.db.assign[pal] or {})[c] or 0, r.c[c]
      local bad; x.why = nil
      if b > 0 then
        for _, o in ipairs(W:Paladins()) do if o ~= pal and (W.db.assign[o] or {})[c] == b then bad = true; x.why = "|cffff5c57También la da " .. o .. "|r" end end
        if D.USELESS[D.CLASSES[c]] and D.USELESS[D.CLASSES[c]][b] and W.db.smartBuffs then bad = true; x.why = "|cffff5c57No les sirve|r" end
      end
      local here = #(W.byClass[c] or {}) > 0
      x:Put(b > 0 and D.BlessIcon(b, true) or nil, bad and C.bad or b > 0 and here and C.lineHi or nil, (here and 1 or 0.4) * (ok and 1 or 0.7))
    end
    local a = W.db.auras[pal] or 0; r.a:Put(a > 0 and D.AuraIcon(a) or nil, nil, ok and 1 or 0.7)
  end)
  pg.list:SetPoint("TOPLEFT", 6, -54); pg.list:SetPoint("BOTTOMRIGHT", -14, 8)
  pg.none = UI.Text(g, 13, C.dim); pg.none:SetPoint("CENTER"); pg.none:SetText("No hay paladines en el grupo.")
  local prev
  for _, t in ipairs({ { "Repartir solo", "main", function() W:AutoAssign() end }, { "Deshacer", "ghost", function() W:Undo() end }, { "Repartir auras", "soft", function() W:Keep(); W:AutoAuras() end },
    { "Pedir datos otra vez", "soft", function() W:ScanSelf(); W:SendSelf(); W:Request(); W:Toast("Preguntando a los paladines...") end },
    { "Vaciar", "danger", function() UI.Confirm("¿Quitar las bendiciones, excepciones y auras que puedes cambiar?", function() W:Keep(); W:ClearAll() end) end } }) do
    local b = UI.Button(pg, t[1], 100, 32, t[2], t[3]); b:Fit(28); if prev then b:SetPoint("LEFT", prev, "RIGHT", 6, 0) else b:SetPoint("BOTTOMLEFT", 12, 12) end prev = b
  end
  local s = UI.Button(pg, "Susurrar a cada paladín", 180, 32, "soft", function() W:Remind() end); s:SetPoint("BOTTOMRIGHT", -12, 12)
end
Win:Add({ key = "reparto", order = 2, name = "Reparto", icon = "Interface\\Icons\\INV_Scroll_03", desc = "Qué da cada paladín a cada clase. Borde rojo: repetida o inútil para esa clase.", build = buildGrid, show = function(pg)
  W:Roster()
  for c, h in ipairs(pg.heads) do local n = #(W.byClass[c] or {}); h.n:SetText(n > 0 and n or ""); h:SetAlpha(n > 0 and 1 or 0.35) end
  local l = W:Paladins(); pg.list:SetData(l); UI.Shown(pg.none, #l == 0)
end })

-------------------------------------------------------------------------------
-- Excepciones
-------------------------------------------------------------------------------
local only = false
local function buildEx(pg)
  local g = UI.Card(pg); g:SetPoint("TOPLEFT", 12, -12); g:SetPoint("BOTTOMRIGHT", -12, 54)
  pg.h = {}
  for i = 1, 8 do local t = UI.Line(g, 11, C.dim); t:SetPoint("TOPLEFT", 326 + (i - 1) * 60, -12); t:SetWidth(56); t:SetJustifyH("CENTER"); pg.h[i] = t end
  pg.list = UI.List(g, 34, function(r)
    r.ic = UI.Icon(r, 22); r.ic:SetPoint("LEFT", 6, 0); r.n = UI.Line(r, 13); r.n:SetPoint("LEFT", 36, 0); r.n:SetWidth(130); r.k = UI.Line(r, 11, C.dim); r.k:SetPoint("LEFT", 172, 0); r.k:SetWidth(140); r.c = {}
    for i = 1, 8 do
      local x = cell(r, 28); r.c[i] = x; x:SetPoint("LEFT", 334 + (i - 1) * 60, 0)
      UI.Tip(x, "Bendición suelta", function() return x.tipText end, "Clic: elegir otra solo para este jugador. Clic derecho: como su clase.")
      x:SetScript("OnClick", function(s, m)
        local e, pal = r.item, pg.pals[i]; if not allowed(pal) then return end
        if m == "RightButton" then W:SetNormal(pal, e.class, e.name, 0) else blessMenu(s, e.name .. ", de " .. pal, W:Owed(e, pal), pal, function(b) W:SetNormal(pal, e.class, e.name, b) end, "Como su clase") end
      end)
    end
  end, function(r, e)
    D.ClassIcon(r.ic, e.class); r.n:SetText(W:Colored(e.name, e.token)); r.k:SetText(D.KIND_NAME[pg.kind[e.name]] or "")
    for i, x in ipairs(r.c) do
      local pal = pg.pals[i]; UI.Shown(x, pal)
      if pal then local b, own = W:Owed(e, pal); x.tipText = b > 0 and (pal .. ": " .. D.BLESS[b][3] .. (own and " (solo para él o ella)" or " (la de su clase)")) or pal .. ": nada"; x:Put(b > 0 and D.BlessIcon(b, not own) or nil, own and C.accent or nil, own and 1 or 0.4) end
    end
  end)
  pg.list:SetPoint("TOPLEFT", 6, -34); pg.list:SetPoint("BOTTOMRIGHT", -14, 8)
  pg.sug = UI.Button(pg, "", 260, 32, "main", function() W:Keep(); local ex = W:Exceptions(); for _, x in ipairs(ex) do W:SetNormal(x.pal, x.class, x.name, x.to) end W:Toast(#ex .. " excepciones puestas.") end); pg.sug:SetPoint("BOTTOMLEFT", 12, 12)
  UI.Tip(pg.sug, "Sugerencias", function() local t = {}; for i, x in ipairs(pg.ex or {}) do if i <= 12 then t[#t + 1] = ("%s (%s): %s en vez de %s"):format(x.name, D.KIND_NAME[x.kind], D.BLESS[x.to][3], D.BLESS[x.from][3]) end end return #t > 0 and table.concat(t, "\n") or "Todo el mundo tiene ya lo que mejor le va." end)
  local o = UI.SwitchRow(pg, "Ver solo las excepciones", nil, function() return only end, function(v) only = v; W:Refresh() end); o:SetWidth(230); o:SetPoint("BOTTOMRIGHT", -12, 14)
end
Win:Add({ key = "excepciones", order = 3, name = "Excepciones", icon = "Interface\\Icons\\Spell_Holy_FistOfJustice", desc = "Quien necesita algo distinto a su clase: tanques, sanadores... Borde dorado: excepción puesta.", build = buildEx, show = function(pg)
  W:Roster(); pg.pals, pg.kind = W:Paladins(), {}
  for i, t in ipairs(pg.h) do t:SetText(pg.pals[i] or "") end
  local rows = {}
  for _, e in ipairs(W.roster) do if not e.pet then
    local own; for _, p in ipairs(pg.pals) do if select(2, W:Owed(e, p)) then own = true end end
    if own or not only then rows[#rows + 1] = e; pg.kind[e.name] = W:Kind(e) end
  end end
  table.sort(rows, function(a, b) if a.class ~= b.class then return a.class < b.class end return a.name < b.name end)
  pg.list:SetData(rows); pg.ex = W:Exceptions(); pg.sug:SetText(#pg.ex > 0 and ("Poner las " .. #pg.ex .. " que sugiero") or "Sin sugerencias"); pg.sug:SetOn(#pg.ex > 0)
end })

-------------------------------------------------------------------------------
-- En vivo
-------------------------------------------------------------------------------
local lack = true
Win:Add({ key = "vivo", order = 4, name = "En vivo", icon = "Interface\\Icons\\Spell_Holy_PrayerOfFortitude", desc = "Lo que lleva puesto cada uno ahora mismo, se lo haya dado quien sea.",
  build = function(pg)
    local g = UI.Card(pg); g:SetPoint("TOPLEFT", 12, -12); g:SetPoint("BOTTOMRIGHT", -12, 54)
    for b = 1, 4 do local t = UI.Line(g, 11, C.dim); t:SetPoint("TOPLEFT", 226 + (b - 1) * 140, -12); t:SetText(D.BLESS[b][3]) end
    pg.list = UI.List(g, 30, function(r)
      r.ic = UI.Icon(r, 20); r.ic:SetPoint("LEFT", 6, 0); r.n = UI.Line(r, 12); r.n:SetPoint("LEFT", 34, 0); r.n:SetWidth(180); r.b = {}
      for b = 1, 4 do local x = CreateFrame("Frame", nil, r); r.b[b] = x; x:SetWidth(130); x:SetHeight(24); x:SetPoint("LEFT", 220 + (b - 1) * 140, 0); x.ic = UI.Icon(x, 20, D.BlessIcon(b, true)); x.ic:SetPoint("LEFT"); x.t = UI.Line(x, 12); x.t:SetPoint("LEFT", 28, 0) end
    end, function(r, x)
      D.ClassIcon(r.ic, x.e.class); r.n:SetText(W:Colored(x.e.name, x.e.token)); r:SetAlpha(W:Here(x.e) and 1 or 0.45)
      for b, f in ipairs(r.b) do local left = W:Left(x.e, b); f.ic:SetAlpha(left and 1 or 0.15); f.t:SetText(left and (left < 180 and "|cffffb84d" or "|cffffffff") .. UI.Clock(left) .. "|r" or x.owed[b] and "|cffff5c57falta|r" or "") end
    end)
    pg.list:SetPoint("TOPLEFT", 6, -34); pg.list:SetPoint("BOTTOMRIGHT", -14, 8)
    pg.none = UI.Text(g, 14, C.good); pg.none:SetPoint("CENTER"); pg.none:SetText("A nadie le falta nada.")
    local s = UI.SwitchRow(pg, "Ver solo a quien le falta algo", nil, function() return lack end, function(v) lack = v; W:Refresh() end); s:SetWidth(270); s:SetPoint("BOTTOMLEFT", 12, 14)
    UI.Button(pg, "Avisar a los paladines que faltan", 240, 32, "main", function() W:Remind(true) end):SetPoint("BOTTOMRIGHT", -12, 12)
  end,
  show = function(pg)
    W:Roster(); local pals, rows = W:Paladins(), {}
    for _, e in ipairs(W.roster) do
      local owed, miss = {}, false
      for _, p in ipairs(pals) do local b = W:Owed(e, p); if b > 0 then owed[b] = true; if not W:Left(e, b) then miss = true end end end
      if miss or not lack then rows[#rows + 1] = { e = e, owed = owed } end
    end
    pg.list:SetData(rows); UI.Shown(pg.none, #rows == 0)
  end })

-------------------------------------------------------------------------------
-- Mi barra
-------------------------------------------------------------------------------
local function key(parent, id)
  local b
  b = UI.Button(parent, "", 170, 26, "soft", function(s, m)
    if m == "RightButton" then W.db.keys[id] = ""; W.Bar:Keys(); s:Show2() return end
    s:SetText("Pulsa una tecla..."); s:SetActive(true); s:EnableKeyboard(true); s:EnableMouseWheel(true)
    local function done(k)
      s:SetScript("OnKeyDown", nil); s:SetScript("OnMouseWheel", nil); s:EnableKeyboard(false); s:EnableMouseWheel(false); s:SetActive(false)
      if k then
        local pre = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "")
        W.db.keys[id] = pre .. k
        for _, o in ipairs({ "auto1", "auto2" }) do if o ~= id and W.db.keys[o] == W.db.keys[id] then W.db.keys[o] = "" end end
      end
      W.Bar:Keys(); W:Refresh(); s:Show2()
    end
    s:SetScript("OnKeyDown", function(_, k) if k == "ESCAPE" then done() elseif not k:find("SHIFT") and not k:find("CTRL") and not k:find("ALT") then done(k) end end)
    s:SetScript("OnMouseWheel", function(_, d) done(d > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN") end)
  end)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  function b:Show2() local k = W.db.keys[id] or ""; self:SetText(k ~= "" and k or "Sin tecla") end
  UI.Tip(b, "Tecla", "Clic y pulsa la tecla (vale la rueda del ratón). Clic derecho: quitarla. Esc: cancelar.")
  return b
end
local function buildBar(pg)
  local function col(t, icon, x, w) local c = UI.Card(pg, t, icon); c:SetPoint("TOPLEFT", x, -12); c:SetPoint("BOTTOM", 0, 12); c:SetWidth(w); c.y = -36; return c end
  local function apply() W.Bar:Refresh() end
  local function row(c, t, w) local l = UI.Line(c, 12); l:SetPoint("TOPLEFT", 14, c.y - 6); l:SetText(t); w:SetPoint("TOPRIGHT", c, "TOPRIGHT", -12, c.y); c.y = c.y - 32 end
  local function sw(c, t, k, d) local r = UI.SwitchRow(c, t, d, function() return W.db.bar[k] end, function(v) W.db.bar[k] = v; apply() end); r:SetPoint("TOPLEFT", 6, c.y); r:SetPoint("RIGHT", -6, 0); c.y = c.y - (d and 42 or 28) end
  local a = col("Lo que llevas tú", "Interface\\Icons\\Spell_Holy_SealOfWisdom", 12, 270)
  local note = UI.Text(a, 11, C.dim); note:SetPoint("TOPLEFT", 14, a.y - 2); note:SetWidth(240); note:SetText("Cada especialización guarda lo suyo y cambia sola con tus talentos."); a.y = a.y - 40
  local seals = { { 0, "Ninguno" } }; for i, s in ipairs(D.SEALS) do if D.SealName(i) and GetSpellInfo(D.SealName(i)) then seals[#seals + 1] = { i, s[2] } end end
  row(a, "Sello", UI.Choice(a, 150, seals, function() return W:Set().seal end, function(v) W:Set().seal = v; apply() end))
  local auras = { { 0, "Ninguna" } }; for i, s in ipairs(D.AURAS) do auras[#auras + 1] = { i, s[2] } end
  row(a, "Aura", UI.Choice(a, 150, auras, function() return W.db.auras[W.player] or 0 end, function(v) W:SetAura(W.player, v) end))
  local rf = UI.SwitchRow(a, "Vigilar Furia recta", "Para tanques: se pone en rojo si no la llevas.", function() return W:Set().rf end, function(v) W:Set().rf = v; apply() end); rf:SetPoint("TOPLEFT", 6, a.y); rf:SetPoint("RIGHT", -6, 0); a.y = a.y - 54
  local h = UI.Line(a, 12, C.gold); h:SetPoint("TOPLEFT", 14, a.y); h:SetText("Teclas del botón automático"); a.y = a.y - 22
  pg.k1, pg.k2 = key(a, "auto1"), key(a, "auto2"); pg.k1:SetWidth(150); pg.k2:SetWidth(150); row(a, "Lo que falte", pg.k1); row(a, "Excepciones", pg.k2)
  local b = col("Qué enseña", "Interface\\Icons\\INV_Misc_Gear_02", 290, 270)
  sw(b, "Mostrar la barra", "shown"); sw(b, "Modo discreto", "discreet", "Lo que está bien casi desaparece; solo destaca lo que falta."); sw(b, "También a solas", "showSolo"); sw(b, "También en grupos de 5", "showParty"); sw(b, "Botón automático", "showAuto"); sw(b, "Sello", "showSeal")
  sw(b, "Furia recta", "showRF"); sw(b, "Aura", "showAura"); sw(b, "Solo las clases que me tocan", "onlyMine"); sw(b, "Jugadores al pasar el ratón", "popout"); sw(b, "Tiempo que queda", "timers"); sw(b, "Cuántos faltan", "counts"); sw(b, "Latido cuando falta algo", "flash"); sw(b, "Fijar en su sitio", "locked")
  local c = col("Forma", "Interface\\Icons\\INV_Misc_EngGizmos_17", 568, 274)
  row(c, "Dirección", UI.Choice(c, 140, { { true, "Hacia abajo" }, { false, "Hacia la derecha" } }, function() return W.db.bar.vertical end, function(v) W.db.bar.vertical = v; apply() end))
  local function sl(t, k, lo, hi, st) row(c, t, UI.Slider(c, 160, lo, hi, st, function() return W.db.bar[k] end, function(v) W.db.bar[k] = v; apply() end)) end
  sl("Filas o columnas", "columns", 1, 4, 1); sl("Tamaño", "size", 26, 60, 1); sl("Separación", "gap", 0, 14, 1); sl("Escala", "scale", 0.6, 1.6, 0.05)
  local rp = UI.Button(c, "Volver a su sitio", 240, 26, "soft", function() W.db.bar.point = { "LEFT", "LEFT", 220, 80 }; apply() end); rp:SetPoint("TOPLEFT", 14, c.y - 6)
end
Win:Add({ key = "barra", order = 5, name = "Mi barra", icon = "Interface\\Icons\\INV_Misc_Gear_02", desc = "Tu sello, tu aura, tus teclas y el aspecto de la barra.", build = buildBar, show = function(pg) pg.k1:Show2(); pg.k2:Show2() end })

-------------------------------------------------------------------------------
-- Perfiles
-------------------------------------------------------------------------------
Win:Add({ key = "perfiles", order = 6, name = "Perfiles", icon = "Interface\\Icons\\INV_Misc_Book_09", desc = "Guarda un reparto y cárgalo otro día. Si faltan paladines, los nuevos ocupan su sitio.",
  build = function(pg)
    local g = UI.Card(pg); g:SetPoint("TOPLEFT", 12, -12); g:SetPoint("BOTTOMRIGHT", -12, 54)
    pg.list = UI.List(g, 48, function(r)
      r.n = UI.Line(r, 14); r.n:SetPoint("TOPLEFT", 12, -7); r.s = UI.Line(r, 11, C.dim); r.s:SetPoint("TOPLEFT", 12, -27); r.s:SetPoint("RIGHT", -290, 0)
      local d = UI.Button(r, "Borrar", 74, 26, "ghost", function() UI.Confirm("¿Borrar el perfil «" .. r.item.name .. "»?", function() W.db.presets[r.item.name] = nil; W:Refresh() end) end); d:SetPoint("RIGHT", -8, 0)
      local s = UI.Button(r, "Actualizar", 90, 26, "soft", function() W:SavePreset(r.item.name); W:Toast("Perfil actualizado con el reparto de ahora.") end); s:SetPoint("RIGHT", d, "LEFT", -4, 0)
      local l = UI.Button(r, "Cargar", 90, 26, "main", function() W:LoadPreset(r.item.name) end); l:SetPoint("RIGHT", s, "LEFT", -4, 0)
    end, function(r, x) r.n:SetText(x.name); r.s:SetText(x.who) end)
    pg.list:SetPoint("TOPLEFT", 8, -8); pg.list:SetPoint("BOTTOMRIGHT", -16, 8)
    pg.none = UI.Text(g, 13, C.dim); pg.none:SetPoint("CENTER"); pg.none:SetText("Todavía no has guardado ninguno.")
    UI.Button(pg, "Guardar el reparto de ahora", 220, 32, "main", function() UI.Ask("Nombre del perfil", "", function(t) t = t:gsub("^%s+", ""):gsub("%s+$", ""); if t ~= "" then W:SavePreset(t) end end) end):SetPoint("BOTTOMLEFT", 12, 12)
  end,
  show = function(pg)
    local t = {}
    for n, p in pairs(W.db.presets) do local w = {}; for pal in pairs(p.assign or {}) do w[#w + 1] = pal end table.sort(w); t[#t + 1] = { name = n, who = #w .. " paladines: " .. table.concat(w, ", ") } end
    table.sort(t, function(a, b) return a.name < b.name end); pg.list:SetData(t); UI.Shown(pg.none, #t == 0)
  end })

-------------------------------------------------------------------------------
-- Ajustes y ayuda
-------------------------------------------------------------------------------
Win:Add({ key = "ajustes", order = 7, name = "Ajustes", icon = "Interface\\Icons\\INV_Misc_Gear_01", desc = "Reglas del reparto, avisos y aspecto. Se guarda al momento.", build = function(pg)
  local function col(t, icon, x, w) local c = UI.Card(pg, t, icon); c:SetPoint("TOPLEFT", x, -12); c:SetPoint("BOTTOM", 0, 12); c:SetWidth(w); c.y = -36; return c end
  local function sw(c, t, d, tb, k, fn) local r = UI.SwitchRow(c, t, d, function() return tb()[k] end, function(v) tb()[k] = v; if fn then fn() end end); r:SetPoint("TOPLEFT", 6, c.y); r:SetPoint("RIGHT", -6, 0); c.y = c.y - (d and 42 or 28) end
  local function row(c, t, w) local l = UI.Line(c, 12); l:SetPoint("TOPLEFT", 14, c.y - 6); l:SetText(t); w:SetPoint("TOPRIGHT", c, "TOPRIGHT", -12, c.y); c.y = c.y - 32 end
  local function db() return W.db end
  local function al() return W.db.alert end
  local a = col("Reglas", "Interface\\Icons\\INV_Misc_Note_01", 12, 270)
  sw(a, "Nada inútil", "Sin Sabiduría a guerreros ni Poderío a magos.", db, "smartBuffs"); sw(a, "Mascotas con su clase", "Cuentan en la clase que el juego les da.", db, "smartPets", function() W:Scan() end)
  sw(a, "Ignorar los grupos 6 a 8", "Para bandas de 25 con suplentes.", db, "skipExtra", function() W:Scan() end); sw(a, "Que otros cambien lo mío", "Aunque no sean líderes.", db, "freeAssign", function() W:SendSelf() end)
  sw(a, "Esperar a que estén todos", "El automático no gasta la mayor si falta gente cerca.", db, "waitForPeople"); sw(a, "Ahorrar símbolos", "En grupos de 5 usa las bendiciones normales.", db, "cheap")
  local b = col("Avisos", "Interface\\Icons\\INV_Misc_Bell_01", 290, 270)
  sw(b, "Repaso con «¿Listos?»", "Si te falta alguien por bendecir, sale en grande.", db, "readyWarn"); sw(b, "Aura para cada jefe", "Te dice si conviene otra (Sindragosa, Koralon...).", db, "bossAura"); sw(b, "Con sonido", nil, al, "sound")
  row(b, "Avisar a falta de", UI.Slider(b, 140, 1, 10, 1, function() return al().minutes end, function(v) al().minutes = v end, function(v) return v .. " min" end))
  row(b, "Pocos símbolos", UI.Slider(b, 140, 0, 100, 5, function() return al().symbols end, function(v) al().symbols = v end))
  row(b, "Comprar hasta", UI.Slider(b, 140, 0, 300, 20, function() return W.db.buy end, function(v) W.db.buy = v end, function(v) return v == 0 and "no" or v end))
  local t = UI.Text(b, 11, C.dim); t:SetPoint("TOPLEFT", 14, b.y - 4); t:SetWidth(240); t:SetText("«Comprar hasta»: al hablar con un vendedor de componentes repone Símbolos de reyes hasta esa cantidad. En «no», no compra nada.")
  local c, LT = col("Aspecto", "Interface\\Icons\\INV_Misc_EngGizmos_17", 568, 274), ns.Letra
  local mm = UI.SwitchRow(c, "Botón en el minimapa", nil, function() return not W.db.minimap.hide end, function(v) W.db.minimap.hide = not v; W.Mini:Apply() end); mm:SetPoint("TOPLEFT", 6, c.y); mm:SetPoint("RIGHT", -6, 0); c.y = c.y - 34
  row(c, "Letra", UI.Choice(c, 160, function() return LT.FontList() end, function() return W.db.letra.font or "" end, function(v) LT:Set("font", v) end))
  row(c, "Tamaño de letra", UI.Slider(c, 140, 0.8, 1.3, 0.05, function() return W.db.letra.letra or 1 end, function(v) LT:Set("letra", v) end))
  if LT.BarList then row(c, "Barras", UI.Choice(c, 160, function() return LT.BarList() end, function() return W.db.letra.barra or "" end, function(v) LT:Set("barra", v) end)) end
  local w = UI.Button(c, "Centrar la ventana", 240, 26, "soft", function() W.db.win.point = nil; Win:Fit() end); w:SetPoint("TOPLEFT", 14, c.y - 6)
end })
local HELP = {
  { "En dos clics", "«Ahora > Repartir solo» y «Decirlo en la banda». Con eso está hecho. Lo demás es para afinar." },
  { "El botón automático", "Está en tu barra. Púlsalo hasta que se ponga verde: él sabe a quién le falta. Ponle una tecla en «Mi barra» y ni siquiera tendrás que mirarlo." },
  { "¿Qué son las excepciones?", "La bendición mayor va a toda una clase, pero un paladín tanque no quiere lo mismo que uno sanador. Una excepción da la bendición normal a una sola persona. Primero se lanza la mayor y luego la excepción, y el botón automático ya lo hace en ese orden." },
  { "Los demás usan el PallyPower de siempre", "Se entienden: hablan el mismo idioma. A quien no lleve nada puedes darle trabajo igual y mandárselo por susurro." },
  { "No soy paladín", "También te sirve: «Lo que te toca recibir» dice qué bendición te falta y quién te la debe, con un botón para pedírsela." },
  { "Órdenes", "/wpp abre la ventana · /wpp repartir · /wpp informe · /wpp avisar · /wpp aura · /wpp deshacer · /wpp barra" },
}
Win:Add({ key = "ayuda", order = 8, name = "Ayuda", icon = "Interface\\Icons\\INV_Misc_QuestionMark", desc = "Lo que hace falta saber.", build = function(pg)
  local y = -12
  for _, h in ipairs(HELP) do
    local c = UI.Card(pg, h[1]); c:SetPoint("TOPLEFT", 12, y); c:SetPoint("RIGHT", -12, 0); local t = UI.Text(c, 12); t:SetWidth(800); t:SetPoint("TOPLEFT", 14, -32); t:SetSpacing(2); t:SetText(h[2])
    local ht = t:GetHeight() + 44; c:SetHeight(ht); y = y - ht - 7
  end
end })

W:OnLogin(function()
  W.Mini = UI.MinimapButton({ name = "WargamesPPMinimap", texture = W.MEDIA .. "LogoIcono", saved = function() return W.db.minimap end,
    onClick = function(s, m)
      if m ~= "RightButton" then Win:Toggle() return end
      UI.Menu(s, { { text = "Pally Power", title = true }, { text = "Repartir solo", func = function() W:AutoAssign() end }, { text = "Decirlo en la banda", func = function() W:Report() end },
        { text = "Avisar a quien le falte", func = function() W:Remind(true) end }, { text = "Barra", checked = W.db.bar.shown, func = function() W.Bar:Toggle() end } })
    end, tip = { "Wargames Pally Power", "Clic: abrir la ventana", "Clic derecho: repartir, avisar...", "Arrastra para moverlo" } })
  ns.Letra.escalaPropia = { leer = function() return W.db.win.scale or 1 end, poner = function(v) W.db.win.scale = v; if Win.frame then Win:Fit() end end }
  ns.Letra.hayBarras = true
  ns.Letra:Init(function() return W.db.letra end); ns.Letra:Add("WargamesPallyPowerFrame"); ns.Letra:Add("WargamesPP_Barra")
  W:Every(1, function() if Win:IsOpen("ahora") or Win:IsOpen("vivo") then W:Refresh() end end)
end)
local soon
local function later() if not soon and Win:IsOpen() then soon = true; W:After(0.1, function() soon = nil; W:Refresh() end) end end
W:Listen("ASSIGN", later); W:Listen("SCANNED", later); W:Listen("SYMBOLS", later)
