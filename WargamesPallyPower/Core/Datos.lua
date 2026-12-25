--[[ Wargames Pally Power 2 - Core/Datos.lua
     Datos del juego: clases (en el orden del protocolo PLPWR para entenderse con PallyPower), bendiciones,
     auras, sellos y prioridades propias para el reparto automático. Todo por id de hechizo (vale en cualquier idioma). ]]
local _, ns = ...
local W = ns.W
local D = {}
W.Data = D

-- Clases en el orden del protocolo (1-11). 11 = mascotas.
D.CLASSES = { "WARRIOR", "ROGUE", "PRIEST", "DRUID", "PALADIN", "HUNTER", "MAGE", "WARLOCK", "SHAMAN", "DEATHKNIGHT", "PET" }
D.CLASS_ID = {}
for i, c in ipairs(D.CLASSES) do D.CLASS_ID[c] = i end
D.NCLASS = #D.CLASSES

function D.ClassName(i)
  local c = D.CLASSES[i]
  if c == "PET" then return "Mascotas" end
  return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[c]) or c
end
function D.ClassIcon(tex, i)
  local c = D.CLASSES[i]
  if c == "PET" then tex:SetTexture("Interface\\Icons\\Ability_Hunter_BeastCall"); tex:SetTexCoord(0.08, 0.92, 0.08, 0.92) return end
  tex:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
  local co = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[c]
  if co then tex:SetTexCoord(co[1] + 0.015, co[2] - 0.015, co[3] + 0.015, co[4] - 0.015) end
end
function D.ClassRGB(i)
  local c = RAID_CLASS_COLORS[D.CLASSES[i]]
  if c then return c.r, c.g, c.b end
  return 0.6, 0.75, 0.5
end

-- Bendiciones: 1 Sabiduría, 2 Poderío, 3 Reyes, 4 Salvaguardia (orden del protocolo)
-- { menor (id), mayor (id), nombre corto, icono de la mayor }
D.BLESS = {
  { 19742, 25894, "Sabiduría" },
  { 19740, 25782, "Poderío" },
  { 20217, 25898, "Reyes" },
  { 20911, 25899, "Salvaguardia" },
}
D.NBLESS = 4
D.GREATER_TIME, D.NORMAL_TIME = 1800, 600

function D.BlessName(b, greater) local x = D.BLESS[b]; return x and GetSpellInfo(greater and x[2] or x[1]) end
function D.BlessIcon(b, greater)
  local x = D.BLESS[b]
  if not x then return "Interface\\Buttons\\UI-EmptySlot-Disabled" end
  return select(3, GetSpellInfo(greater == false and x[1] or x[2])) or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- Auras: 1 Devoción, 2 Reprensión, 3 Concentración, 4 Sombras, 5 Escarcha, 6 Fuego, 7 Cruzado
D.AURAS = { { 465, "Devoción" }, { 7294, "Reprensión" }, { 19746, "Concentración" }, { 19876, "Sombras" }, { 19888, "Escarcha" }, { 19891, "Fuego" }, { 32223, "Cruzado" } }
D.NAURA = #D.AURAS
function D.AuraName(a) local x = D.AURAS[a]; return x and GetSpellInfo(x[1]) end
function D.AuraIcon(a) local x = D.AURAS[a]; return x and select(3, GetSpellInfo(x[1])) or "Interface\\Buttons\\UI-EmptySlot-Disabled" end

-- Sellos
D.SEALS = { { 20164, "Justicia" }, { 20165, "Luz" }, { 20166, "Sabiduría" }, { 21084, "Rectitud" }, { 53720, "Mártir" },
            { 31801, "Venganza" }, { 20375, "Orden" }, { 53736, "Corrupción" }, { 31892, "Sangre" } }
function D.SealName(s) local x = D.SEALS[s]; return x and GetSpellInfo(x[1]) end
function D.SealIcon(s) local x = D.SEALS[s]; return x and select(3, GetSpellInfo(x[1])) or "Interface\\Buttons\\UI-EmptySlot-Disabled" end
D.RF = 25780     -- Furia recta
D.SYMBOL = 21177 -- Símbolo de reyes

-- Talentos que mejoran bendiciones y auras: { pestaña, índice }
D.TALENT_BLESS = { [1] = { 1, 10 }, [2] = { 3, 5 } }
D.TALENT_AURA = { [1] = { 2, 11 }, [2] = { 3, 14 }, [3] = { 1, 9 } }

-- Cuánto vale cada bendición para cada papel: { Sabiduría, Poderío, Reyes, Salvaguardia }
D.VALUE = {
  tank   = { 0, 45, 100, 80 },   -- aguantar
  tankM  = { 40, 30, 100, 80 },  -- paladín tanque: también gasta maná
  melee  = { 0, 80, 100, 15 },
  hybrid = { 35, 80, 100, 15 },  -- cuerpo a cuerpo o cazador con maná
  caster = { 80, 0, 100, 15 },
  pet    = { 0, 70, 100, 20 },
}
-- Papel por defecto de cada clase (el de cada jugador se afina en Reparto.lua)
D.KIND = { WARRIOR = "melee", ROGUE = "melee", DEATHKNIGHT = "melee", HUNTER = "hybrid", PALADIN = "hybrid", SHAMAN = "caster", DRUID = "caster",
  PRIEST = "caster", MAGE = "caster", WARLOCK = "caster", PET = "pet" }
D.KIND_NAME = { tank = "tanque", tankM = "tanque", melee = "cuerpo a cuerpo", hybrid = "cuerpo a cuerpo", caster = "lanzador o sanador", pet = "mascota" }

-- Reglas «inteligentes»: bendiciones que no sirven a una clase
D.USELESS = { WARRIOR = { [1] = true }, ROGUE = { [1] = true }, DEATHKNIGHT = { [1] = true }, PRIEST = { [2] = true }, MAGE = { [2] = true }, WARLOCK = { [2] = true } }

D.AURA_ORDER = { 1, 2, 3, 7, 4, 5, 6 }

-- Aura que conviene contra algunos jefes (id de criatura -> aura)
D.BOSS_AURA = {
  [36853] = 5, [38433] = 5, [32845] = 5, [15989] = 5, [15990] = 5,                       -- Sindragosa, Toravon, Hodir, Sapphiron, Kel'Thuzad
  [33118] = 6, [33186] = 6, [35013] = 6, [10184] = 6, [39747] = 6, [39863] = 6, [34780] = 6, -- Ignis, Razorscale, Koralon, Onyxia, Saviana, Halion, Jaraxxus
  [40142] = 4, [36855] = 4, [37970] = 4, [37955] = 4, [16011] = 4, [33271] = 4,          -- Halion crepuscular, Susurramuerte, Príncipes, Lana'thel, Loatheb, Vezax
}
D.MARKS = { "Sab", "Pod", "Rey", "Salv" }
