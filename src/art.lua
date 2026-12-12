-- Procedural card art: every card is drawn with love.graphics once, into canvases.
local C = require "src.cards"
local lg = love.graphics

local Art = {}
Art.W, Art.H = 240, 400 -- native canvas size of a card (drawn scaled down)
Art.largeIndices = false

local faces, back = {}, nil

-- faces[c] and back hold the pre-rendered card canvases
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

---------------------------------------------------------------- deck styles
-- Original designs, each borrowing the best-known traits of a regional Italian pattern.
--   frame:   "double" (framed, corner flourishes) | "single" (one suit-coloured rule) | "thin" (fine gold double rule)
--   indices: "box" (number and suit in a box) | "corner" (large numeral) | "boxed" (small boxed numeral);
--            all are drawn top left and, turned round, bottom right
--   courts:  "full" (full-length figure with a name banner) | "double" (two-headed, mirrored at the centre)
--   sword:   "straight" | "curved";  club: "staff" | "knobbly"
--   sheaf:   swords and clubs on the 2-7 are long and cross through the centre
--   ace:     "laurel" | "burst" | "ribbon";  back: "lattice" | "tartan" | "rings" | "diamonds"
--   kingRaises: the Re holds his suit up in his left hand (the sceptre moves to his right)
Art.STYLES = {
  { id = "classico", name = "Classico", blurb = "The house deck: framed cards, index boxes and full-length figures",
    paper = { 0.97, 0.93, 0.82 }, paperD = { 0.88, 0.80, 0.63 },
    frame = "double", indices = "box", courts = "full", sword = "straight", club = "staff", sheaf = false,
    ace = "laurel", back = "lattice" },
  { id = "napoletane", name = "Napoletane", blurb = "Southern style: corner numerals, rough-hewn clubs and a blue tartan back",
    paper = { 0.99, 0.97, 0.92 }, paperD = { 0.86, 0.84, 0.78 },
    frame = "single", indices = "corner", courts = "full", sword = "straight", club = "knobbly", sheaf = false,
    ace = "burst", back = "tartan", kingRaises = true },
  { id = "piacentine", name = "Piacentine", blurb = "Northern style: two-headed figures, curved swords crossed in a sheaf",
    paper = { 0.98, 0.94, 0.84 }, paperD = { 0.86, 0.78, 0.62 },
    frame = "single", indices = "boxed", courts = "double", sword = "curved", club = "knobbly", sheaf = true,
    ace = "ribbon", back = "rings", kingRaises = true },
  { id = "trevigiane", name = "Trevigiane", blurb = "Venetian style: two-headed figures, long straight swords and batons",
    paper = { 0.96, 0.95, 0.90 }, paperD = { 0.82, 0.80, 0.74 },
    frame = "thin", indices = "boxed", courts = "double", sword = "straight", club = "staff", sheaf = true,
    ace = "ribbon", back = "diamonds", kingRaises = true },
}
local ST = Art.STYLES[1] -- the current style

function Art.style() return ST end

-- Switch deck style by id; re-renders the cards if they have been drawn already.
function Art.setStyle(id)
  for _, s in ipairs(Art.STYLES) do
    if s.id == id then
      if s ~= ST then
        ST = s
        Art.reload()
      end
      return true
    end
  end
  return false
end

-- shorthand helpers: set a palette colour (with optional alpha) and draw a polygon
local function col(c, a) lg.setColor(c[1], c[2], c[3], a or 1) end
local function poly(mode, ...) lg.polygon(mode, ...) end
-- fill a polygon that may be concave
local function fillPoly(pts)
  local ok, tris = pcall(love.math.triangulate, pts)
  if not ok then return end
  for _, t in ipairs(tris) do lg.polygon("fill", t) end
end

---------------------------------------------------------------- suit symbols
-- each drawn in a unit box approx -30..30 around the origin
-- cup (golden chalice)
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

-- coin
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

-- ext: extra blade / shaft length upwards (long swords and clubs in a sheaf)
-- sword hilt shared by the straight and curved swords
local function hilt()
  lg.setLineWidth(1)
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

-- straight sword
local function drawSpade(e)
  e = e or 0
  lg.setLineWidth(1)
  -- blade
  col(P.steelD); poly("fill", 0, -33 - e, 5.5, -24 - e, 5.5, 13, -5.5, 13, -5.5, -24 - e)
  col(P.steel); poly("fill", 0, -31 - e, 4, -23.5 - e, 4, 13, -4, 13, -4, -23.5 - e)
  col(P.steelL); poly("fill", 0, -31 - e, 0, 13, -4, 13, -4, -23.5 - e)
  col(P.steelD, 0.6); lg.line(0, -27 - e, 0, 12)
  hilt()
