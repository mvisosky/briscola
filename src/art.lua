-- Procedural card art: every card is drawn with love.graphics once, into canvases.
local C = require "src.cards"
local lg = love.graphics

local Art = {}
Art.W, Art.H = 240, 400 -- native canvas size of a card (drawn scaled down)

local faces, back = {}, nil

---------------------------------------------------------------- palette
local P = {
  gold = { 0.86, 0.66, 0.18 }, goldD = { 0.52, 0.36, 0.06 }, goldL = { 1.0, 0.90, 0.52 },
  red = { 0.74, 0.12, 0.12 }, redD = { 0.42, 0.05, 0.06 },
  steel = { 0.62, 0.72, 0.86 }, steelD = { 0.25, 0.33, 0.50 }, steelL = { 0.90, 0.95, 1.0 },
  wood = { 0.55, 0.34, 0.15 }, woodD = { 0.30, 0.17, 0.06 }, woodL = { 0.75, 0.52, 0.28 },
  leaf = { 0.27, 0.55, 0.18 }, leafD = { 0.12, 0.32, 0.08 },
  ink = { 0.16, 0.10, 0.06 }, paper = { 0.97, 0.93, 0.82 }, paperD = { 0.88, 0.80, 0.63 },
  skin = { 0.96, 0.80, 0.66 }, skinD = { 0.78, 0.56, 0.42 },
  blue = { 0.16, 0.30, 0.62 }, green = { 0.16, 0.46, 0.26 }, purple = { 0.42, 0.16, 0.46 },
}
Art.P = P
Art.SUIT_COLOR = { { 0.72, 0.14, 0.12 }, { 0.80, 0.56, 0.08 }, { 0.20, 0.32, 0.60 }, { 0.22, 0.48, 0.20 } }

local function col(c, a) lg.setColor(c[1], c[2], c[3], a or 1) end
local function poly(mode, ...) lg.polygon(mode, ...) end

---------------------------------------------------------------- suit symbols
-- each drawn in a unit box approx -30..30 around the origin
local function drawCoppe()
  lg.setLineWidth(1.4)
  -- foot
  col(P.goldD); lg.ellipse("fill", 0, 27, 17, 5.5)
  col(P.gold); lg.ellipse("fill", 0, 26, 15, 4.2)
  -- stem
  col(P.goldD); poly("fill", -4, -2, 4, -2, 6, 25, -6, 25)
  col(P.gold); poly("fill", -2.5, -2, 2.5, -2, 4, 24, -4, 24)
  col(P.goldL); lg.rectangle("fill", -1.2, 0, 1.6, 22)
  -- knot
  col(P.goldD); lg.ellipse("fill", 0, 9, 7.5, 4.5)
  col(P.gold); lg.ellipse("fill", 0, 8.5, 6, 3.4)
  col(P.red); lg.circle("fill", 0, 8.5, 2)
  -- bowl
  col(P.goldD); lg.arc("fill", 0, -22, 22, 0, math.pi, 28)
  col(P.gold); lg.arc("fill", 0, -22, 20, 0, math.pi, 28)
  col(P.goldL, 0.8); lg.arc("fill", -7, -22, 9, math.pi * 0.5, math.pi, 12)
  -- gem band
  for i = -2, 2 do
    local x = i * 7
    local y = -13 - math.abs(i) * 1.5
    col(P.redD); lg.circle("fill", x, y, 2.6)
    col(P.red); lg.circle("fill", x - 0.4, y - 0.4, 1.8)
  end
  -- rim
  col(P.goldD); lg.ellipse("fill", 0, -22, 22, 5.5)
  col(P.redD); lg.ellipse("fill", 0, -22, 19, 3.8)
  col(P.red, 0.7); lg.ellipse("fill", 0, -21.6, 15, 2.4)
  col(P.goldL); lg.setLineWidth(1); lg.ellipse("line", 0, -22, 21, 5)
end

