-- Main menu: difficulty buttons with opponent portraits, game mode and match length,
-- and the How to play panel.
local lg = love.graphics
local C = require "src.cards"
local Art = require "src.art"
local UI = require "src.ui"
local Stats = require "src.stats"
local Music = require "src.music"
local Portrait = require "src.portrait"
local Options = require "src.options"
local Match = require "src.match"

local Menu = {}
local buttons, modeButtons, showRules, closeButton, t, ML
local portraits = {}
local rulesScroll, rulesMaxScroll = 0, 0
local rulesDragId, rulesDragY, rulesDragged = nil, nil, false

local MODE_FILE = "mode.txt"
local MATCH_FILE = "match.txt"
Menu.players = nil -- 2 or 4, remembered between sessions
Menu.bestOf = nil  -- 1 (single game), 3 or 5, remembered between sessions

-- How to play text for 1 vs 1 and for 2 vs 2
local RULES = {
  "Briscola uses a 40-card Italian deck in four suits: Coppe (cups), Denari (coins), Spade (swords) and Bastoni (clubs).",
  "Each player holds 3 cards. One card is turned face up under the deck. Its suit is the briscola (trump) for the whole game.",
  "You don't have to follow suit. The highest briscola wins the trick; if no briscola was played, the highest card of the suit that was led wins.",
  "Card strength, from highest: Asso, 3, Re, Cavallo, Fante, 7, 6, 5, 4, 2.",
  "Points: Asso 11, 3 = 10, Re 4, Cavallo 3, Fante 2. All other cards are worth nothing. The deck holds 120 points in total.",
  "The trick winner draws first and leads the next trick. The face-up briscola is the last card drawn.",
  "When all cards are played, a player with 61 points or more wins. 60 each is a draw.",
}

local RULES4 = {
  "Four players in two teams of two. Your partner sits opposite you; the opponents sit to your left and right. Play passes to the right.",
  "Each player holds 3 cards. One card is turned face up under the deck. Its suit is the briscola (trump) for the whole game.",
  "You don't have to follow suit. The highest briscola wins the trick; if no briscola was played, the highest card of the suit that was led wins.",
  "Card strength, from highest: Asso, 3, Re, Cavallo, Fante, 7, 6, 5, 4, 2. Points: Asso 11, 3 = 10, Re 4, Cavallo 3, Fante 2.",
  "The trick winner draws first, then the others in turn, and leads next. Partners pool their tricks: a team with 61 or more of the 120 points wins.",
  "Table talk: on your turn, press T (or Talk to partner) to tell your partner about your hand, or to ask them to load points onto a trick you'll win (\"Caricami!\") or to play low (\"Liscio\"). Only true claims are offered.",
  "Talk is open: everyone hears it, opponents included, and the computer players talk to their partners too. Announced trumps stay on show under the player's name until played.",
}

-- begin a game at the chosen difficulty with the current mode and match length
local function start(level) SwitchScene("play", level, Menu.players, Match.new(Menu.bestOf)) end

