local lg = love.graphics
local C = require "src.cards"
local Art = require "src.art"
local UI = require "src.ui"
local Stats = require "src.stats"
local Music = require "src.music"
local Portrait = require "src.portrait"

local Menu = {}
local buttons, showRules, closeButton, t
local portraits = {}

local RULES = {
  "Briscola uses a 40-card Italian deck in four suits: Coppe (cups), Denari (coins), Spade (swords) and Bastoni (clubs).",
  "Each player holds 3 cards. One card is turned face up under the deck. Its suit is the briscola (trump) for the whole game.",
  "You don't have to follow suit. The highest briscola wins the trick; if no briscola was played, the highest card of the suit that was led wins.",
  "Card strength, from highest: Asso, 3, Re, Cavallo, Fante, 7, 6, 5, 4, 2.",
  "Points: Asso 11, 3 = 10, Re 4, Cavallo 3, Fante 2. All other cards are worth nothing. The deck holds 120 points in total.",
  "The trick winner draws first and leads the next trick. The face-up briscola is the last card drawn.",
  "When all cards are played, a player with 61 points or more wins. 60 each is a draw.",
}

local function start(level) SwitchScene("play", level) end

function Menu.enter()
  Music.setPlaying(true)
  t = 0
  showRules = false
  local bw, bh, gap = 262, 96, 14
  local x0 = 640 - (bw * 4 + gap * 3) / 2
  local colors = { { 0.16, 0.38, 0.20 }, { 0.55, 0.38, 0.06 }, { 0.45, 0.07, 0.10 }, { 0.30, 0.08, 0.36 } }
  buttons = {}
  for i, lvl in ipairs({ "easy", "medium", "hard", "insane" }) do
    local who = Portrait.new(lvl)
    portraits[lvl] = who
    buttons[#buttons + 1] = UI.button(({ "Easy", "Medium", "Hard", "Insane" })[i], x0 + (i - 1) * (bw + gap), 462, bw, bh,
      function() start(lvl) end, { sub = who:name(), note = who.char.blurb, size = 26, color = colors[i],
        iconW = 62, icon = function(cx, cy, w) who:draw(cx, cy + 3, w) end })
    buttons[#buttons].level = lvl
  end
  buttons[#buttons + 1] = UI.button("How to play", 640 - 230, 640, 220, 52, function() showRules = true end, { size = 22, color = { 0.12, 0.22, 0.30 } })
  buttons[#buttons + 1] = UI.button("Quit", 640 + 10, 640, 220, 52, function() love.event.quit() end, { size = 22, color = { 0.25, 0.25, 0.25 } })
  closeButton = UI.button("Close", 640 - 90, 690, 180, 48, function() showRules = false end, { size = 20 })
end

function Menu.update(dt)
  t = t + dt
  if showRules then closeButton:update(dt) return end
  for _, b in ipairs(buttons) do b:update(dt) end
  -- each opponent idles and blinks; the one you hover over smiles back
  for _, b in ipairs(buttons) do
    local who = b.level and portraits[b.level]
    if who then
      who:setBase(b.hover > 0.5 and "pleased" or "neutral")
      who:update(dt)
    end
  end
end

function Menu.draw()
  -- fanned aces
  local cards = { C.id(1, 1), C.id(2, 1), C.id(3, 1), C.id(4, 1) }
  for i, c in ipairs(cards) do
    local k = i - 2.5
    local bob = math.sin(t * 1.2 + i) * 3
    Art.drawCard(c, 640 + k * 92, 300 + math.abs(k) * 14 + bob, 130, k * 0.16, true)
  end

  UI.ctext("BRISCOLA", 640, 40, 92, UI.GOLD, true)
  UI.ctext("Il classico gioco di carte italiano", 640, 146, 22, UI.CREAM, true)

  for _, b in ipairs(buttons) do b:draw() end
  for _, b in ipairs(buttons) do
    if b.level then
      UI.text(Stats.line(b.level), b.x, b.y + b.h + 10, 14, UI.DIM, "center", b.w)
    end
  end
  UI.ctext("Choose a difficulty to begin   ·   F11 toggles fullscreen   ·   M toggles sound   ·   N toggles music", 640, 760, 15, { 1, 1, 1, 0.45 })

  if showRules then
    lg.setColor(0, 0, 0, 0.6)
    lg.rectangle("fill", 0, 0, UI.VW, UI.VH)
    UI.panel(170, 60, 940, 700, 0.95)
    UI.ctext("How to play", 640, 80, 38, UI.GOLD, true)
    local y = 140
    for _, line in ipairs(RULES) do
      lg.setColor(UI.GOLD)
      lg.circle("fill", 214, y + 12, 4)
      UI.text(line, 232, y, 19, UI.CREAM, "left", 840)
      local _, wrapped = UI.font(19):getWrap(line, 840 * UI.scale)
      y = y + #wrapped * UI.textHeight(19) + 14
    end
    closeButton:draw()
  end
end

function Menu.mousepressed(x, y, b)
  if showRules then closeButton:mousepressed(x, y, b) return end
  for _, btn in ipairs(buttons) do if btn:mousepressed(x, y, b) then return end end
end

function Menu.keypressed(key)
  if showRules then
    if key == "escape" or key == "return" then showRules = false end
    return
  end
  if key == "1" then start("easy") elseif key == "2" then start("medium") elseif key == "3" then start("hard") elseif key == "4" then start("insane")
  elseif key == "escape" then love.event.quit() end
end

return Menu