local function drawDenari()
  col(P.goldD); lg.circle("fill", 0, 0, 25, 48)
  col(P.gold); lg.circle("fill", 0, 0, 23, 48)
  -- sunburst rays
  for i = 0, 15 do
    local a = i / 16 * math.pi * 2
    local a1, a2 = a - 0.11, a + 0.11
    local r1, r2 = 9, 20
    col(i % 2 == 0 and P.goldL or P.goldD, 0.85)
    poly("fill", math.cos(a1) * r1, math.sin(a1) * r1, math.cos(a) * r2, math.sin(a) * r2,
      math.cos(a2) * r1, math.sin(a2) * r1)
  end
  -- dotted ring
  for i = 0, 23 do
    local a = i / 24 * math.pi * 2
    col(P.goldD); lg.circle("fill", math.cos(a) * 21.5, math.sin(a) * 21.5, 1.1)
  end
  -- rosette
  for i = 0, 7 do
    local a = i / 8 * math.pi * 2
    lg.push(); lg.rotate(a)
    col(P.red); lg.ellipse("fill", 5.5, 0, 4.5, 2.2)
    lg.pop()
  end
  col(P.goldL); lg.circle("fill", 0, 0, 3.4)
  col(P.redD); lg.circle("fill", 0, 0, 1.6)
  lg.setLineWidth(1.2); col(P.goldL, 0.8); lg.arc("line", "open", 0, 0, 23.5, math.pi * 1.05, math.pi * 1.55, 16)
end

local function drawSpade()
  lg.setLineWidth(1)
  -- blade
  col(P.steelD); poly("fill", 0, -33, 5.5, -24, 5.5, 13, -5.5, 13, -5.5, -24)
  col(P.steel); poly("fill", 0, -31, 4, -23.5, 4, 13, -4, 13, -4, -23.5)
  col(P.steelL); poly("fill", 0, -31, 0, 13, -4, 13, -4, -23.5)
  col(P.steelD, 0.6); lg.line(0, -27, 0, 12)
  -- crossguard
  col(P.goldD); lg.rectangle("fill", -15, 12, 30, 6, 2.5, 2.5)
  col(P.gold); lg.rectangle("fill", -14, 12.6, 28, 4.2, 2, 2)
  col(P.goldD); lg.circle("fill", -15, 15, 3.4); lg.circle("fill", 15, 15, 3.4)
  col(P.gold); lg.circle("fill", -15, 15, 2.3); lg.circle("fill", 15, 15, 2.3)
  col(P.red); lg.circle("fill", 0, 15, 2)
  -- grip
  col(P.redD); lg.rectangle("fill", -3, 18, 6, 11)
  col(P.goldL); for y = 19.5, 28, 2.6 do lg.line(-3, y, 3, y + 1.2) end
  -- pommel
  col(P.goldD); lg.circle("fill", 0, 31.5, 4.6)
  col(P.red); lg.circle("fill", 0, 31.5, 3.2)
  col(P.goldL); lg.circle("fill", -1, 30.5, 1)
end

local function drawBastoni()
  lg.setLineWidth(1.2)
  -- shaft
  col(P.woodD); poly("fill", -8, -27, 8, -27, 5.5, 29, -5.5, 29)
  col(P.wood); poly("fill", -6.5, -27, 6.5, -27, 4.2, 28.5, -4.2, 28.5)
  col(P.woodL); poly("fill", -4.5, -26, -1.5, -26, -1.5, 28, -3, 28)
  -- caps
  col(P.woodD); lg.ellipse("fill", 0, -27, 8.5, 4)
  col(P.woodL); lg.ellipse("fill", 0, -27.5, 6.5, 2.6)
  col(P.woodD); lg.ellipse("fill", 0, 29, 5.8, 2.6)
  -- knots
  local knots = { { -6, -14 }, { 5.5, -3 }, { -5, 9 }, { 4.5, 19 } }
  for _, k in ipairs(knots) do
    col(P.woodD); lg.ellipse("fill", k[1], k[2], 3.6, 2.4)
    col(P.wood); lg.ellipse("fill", k[1] * 0.92, k[2] - 0.4, 2.2, 1.3)
  end
  -- leaf sprigs
  local function leaf(x, y, a, s)
    lg.push(); lg.translate(x, y); lg.rotate(a)
    col(P.leafD); lg.ellipse("fill", s * 5, 0, s * 5.5, s * 2.4)
    col(P.leaf); lg.ellipse("fill", s * 5, -0.3, s * 4.5, s * 1.6)
    lg.pop()
  end
  leaf(6, -16, -0.5, 1); leaf(6, -16, 0.35, 0.8)
  leaf(-5, 7, math.pi + 0.5, 1); leaf(-5, 7, math.pi - 0.3, 0.75)
end

local SYMBOL = { drawCoppe, drawDenari, drawSpade, drawBastoni }

function Art.symbol(suit, x, y, s, rot)
  lg.push()
  lg.translate(x, y)
  if rot then lg.rotate(rot) end
  lg.scale(s or 1)
  SYMBOL[suit]()
  lg.pop()
end