-- single game -> best of 3 -> best of 5 -> single game
local function cycleMatch()
  local L = Match.LENGTHS
  local k = 1
  for i, v in ipairs(L) do if v == Menu.bestOf then k = i end end
  Menu.bestOf = L[k % #L + 1]
  pcall(love.filesystem.write, MATCH_FILE, tostring(Menu.bestOf))
end

-- choose 2 or 4 players and remember it
local function setPlayers(n)
  Menu.players = n
  pcall(love.filesystem.write, MODE_FILE, tostring(n))
end

-- Compute responsive layout metrics (desktop keeps exact 1280x800 coordinates;
-- mobile scales components up across phone and tablet screen dimensions).
local function makeLayout()
  if not UI.mobile then
    return {
      titleY = 40, titleSize = 92,
      subY = 146, subSize = 22,
      aceY = 300, aceW = 130, aceSpacing = 92, aceArc = 14, showAces = true,
      bw = 262, bh = 96, gap = 14, diffY = 462,
      diffSize = 26, diffSub = nil, diffNote = nil, iconW = 62,
      statsGap = 10, statsSize = 14,
      modeY = 600, modeH = 42, modeSize = 20,
      actY = 660, actH = 50, actSize = 22,
      hintY = 760, hintSize = 15,
      rx = 170, ry = 40, rw = 940, rh = 720,
      rTitleY = 58, rTitleSize = 38,
      rBodyY = 118, rBodySize = 19, rBulletX = 214, rTextX = 232, rTextW = 840, rLineGap = 14,
      closeW = 180, closeH = 48, closeY = 690, closeSize = 22,
    }
  end
  if UI.portrait then
    local ey = UI.extraY
    local topY = -ey
    local botY = 1280 + ey
    local diffY = math.floor(topY + 206 + ey * 0.25)
    local bw, bh, gap = 332, 236, 20
    local modeY = diffY + bh * 2 + gap + 28
    local matchY = modeY + 96
    local actY = matchY + 92
    local quitY = actY + 98
    local rx, ry, rw, rh = 22, topY + 24, 676, (botY - topY) - 48
    local closeW, closeH = 320, 78
    return {
      portrait = true, cx = 360, showAces = false, grid = true,
      titleY = topY + 28 + math.floor(ey * 0.1), titleSize = 98,
      subY = topY + 136 + math.floor(ey * 0.1), subSize = 28,
      bw = bw, bh = bh, gap = gap, diffY = diffY,
      diffSize = 36, diffSub = 24, diffNote = 20, iconW = 92,
      statsGap = 8, statsSize = 22,
      modeY = modeY, modeH = 80, modeSize = 30,
      matchY = matchY, matchH = 76, matchSize = 30,
      actY = actY, actH = 82, actSize = 30,
      quitY = (quitY + 72 <= botY - 46) and quitY or nil, quitH = 72,
      hintY = botY - 38, hintSize = 22,
      rx = rx, ry = ry, rw = rw, rh = rh,
      rTitleY = ry + 22, rTitleSize = 48,
      rViewY = ry + 96, rViewH = rh - 208,
      rBodyY = ry + 96, rBodySize = 31, rBulletX = rx + 36, rTextX = rx + 56, rTextW = rw - 92, rLineGap = 22,
      closeW = closeW, closeH = closeH, closeY = ry + rh - closeH - 20, closeSize = 32,
    }
  end
  local pf, ex = UI.phoneFactor, UI.extraX
  local availW = 1280 + 2 * ex - 36
  local gap = 16
  local bw = math.min(392, math.floor((availW - gap * 3) / 4))
  local bh = math.floor(114 + 20 * pf + 0.5)
  local rowW = math.floor(840 + ex * 1.4 + 40 * pf)
  local rowGap = 18
  local innerW = rowW - rowGap * 2
  local mw1 = math.floor(innerW * 0.30)
  local mw2 = math.floor(innerW * 0.40)
  local mw3 = innerW - mw1 - mw2
  local aw = math.floor(innerW / 3)
  local rw = math.min(1380, math.floor(1080 + ex * 1.6))
  local rx = math.floor(640 - rw / 2)
  local ry, rh = 20, 760
  local closeW = math.floor(220 + 50 * pf)
  local closeH = math.floor(58 + 10 * pf + 0.5)
  return {
    cx = 640, showAces = true,
    titleY = 4, titleSize = math.floor(104 + 6 * pf + 0.5),
    subY = math.floor(114 - 8 * pf + 0.5), subSize = math.floor(25 + 4 * pf + 0.5),
    aceY = math.floor(294 - 16 * pf + 0.5), aceW = math.floor(136 + 20 * pf + 0.5),
    aceSpacing = math.floor(102 + 20 * pf + 0.5), aceArc = 10,
    bw = bw, bh = bh, gap = gap, diffY = math.floor(450 - 10 * pf + 0.5),
    diffSize = math.floor(30 + 8 * pf + 0.5),
    diffSub = math.floor(18 + 6 * pf + 0.5),
    diffNote = math.floor(14 + 5 * pf + 0.5),
    iconW = math.floor(76 + 14 * pf + 0.5),
    statsGap = 6, statsSize = math.floor(17 + 6 * pf + 0.5),
    rowX0 = math.floor(640 - rowW / 2), rowGap = rowGap,
    mw1 = mw1, mw2 = mw2, mw3 = mw3, aw = aw,
    modeY = math.floor(612 + 4 * pf + 0.5), modeH = math.floor(58 + 8 * pf + 0.5), modeSize = math.floor(24 + 6 * pf + 0.5),
    actY = math.floor(692 + 2 * pf + 0.5), actH = math.floor(60 + 6 * pf + 0.5), actSize = math.floor(25 + 6 * pf + 0.5),
    hintY = 770, hintSize = math.floor(17 + 4 * pf + 0.5),
    rx = rx, ry = ry, rw = rw, rh = rh,
    rTitleY = ry + 18, rTitleSize = math.floor(44 + 8 * pf + 0.5),
    rBodyY = ry + 84, rBodySize = math.floor(22 + 5 * pf + 0.5),
    rBulletX = rx + 46, rTextX = rx + 66, rTextW = rw - 110, rLineGap = 14,
    closeW = closeW, closeH = closeH, closeY = ry + rh - closeH - 20,
    closeSize = math.floor(26 + 5 * pf + 0.5),
  }
end

-- Create all buttons. Called again whenever the mode, match length or screen size changes,
-- because their labels, colours and responsive bounds depend on them.
local function build()
  ML = makeLayout()
  local bw, bh, gap = ML.bw, ML.bh, ML.gap
  local x0 = (ML.cx or 640) - (ML.grid and (bw * 2 + gap) / 2 or (bw * 4 + gap * 3) / 2)
  local colors = { { 0.16, 0.38, 0.20 }, { 0.55, 0.38, 0.06 }, { 0.45, 0.07, 0.10 }, { 0.30, 0.08, 0.36 } }
  buttons = {}
  for i, lvl in ipairs({ "easy", "medium", "hard", "insane" }) do
    local sub, note, face
    if Menu.players == 4 then
      local cast = Portrait.CAST4[lvl]
      face = cast[2]
      sub = "vs " .. Portrait.SHORT[cast[2]] .. " & " .. Portrait.SHORT[cast[4]]
      note = "Partner: " .. Portrait.CHARS[cast[3]].name
    else
      face = lvl
    end
    -- portraits are reused across rebuilds
    local who = portraits[face] or Portrait.new(face)
    portraits[face] = who
    sub = sub or who:name()
    note = ML.grid and Stats.line(Stats.key(lvl, Menu.players)) or (note or who.char.blurb)
    local bx = ML.grid and (x0 + ((i - 1) % 2) * (bw + gap)) or (x0 + (i - 1) * (bw + gap))
    local by = ML.grid and (ML.diffY + math.floor((i - 1) / 2) * (bh + gap)) or ML.diffY
    buttons[#buttons + 1] = UI.button(({ "Easy", "Medium", "Hard", "Insane" })[i], bx, by, bw, bh,
      function() start(lvl) end, { sub = sub, note = note, size = ML.diffSize, subSize = ML.diffSub, noteSize = ML.diffNote,
        color = colors[i], iconW = ML.iconW, iconTop = ML.grid, icon = function(cx, cy, w) who:draw(cx, cy + 3, w) end })
    buttons[#buttons].level = lvl
    buttons[#buttons].face = face
  end
  local on, off = { 0.16, 0.38, 0.20 }, { 0.10, 0.14, 0.12 }
  if ML.portrait then
    local x1, x2, cw = 18, 370, 332
    buttons[#buttons + 1] = UI.button("How to play", x1, ML.actY, cw, ML.actH, function() showRules = true; rulesScroll = 0 end,
      { size = ML.actSize, color = { 0.12, 0.22, 0.30 } })
    buttons[#buttons + 1] = UI.button("Options", x2, ML.actY, cw, ML.actH, function() Options.show() end,
      { size = ML.actSize, color = { 0.12, 0.22, 0.30 } })
    if ML.quitY then
      buttons[#buttons + 1] = UI.button("Quit", x1, ML.quitY, 684, ML.quitH, function() love.event.quit() end,
        { size = 28, color = { 0.25, 0.25, 0.25 } })
    end
    modeButtons = {
      UI.button("1 vs 1", x1, ML.modeY, cw, ML.modeH, function() setPlayers(2); build() end,
        { size = ML.modeSize, color = Menu.players == 2 and on or off }),
      UI.button("2 vs 2 · partners", x2, ML.modeY, cw, ML.modeH, function() setPlayers(4); build() end,
        { size = 28, color = Menu.players == 4 and on or off }),
      UI.button("Match: " .. Match.label(Menu.bestOf), x1, ML.matchY, 684, ML.matchH, function() cycleMatch(); build() end,
        { size = ML.matchSize, color = Menu.bestOf > 1 and { 0.55, 0.38, 0.06 } or off }),
    }
  elseif UI.mobile then
    local x = ML.rowX0
    buttons[#buttons + 1] = UI.button("How to play", x, ML.actY, ML.aw, ML.actH, function() showRules = true; rulesScroll = 0 end,
      { size = ML.actSize, color = { 0.12, 0.22, 0.30 } })
    buttons[#buttons + 1] = UI.button("Options", x + ML.aw + ML.rowGap, ML.actY, ML.aw, ML.actH, function() Options.show() end,
      { size = ML.actSize, color = { 0.12, 0.22, 0.30 } })
    buttons[#buttons + 1] = UI.button("Quit", x + (ML.aw + ML.rowGap) * 2, ML.actY, ML.aw, ML.actH, function() love.event.quit() end,
      { size = ML.actSize, color = { 0.25, 0.25, 0.25 } })
    modeButtons = {
      UI.button("1 vs 1", x, ML.modeY, ML.mw1, ML.modeH, function() setPlayers(2); build() end,
        { size = ML.modeSize, color = Menu.players == 2 and on or off }),
      UI.button("2 vs 2  ·  partners", x + ML.mw1 + ML.rowGap, ML.modeY, ML.mw2, ML.modeH, function() setPlayers(4); build() end,
        { size = ML.modeSize, color = Menu.players == 4 and on or off }),
      UI.button(Match.label(Menu.bestOf), x + ML.mw1 + ML.mw2 + ML.rowGap * 2, ML.modeY, ML.mw3, ML.modeH, function() cycleMatch(); build() end,
        { size = ML.modeSize, color = Menu.bestOf > 1 and { 0.55, 0.38, 0.06 } or off }),
    }
  else
    buttons[#buttons + 1] = UI.button("How to play", 640 - 310, ML.actY, 200, ML.actH, function() showRules = true; rulesScroll = 0 end, { size = ML.actSize, color = { 0.12, 0.22, 0.30 } })
    buttons[#buttons + 1] = UI.button("Options", 640 - 100, ML.actY, 200, ML.actH, function() Options.show() end, { size = ML.actSize, color = { 0.12, 0.22, 0.30 } })
    buttons[#buttons + 1] = UI.button("Quit", 640 + 110, ML.actY, 200, ML.actH, function() love.event.quit() end, { size = ML.actSize, color = { 0.25, 0.25, 0.25 } })
    modeButtons = {
      UI.button("1 vs 1", 317, ML.modeY, 220, ML.modeH, function() setPlayers(2); build() end,
        { size = ML.modeSize, color = Menu.players == 2 and on or off }),
      UI.button("2 vs 2  ·  partners", 543, ML.modeY, 220, ML.modeH, function() setPlayers(4); build() end,
        { size = ML.modeSize, color = Menu.players == 4 and on or off }),
      UI.button(Match.label(Menu.bestOf), 783, ML.modeY, 180, ML.modeH, function() cycleMatch(); build() end,
        { size = ML.modeSize, color = Menu.bestOf > 1 and { 0.55, 0.38, 0.06 } or off }),
    }
  end
  closeButton = UI.button("Close", math.floor((ML.cx or 640) - ML.closeW / 2), ML.closeY,
    ML.closeW, ML.closeH, function() showRules = false end, { size = ML.closeSize })
end

-- on first entry, restore the saved mode and match length
function Menu.enter()
  Music.setPlaying(true)
  t = 0
  showRules = false
  if not Menu.players then
    local s = love.filesystem.getInfo(MODE_FILE) and love.filesystem.read(MODE_FILE) or ""
    Menu.players = (s:match("4") and 4) or 2
  end
  if not Menu.bestOf then
    local s = love.filesystem.getInfo(MATCH_FILE) and love.filesystem.read(MATCH_FILE) or ""
    Menu.bestOf = tonumber(s:match("%d")) or 1
    local ok = false
    for _, v in ipairs(Match.LENGTHS) do if v == Menu.bestOf then ok = true end end
    if not ok then Menu.bestOf = 1 end
  end
  build()
end

function Menu.resize()
  if Menu.players then build() end
end

-- animate the buttons and portraits (only the Close button while the rules are open)
function Menu.update(dt)
  t = t + dt
  if showRules then closeButton:update(dt) return end
  for _, b in ipairs(buttons) do b:update(dt) end
  for _, b in ipairs(modeButtons) do b:update(dt) end
  -- each opponent idles and blinks; the one you hover over smiles back
  for _, b in ipairs(buttons) do
    local who = b.face and portraits[b.face]
    if who then
      who:setBase(b.hover > 0.5 and "pleased" or "neutral")
      who:update(dt)
    end
  end
end

-- title, animated aces, buttons with records, and the rules overlay if open
function Menu.draw()
  local cx = ML.cx or 640
  if ML.showAces then
    -- fanned aces
    local cards = { C.id(1, 1), C.id(2, 1), C.id(3, 1), C.id(4, 1) }
    -- a slow wave rolls across the fan: each card rises and falls a beat after its
    -- neighbour, leaning gently into the motion
    for i, c in ipairs(cards) do
      local k = i - 2.5
      local phase = t * 1.1 - i * 0.85
      local bob = math.sin(phase) * 9 + math.sin(t * 0.47 + i * 1.7) * 2.5
      local sway = math.cos(phase) * 0.035
      local drift = math.sin(t * 0.6 - i * 0.85) * 3
      Art.drawCard(c, cx + k * ML.aceSpacing + drift, ML.aceY + math.abs(k) * ML.aceArc + bob, ML.aceW, k * 0.16 + sway, true)
    end
  end

  UI.ctext("BRISCOLA", cx, ML.titleY, ML.titleSize, UI.GOLD, true)
  UI.ctext("Il classico gioco di carte italiano", cx, ML.subY, ML.subSize, UI.CREAM, true)

  for _, b in ipairs(buttons) do b:draw() end
  for _, b in ipairs(modeButtons) do b:draw() end
  if not ML.grid then
    for _, b in ipairs(buttons) do
      if b.level then
        UI.text(Stats.line(Stats.key(b.level, Menu.players)), b.x, b.y + b.h + ML.statsGap, ML.statsSize, UI.DIM, "center", b.w)
      end
    end
  end
  if UI.mobile then
    UI.ctext("Tap a difficulty to begin", cx, ML.hintY, ML.hintSize, { 1, 1, 1, 0.45 })
  else
    UI.ctext("Choose a difficulty to begin   ·   Tab 1 vs 1 / 2 vs 2   ·   B match length   ·   O options   ·   F11 fullscreen   ·   M sound   ·   N music", 640, 760, 15, { 1, 1, 1, 0.45 })
  end

  if showRules then
    lg.setColor(0, 0, 0, 0.6)
    lg.rectangle("fill", UI.left, UI.top, UI.right - UI.left, UI.bottom - UI.top)
    UI.panel(ML.rx, ML.ry, ML.rw, ML.rh, 0.95)
    UI.ctext(Menu.players == 4 and "How to play  ·  2 vs 2" or "How to play", cx, ML.rTitleY, ML.rTitleSize, UI.GOLD, true)
    local bOff = math.floor(UI.textHeight(ML.rBodySize) * 0.52)
    local startY = ML.rViewY and (ML.rViewY - rulesScroll) or ML.rBodyY
    local y = startY
    if ML.rViewY then UI.setScissor(ML.rx + 8, ML.rViewY, ML.rw - 16, ML.rViewH) end
    for _, line in ipairs(Menu.players == 4 and RULES4 or RULES) do
      lg.setColor(UI.GOLD)
      lg.circle("fill", ML.rBulletX, y + bOff, UI.mobile and 5 or 4)
      UI.text(line, ML.rTextX, y, ML.rBodySize, UI.CREAM, "left", ML.rTextW)
      -- measure the wrapped text to know where the next rule starts
      y = y + UI.wrapLines(line, ML.rBodySize, ML.rTextW) * UI.textHeight(ML.rBodySize) + ML.rLineGap
    end
    if ML.rViewY then
      UI.setScissor()
      local totalH = y - startY
      rulesMaxScroll = math.max(0, totalH - ML.rViewH)
      if rulesScroll > rulesMaxScroll then rulesScroll = rulesMaxScroll end
      if rulesMaxScroll > 0 then
        local trackH = ML.rViewH - 8
        local thumbH = math.max(48, math.floor(trackH * ML.rViewH / totalH))
        local thumbY = ML.rViewY + 4 + math.floor((trackH - thumbH) * (rulesScroll / rulesMaxScroll))
        lg.setColor(0.86, 0.68, 0.28, 0.55)
        lg.rectangle("fill", ML.rx + ML.rw - 14, thumbY, 6, thumbH, 3, 3)
      end
    end
    closeButton:draw()
  end
end

-- clicks go to the rules panel when it is open
function Menu.mousepressed(x, y, b)
  if showRules then
    if closeButton:mousepressed(x, y, b) then return end
    if b == 1 and (x < ML.rx or x > ML.rx + ML.rw or y < ML.ry or y > ML.ry + ML.rh) then
      showRules = false
    end
    return
  end
  for _, btn in ipairs(buttons) do if btn:mousepressed(x, y, b) then return end end
  for _, btn in ipairs(modeButtons) do if btn:mousepressed(x, y, b) then return end end
end

function Menu.touchpressed(id, x, y)
  if showRules then
    if closeButton:contains(x, y) then
      closeButton:mousepressed(x, y, 1)
      return
    end
    if x >= ML.rx and x <= ML.rx + ML.rw and y >= ML.ry and y <= ML.ry + ML.rh then
      rulesDragId, rulesDragY, rulesDragged = id, y, false
      return
    end
    showRules = false
    return
  end
  Menu.mousepressed(x, y, 1)
end

function Menu.touchmoved(id, x, y)
  if showRules and rulesDragId == id then
    local dy = y - rulesDragY
    if math.abs(dy) > 4 then rulesDragged = true end
    rulesScroll = math.max(0, math.min(rulesMaxScroll, rulesScroll - dy))
    rulesDragY = y
  end
end

function Menu.touchreleased(id)
  if rulesDragId == id then
    rulesDragId, rulesDragY, rulesDragged = nil, nil, false
  end
end

-- 1-4 start a game; Tab, B and O change settings; Esc closes the rules or quits
function Menu.keypressed(key)
  if showRules then
    if key == "escape" or key == "return" then showRules = false end
    return
  end
  if key == "1" then start("easy") elseif key == "2" then start("medium") elseif key == "3" then start("hard") elseif key == "4" then start("insane")
  elseif key == "tab" then setPlayers(Menu.players == 4 and 2 or 4); build()
  elseif key == "b" then cycleMatch(); build()
  elseif key == "o" then Options.show()
  elseif key == "escape" then love.event.quit() end
end

return Menu
