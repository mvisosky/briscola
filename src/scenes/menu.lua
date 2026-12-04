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
local buttons, modeButtons, showRules, closeButton, t
local portraits = {}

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

-- Create all buttons. Called again whenever the mode or match length changes, because
-- their labels and colours depend on both.
local function build()
  local bw, bh, gap = 262, 96, 14
  local x0 = 640 - (bw * 4 + gap * 3) / 2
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
    note = note or who.char.blurb
    buttons[#buttons + 1] = UI.button(({ "Easy", "Medium", "Hard", "Insane" })[i], x0 + (i - 1) * (bw + gap), 462, bw, bh,
      function() start(lvl) end, { sub = sub, note = note, size = 26, color = colors[i],
        iconW = 62, icon = function(cx, cy, w) who:draw(cx, cy + 3, w) end })
    buttons[#buttons].level = lvl
    buttons[#buttons].face = face
  end
  buttons[#buttons + 1] = UI.button("How to play", 640 - 310, 660, 200, 50, function() showRules = true end, { size = 22, color = { 0.12, 0.22, 0.30 } })
  buttons[#buttons + 1] = UI.button("Options", 640 - 100, 660, 200, 50, function() Options.show() end, { size = 22, color = { 0.12, 0.22, 0.30 } })
  buttons[#buttons + 1] = UI.button("Quit", 640 + 110, 660, 200, 50, function() love.event.quit() end, { size = 22, color = { 0.25, 0.25, 0.25 } })
  local on, off = { 0.16, 0.38, 0.20 }, { 0.10, 0.14, 0.12 }
  modeButtons = {
    UI.button("1 vs 1", 317, 600, 220, 42, function() setPlayers(2); build() end,
      { size = 20, color = Menu.players == 2 and on or off }),
    UI.button("2 vs 2  ·  partners", 543, 600, 220, 42, function() setPlayers(4); build() end,
      { size = 20, color = Menu.players == 4 and on or off }),
    UI.button(Match.label(Menu.bestOf), 783, 600, 180, 42, function() cycleMatch(); build() end,
      { size = 20, color = Menu.bestOf > 1 and { 0.55, 0.38, 0.06 } or off }),
  }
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
  closeButton = UI.button("Close", 640 - 90, 690, 180, 48, function() showRules = false end, { size = 20 })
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
    Art.drawCard(c, 640 + k * 92 + drift, 300 + math.abs(k) * 14 + bob, 130, k * 0.16 + sway, true)
  end

  UI.ctext("BRISCOLA", 640, 40, 92, UI.GOLD, true)
  UI.ctext("Il classico gioco di carte italiano", 640, 146, 22, UI.CREAM, true)

  for _, b in ipairs(buttons) do b:draw() end
  for _, b in ipairs(modeButtons) do b:draw() end
  for _, b in ipairs(buttons) do
    if b.level then
      UI.text(Stats.line(Stats.key(b.level, Menu.players)), b.x, b.y + b.h + 10, 14, UI.DIM, "center", b.w)
    end
  end
  UI.ctext("Choose a difficulty to begin   ·   Tab 1 vs 1 / 2 vs 2   ·   B match length   ·   O options   ·   F11 fullscreen   ·   M sound   ·   N music", 640, 760, 15, { 1, 1, 1, 0.45 })

  if showRules then
    lg.setColor(0, 0, 0, 0.6)
    lg.rectangle("fill", 0, 0, UI.VW, UI.VH)
    UI.panel(170, 40, 940, 720, 0.95)
    UI.ctext(Menu.players == 4 and "How to play  ·  2 vs 2" or "How to play", 640, 58, 38, UI.GOLD, true)
    local y = 118
    for _, line in ipairs(Menu.players == 4 and RULES4 or RULES) do
      lg.setColor(UI.GOLD)
      lg.circle("fill", 214, y + 12, 4)
      UI.text(line, 232, y, 19, UI.CREAM, "left", 840)
      -- measure the wrapped text to know where the next rule starts
      local _, wrapped = UI.font(19):getWrap(line, 840 * UI.scale)
      y = y + #wrapped * UI.textHeight(19) + 14
    end
    closeButton:draw()
  end
end

-- clicks go to the rules panel when it is open
function Menu.mousepressed(x, y, b)
  if showRules then closeButton:mousepressed(x, y, b) return end
  for _, btn in ipairs(buttons) do if btn:mousepressed(x, y, b) then return end end
  for _, btn in ipairs(modeButtons) do if btn:mousepressed(x, y, b) then return end end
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