---------------------------------------------------------------- frame & template
local function speckle(seed, x, y, w, h, n, c, a)
  local rng = love.math.newRandomGenerator(seed)
  for _ = 1, n do
    col(c, a * rng:random())
    lg.circle("fill", x + rng:random() * w, y + rng:random() * h, 0.6 + rng:random() * 1.2, 5)
  end
end

local function flourish(x, y, sx, sy, c)
  lg.push(); lg.translate(x, y); lg.scale(sx, sy)
  col(c); lg.setLineWidth(2)
  local curve = love.math.newBezierCurve({ 0, 0, 18, 0, 22, 10, 12, 14 })
  lg.line(curve:render(4))
  curve = love.math.newBezierCurve({ 0, 0, 0, 18, 10, 22, 14, 12 })
  lg.line(curve:render(4))
  lg.circle("fill", 12, 14, 2.2); lg.circle("fill", 14, 12, 2.2)
  lg.circle("fill", 4, 4, 2.6)
  lg.pop()
end

local function template(c)
  local W, H = Art.W, Art.H
  local sc = Art.SUIT_COLOR[C.suit(c)]
  lg.clear(0, 0, 0, 0)
  -- paper
  col(P.paperD); lg.rectangle("fill", 0, 0, W, H, 18, 18)
  col(P.paper); lg.rectangle("fill", 3, 3, W - 6, H - 6, 16, 16)
  speckle(c * 31, 8, 8, W - 16, H - 16, 260, P.paperD, 0.55)
  -- warm centre glow
  for r = 6, 1, -1 do
    col({ 1, 0.98, 0.9 }, 0.06)
    lg.ellipse("fill", W / 2, H / 2, 16 * r, 28 * r)
  end
  -- double border
  lg.setLineWidth(3); col(sc); lg.rectangle("line", 12, 12, W - 24, H - 24, 10, 10)
  lg.setLineWidth(1.2); col(P.goldD); lg.rectangle("line", 18, 18, W - 36, H - 36, 7, 7)
  flourish(22, 22, 1, 1, P.goldD)
  flourish(W - 22, 22, -1, 1, P.goldD)
  flourish(22, H - 22, 1, -1, P.goldD)
  flourish(W - 22, H - 22, -1, -1, P.goldD)
end

local fontIndex, fontBanner
local function indices(c)
  local suit, rank = C.suit(c), C.rank(c)
  local sc = Art.SUIT_COLOR[suit]
  local label = tostring(rank)
  local function one()
    lg.setFont(fontIndex)
    col(P.paper); lg.rectangle("fill", 21, 22, 38, 70, 6, 6)
    col(sc, 0.6); lg.setLineWidth(1); lg.rectangle("line", 21, 22, 38, 70, 6, 6)
    col(sc)
    lg.printf(label, 16, 25, 48, "center")
    Art.symbol(suit, 40, 73, 0.32)
  end
  one()
  lg.push(); lg.translate(Art.W, Art.H); lg.rotate(math.pi); one(); lg.pop()
end

---------------------------------------------------------------- pip cards
local LAYOUTS = {
  [2] = { { 120, 128 }, { 120, 272 } },
  [3] = { { 120, 108 }, { 120, 200 }, { 120, 292 } },
  [4] = { { 84, 130 }, { 156, 130 }, { 84, 270 }, { 156, 270 } },
  [5] = { { 84, 118 }, { 156, 118 }, { 120, 200 }, { 84, 282 }, { 156, 282 } },
  [6] = { { 84, 112 }, { 156, 112 }, { 84, 200 }, { 156, 200 }, { 84, 288 }, { 156, 288 } },
  [7] = { { 84, 108 }, { 156, 108 }, { 120, 158 }, { 84, 214 }, { 156, 214 }, { 84, 296 }, { 156, 296 } },
}

local function drawPips(c)
  local suit, rank = C.suit(c), C.rank(c)
  local s = rank <= 3 and 1.35 or 1.12
  if rank >= 6 then s = 0.98 end
  if rank == 7 then s = 0.9 end
  for _, p in ipairs(LAYOUTS[rank]) do
    col({ 0, 0, 0 }, 0.08)
    lg.ellipse("fill", p[1] + 2, p[2] + 31 * s, 16 * s, 3.5 * s)
    Art.symbol(suit, p[1], p[2], s)
  end
end

