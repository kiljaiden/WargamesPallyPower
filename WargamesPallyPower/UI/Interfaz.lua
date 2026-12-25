--[[ Interfaz.lua - kit de interfaz común de la Comunidad Wargames (WoW 3.3.5a)
     Piezas propias, sin plantillas del juego: textos, botones, interruptores, deslizadores, casillas, listas largas,
     menús, diálogos, ventana con carril de secciones y botón de minimapa. Cada addon pone su paleta antes de cargarlo:
       ns.PALETA = { accent = { r, g, b }, ... }
     Uso:  local UI = ns.UI   (UI.C = colores)
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local ADDON, ns = ...
local UI = {}
ns.UI = UI

local WHITE = "Interface\\Buttons\\WHITE8X8"
UI.WHITE = WHITE
UI.FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

local C = {
  bg = { 0.045, 0.043, 0.055 }, rail = { 0.030, 0.028, 0.038 }, card = { 0.085, 0.080, 0.100 }, cardHi = { 0.130, 0.120, 0.150 },
  line = { 0.180, 0.165, 0.205 }, lineHi = { 0.340, 0.300, 0.360 }, accent = { 0.86, 0.22, 0.20 }, gold = { 1.00, 0.80, 0.36 },
  text = { 0.93, 0.91, 0.88 }, dim = { 0.64, 0.61, 0.60 }, faint = { 0.40, 0.38, 0.41 },
  good = { 0.38, 0.84, 0.46 }, warn = { 1.00, 0.72, 0.28 }, bad = { 0.96, 0.33, 0.31 }, info = { 0.44, 0.68, 1.00 },
}
for k, v in pairs(ns.PALETA or {}) do C[k] = v end
UI.C = C

local function call(fn, ...)
  if not fn then return end
  local ok, err = pcall(fn, ...)
  if not ok then geterrorhandler()(err) end
end

function UI.Hex(c) return ("|cff%02x%02x%02x"):format(c[1] * 255, c[2] * 255, c[3] * 255) end
function UI.Shown(f, v) if v then f:Show() else f:Hide() end end
function UI.Clock(s)
  s = math.max(0, math.floor((s or 0) + 0.5))
  if s >= 3600 then return ("%dh%02d"):format(math.floor(s / 3600), math.floor(s / 60) % 60) end
  if s >= 60 then return ("%d:%02d"):format(math.floor(s / 60), s % 60) end
  return s .. "s"
end

-------------------------------------------------------------------------------
-- Básicos
-------------------------------------------------------------------------------
function UI.Tex(parent, layer, color, alpha)
  local t = parent:CreateTexture(nil, layer or "BACKGROUND")
  t:SetTexture(WHITE)
  if color then t:SetVertexColor(color[1], color[2], color[3], alpha or 1) end
  return t
end

--- Borde de 1 px. Devuelve un objeto con :Color(color, alfa).
function UI.Border(f, color, alpha)
  local b = {}
  for i = 1, 4 do b[i] = UI.Tex(f, "BORDER", color or C.line, alpha) end
  b[1]:SetPoint("TOPLEFT"); b[1]:SetPoint("TOPRIGHT"); b[1]:SetHeight(1)
  b[2]:SetPoint("BOTTOMLEFT"); b[2]:SetPoint("BOTTOMRIGHT"); b[2]:SetHeight(1)
  b[3]:SetPoint("TOPLEFT"); b[3]:SetPoint("BOTTOMLEFT"); b[3]:SetWidth(1)
  b[4]:SetPoint("TOPRIGHT"); b[4]:SetPoint("BOTTOMRIGHT"); b[4]:SetWidth(1)
  function b:Color(c, a) for i = 1, 4 do self[i]:SetVertexColor(c[1], c[2], c[3], a or 1) end end
  return b
end

function UI.Text(parent, size, color, flags)
  local t = parent:CreateFontString(nil, "OVERLAY")
  t:SetFont(UI.FONT, size or 12, flags)
  t:SetJustifyH("LEFT")
  color = color or C.text
  t:SetTextColor(color[1], color[2], color[3])
  if not flags then t:SetShadowColor(0, 0, 0, 0.8); t:SetShadowOffset(1, -1) end
  return t
end
--- Texto de una sola línea (se corta con «...» si no cabe).
function UI.Line(parent, size, color, flags)
  local t = UI.Text(parent, size, color, flags)
  t:SetHeight((size or 12) + 3)
  return t
end

function UI.Icon(parent, size, path)
  local t = parent:CreateTexture(nil, "ARTWORK")
  t:SetWidth(size); t:SetHeight(size)
  t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  if path then t:SetTexture(path) end
  return t
end

function UI.ClassIcon(tex, class)
  local co = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
  if co then
    tex:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
    tex:SetTexCoord(co[1] + 0.015, co[2] - 0.015, co[3] + 0.015, co[4] - 0.015)
  else
    tex:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark"); tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  end
end

--- Ayuda al pasar el ratón: título y líneas (texto o función que las devuelve).
function UI.Tip(f, title, ...)
  f.tipTitle, f.tipLines = title, { ... }
  if f.tipHooked then return f end
  f.tipHooked = true
  f:HookScript("OnEnter", function(s)
    if not s.tipTitle then return end
    GameTooltip:SetOwner(s, s.tipAnchor or "ANCHOR_TOP")
    GameTooltip:AddLine(s.tipTitle, C.gold[1], C.gold[2], C.gold[3])
    for _, l in ipairs(s.tipLines) do
      if type(l) == "function" then l = l(s) end
      if l and l ~= "" then GameTooltip:AddLine(l, 1, 1, 1, true) end
    end
    GameTooltip:Show()
  end)
  f:HookScript("OnLeave", function() GameTooltip:Hide() end)
  return f
end

-------------------------------------------------------------------------------
-- Botones: "main" (acento), "soft" (tarjeta), "ghost" (sin fondo), "danger"
-------------------------------------------------------------------------------
local function paintButton(b)
  local on, over = b.active, b.over
  local s = b.style
  if s == "main" or on then
    local k = s == "danger" and C.bad or C.accent
    local m = (b.off and 0.35) or (over and 1.15) or 0.92
    b.bg:SetVertexColor(math.min(1, k[1] * m), math.min(1, k[2] * m), math.min(1, k[3] * m), 1)
    b.edge:Color(k, over and 1 or 0.6)
    b.label:SetTextColor(1, 1, 1)
  elseif s == "danger" then
    b.bg:SetVertexColor(C.bad[1] * 0.30, C.bad[2] * 0.30, C.bad[3] * 0.30, over and 1 or 0.7)
    b.edge:Color(C.bad, over and 0.9 or 0.45)
    b.label:SetTextColor(1, 0.75, 0.72)
  elseif s == "ghost" then
    b.bg:SetVertexColor(C.cardHi[1], C.cardHi[2], C.cardHi[3], over and 0.9 or 0)
    b.edge:Color(C.line, 0)
    local c = over and C.text or C.dim
    b.label:SetTextColor(c[1], c[2], c[3])
  else
    local c = over and C.cardHi or C.card
    b.bg:SetVertexColor(c[1], c[2], c[3], 1)
    b.edge:Color(over and C.lineHi or C.line, 1)
    b.label:SetTextColor(C.text[1], C.text[2], C.text[3])
  end
  b:SetAlpha(b.off and 0.45 or 1)
end

local BM = {}
function BM:SetText(t) self.label:SetText(t or "") end
function BM:GetText() return self.label:GetText() end
function BM:SetActive(v) self.active = v and true or false; paintButton(self) end
function BM:SetOn(v) self.off = not v; if v then self:Enable() else self:Disable() end; paintButton(self) end
function BM:SetStyle(s) self.style = s; paintButton(self) end
--- Ancho según el texto (y el icono).
function BM:Fit(pad) self:SetWidth(self.label:GetStringWidth() + (self.icon and 22 or 0) + (pad or 22)); return self end

function UI.Button(parent, text, w, h, style, fn, icon)
  local b = CreateFrame("Button", nil, parent)
  b:SetWidth(w or 120); b:SetHeight(h or 26)
  b.style = style or "soft"
  b.bg = UI.Tex(b, "BACKGROUND", C.card); b.bg:SetAllPoints()
  b.edge = UI.Border(b, C.line)
  b.label = UI.Line(b, 12); b.label:SetJustifyH("CENTER")
  if icon then
    b.icon = UI.Icon(b, math.min(18, (h or 26) - 6), icon); b.icon:SetPoint("LEFT", 6, 0)
    b.label:SetPoint("LEFT", b.icon, "RIGHT", 4, 0); b.label:SetPoint("RIGHT", -6, 0)
  else
    b.label:SetPoint("LEFT", 5, 0); b.label:SetPoint("RIGHT", -5, 0)
  end
  for k, f in pairs(BM) do b[k] = f end
  b:SetText(text)
  b:SetScript("OnEnter", function(s) s.over = true; paintButton(s) end)
  b:SetScript("OnLeave", function(s) s.over = false; paintButton(s) end)
  b:SetScript("OnMouseDown", function(s) if not s.off then s.bg:SetAlpha(0.75) end end)
  b:SetScript("OnMouseUp", function(s) s.bg:SetAlpha(1); paintButton(s) end)
  if fn then b:SetScript("OnClick", function(s, m) call(fn, s, m) end) end
  paintButton(b)
  return b
end

--- Botón cuadrado con icono del juego.
function UI.IconButton(parent, icon, size, fn, title, ...)
  local b = CreateFrame("Button", nil, parent)
  b:SetWidth(size); b:SetHeight(size)
  b.bg = UI.Tex(b, "BACKGROUND", C.card); b.bg:SetAllPoints()
  b.icon = UI.Icon(b, size - 4, icon); b.icon:SetPoint("CENTER")
  b.edge = UI.Border(b, C.line)
  b:SetScript("OnEnter", function(s) s.edge:Color(C.gold) end)
  b:SetScript("OnLeave", function(s) s.edge:Color(s.active and C.accent or C.line) end)
  if fn then b:RegisterForClicks("LeftButtonUp", "RightButtonUp"); b:SetScript("OnClick", function(s, m) call(fn, s, m) end) end
  function b:SetActive(v) self.active = v; self.edge:Color(v and C.accent or C.line) end
  if title then UI.Tip(b, title, ...) end
  return b
end

-------------------------------------------------------------------------------
-- Interruptor, deslizador, elección
-------------------------------------------------------------------------------
function UI.Switch(parent, get, set)
  local s = CreateFrame("Button", nil, parent)
  s:SetWidth(34); s:SetHeight(16)
  s.bg = UI.Tex(s, "BACKGROUND", C.cardHi); s.bg:SetAllPoints()
  s.edge = UI.Border(s, C.lineHi)
  s.knob = UI.Tex(s, "ARTWORK", C.text); s.knob:SetWidth(12); s.knob:SetHeight(10)
  function s:Update()
    local v = get and get() or false
    self.value = v
    self.knob:ClearAllPoints(); self.knob:SetPoint(v and "RIGHT" or "LEFT", v and -3 or 3, 0)
    local c = v and C.accent or C.cardHi
    self.bg:SetVertexColor(c[1], c[2], c[3], 1)
    local k = v and C.text or C.dim
    self.knob:SetVertexColor(k[1], k[2], k[3], 1)
  end
  s:SetScript("OnClick", function(self) call(set, not self.value); self:Update() end)
  s:SetScript("OnShow", s.Update)
  s:Update()
  return s
end

--- Fila de ajuste: título, explicación e interruptor a la derecha.
function UI.SwitchRow(parent, title, desc, get, set)
  local r = CreateFrame("Button", nil, parent)
  r:SetHeight(desc and 40 or 26)
  r.hl = UI.Tex(r, "BACKGROUND", C.cardHi, 0); r.hl:SetAllPoints()
  r.sw = UI.Switch(r, get, set); r.sw:SetPoint("RIGHT", -8, 0)
  r.t = UI.Line(r, 12); r.t:SetPoint("TOPLEFT", 8, desc and -5 or -6); r.t:SetPoint("RIGHT", r.sw, "LEFT", -10, 0); r.t:SetText(title)
  if desc then
    r.d = UI.Line(r, 10, C.dim); r.d:SetPoint("TOPLEFT", r.t, "BOTTOMLEFT", 0, -2); r.d:SetPoint("RIGHT", r.sw, "LEFT", -10, 0); r.d:SetText(desc)
    UI.Tip(r, title, desc)
  end
  r:HookScript("OnEnter", function(s) s.hl:SetAlpha(1); s.hl:SetVertexColor(C.cardHi[1], C.cardHi[2], C.cardHi[3], 0.6) end)
  r:HookScript("OnLeave", function(s) s.hl:SetVertexColor(C.cardHi[1], C.cardHi[2], C.cardHi[3], 0) end)
  r:SetScript("OnClick", function(s) s.sw:GetScript("OnClick")(s.sw) end)
  function r:Update() self.sw:Update() end
  return r
end

function UI.Slider(parent, w, min, max, step, get, set, fmt)
  local h = CreateFrame("Frame", nil, parent)
  h:SetWidth(w); h:SetHeight(20)
  local s = CreateFrame("Slider", nil, h)
  s:SetPoint("LEFT"); s:SetPoint("RIGHT", -48, 0); s:SetHeight(16)
  s:SetOrientation("HORIZONTAL")
  local track = UI.Tex(s, "BACKGROUND", C.cardHi); track:SetPoint("LEFT"); track:SetPoint("RIGHT"); track:SetHeight(4)
  s:SetThumbTexture(WHITE)
  local th = s:GetThumbTexture(); th:SetWidth(10); th:SetHeight(14); th:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1)
  s:SetMinMaxValues(min, max); s:SetValueStep(step)
  h.val = UI.Line(h, 12, C.gold); h.val:SetPoint("RIGHT", 0, 0); h.val:SetWidth(42); h.val:SetJustifyH("RIGHT")
  local quiet = false
  local function show(v) h.val:SetText(fmt and fmt(v) or tostring(v)) end
  function h:Update() quiet = true; local v = get() or min; s:SetValue(v); show(v); quiet = false end
  s:SetScript("OnValueChanged", function(_, v)
    if quiet then return end
    v = math.floor((v - min) / step + 0.5) * step + min
    v = math.floor(v * 100 + 0.5) / 100
    show(v); call(set, v)
  end)
  s:EnableMouseWheel(true)
  s:SetScript("OnMouseWheel", function(_, d) s:SetValue(s:GetValue() + d * step) end)
  h:SetScript("OnShow", h.Update)
  h:Update()
  return h
end

--- Elección con menú. options: { { valor, nombre }, ... } o función que la devuelve.
function UI.Choice(parent, w, options, get, set)
  local b
  local function opts() return type(options) == "function" and options() or options end
  b = UI.Button(parent, "", w, 24, "soft", function(s)
    local items = {}
    for _, o in ipairs(opts()) do items[#items + 1] = { text = o[2], checked = get() == o[1], func = function() call(set, o[1]); b:Update() end } end
    UI.Menu(s, items)
  end)
  b.label:SetJustifyH("LEFT"); b.label:ClearAllPoints(); b.label:SetPoint("LEFT", 8, 0); b.label:SetPoint("RIGHT", -18, 0)
  b.arrow = UI.Text(b, 10, C.dim); b.arrow:SetPoint("RIGHT", -7, 0); b.arrow:SetText("v")
  function b:Update()
    local v, n = get(), nil
    for _, o in ipairs(opts()) do if o[1] == v then n = o[2] end end
    self:SetText(n or "Elegir...")
  end
  b:SetScript("OnShow", b.Update)
  b:Update()
  return b
end

-------------------------------------------------------------------------------
-- Casillas de texto
-------------------------------------------------------------------------------
function UI.Edit(parent, w, h, hint, onChange, onEnter)
  local e = CreateFrame("EditBox", nil, parent)
  e:SetWidth(w or 160); e:SetHeight(h or 24)
  e:SetAutoFocus(false); e:SetFont(UI.FONT, 12); e:SetTextInsets(8, 8, 0, 0)
  e:SetTextColor(C.text[1], C.text[2], C.text[3])
  e.bg = UI.Tex(e, "BACKGROUND", C.rail); e.bg:SetAllPoints()
  e.edge = UI.Border(e, C.line)
  e.hint = UI.Line(e, 12, C.faint); e.hint:SetPoint("LEFT", 8, 0); e.hint:SetPoint("RIGHT", -6, 0); e.hint:SetText(hint or "")
  local function upd(s) UI.Shown(s.hint, (s:GetText() or "") == "" and not s.focused) end
  e:SetScript("OnEditFocusGained", function(s) s.focused = true; s.edge:Color(C.accent); upd(s) end)
  e:SetScript("OnEditFocusLost", function(s) s.focused = false; s.edge:Color(C.line); upd(s) end)
  e:SetScript("OnEscapePressed", e.ClearFocus)
  e:SetScript("OnEnterPressed", function(s) s:ClearFocus(); call(onEnter, s:GetText() or "", s) end)
  e:SetScript("OnTextChanged", function(s) upd(s); if not s.quiet then call(onChange, s:GetText() or "", s) end end)
  --- Pone texto sin avisar del cambio.
  function e:Put(t) self.quiet = true; self:SetText(t or ""); self.quiet = false; upd(self) end
  return e
end

--- Casilla de varias líneas con desplazamiento.
function UI.MultiEdit(parent, onChange)
  local f = CreateFrame("Frame", nil, parent)
  f.bg = UI.Tex(f, "BACKGROUND", C.rail); f.bg:SetAllPoints()
  f.edge = UI.Border(f, C.line)
  local sf = CreateFrame("ScrollFrame", nil, f); sf:SetPoint("TOPLEFT", 8, -6); sf:SetPoint("BOTTOMRIGHT", -8, 6)
  local e = CreateFrame("EditBox", nil, sf)
  e:SetMultiLine(true); e:SetAutoFocus(false); e:SetFont(UI.FONT, 12); e:SetWidth(200); e:SetHeight(40)
  e:SetTextColor(C.text[1], C.text[2], C.text[3])
  sf:SetScrollChild(e)
  sf:SetScript("OnSizeChanged", function(_, w) e:SetWidth(math.max(40, w)) end)
  f:EnableMouse(true); f:SetScript("OnMouseDown", function() e:SetFocus() end)
  sf:EnableMouseWheel(true)
  sf:SetScript("OnMouseWheel", function(s, d) s:SetVerticalScroll(math.max(0, math.min(s:GetVerticalScrollRange(), s:GetVerticalScroll() - d * 28))) end)
  e:SetScript("OnCursorChanged", function(_, _, y, _, h)
    local top, view = sf:GetVerticalScroll(), sf:GetHeight()
    y = -y
    if y < top then sf:SetVerticalScroll(math.max(0, y)) elseif y + h > top + view then sf:SetVerticalScroll(y + h - view) end
  end)
  e:SetScript("OnEscapePressed", e.ClearFocus)
  e:SetScript("OnEditFocusGained", function() f.edge:Color(C.accent) end)
  e:SetScript("OnEditFocusLost", function() f.edge:Color(C.line) end)
  local quiet = false
  e:SetScript("OnTextChanged", function(s) if not quiet then call(onChange, s:GetText() or "") end end)
  function f:Put(t) quiet = true; e:SetText(t or ""); quiet = false end
  function f:Get() return e:GetText() or "" end
  f.edit = e
  return f
end

-------------------------------------------------------------------------------
-- Tarjeta
-------------------------------------------------------------------------------
function UI.Card(parent, title, icon)
  local f = CreateFrame("Frame", nil, parent)
  f.bg = UI.Tex(f, "BACKGROUND", C.card, 0.92); f.bg:SetAllPoints()
  f.edge = UI.Border(f, C.line)
  if title then
    f.bar = UI.Tex(f, "ARTWORK", C.accent); f.bar:SetWidth(3); f.bar:SetHeight(16); f.bar:SetPoint("TOPLEFT", 0, -9)
    if icon then f.icon = UI.Icon(f, 18, icon); f.icon:SetPoint("TOPLEFT", 12, -8) end
    f.title = UI.Line(f, 13, C.gold); f.title:SetPoint("TOPLEFT", icon and 36 or 12, -9); f.title:SetPoint("RIGHT", -10, 0)
    f.title:SetText(title)
  end
  return f
end

-------------------------------------------------------------------------------
-- Desplazamiento libre y listas largas (solo crean las filas que se ven)
-------------------------------------------------------------------------------
local function thumb(owner, onDrag)
  local t = CreateFrame("Button", nil, owner)
  t:SetWidth(6); t:SetHeight(30)
  t.tex = UI.Tex(t, "ARTWORK", C.lineHi, 0.9); t.tex:SetAllPoints()
  t:SetScript("OnEnter", function(s) s.tex:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1) end)
  t:SetScript("OnLeave", function(s) s.tex:SetVertexColor(C.lineHi[1], C.lineHi[2], C.lineHi[3], 0.9) end)
  t:SetScript("OnMouseDown", function(s)
    local _, y0 = GetCursorPosition()
    local start = s.frac or 0
    s:SetScript("OnUpdate", function()
      local _, y = GetCursorPosition()
      local room = owner:GetHeight() - s:GetHeight()
      if room > 0 then onDrag(math.max(0, math.min(1, start + (y0 - y) / s:GetEffectiveScale() / room))) end
    end)
  end)
  t:SetScript("OnMouseUp", function(s) s:SetScript("OnUpdate", nil) end)
  t:SetScript("OnHide", function(s) s:SetScript("OnUpdate", nil) end)
  function t:Place(frac, view, total)
    if total <= view + 0.5 then self:Hide() return end
    self.frac = frac
    local h = math.max(24, owner:GetHeight() * view / total)
    self:SetHeight(h); self:ClearAllPoints()
    self:SetPoint("TOPRIGHT", owner, "TOPRIGHT", 8, -(owner:GetHeight() - h) * frac)
    self:Show()
  end
  return t
end

--- Zona que se desplaza. Pon las piezas en f.child y llama a f:Fit(altura).
function UI.Scroll(parent)
  local sf = CreateFrame("ScrollFrame", nil, parent)
  local ch = CreateFrame("Frame", nil, sf); ch:SetWidth(100); ch:SetHeight(10)
  sf:SetScrollChild(ch); sf.child = ch
  sf.total = 10
  local th
  local function upd()
    local range = math.max(0, sf.total - sf:GetHeight())
    local v = math.min(range, sf:GetVerticalScroll())
    sf:SetVerticalScroll(v)
    th:Place(range > 0 and v / range or 0, sf:GetHeight(), sf.total)
  end
  th = thumb(sf, function(fr) sf:SetVerticalScroll(fr * math.max(0, sf.total - sf:GetHeight())); upd() end)
  sf:EnableMouseWheel(true)
  sf:SetScript("OnMouseWheel", function(_, d)
    sf:SetVerticalScroll(math.max(0, math.min(math.max(0, sf.total - sf:GetHeight()), sf:GetVerticalScroll() - d * 40))); upd()
  end)
  sf:SetScript("OnSizeChanged", function(_, w) ch:SetWidth(math.max(10, w)); upd() end)
  function sf:Fit(h) self.total = math.max(1, h); ch:SetHeight(self.total); upd() end
  return sf
end

--- Lista: create(fila) una vez por fila, fill(fila, elemento, i) al pintar. fila.item y fila.index siempre puestos.
function UI.List(parent, rowH, create, fill)
  local l = CreateFrame("Frame", nil, parent)
  l.rows, l.data, l.off = {}, {}, 0
  local th
  local function count() return math.max(1, math.floor((l:GetHeight() + 1) / rowH)) end
  function l:Paint()
    local n = count()
    local max = math.max(0, #self.data - n)
    self.off = math.max(0, math.min(max, self.off))
    for i = 1, math.max(n, #self.rows) do
      local item = i <= n and self.data[i + self.off]
      local r = self.rows[i]
      if item and not r then
        r = CreateFrame("Button", nil, self); self.rows[i] = r
        r:SetHeight(rowH - 1); r:SetPoint("TOPLEFT", 0, -(i - 1) * rowH); r:SetPoint("RIGHT")
        r.bg = UI.Tex(r, "BACKGROUND", C.cardHi, 0.35); r.bg:SetAllPoints()
        r.mark = UI.Tex(r, "ARTWORK", C.accent); r.mark:SetWidth(2); r.mark:SetPoint("TOPLEFT"); r.mark:SetPoint("BOTTOMLEFT"); r.mark:Hide()
        r.Color = function(s) s.bg:SetVertexColor(C.cardHi[1], C.cardHi[2], C.cardHi[3], (s.over or s.sel) and 1 or 0.35) end
        r.Select = function(s, v) s.sel = v; UI.Shown(s.mark, v); s:Color() end
        r:SetScript("OnEnter", function(s) s.over = true; s:Color(); call(s.enter, s) end)
        r:SetScript("OnLeave", function(s) s.over = false; s:Color(); GameTooltip:Hide() end)
        create(r)
      end
      if r then
        if item then r.item, r.index = item, i + self.off; r:Show(); fill(r, item, i + self.off) else r.item = nil; r:Hide() end
      end
    end
    th:Place(max > 0 and self.off / max or 0, n, #self.data)
  end
  th = thumb(l, function(fr) l.off = math.floor(fr * math.max(0, #l.data - count()) + 0.5); l:Paint() end)
  function l:SetData(d) self.data = d or {}; self:Paint() end
  l:EnableMouseWheel(true)
  l:SetScript("OnMouseWheel", function(s, d) s.off = s.off - d * 2; s:Paint() end)
  l:SetScript("OnSizeChanged", function(s) s:Paint() end)
  return l
end

-------------------------------------------------------------------------------
-- Menú: { text, title, checked, func, sub = tabla o función, icon, color }
-------------------------------------------------------------------------------
local menu
function UI.Menu(anchor, items)
  if not menu then
    menu = CreateFrame("Frame", nil, UIParent)
    menu:SetFrameStrata("FULLSCREEN_DIALOG"); menu:SetClampedToScreen(true); menu:EnableMouse(true)
    menu.bg = UI.Tex(menu, "BACKGROUND", C.rail, 0.99); menu.bg:SetAllPoints(); menu.edge = UI.Border(menu, C.lineHi)
    menu.rows = {}
    local cat = CreateFrame("Button", nil, UIParent)
    cat:SetAllPoints(UIParent); cat:SetFrameStrata("FULLSCREEN"); cat:RegisterForClicks("AnyUp"); cat:Hide()
    cat:SetScript("OnClick", function() menu:Hide() end)
    menu.cat = cat
    menu:SetScript("OnHide", function() cat:Hide() end)
  end
  if menu:IsShown() and menu.anchor == anchor and menu.items == items then menu:Hide() return end
  menu.anchor, menu.items = anchor, items
  local function fill(list, back)
    local y, w = -5, 150
    local all = {}
    if back then all[1] = { text = "< Volver", back = true, color = C.dim } end
    for _, it in ipairs(list) do all[#all + 1] = it end
    for i, it in ipairs(all) do
      local r = menu.rows[i]
      if not r then
        r = CreateFrame("Button", nil, menu); menu.rows[i] = r
        r:SetHeight(21)
        r.hl = r:CreateTexture(nil, "HIGHLIGHT"); r.hl:SetTexture(WHITE); r.hl:SetAllPoints(); r.hl:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 0.35)
        r.ic = UI.Icon(r, 15); r.ic:SetPoint("LEFT", 8, 0)
        r.chk = UI.Tex(r, "ARTWORK", C.accent); r.chk:SetWidth(6); r.chk:SetHeight(6); r.chk:SetPoint("LEFT", 9, 0)
        r.t = UI.Line(r, 12); r.t:SetPoint("LEFT", 26, 0)
      end
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 1, y); r:SetPoint("RIGHT", -1, 0)
      r.t:SetWidth(0); r.t:SetText((it.text or "") .. (it.sub and "  >" or ""))
      local c = it.title and C.gold or it.color or C.text
      r.t:SetTextColor(c[1], c[2], c[3])
      UI.Shown(r.chk, it.checked); UI.Shown(r.ic, it.icon); if it.icon then r.ic:SetTexture(it.icon) end
      r:EnableMouse(not it.title)
      r:SetScript("OnClick", function()
        if it.back then fill(menu.items)
        elseif it.sub then fill(type(it.sub) == "function" and it.sub() or it.sub, true)
        else menu:Hide(); call(it.func) end
      end)
      w = math.max(w, r.t:GetStringWidth() + 46)
      r:Show(); y = y - 21
    end
    for i = #all + 1, #menu.rows do menu.rows[i]:Hide() end
    menu:SetWidth(w); menu:SetHeight(-y + 5)
  end
  fill(items)
  menu:ClearAllPoints()
  menu:SetScale(anchor and anchor.GetEffectiveScale and math.max(0.6, anchor:GetEffectiveScale() / UIParent:GetEffectiveScale()) or 1)
  if anchor then menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2) else menu:SetPoint("CENTER") end
  menu.cat:Show(); menu:Show(); menu:Raise()
end

-------------------------------------------------------------------------------
-- Diálogos: pregunta de texto, confirmación y texto largo (copiar y pegar)
-------------------------------------------------------------------------------
local dlg
local function dialog()
  if dlg then return dlg end
  dlg = CreateFrame("Frame", nil, UIParent)
  dlg:SetFrameStrata("FULLSCREEN_DIALOG"); dlg:SetWidth(420); dlg:SetHeight(150); dlg:SetPoint("CENTER", 0, 80); dlg:EnableMouse(true)
  dlg.bg = UI.Tex(dlg, "BACKGROUND", C.bg, 0.99); dlg.bg:SetAllPoints(); dlg.edge = UI.Border(dlg, C.accent)
  dlg.t = UI.Text(dlg, 13, C.text); dlg.t:SetPoint("TOPLEFT", 16, -16); dlg.t:SetPoint("RIGHT", -16, 0)
  dlg.e = UI.Edit(dlg, 388, 26, nil, nil, function() dlg.accept() end); dlg.e:SetPoint("BOTTOMLEFT", 16, 52)
  dlg.e:SetScript("OnEscapePressed", function() dlg:Hide() end)
  dlg.m = UI.MultiEdit(dlg); dlg.m:SetPoint("TOPLEFT", 16, -52); dlg.m:SetPoint("BOTTOMRIGHT", -16, 52)
  dlg.m.edit:SetScript("OnEscapePressed", function() dlg:Hide() end)
  dlg.accept = function() local fn, v = dlg.fn, dlg.kind == "long" and dlg.m:Get() or dlg.e:GetText(); dlg:Hide(); call(fn, v) end
  dlg.ok = UI.Button(dlg, "Aceptar", 120, 26, "main", function() dlg.accept() end); dlg.ok:SetPoint("BOTTOMRIGHT", -16, 14)
  dlg.no = UI.Button(dlg, "Cancelar", 100, 26, "soft", function() dlg:Hide() end); dlg.no:SetPoint("RIGHT", dlg.ok, "LEFT", -8, 0)
  return dlg
end
local function open(kind, text, value, fn, ok)
  local d = dialog()
  d.kind, d.fn = kind, fn
  d.t:SetText(text)
  UI.Shown(d.e, kind == "ask"); UI.Shown(d.m, kind == "long"); UI.Shown(d.no, fn)
  d.ok:SetText(ok or (fn and "Aceptar") or "Cerrar"); d.ok:SetStyle(kind == "yes" and "danger" or "main")
  d:SetWidth(kind == "long" and 560 or 420); d:SetHeight(kind == "long" and 360 or 150)
  d:Show(); d:Raise()
  if kind == "ask" then d.e:Put(value); d.e:SetFocus(); d.e:HighlightText()
  elseif kind == "long" then d.m:Put(value); d.m.edit:SetFocus(); d.m.edit:HighlightText() end
end
function UI.Ask(text, value, fn) open("ask", text, value or "", fn) end
function UI.Confirm(text, fn, ok) open("yes", text, nil, fn, ok or "Sí, hazlo") end
--- Texto largo: sin fn es solo para copiar.
function UI.Long(text, value, fn, ok) open("long", text, value or "", fn, ok) end

-------------------------------------------------------------------------------
-- Ventana con carril de secciones
--   opt: name, title, sub, logo, w, h, saved() -> tabla { point }, credit, onShow
--   sección: { key, name, icon, group, order, desc, build(pág), show(pág, arg), badge() }
-------------------------------------------------------------------------------
function UI.Window(opt)
  local W = { sections = {}, pages = {}, opt = opt }
  local RAIL = opt.rail or 184

  function W:Add(s)
    s.order = s.order or 50
    self.sections[#self.sections + 1] = s
    table.sort(self.sections, function(a, b) return a.order < b.order end)
  end
  function W:Get(key) for _, s in ipairs(self.sections) do if s.key == key then return s end end end

  local function create()
    local f = CreateFrame("Frame", opt.name, UIParent)
    W.frame = f
    f:SetWidth(opt.w); f:SetHeight(opt.h); f:SetFrameStrata("HIGH"); f:SetToplevel(true)
    f:EnableMouse(true); f:SetMovable(true); f:SetClampedToScreen(true); f:Hide()
    tinsert(UISpecialFrames, opt.name)
    f.bg = UI.Tex(f, "BACKGROUND", C.bg, 0.97); f.bg:SetAllPoints()
    f.edge = UI.Border(f, C.lineHi)
    -- carril
    local rail = CreateFrame("Frame", nil, f)
    rail:SetPoint("TOPLEFT", 1, -1); rail:SetPoint("BOTTOMLEFT", 1, 1); rail:SetWidth(RAIL)
    rail.bg = UI.Tex(rail, "BACKGROUND", C.rail); rail.bg:SetAllPoints()
    rail.ln = UI.Tex(rail, "BORDER", C.line); rail.ln:SetWidth(1); rail.ln:SetPoint("TOPRIGHT"); rail.ln:SetPoint("BOTTOMRIGHT")
    rail.logo = rail:CreateTexture(nil, "ARTWORK"); rail.logo:SetWidth(46); rail.logo:SetHeight(46); rail.logo:SetPoint("TOPLEFT", 10, -9); rail.logo:SetTexture(opt.logo)
    rail.t = UI.Line(rail, 15, C.gold); rail.t:SetPoint("TOPLEFT", rail.logo, "TOPRIGHT", 8, -7); rail.t:SetPoint("RIGHT", -4, 0); rail.t:SetText(opt.title)
    rail.s = UI.Line(rail, 10, C.dim); rail.s:SetPoint("TOPLEFT", rail.t, "BOTTOMLEFT", 0, -1); rail.s:SetPoint("RIGHT", -4, 0); rail.s:SetText(opt.sub or "")
    rail.c = UI.Text(rail, 9, C.faint); rail.c:SetPoint("BOTTOMLEFT", 10, 8); rail.c:SetPoint("RIGHT", -8, 0); rail.c:SetText(opt.credit or "")
    local y, last = -68, nil
    W.nav = {}
    for _, s in ipairs(W.sections) do
      if s.group and s.group ~= last then
        last = s.group
        local g = UI.Line(rail, 9, C.faint); g:SetPoint("TOPLEFT", 12, y - 4); g:SetText(s.group:upper()); y = y - 18
      end
      local b = CreateFrame("Button", nil, rail)
      b:SetHeight(28); b:SetPoint("TOPLEFT", 0, y); b:SetPoint("RIGHT", -1, 0)
      b.bg = UI.Tex(b, "BACKGROUND", C.cardHi, 0); b.bg:SetAllPoints()
      b.mk = UI.Tex(b, "ARTWORK", C.accent); b.mk:SetWidth(3); b.mk:SetPoint("TOPLEFT"); b.mk:SetPoint("BOTTOMLEFT")
      b.ic = UI.Icon(b, 18, s.icon); b.ic:SetPoint("LEFT", 13, 0)
      b.t = UI.Line(b, 12); b.t:SetPoint("LEFT", b.ic, "RIGHT", 8, 0); b.t:SetPoint("RIGHT", -28, 0); b.t:SetText(s.name)
      b.n = UI.Line(b, 11, C.gold); b.n:SetPoint("RIGHT", -10, 0)
      b.Paint = function(self)
        local on = W.key == s.key
        UI.Shown(self.mk, on)
        self.bg:SetVertexColor(C.cardHi[1], C.cardHi[2], C.cardHi[3], on and 1 or (self.over and 0.55 or 0))
        local c = on and C.text or C.dim; self.t:SetTextColor(c[1], c[2], c[3])
        self.ic:SetAlpha(on and 1 or 0.7)
        self.n:SetText(s.badge and s.badge() or "")
      end
      b:SetScript("OnEnter", function(self) self.over = true; self:Paint() end)
      b:SetScript("OnLeave", function(self) self.over = false; self:Paint() end)
      b:SetScript("OnClick", function() PlaySound("igMainMenuOptionCheckBoxOn"); W:Open(s.key) end)
      if s.desc then b.tipAnchor = "ANCHOR_RIGHT"; UI.Tip(b, s.name, s.desc) end
      W.nav[#W.nav + 1] = b
      y = y - 29
    end
    -- cabecera (también sirve para mover)
    local head = CreateFrame("Frame", nil, f)
    head:SetPoint("TOPLEFT", RAIL + 1, -1); head:SetPoint("TOPRIGHT", -1, -1); head:SetHeight(52)
    head:EnableMouse(true); head:RegisterForDrag("LeftButton")
    local function stop()
      f:StopMovingOrSizing()
      local p, _, rp, x, yy = f:GetPoint()
      local db = opt.saved(); db.point = { p, rp, math.floor(x + 0.5), math.floor(yy + 0.5) }
    end
    head:SetScript("OnDragStart", function() f:StartMoving() end); head:SetScript("OnDragStop", stop)
    rail:EnableMouse(true); rail:RegisterForDrag("LeftButton")
    rail:SetScript("OnDragStart", function() f:StartMoving() end); rail:SetScript("OnDragStop", stop)
    head.t = UI.Line(head, 18, C.text); head.t:SetPoint("TOPLEFT", 18, -9)
    head.d = UI.Line(head, 11, C.dim); head.d:SetPoint("TOPLEFT", 18, -31); head.d:SetPoint("RIGHT", -50, 0)
    head.ln = UI.Tex(head, "BORDER", C.line); head.ln:SetHeight(1); head.ln:SetPoint("BOTTOMLEFT"); head.ln:SetPoint("BOTTOMRIGHT")
    f.head = head
    local x = UI.Button(head, "×", 26, 26, "ghost", function() f:Hide() end); x:SetPoint("TOPRIGHT", -10, -10); x.label:SetFont(UI.FONT, 18)
    f.body = CreateFrame("Frame", nil, f); f.body:SetPoint("TOPLEFT", RAIL + 1, -53); f.body:SetPoint("BOTTOMRIGHT", -1, 1)
    -- aviso breve abajo
    f.toast = CreateFrame("Frame", nil, f); f.toast:SetHeight(28); f.toast:SetPoint("BOTTOM", f.body, "BOTTOM", 0, 12); f.toast:SetFrameLevel(f:GetFrameLevel() + 60); f.toast:Hide()
    f.toast.bg = UI.Tex(f.toast, "BACKGROUND", C.rail, 0.97); f.toast.bg:SetAllPoints(); f.toast.edge = UI.Border(f.toast, C.accent)
    f.toast.t = UI.Line(f.toast, 12); f.toast.t:SetPoint("CENTER")
    f.toast:SetScript("OnUpdate", function(s, el) s.left = s.left - el; if s.left <= 0 then s:Hide() elseif s.left < 0.4 then s:SetAlpha(s.left / 0.4) end end)
    f:SetScript("OnShow", function() PlaySound("igCharacterInfoOpen"); call(opt.onShow) end)
    f:SetScript("OnHide", function() PlaySound("igCharacterInfoClose"); call(opt.onHide) end)
  end

  function W:Fit()
    -- si la pantalla es pequeña, la ventana se encoge sola
    local db = opt.saved()
    local s = math.min(1, (UIParent:GetHeight() - 20) / opt.h, (UIParent:GetWidth() - 20) / opt.w)
    self.frame:SetScale(math.max(0.5, s * (db.scale or 1)))
    local p = db.point
    self.frame:ClearAllPoints()
    if p then self.frame:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else self.frame:SetPoint("CENTER") end
  end

  function W:Open(key, arg)
    if not self.frame then create() end
    local db = opt.saved()
    local s = self:Get(key or db.section) or self.sections[1]
    if not self.frame:IsShown() then self:Fit(); self.frame:Show() end
    if self.key and self.key ~= s.key and self.pages[self.key] then self.pages[self.key]:Hide() end
    self.key, db.section = s.key, s.key
    local pg = self.pages[s.key]
    if not pg then
      pg = CreateFrame("Frame", nil, self.frame.body); pg:SetAllPoints(); pg:Hide()
      pg:SetWidth(opt.w - RAIL - 2); pg:SetHeight(opt.h - 54)
      self.pages[s.key] = pg
      call(s.build, pg)
    end
    self.frame.head.t:SetText(s.name); self.frame.head.d:SetText(s.desc or "")
    pg:Show()
    call(s.show, pg, arg)
    for _, b in ipairs(self.nav) do b:Paint() end
  end
  function W:IsOpen(key) return self.frame and self.frame:IsShown() and (not key or self.key == key) or false end
  function W:Toggle() if self:IsOpen() then self.frame:Hide() else self:Open() end end
  function W:Page() return self.key and self.pages[self.key] end
  function W:Refresh()
    if not self:IsOpen() then return end
    local s = self:Get(self.key)
    if s then call(s.show, self.pages[self.key]) end
    for _, b in ipairs(self.nav) do b:Paint() end
  end
  --- Aviso breve en la ventana; si está cerrada, al chat con `fallback`.
  function W:Toast(text, color)
    if not self:IsOpen() then call(opt.print, text) return end
    local t = self.frame.toast
    t.t:SetText(text); t:SetWidth(t.t:GetStringWidth() + 36); t.edge:Color(color or C.accent); t.left = 3.5; t:SetAlpha(1); t:Show()
  end
  return W
end

-------------------------------------------------------------------------------
-- Botón del minimapa: { name, texture, saved() -> { angle, hide }, onClick(botón, ratón), tip = { título, ... } }
--   El icono va en ARTWORK y el resto con nombre «Background/Border», para que las bolsas de botones lo respeten.
-------------------------------------------------------------------------------
function UI.MinimapButton(o)
  local b = CreateFrame("Button", o.name, Minimap)
  b:SetWidth(32); b:SetHeight(32); b:SetFrameStrata("MEDIUM"); b:SetFrameLevel(8)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp"); b:RegisterForDrag("LeftButton")
  local ic = b:CreateTexture(o.name .. "Icon", "ARTWORK"); ic:SetWidth(21); ic:SetHeight(21); ic:SetPoint("CENTER"); ic:SetTexture(o.texture)
  b.icon = ic
  local bd = b:CreateTexture(o.name .. "Border", "OVERLAY"); bd:SetWidth(54); bd:SetHeight(54); bd:SetPoint("TOPLEFT"); bd:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local function place()
    local a = math.rad(o.saved().angle or 200)
    b:ClearAllPoints(); b:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * 80, math.sin(a) * 80)
  end
  b:SetScript("OnDragStart", function(s) s:SetScript("OnUpdate", function()
    local x, y = GetCursorPosition(); local sc = Minimap:GetEffectiveScale(); local cx, cy = Minimap:GetCenter()
    o.saved().angle = math.deg(math.atan2(y / sc - cy, x / sc - cx)); place()
  end) end)
  b:SetScript("OnDragStop", function(s) s:SetScript("OnUpdate", nil) end)
  b:SetScript("OnClick", function(s, m) call(o.onClick, s, m) end)
  b.tipAnchor = "ANCHOR_LEFT"
  UI.Tip(b, unpack(o.tip))
  function b:Apply() place(); UI.Shown(self, not o.saved().hide) end
  b:Apply()
  return b
end