end

-- a sabre: the blade bows to one side and broadens before the point
local function drawSpadeCurved(e)
  e = e or 0
  local len = 46 + e
  local function edge(scale, grow)
    local L, R = {}, {}
    local N = 14
    for i = 0, N do
      local t = i / N
      local cx = 10 * math.sin(math.pi * t * 0.9) -- a sabre: the whole blade bows
      local cy = 13 - len * t
      local hw = (4 + 3.2 * t - 7.2 * t ^ 8) * scale + grow
      if hw < 0 then hw = 0 end
      L[#L + 1] = cx - hw; L[#L + 1] = cy
      R[#R + 1] = cx + hw; R[#R + 1] = cy
    end
    local pts = {}
    for i = 1, #L, 2 do pts[#pts + 1] = L[i]; pts[#pts + 1] = L[i + 1] end
    for i = #R - 1, 1, -2 do pts[#pts + 1] = R[i]; pts[#pts + 1] = R[i + 1] end
    return pts
  end
  col(P.steelD); fillPoly(edge(1, 1.4))
  col(P.steel); fillPoly(edge(1, 0))
  col(P.steelL); fillPoly(edge(0.45, -0.6))
  hilt()
end

-- stretch a y coordinate of a 56-tall club so that its top reaches up by e
local function stretch(y, e) return y - e * (29 - y) / 56 end

-- a single leaf at (x, y), angle a, scale s
local function leaf(x, y, a, s)
  lg.push(); lg.translate(x, y); lg.rotate(a)
  col(P.leafD); lg.ellipse("fill", s * 5, 0, s * 5.5, s * 2.4)
  col(P.leaf); lg.ellipse("fill", s * 5, -0.3, s * 4.5, s * 1.6)
  lg.pop()
end

-- smooth club (staff) with knots and leaves
local function drawBastoni(e)
  e = e or 0
  local function Y(y) return stretch(y, e) end
  lg.setLineWidth(1.2)
  -- shaft
  col(P.woodD); poly("fill", -8, Y(-27), 8, Y(-27), 5.5, 29, -5.5, 29)
  col(P.wood); poly("fill", -6.5, Y(-27), 6.5, Y(-27), 4.2, 28.5, -4.2, 28.5)
  col(P.woodL); poly("fill", -4.5, Y(-26), -1.5, Y(-26), -1.5, 28, -3, 28)
  -- caps
  col(P.woodD); lg.ellipse("fill", 0, Y(-27), 8.5, 4)
  col(P.woodL); lg.ellipse("fill", 0, Y(-27) - 0.5, 6.5, 2.6)
  col(P.woodD); lg.ellipse("fill", 0, 29, 5.8, 2.6)
  -- knots
  local knots = { { -6, -14 }, { 5.5, -3 }, { -5, 9 }, { 4.5, 19 } }
  for _, k in ipairs(knots) do
    col(P.woodD); lg.ellipse("fill", k[1], Y(k[2]), 3.6, 2.4)
    col(P.wood); lg.ellipse("fill", k[1] * 0.92, Y(k[2]) - 0.4, 2.2, 1.3)
  end
  -- leaf sprigs
  leaf(6, Y(-16), -0.5, 1); leaf(6, Y(-16), 0.35, 0.8)
  leaf(-5, Y(7), math.pi + 0.5, 1); leaf(-5, Y(7), math.pi - 0.3, 0.75)
end

-- a rough-hewn branch: irregular bark, a flat slanted saw cut at the top showing the rings,
-- angular stubs where side branches were lopped off, and a leafy sprig
local function drawBastoniKnobbly(e)
  e = e or 0
  local function Y(y) return stretch(y, e) end
  local wood, woodD, woodL = { 0.62, 0.40, 0.18 }, { 0.34, 0.19, 0.07 }, { 0.80, 0.60, 0.34 }
  local cutA, cutB = Y(-29), Y(-33) -- the cut slopes up from left to right
  -- silhouette: uneven sides, wider towards the top
  local outline = {
    -4.6, 30, -5.4, 20, -7.2, 10, -6.4, 1, -8.6, -9, -8.8, -19, -10, cutA,
    9.6, cutB, 8.8, -22, 7.2, -13, 8.4, -5, 6.2, 5, 5.6, 17, 4.6, 30,
  }
  for i = 2, #outline, 2 do
    local y = outline[i]
    if y ~= cutA and y ~= cutB then outline[i] = Y(y) end
  end
  local edge = {}
  for i = 1, #outline, 2 do
    edge[i] = outline[i] + (outline[i] < 0 and -1.4 or 1.4)
    edge[i + 1] = outline[i + 1]
  end
  -- stubs of lopped-off branches, angled upwards, with pale cut ends
  local stubs = { { -7.6, -12, -1 }, { 7.6, -1, 1 }, { -6.6, 12, -1 } }
  for _, s in ipairs(stubs) do
    local y = Y(s[2])
    lg.push(); lg.translate(s[1], y); lg.rotate(s[3] * -0.75)
    col(woodD); lg.rectangle("fill", s[3] > 0 and 0 or -8.5, -2.6, 8.5, 5.2)
    col(wood); lg.rectangle("fill", s[3] > 0 and 0 or -8, -1.8, 8, 3.6)
    col(woodL); lg.ellipse("fill", s[3] * 8.5, 0, 1.4, 2.6)
    lg.pop()
  end
  col(woodD); fillPoly(edge)
  col(wood); fillPoly(outline)
  -- bark: a lighter flank and darker grain lines
  col(woodL, 0.7); poly("fill", -6.5, Y(-18), -3.5, Y(-18), -2.6, 26, -4, 26)
  col(woodD, 0.55); lg.setLineWidth(1)
  lg.line(1.5, Y(-24), 2.5, Y(-10), 1.2, Y(4), 2, Y(22))
  lg.line(5, Y(-18), 4.2, Y(-6))
  lg.line(-2, Y(6), -1.2, Y(18))
  -- the flat saw cut, with growth rings
  local cx, cy = -0.2, (cutA + cutB) / 2
  local tilt = math.atan2(cutB - cutA, 19.6)
  lg.push(); lg.translate(cx, cy); lg.rotate(tilt)
  col(woodD); lg.ellipse("fill", 0, 0, 10.4, 3.4)
  col(woodL); lg.ellipse("fill", 0, 0, 9.2, 2.5)
  col(wood); lg.setLineWidth(0.8)
  lg.ellipse("line", 0, 0, 6, 1.6); lg.ellipse("line", 0, 0, 2.8, 0.8)
  lg.pop()
  -- a sprig growing from the upper stub, and one lower down
  leaf(-14, Y(-17), math.pi + 0.9, 0.85); leaf(-14, Y(-17), math.pi + 0.2, 0.7)
  leaf(14, Y(-6), -0.6, 0.75)
end


-- drawing function for a suit in the current deck style
local function symbolFn(suit)
  if suit == 1 then return drawCoppe end
  if suit == 2 then return drawDenari end
  if suit == 3 then return ST.sword == "curved" and drawSpadeCurved or drawSpade end
  return ST.club == "knobbly" and drawBastoniKnobbly or drawBastoni
end

-- ext lengthens swords and clubs upwards (ignored for cups and coins)
function Art.symbol(suit, x, y, s, rot, ext)
  lg.push()
  lg.translate(x, y)
  if rot then lg.rotate(rot) end
  lg.scale(s or 1)
  symbolFn(suit)(ext)
  lg.pop()
end

---------------------------------------------------------------- frame & template
-- random dots that give the paper some grain (seeded, so each card is stable)
local function speckle(seed, x, y, w, h, n, c, a)
  local rng = love.math.newRandomGenerator(seed)
  for _ = 1, n do
    col(c, a * rng:random())
    lg.circle("fill", x + rng:random() * w, y + rng:random() * h, 0.6 + rng:random() * 1.2, 5)
  end
end

-- curled corner ornament; sx and sy mirror it into each corner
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

-- blank card: paper, soft glow and the style's frame
local function template(c)
  local W, H = Art.W, Art.H
  local sc = Art.SUIT_COLOR[C.suit(c)]
  lg.clear(0, 0, 0, 0)
  -- paper
  col(ST.paperD); lg.rectangle("fill", 0, 0, W, H, 18, 18)
  col(ST.paper); lg.rectangle("fill", 3, 3, W - 6, H - 6, 16, 16)
  speckle(c * 31, 8, 8, W - 16, H - 16, 260, ST.paperD, 0.55)
  -- warm centre glow
  for r = 6, 1, -1 do
    col({ 1, 0.98, 0.9 }, 0.06)
    lg.ellipse("fill", W / 2, H / 2, 16 * r, 28 * r)
  end
  if ST.frame == "double" then
    lg.setLineWidth(3); col(sc); lg.rectangle("line", 12, 12, W - 24, H - 24, 10, 10)
    lg.setLineWidth(1.2); col(P.goldD); lg.rectangle("line", 18, 18, W - 36, H - 36, 7, 7)
    flourish(22, 22, 1, 1, P.goldD)
    flourish(W - 22, 22, -1, 1, P.goldD)
    flourish(22, H - 22, 1, -1, P.goldD)
    flourish(W - 22, H - 22, -1, -1, P.goldD)
  elseif ST.frame == "single" then
    lg.setLineWidth(2); col(sc, 0.85); lg.rectangle("line", 10, 10, W - 20, H - 20, 12, 12)
  else -- thin
    lg.setLineWidth(1.2); col(P.goldD, 0.9)
    lg.rectangle("line", 10, 10, W - 20, H - 20, 12, 12)
    lg.rectangle("line", 14, 14, W - 28, H - 28, 9, 9)
  end
end

local fontIndex, fontBanner, fontCorner, fontBoxed
-- the rank (and for "box" style the suit) in the top-left and bottom-right corners
local function indices(c)
  local suit, rank = C.suit(c), C.rank(c)
  local sc = Art.SUIT_COLOR[suit]
  local label = tostring(rank)
  local function one()
    if ST.indices == "box" then
      lg.setFont(fontIndex)
      if Art.largeIndices then
        col(ST.paper); lg.rectangle("fill", 15, 16, 44, 80, 7, 7)
        col(sc, 0.72); lg.setLineWidth(1.8); lg.rectangle("line", 15, 16, 44, 80, 7, 7); lg.setLineWidth(1)
        col(sc)
        lg.printf(label, 11, 17, 52, "center")
        lg.printf(label, 12, 17, 52, "center")
        Art.symbol(suit, 37, 75, 0.42)
      else
        col(ST.paper); lg.rectangle("fill", 21, 22, 38, 70, 6, 6)
        col(sc, 0.6); lg.setLineWidth(1); lg.rectangle("line", 21, 22, 38, 70, 6, 6)
        col(sc)
        lg.printf(label, 16, 25, 48, "center")
        Art.symbol(suit, 40, 73, 0.32)
      end
    elseif ST.indices == "corner" then
      -- a bold numeral in the corner, with a small underline
      lg.setFont(fontCorner)
      if Art.largeIndices then
        col(sc)
        lg.printf(label, 2, 11, 60, "center")
        lg.printf(label, 3, 11, 60, "center")
        lg.setLineWidth(2.6); lg.line(18, 60, 46, 60); lg.setLineWidth(1)
      else
        col(sc); lg.printf(label, 4, 14, 64, "center")
        lg.setLineWidth(2); lg.line(24, 56, 48, 56)
      end
    else -- boxed: a small boxed numeral, set in from the corner
      lg.setFont(fontBoxed)
      if Art.largeIndices then
        local bw, bh, bx, by = 44, 42, 15, 17
        col(ST.paper); lg.rectangle("fill", bx, by, bw, bh, 6, 6)
        col(sc, 0.72); lg.setLineWidth(1.8); lg.rectangle("line", bx, by, bw, bh, 6, 6); lg.setLineWidth(1)
        col(sc)
        lg.printf(label, bx, by + (bh - fontBoxed:getHeight()) / 2, bw, "center")
        lg.printf(label, bx + 1, by + (bh - fontBoxed:getHeight()) / 2, bw, "center")
      else
        local bw, bh, bx, by = 38, 32, 20, 23
        col(ST.paper); lg.rectangle("fill", bx, by, bw, bh, 5, 5)
        col(sc, 0.6); lg.setLineWidth(1); lg.rectangle("line", bx, by, bw, bh, 5, 5)
        col(sc); lg.printf(label, bx, by + (bh - fontBoxed:getHeight()) / 2, bw, "center")
      end
    end
  end
  one()
  lg.push(); lg.translate(Art.W, Art.H); lg.rotate(math.pi); one(); lg.pop()
end

---------------------------------------------------------------- pip cards
-- symbol positions for the 2 to 7 of a suit
local LAYOUTS = {
  [2] = { { 120, 128 }, { 120, 272 } },
  [3] = { { 120, 108 }, { 120, 200 }, { 120, 292 } },
  [4] = { { 84, 130 }, { 156, 130 }, { 84, 270 }, { 156, 270 } },
  [5] = { { 84, 118 }, { 156, 118 }, { 120, 200 }, { 84, 282 }, { 156, 282 } },
  [6] = { { 84, 112 }, { 156, 112 }, { 84, 200 }, { 156, 200 }, { 84, 288 }, { 156, 288 } },
  [7] = { { 84, 108 }, { 156, 108 }, { 120, 158 }, { 84, 214 }, { 156, 214 }, { 84, 296 }, { 156, 296 } },
}

-- swords or clubs drawn long, fanned out and crossing at the centre of the card,
-- alternately pointing up and down, with a rosette over the crossing
local function drawSheaf(c)
  local suit, n = C.suit(c), C.rank(c)
  if suit == 3 and ST.sword == "curved" then
    -- curved swords in mirrored pairs, nested like brackets, hilts at alternate ends
    local ext, s = 62, 1.18
    local function sword(x, mirror, down, e)
      lg.push()
      lg.translate(x, 200)
      if down then lg.rotate(math.pi) end
      lg.scale(mirror and -1 or 1, 1)
      Art.symbol(3, 0, e * s / 2, s, nil, e)
      lg.pop()
    end
    if n % 2 == 1 then sword(120, false, false, ext) end
    for j = 1, math.floor(n / 2) do
      local d = 20 * j - (n % 2 == 0 and 10 or 0)
      local down = j % 2 == (n % 2)
      local e = ext - 16 * (j - 1) -- outer pairs shorter: the group makes an oval
      sword(120 - d, not down, down, e)
      sword(120 + d, down, down, e)
    end
    return
  end
  local ext, s = 62, 1.22
  local spread = 0.17 * (n - 1)
  for i = 1, n do
    local a = n == 1 and 0 or (-spread + 2 * spread * (i - 1) / (n - 1))
    if i % 2 == 0 and suit == 3 then a = a + math.pi end -- swords alternate; clubs all stand upright
    lg.push()
    lg.translate(120, 200)
    lg.rotate(a)
    Art.symbol(suit, 0, ext * s / 2, s, nil, ext)
    lg.pop()
  end
  col(P.goldD); lg.circle("fill", 120, 200, 11)
  col(P.gold); lg.circle("fill", 120, 200, 9)
  for k = 0, 7 do
    local a = k / 8 * math.pi * 2
    col(P.red); lg.circle("fill", 120 + math.cos(a) * 5, 200 + math.sin(a) * 5, 2)
  end
  col(P.goldL); lg.circle("fill", 120, 200, 2.4)
end

-- number cards (2-7)
local function drawPips(c)
  local suit, rank = C.suit(c), C.rank(c)
  if ST.sheaf and suit >= 3 then return drawSheaf(c) end
  local s = rank <= 3 and 1.35 or 1.12
  if rank >= 6 then s = 0.98 end
  if rank == 7 then s = 0.9 end
  for _, p in ipairs(LAYOUTS[rank]) do
    col({ 0, 0, 0 }, 0.08)
    lg.ellipse("fill", p[1] + 2, p[2] + 31 * s, 16 * s, 3.5 * s)
    Art.symbol(suit, p[1], p[2], s)
  end
end

-- wreath with a red tie, used behind the "laurel" aces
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

-- a scroll ribbon across the card, carrying a word
local function ribbon(text, y, sc)
  col(sc, 0.9); poly("fill", 30, y + 4, 52, y + 4, 52, y + 26, 30, y + 26)
  poly("fill", 210, y + 4, 188, y + 4, 188, y + 26, 210, y + 26)
  col(ST.paper); poly("fill", 30, y + 4, 38, y + 15, 30, y + 26); poly("fill", 210, y + 4, 202, y + 15, 210, y + 26)
  col(P.goldD); lg.rectangle("fill", 44, y - 2, 152, 28, 4, 4)
  col(P.goldL); lg.rectangle("fill", 46, y, 148, 24, 3, 3)
  lg.setFont(fontBanner)
  local th = fontBanner:getHeight()
  col(P.ink); lg.printf(text, 46, y + 12 - th / 2, 148, "center")
end

-- the ace: one large symbol with the style's decoration
local function drawAce(c)
  local suit = C.suit(c)
  local sc = Art.SUIT_COLOR[suit]
  if ST.ace == "burst" then
    -- rays in the suit colour behind a large symbol
    for i = 0, 47 do
      local a = i / 48 * math.pi * 2
      col(i % 2 == 0 and sc or P.gold, i % 2 == 0 and 0.30 or 0.45)
      local a1, a2 = a - 0.05, a + 0.05
      poly("fill", 120, 200, 120 + math.cos(a1) * 100, 200 + math.sin(a1) * 100,
        120 + math.cos(a2) * 100, 200 + math.sin(a2) * 100)
    end
    col(ST.paper); lg.circle("fill", 120, 200, 62)
    col(sc); lg.setLineWidth(2.5); lg.circle("line", 120, 200, 62)
    Art.symbol(suit, 120, 200, suit == 2 and 2.3 or 1.9)
    return
  elseif ST.ace == "ribbon" then
    col(sc, 0.08); lg.ellipse("fill", 120, 196, 84, 120)
    col(P.goldD, 0.6); lg.setLineWidth(1.5); lg.ellipse("line", 120, 196, 84, 120)
    if suit >= 3 and ST.sheaf then
      Art.symbol(suit, 120, 196 + 62 * 1.5 / 2 - 4, 1.5, nil, 62)
    else
      Art.symbol(suit, 120, 186, 2.3)
    end
    -- the ace of coins carries the name of the deck
    if suit == 2 then ribbon(ST.name:upper(), 296, sc) end
    return
  end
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
local doubleCourt = false -- set while drawing one half of a two-headed court card

-- name banner under a full-length court figure (only in styles that show it)
local function banner(text, sc)
  if doubleCourt or ST.courts ~= "full" or ST.indices ~= "box" then return end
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

-- background panel behind a court figure
local function panel(sc)
  if doubleCourt then return end
  local top = ST.indices == "box" and 40 or 64 -- leave room for corner numerals
  col(sc, 0.16); lg.rectangle("fill", 34, top, 172, 312 - top, 8, 8)
  col(sc, 0.22); lg.arc("fill", 120, 150, 84, math.pi, math.pi * 2, 30)
  lg.rectangle("fill", 36, 150, 168, 136)
  for i = 0, 5 do
    col(i % 2 == 0 and P.paperD or { 0.8, 0.7, 0.55 }, 0.9)
    lg.rectangle("fill", 35 + i * 28.33, 286, 28.33, 25)
  end
  col(P.goldD); lg.setLineWidth(2); lg.rectangle("line", 34, top, 172, 312 - top, 8, 8)
end

-- simple face used by all court figures; `beard` is an optional beard colour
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

-- Fante: standing page holding the suit symbol aloft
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

-- Cavallo: rider on a horse; horse and cloak colours vary by suit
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

-- Re: enthroned king with crown and sceptre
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
  -- arms: the sceptre hand rests low; with kingRaises his left arm (the viewer's right) is raised
  local raise = ST.kingRaises
  local sx = raise and 86 or 156 -- the hand holding the sceptre
  lg.setLineWidth(12)
  col(robe); lg.line(100, 164, 86, 206)
  if raise then lg.line(140, 164, 160, 130) else lg.line(140, 164, 156, 204) end
  lg.setLineWidth(1)
  col(P.skin); lg.circle("fill", 86, 210, 6.5)
  if raise then lg.circle("fill", 162, 126, 6.5) else lg.circle("fill", 156, 208, 6.5) end
  -- mantle shoulders
  col(P.paper); lg.ellipse("fill", 120, 154, 30, 10)
  col(P.ink); for x = 96, 144, 9 do lg.rectangle("fill", x, 152, 2.5, 4) end
  -- scepter
  col(P.goldD); lg.setLineWidth(4); lg.line(sx, 150, sx, 262)
  col(P.gold); lg.setLineWidth(2.5); lg.line(sx, 150, sx, 262)
  lg.setLineWidth(1)
  col(P.gold); lg.circle("fill", sx, 146, 6)
  col(P.red); lg.circle("fill", sx, 146, 3)
  col(P.skin); lg.circle("fill", sx, raise and 210 or 208, 6.5)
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
  if raise then
    Art.symbol(suit, 165, 106, 0.58) -- held up in his left hand
    col(P.skin); lg.circle("fill", 162, 126, 6.5) -- fingers in front of the suit
  else
    Art.symbol(suit, 84, 230, 0.75)
  end
  banner("RE", sc)
end

---------------------------------------------------------------- face & back builders
-- two-headed court card: the top half of the figure, and the same half turned upside down
local function drawDouble(fn, c)
  local suit = C.suit(c)
  local sc = Art.SUIT_COLOR[suit]
  local W, H = Art.W, Art.H
  col(sc, 0.15); lg.rectangle("fill", 34, 40, 172, 320, 8, 8)
  doubleCourt = true
  for half = 0, 1 do
    lg.push()
    if half == 1 then lg.translate(W, H); lg.rotate(math.pi) end
    lg.setScissor(34, half == 0 and 40 or H / 2, 172, H / 2 - 40)
    col(sc, 0.12); lg.arc("fill", 120, 150, 84, math.pi, math.pi * 2, 30)
    -- enlarge the upper body about the divider so the head sits near the end of the card
    local k, dx = 1.3, 0
    if C.rank(c) == 9 then k, dx = 1.15, -14 end -- keep the horse's head on the card
    lg.translate(120 + dx, H / 2); lg.scale(k); lg.translate(-120, -H / 2)
    fn(c)
    lg.setScissor()
    lg.pop()
  end
  doubleCourt = false
  -- the dividing line, with the suit on either side
  col(P.goldD); lg.setLineWidth(2.5); lg.line(34, H / 2, 206, H / 2)
  col(P.gold); lg.setLineWidth(1); lg.line(34, H / 2 - 3, 206, H / 2 - 3); lg.line(34, H / 2 + 3, 206, H / 2 + 3)
  Art.symbol(suit, 58, H / 2 - 26, 0.5)
  Art.symbol(suit, W - 58, H / 2 + 26, 0.5, math.pi)
  col(P.goldD); lg.setLineWidth(2); lg.rectangle("line", 34, 40, 172, 320, 8, 8)
end

-- court painters by rank (8, 9, 10)
local COURT = { [8] = function(c) return drawFante(c) end, [9] = function(c) return drawCavallo(c) end,
  [10] = function(c) return drawRe(c) end }

-- compose a complete card face
local function drawFace(c)
  template(c)
  local rank = C.rank(c)
  if rank == 1 then drawAce(c)
  elseif rank <= 7 then drawPips(c)
  elseif ST.courts == "double" then drawDouble(COURT[rank], c)
  elseif ST.indices == "box" then COURT[rank](c)
  else
    -- the picture starts lower to clear the corner numerals; move it down to centre it
    lg.push(); lg.translate(0, 12); COURT[rank](c); lg.pop()
  end
  indices(c)
end

-- the shared edge of every card back: a gold rim, the field colour and fine borders
local function backFrame(field, inner)
  local W, H = Art.W, Art.H
  col(P.goldD); lg.rectangle("fill", 0, 0, W, H, 18, 18)
  col(field); lg.rectangle("fill", 4, 4, W - 8, H - 8, 15, 15)
  col(inner or field); lg.rectangle("fill", 16, 16, W - 32, H - 32, 8, 8)
end

-- the two inner border lines on a card back
local function backBorders(c1, c2)
  local W, H = Art.W, Art.H
  lg.setLineWidth(3); col(c1); lg.rectangle("line", 12, 12, W - 24, H - 24, 10, 10)
  lg.setLineWidth(1.2); col(c2); lg.rectangle("line", 20, 20, W - 40, H - 40, 6, 6)
  lg.setLineWidth(1)
end

-- Napoletane: a blue tartan
local function drawBackTartan()
  local W, H = Art.W, Art.H
  lg.clear(0, 0, 0, 0)
  backFrame({ 0.10, 0.17, 0.40 }, { 0.12, 0.22, 0.50 })
  lg.setScissor(16, 16, W - 32, H - 32)
  for x = 0, W, 30 do
    col({ 1, 1, 1 }, 0.10); lg.rectangle("fill", x, 0, 12, H)
    col({ 0.85, 0.15, 0.18 }, 0.55); lg.rectangle("fill", x + 20, 0, 2, H)
  end
  for y = 0, H, 30 do
    col({ 1, 1, 1 }, 0.10); lg.rectangle("fill", 0, y, W, 12)
    col({ 0.85, 0.15, 0.18 }, 0.55); lg.rectangle("fill", 0, y + 20, W, 2)
  end
  for x = 0, W, 30 do
    for y = 0, H, 30 do
      col({ 1, 1, 1 }, 0.12); lg.rectangle("fill", x, y, 12, 12)
    end
  end
  lg.setScissor()
  backBorders({ 0.96, 0.94, 0.88 }, P.gold)
  -- small oval cartouche
  col({ 0.08, 0.12, 0.30 }); lg.ellipse("fill", W / 2, H / 2, 46, 30)
  col({ 0.96, 0.94, 0.88 }); lg.setLineWidth(2.5); lg.ellipse("line", W / 2, H / 2, 46, 30)
  col(P.gold); lg.setLineWidth(1); lg.ellipse("line", W / 2, H / 2, 40, 24)
  Art.symbol(2, W / 2, H / 2, 0.55)
end

-- Piacentine: interlocking rings on terracotta
local function drawBackRings()
  local W, H = Art.W, Art.H
  lg.clear(0, 0, 0, 0)
  backFrame({ 0.40, 0.14, 0.06 }, { 0.56, 0.22, 0.10 })
  lg.setScissor(16, 16, W - 32, H - 32)
  lg.setLineWidth(2)
  local r = 16
  for i = -1, 12 do
    for j = -1, 20 do
      local x = i * r * 1.25 + ((j % 2 == 0) and 0 or r * 0.625)
      local y = j * r * 1.1
      col(P.gold, 0.45); lg.circle("line", x, y, r)
      col(P.goldL, 0.7); lg.circle("fill", x, y, 1.6)
    end
  end
  lg.setScissor()
  backBorders(P.gold, P.goldL)
  flourish(24, 24, 1, 1, P.gold); flourish(W - 24, 24, -1, 1, P.gold)
  flourish(24, H - 24, 1, -1, P.gold); flourish(W - 24, H - 24, -1, -1, P.gold)
end

-- Trevigiane: plum diamonds with gold studs
local function drawBackDiamonds()
  local W, H = Art.W, Art.H
  lg.clear(0, 0, 0, 0)
  backFrame({ 0.22, 0.07, 0.25 }, { 0.32, 0.12, 0.36 })
  lg.setScissor(16, 16, W - 32, H - 32)
  local dw, dh = 24, 36
  for i = -1, 11 do
    for j = -1, 24 do
      local x = i * dw + ((j % 2 == 0) and 0 or dw / 2)
      local y = j * dh / 2
      if (i + j) % 2 == 0 then
        col({ 0.42, 0.18, 0.46 }); poly("fill", x, y - dh / 2, x + dw / 2, y, x, y + dh / 2, x - dw / 2, y)
      end
      col(P.gold, 0.8); lg.circle("fill", x, y - dh / 2, 1.8)
    end
  end
  lg.setScissor()
  backBorders(P.gold, P.goldL)
  col({ 0.18, 0.05, 0.20 }); lg.circle("fill", W / 2, H / 2, 30)
  col(P.gold); lg.setLineWidth(2.5); lg.circle("line", W / 2, H / 2, 30)
  Art.symbol(1, W / 2, H / 2, 0.55)
end

local BACK_D = { 0.38, 0.05, 0.09 }
-- card back for the current style; the code below the dispatch is the Classico lattice
local function drawBack()
  if ST.back == "tartan" then return drawBackTartan() end
  if ST.back == "rings" then return drawBackRings() end
  if ST.back == "diamonds" then return drawBackDiamonds() end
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

-- render into a mipmapped canvas (when NPOT mipmaps are supported), via an MSAA canvas where available
local function render(fn)
  local W, H = Art.W, Art.H
  local useMip = lg.getSupported and lg.getSupported().fullnpot
  local final = lg.newCanvas(W, H, useMip and { mipmaps = "manual" } or nil)
  local okMsaa, ms = pcall(lg.newCanvas, W, H, { msaa = 8 })
  if not okMsaa then ms = nil end
  -- save graphics state, draw into the canvas, then restore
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
  if useMip then
    final:generateMipmaps()
    final:setFilter("linear", "linear", 4)
    final:setMipmapFilter("linear", 0)
  else
    final:setFilter("linear", "linear")
  end
  if ms then ms:release() end
  return final
end

-- (re)render all 40 faces and the back, releasing any old canvases
function Art.load()
  fontIndex = lg.newFont(Art.largeIndices and 40 or 32)
  fontBanner = lg.newFont(Art.largeIndices and 23 or 19)
  fontCorner = lg.newFont(Art.largeIndices and 48 or 40)
  fontBoxed = lg.newFont(Art.largeIndices and 34 or 26)
  for c = 1, 40 do
    local old = faces[c]
    faces[c] = render(function() drawFace(c) end)
    if old then old:release() end
  end
  local oldBack = back
  back = render(drawBack)
  if oldBack then oldBack:release() end
end

-- Changing the window mode can recreate the graphics context and wipe canvas
-- contents, so re-render the cards afterwards (no-op before the first load).
function Art.reload()
  if back then Art.load() end
end

-- access to the rendered canvases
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
-- Pre-render the table background at window size: a radial green gradient plus grain.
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

-- draw the background in real window pixels
function Art.drawFelt()
  if felt then lg.setColor(1, 1, 1, 1); lg.draw(felt, 0, 0) end
end

return Art