local function laurel(cx, cy, r)
  for side = -1, 1, 2 do
    for i = 0, 9 do
      local a = math.pi / 2 + side * (0.35 + i * 0.25)
      local x, y = cx + math.cos(a) * r, cy + math.sin(a) * r
      lg.push(); lg.translate(x, y); lg.rotate(a + side * 1.2)
      col(P.leafD); lg.ellipse("fill", 0, 0, 9, 4)
      col(P.leaf); lg.ellipse("fill", 0, -0.5, 7, 2.6)
      lg.pop()
    end
  end
  col(P.redD); poly("fill", cx - 4, cy + r + 4, cx - 12, cy + r + 20, cx - 2, cy + r + 15)
  poly("fill", cx + 4, cy + r + 4, cx + 12, cy + r + 20, cx + 2, cy + r + 15)
  col(P.red); lg.circle("fill", cx, cy + r + 2, 5)
end

local function drawAce(c)
  local suit = C.suit(c)
  local sc = Art.SUIT_COLOR[suit]
  col(sc, 0.10); lg.circle("fill", 120, 200, 92)
  col(P.goldD, 0.7); lg.setLineWidth(1.5); lg.circle("line", 120, 200, 92)
  for i = 0, 35 do
    local a = i / 36 * math.pi * 2
    col(P.gold, 0.35)
    lg.line(120 + math.cos(a) * 60, 200 + math.sin(a) * 60, 120 + math.cos(a) * 88, 200 + math.sin(a) * 88)
  end
  laurel(120, 200, 80)
  Art.symbol(suit, 120, 200, 2.2)
end

---------------------------------------------------------------- court cards
local function banner(text, sc)
  local y = 318
  col(P.redD); poly("fill", 34, y, 52, y, 52, y + 26, 34, y + 26)
  poly("fill", 206, y, 188, y, 188, y + 26, 206, y + 26)
  col(P.paper); poly("fill", 34, y, 42, y + 13, 34, y + 26); poly("fill", 206, y, 198, y + 13, 206, y + 26)
  col(sc); lg.rectangle("fill", 48, y - 4, 144, 30, 3, 3)
  col(P.goldL); lg.setLineWidth(1.5); lg.rectangle("line", 51, y - 1, 138, 24, 2, 2)
  lg.setFont(fontBanner)
  local th = fontBanner:getHeight()
  col(P.ink, 0.5); lg.printf(text, 49, y + 11 - th / 2 + 1, 144, "center")
  col(P.paper); lg.printf(text, 48, y + 11 - th / 2, 144, "center")
end

local function panel(sc)
  col(sc, 0.16); lg.rectangle("fill", 34, 40, 172, 272, 8, 8)
  col(sc, 0.22); lg.arc("fill", 120, 150, 84, math.pi, math.pi * 2, 30)
  lg.rectangle("fill", 36, 150, 168, 136)
  for i = 0, 5 do
    col(i % 2 == 0 and P.paperD or { 0.8, 0.7, 0.55 }, 0.9)
    lg.rectangle("fill", 35 + i * 28.33, 286, 28.33, 25)
  end
  col(P.goldD); lg.setLineWidth(2); lg.rectangle("line", 34, 40, 172, 272, 8, 8)
end

local function head(x, y, r, beard)
  col(P.skinD); lg.circle("fill", x, y, r + 1.2)
  col(P.skin); lg.circle("fill", x, y, r)
  col(P.red, 0.25); lg.circle("fill", x - r * 0.55, y + r * 0.3, r * 0.2); lg.circle("fill", x + r * 0.55, y + r * 0.3, r * 0.2)
  col(P.ink); lg.circle("fill", x - r * 0.35, y - r * 0.1, 1.5); lg.circle("fill", x + r * 0.35, y - r * 0.1, 1.5)
  lg.setLineWidth(1.2)
  col(P.skinD); lg.line(x, y, x - 1.5, y + r * 0.3)
  if beard then
    col(beard); poly("fill", x - r * 0.95, y + r * 0.15, x + r * 0.95, y + r * 0.15, x + r * 0.55, y + r * 1.35, x, y + r * 1.8, x - r * 0.55, y + r * 1.35)
    col(P.redD, 0.8); lg.ellipse("fill", x, y + r * 0.5, r * 0.3, r * 0.12)
  else
    col(P.redD, 0.8); lg.line(x - r * 0.25, y + r * 0.5, x + r * 0.25, y + r * 0.5)
  end
end

local function drawFante(c)
  local suit = C.suit(c)
  local sc = Art.SUIT_COLOR[suit]
  panel(sc)
  local tunic = ({ P.blue, P.green, P.red, P.purple })[suit]
  -- legs (hose in particolor)
  col(P.ink); lg.rectangle("fill", 104, 230, 12, 56); lg.rectangle("fill", 124, 230, 12, 56)
  col(sc); lg.rectangle("fill", 105, 232, 10, 50)
  col(P.goldL); lg.rectangle("fill", 125, 232, 10, 50)
  col(P.ink); lg.ellipse("fill", 108, 287, 10, 4); lg.ellipse("fill", 132, 287, 10, 4)
  -- tunic
  col(P.ink); poly("fill", 96, 150, 144, 150, 156, 240, 84, 240)
  col(tunic); poly("fill", 98, 152, 142, 152, 153, 237, 87, 237)
  col(P.goldL, 0.8); for x = 92, 146, 8 do lg.rectangle("fill", x, 230, 4, 6) end
  col(P.gold); lg.rectangle("fill", 92, 196, 56, 7)
  col(P.goldD); lg.rectangle("fill", 115, 195, 10, 9)
  col(P.paper); poly("fill", 104, 148, 136, 148, 128, 162, 112, 162)
  -- arms: one at the side, one raised holding the suit
  lg.setLineWidth(11)
  col(tunic); lg.line(98, 160, 84, 210)
  col(tunic); lg.line(142, 160, 162, 140)
  lg.setLineWidth(1)
  col(P.skin); lg.circle("fill", 84, 213, 6); lg.circle("fill", 164, 136, 6)
  -- hair, then head, then cap
  col(P.woodD); lg.arc("fill", 120, 126, 18, math.pi, math.pi * 2); lg.rectangle("fill", 102, 124, 6, 16); lg.rectangle("fill", 132, 124, 6, 16)
  head(120, 130, 16)
  col(P.woodD); lg.arc("fill", 120, 124, 16, math.pi * 1.1, math.pi * 1.9)
  col(sc); lg.ellipse("fill", 118, 112, 22, 7)
  col(tunic); lg.arc("fill", 118, 112, 15, math.pi, math.pi * 2)
  -- feather
  local f = love.math.newBezierCurve({ 128, 106, 150, 90, 156, 72, 146, 58 }):render(4)
  col(P.paper); lg.setLineWidth(6); lg.line(f)
  col(P.red); lg.setLineWidth(2); lg.line(f)
  lg.setLineWidth(1)
  Art.symbol(suit, 170, 108, 0.85)
  banner("FANTE", sc)
end

local function drawCavallo(c)
  local suit = C.suit(c)
  local sc = Art.SUIT_COLOR[suit]
  panel(sc)
  local coat = ({ { 0.93, 0.90, 0.84 }, { 0.55, 0.35, 0.20 }, { 0.36, 0.30, 0.30 }, { 0.75, 0.55, 0.35 } })[suit]
  local coatD = { coat[1] * 0.7, coat[2] * 0.7, coat[3] * 0.7 }
  -- legs
  col(coatD)
  lg.rectangle("fill", 72, 238, 9, 46); lg.rectangle("fill", 90, 240, 9, 44)
  lg.rectangle("fill", 140, 240, 9, 44); lg.rectangle("fill", 158, 236, 9, 40)
  col(P.ink)
  for _, x in ipairs({ 72, 90, 140, 158 }) do lg.rectangle("fill", x - 1, x == 158 and 274 or 282, 11, 6) end
  -- tail
  col(P.ink); lg.setLineWidth(7)
  lg.line(love.math.newBezierCurve({ 66, 212, 44, 220, 50, 252, 40, 270 }):render(4))
  lg.setLineWidth(1)
  -- body
  col(coatD); lg.ellipse("fill", 118, 224, 56, 26)
  col(coat); lg.ellipse("fill", 118, 222, 53, 23)
  -- neck and head
  col(coatD); poly("fill", 148, 216, 170, 148, 192, 154, 178, 224)
  col(coat); poly("fill", 150, 214, 172, 150, 190, 156, 176, 222)
  lg.push(); lg.translate(186, 150); lg.rotate(0.6)
  col(coatD); lg.ellipse("fill", 0, 10, 10, 22)
  col(coat); lg.ellipse("fill", -0.5, 9, 8.5, 20.5)
  col(P.ink); lg.circle("fill", -3, -2, 2); lg.circle("fill", 1, 26, 1.5)
  col(coatD); poly("fill", -6, -14, -2, -26, 2, -12)
  lg.pop()
  -- mane
  col(P.ink); lg.setLineWidth(5)
  for i = 0, 5 do
    local x, y = 168 - i * 3.2, 148 + i * 12
    lg.line(x, y, x - 9, y + 6)
  end
  lg.setLineWidth(2)
  -- bridle
  col(P.redD); lg.line(194, 170, 152, 182)
  -- saddle cloth
  col(sc); poly("fill", 92, 200, 140, 200, 136, 246, 96, 246)
  col(P.gold); lg.line(96, 242, 136, 242)
  for x = 98, 134, 6 do lg.circle("fill", x, 246, 2) end
  -- rider
  local cloak = ({ P.blue, P.red, P.green, P.purple })[suit]
  col(P.ink); lg.rectangle("fill", 108, 210, 10, 34)
  col(cloak); poly("fill", 100, 150, 132, 150, 138, 214, 96, 214)
  col(P.gold); lg.rectangle("fill", 98, 196, 40, 5)
  lg.setLineWidth(9)
  col(cloak); lg.line(130, 160, 150, 178)
  col(cloak); lg.line(102, 160, 88, 130)
  lg.setLineWidth(1)
  col(P.skin); lg.circle("fill", 152, 180, 5); lg.circle("fill", 87, 126, 5)
  head(116, 134, 14, P.woodD)
  col(P.ink); lg.ellipse("fill", 116, 121, 22, 5)
  col(sc); poly("fill", 104, 121, 128, 121, 124, 102, 108, 102)
  col(P.gold); lg.rectangle("fill", 105, 115, 22, 4)
  Art.symbol(suit, 84, 96, 0.8)
  banner("CAVALLO", sc)
end

local function drawRe(c)
  local suit = C.suit(c)
  local sc = Art.SUIT_COLOR[suit]
  panel(sc)
  local robe = ({ P.red, P.purple, P.blue, P.green })[suit]
  -- throne
  col(P.goldD); lg.rectangle("fill", 76, 112, 88, 140, 10, 10)
  col(P.gold); lg.rectangle("fill", 80, 116, 80, 132, 8, 8)
  col(P.redD); lg.rectangle("fill", 86, 122, 68, 120, 6, 6)
  col(P.gold); lg.circle("fill", 78, 112, 6); lg.circle("fill", 162, 112, 6)
  -- robe
  col(P.ink); poly("fill", 98, 150, 142, 150, 170, 286, 70, 286)
  col(robe); poly("fill", 100, 152, 140, 152, 167, 284, 73, 284)
  -- ermine trim
  col(P.paper); poly("fill", 114, 152, 126, 152, 130, 284, 110, 284)
  lg.rectangle("fill", 72, 272, 96, 13, 4, 4)
  col(P.ink)
  for y = 166, 262, 14 do lg.rectangle("fill", 118.5, y, 3, 5) end
  for x = 78, 162, 12 do lg.rectangle("fill", x, 276, 3, 5) end
  -- arms
  lg.setLineWidth(12)
  col(robe); lg.line(100, 164, 86, 206); lg.line(140, 164, 156, 204)
  lg.setLineWidth(1)
  col(P.skin); lg.circle("fill", 86, 210, 6.5); lg.circle("fill", 156, 208, 6.5)
  -- mantle shoulders
  col(P.paper); lg.ellipse("fill", 120, 154, 30, 10)
  col(P.ink); for x = 96, 144, 9 do lg.rectangle("fill", x, 152, 2.5, 4) end
  -- scepter
  col(P.goldD); lg.setLineWidth(4); lg.line(156, 150, 156, 262)
  col(P.gold); lg.setLineWidth(2.5); lg.line(156, 150, 156, 262)
  lg.setLineWidth(1)
  col(P.gold); lg.circle("fill", 156, 146, 6)
  col(P.red); lg.circle("fill", 156, 146, 3)
  col(P.skin); lg.circle("fill", 156, 208, 6.5)
  -- head, hair, crown
  col(P.paperD); lg.arc("fill", 120, 128, 19, math.pi, math.pi * 2); lg.rectangle("fill", 101, 126, 6, 14); lg.rectangle("fill", 133, 126, 6, 14)
  head(120, 130, 16, { 0.82, 0.78, 0.70 })
  col(P.goldD); poly("fill", 101, 118, 139, 118, 141, 98, 99, 98)
  col(P.gold); poly("fill", 102, 117, 138, 117, 138, 102, 102, 102)
  for i = 0, 3 do
    local x = 102 + i * 9
    col(P.gold); poly("fill", x, 103, x + 4.5, 88, x + 9, 103)
    col(P.goldL); lg.circle("fill", x + 4.5, 88, 2)
  end
  col(P.gold); poly("fill", 129, 103, 133.5, 88, 138, 103)
  col(P.goldL); lg.circle("fill", 133.5, 88, 2)
  col(P.red); lg.circle("fill", 111, 110, 2.4); lg.circle("fill", 129, 110, 2.4)
  col(P.blue); lg.circle("fill", 120, 110, 2.8)
  Art.symbol(suit, 84, 230, 0.75)
  banner("RE", sc)
end

---------------------------------------------------------------- face & back builders
local function drawFace(c)
  template(c)
  local rank = C.rank(c)
  if rank == 1 then drawAce(c)
  elseif rank <= 7 then drawPips(c)
  elseif rank == 8 then drawFante(c)
  elseif rank == 9 then drawCavallo(c)
  else drawRe(c) end
  indices(c)
end

local BACK_D = { 0.38, 0.05, 0.09 }
local function drawBack()
  local W, H = Art.W, Art.H
  lg.clear(0, 0, 0, 0)
  col(P.goldD); lg.rectangle("fill", 0, 0, W, H, 18, 18)
  col(BACK_D); lg.rectangle("fill", 4, 4, W - 8, H - 8, 15, 15)
  col({ 0.52, 0.08, 0.12 }); lg.rectangle("fill", 16, 16, W - 32, H - 32, 8, 8)
  -- lattice
  lg.setScissor(16, 16, W - 32, H - 32)
  lg.setLineWidth(1.5)
  local step = 26
  col(P.gold, 0.4)
  for i = -20, 20 do
    lg.line(i * step, 0, i * step + H, H)
    lg.line(i * step + H, 0, i * step, H)
  end
  -- diamonds where lines cross; little rosettes in each cell
  for i = -20, 20 do
    for j = -20, 20 do
      local x = (i + j) * step / 2
      local y = (j - i) * step / 2
      if x > 0 and x < W and y > 0 and y < H then
        col(P.goldL, 0.85); lg.circle("fill", x, y, 2)
        col(BACK_D); lg.circle("fill", x + step / 2, y, 3.2)
        col(P.gold, 0.7); lg.setLineWidth(1); lg.circle("line", x + step / 2, y, 3.2)
      end
    end
  end
  lg.setScissor()
  -- inner vignette
  lg.setLineWidth(6)
  for r = 1, 8 do
    col({ 0.18, 0.0, 0.03 }, 0.06)
    lg.rectangle("line", 16 + r * 3, 16 + r * 3, W - 32 - r * 6, H - 32 - r * 6, 8, 8)
  end
  -- borders
  lg.setLineWidth(3); col(P.gold); lg.rectangle("line", 12, 12, W - 24, H - 24, 10, 10)
  lg.setLineWidth(1.2); col(P.goldL); lg.rectangle("line", 20, 20, W - 40, H - 40, 6, 6)
  flourish(24, 24, 1, 1, P.gold); flourish(W - 24, 24, -1, 1, P.gold)
  flourish(24, H - 24, 1, -1, P.gold); flourish(W - 24, H - 24, -1, -1, P.gold)
  -- medallion
  local cx, cy = W / 2, H / 2
  col({ 0.25, 0.02, 0.05 }); lg.circle("fill", cx, cy, 66)
  col(P.gold); lg.setLineWidth(3); lg.circle("line", cx, cy, 66)
  lg.setLineWidth(1); col(P.goldL); lg.circle("line", cx, cy, 60)
  for i = 0, 15 do
    local a = (i + 0.5) / 16 * math.pi * 2
    lg.push(); lg.translate(cx, cy); lg.rotate(a)
    col(i % 2 == 0 and P.gold or P.goldD, 0.9); lg.ellipse("fill", 48, 0, 9, 3.5)
    lg.pop()
  end
  Art.symbol(1, cx, cy - 22, 0.5); Art.symbol(2, cx + 22, cy, 0.5)
  Art.symbol(3, cx, cy + 22, 0.5); Art.symbol(4, cx - 22, cy, 0.5)
  -- top and bottom cartouches
  for _, y in ipairs({ 62, H - 62 }) do
    col({ 0.25, 0.02, 0.05 }); lg.ellipse("fill", cx, y, 42, 17)
    col(P.gold); lg.setLineWidth(2); lg.ellipse("line", cx, y, 42, 17)
    col(P.goldL); lg.circle("fill", cx, y, 5)
    col(P.red); lg.circle("fill", cx, y, 2.5)
    col(P.gold); lg.circle("fill", cx - 22, y, 3); lg.circle("fill", cx + 22, y, 3)
    col(P.gold, 0.8); lg.circle("fill", cx - 32, y, 2); lg.circle("fill", cx + 32, y, 2)
  end
end

-- render into a mipmapped canvas, via an MSAA canvas for smooth edges where available
local function render(fn)
  local W, H = Art.W, Art.H
  local final = lg.newCanvas(W, H, { mipmaps = "manual" })
  local okMsaa, ms = pcall(lg.newCanvas, W, H, { msaa = 8 })
  if not okMsaa then ms = nil end
  lg.push("all")
  lg.origin()
  lg.setCanvas(ms or final)
  fn()
  lg.setCanvas()
  if ms then
    lg.setCanvas(final)
    lg.clear(0, 0, 0, 0)
    lg.setColor(1, 1, 1, 1)
    lg.setBlendMode("alpha", "premultiplied")
    lg.draw(ms)
    lg.setCanvas()
  end
  lg.pop()
  final:generateMipmaps()
  final:setFilter("linear", "linear", 4)
  final:setMipmapFilter("linear", 0)
  if ms then ms:release() end
  return final
end

function Art.load()
  fontIndex = lg.newFont(32)
  fontBanner = lg.newFont(19)
  for c = 1, 40 do faces[c] = render(function() drawFace(c) end) end
  back = render(drawBack)
end

-- Changing the window mode can recreate the graphics context and wipe canvas
-- contents, so re-render the cards afterwards (no-op before the first load).
function Art.reload()
  if back then Art.load() end
end

function Art.face(c) return faces[c] end
function Art.back() return back end

-- Draw a card centred at x,y with display width w.
-- opts: squash (horizontal scale for flipping), shadow, glow={r,g,b,a}, dim, alpha
function Art.drawCard(c, x, y, w, rot, faceUp, opts)
  opts = opts or {}
  local s = w / Art.W
  local sx = s * (opts.squash or 1)
  local img = (faceUp and c) and faces[c] or back
  local hw, hh = Art.W * sx / 2, Art.H * s / 2
  lg.push()
  lg.translate(x, y)
  lg.rotate(rot or 0)
  if opts.shadow ~= false then
    local lift = opts.lift or 0
    lg.setColor(0, 0, 0, 0.28 * (opts.alpha or 1))
    lg.rectangle("fill", -hw + 3 + lift * 0.3, -hh + 5 + lift * 0.6, hw * 2, hh * 2, 18 * s, 18 * s)
  end
  if opts.glow then
    local g = opts.glow
    lg.setColor(g[1], g[2], g[3], g[4] or 0.8)
    lg.setLineWidth(6)
    lg.rectangle("line", -hw - 4, -hh - 4, hw * 2 + 8, hh * 2 + 8, 22 * s, 22 * s)
    lg.setLineWidth(1)
  end
  lg.setColor(1, 1, 1, opts.alpha or 1)
  lg.draw(img, 0, 0, 0, sx, s, Art.W / 2, Art.H / 2)
  if opts.dim then
    lg.setColor(0, 0, 0, opts.dim)
    lg.rectangle("fill", -hw, -hh, hw * 2, hh * 2, 18 * s, 18 * s)
  end
  lg.pop()
  lg.setColor(1, 1, 1, 1)
end

---------------------------------------------------------------- felt table
local felt
function Art.buildFelt(w, h)
  if felt and felt:getWidth() == w and felt:getHeight() == h then return end
  if felt then felt:release() end
  felt = lg.newCanvas(w, h)
  lg.push("all")
  lg.origin()
  lg.setCanvas(felt)
  lg.clear(0.02, 0.12, 0.06, 1)
  local cx, cy = w / 2, h * 0.5
  local verts = { { cx, cy, 0, 0, 0.12, 0.44, 0.24, 1 } }
  local n = 64
  local r = math.sqrt(w * w + h * h) * 0.58
  for i = 0, n do
    local a = i / n * math.pi * 2
    verts[#verts + 1] = { cx + math.cos(a) * r, cy + math.sin(a) * r * 0.9, 0, 0, 0.02, 0.10, 0.05, 1 }
  end
  lg.setColor(1, 1, 1, 1)
  lg.draw(lg.newMesh(verts, "fan"))
  -- felt grain
  local id = love.image.newImageData(128, 128)
  local rng = love.math.newRandomGenerator(7)
  id:mapPixel(function() local v = rng:random(); return v, v, v, 0.07 end)
  local tex = lg.newImage(id)
  tex:setWrap("repeat", "repeat")
  lg.draw(tex, lg.newQuad(0, 0, w, h, 128, 128), 0, 0)
  lg.setCanvas()
  lg.pop()
end

function Art.drawFelt()
  if felt then lg.setColor(1, 1, 1, 1); lg.draw(felt, 0, 0) end
end

return Art
