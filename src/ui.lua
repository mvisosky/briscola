-- Virtual-resolution layout, crisp scaled text, and simple buttons.
local lg = love.graphics

local UI = {}
UI.VW, UI.VH = 1280, 800
UI.scale, UI.ox, UI.oy = 1, 0, 0

local fontCache = {}

-- Fit the 1280x800 virtual screen inside the window, centred, keeping its shape.
function UI.resize(w, h)
  UI.scale = math.min(w / UI.VW, h / UI.VH)
  UI.ox = (w - UI.VW * UI.scale) / 2
  UI.oy = (h - UI.VH * UI.scale) / 2
  fontCache = {}
end

-- window pixels -> virtual coordinates
function UI.toVirtual(x, y)
  return (x - UI.ox) / UI.scale, (y - UI.oy) / UI.scale
end

-- mouse position in virtual coordinates
function UI.mouse()
  return UI.toVirtual(love.mouse.getPosition())
end

-- a font rasterised at the real on-screen pixel size
function UI.font(size)
  local px = math.max(6, math.floor(size * UI.scale + 0.5))
  local f = fontCache[px]
  if not f then
    f = lg.newFont(px)
    fontCache[px] = f
  end
  return f
end

-- Draw text in virtual coordinates. align: "left" | "center" | "right"; width optional.
function UI.text(str, x, y, size, color, align, width, shadow)
  local f = UI.font(size)
  -- undo the screen scale so the pixel-sized font is drawn 1:1
  local s = UI.scale
  lg.push()
  lg.translate(x, y)
  lg.scale(1 / s)
  lg.setFont(f)
  local w = (width or 0) * s
  if shadow then
    lg.setColor(0, 0, 0, (color and color[4] or 1) * 0.55)
    if width then lg.printf(str, 2 * s, 2 * s, w, align or "left") else lg.print(str, 2 * s, 2 * s) end
  end
  if color then lg.setColor(color) else lg.setColor(1, 1, 1, 1) end
  if width then lg.printf(str, 0, 0, w, align or "left") else lg.print(str, 0, 0) end
  lg.pop()
  lg.setColor(1, 1, 1, 1)
end

-- text measurements in virtual units
function UI.textHeight(size) return UI.font(size):getHeight() / UI.scale end
function UI.textWidth(str, size) return UI.font(size):getWidth(str) / UI.scale end

-- centred text helper
function UI.ctext(str, cx, y, size, color, shadow)
  UI.text(str, cx - 600, y, size, color, "center", 1200, shadow)
end

UI.GOLD = { 0.96, 0.82, 0.42, 1 }
UI.CREAM = { 0.98, 0.95, 0.86, 1 }
UI.DIM = { 0.80, 0.86, 0.80, 1 }

---------------------------------------------------------------- panels & buttons
-- rounded dark green panel with a gold border
function UI.panel(x, y, w, h, alpha)
  lg.setColor(0.03, 0.08, 0.05, alpha or 0.78)
  lg.rectangle("fill", x, y, w, h, 12, 12)
  lg.setColor(0.86, 0.68, 0.28, 0.85)
  lg.setLineWidth(2)
  lg.rectangle("line", x, y, w, h, 12, 12)
  lg.setLineWidth(1)
  lg.setColor(1, 1, 1, 1)
end

local Button = {}
Button.__index = Button

-- opts: color, size, sub (second line), note (third line), icon (drawing function), iconW
function UI.button(label, x, y, w, h, onClick, opts)
  return setmetatable({ label = label, x = x, y = y, w = w, h = h, onClick = onClick,
    opts = opts or {}, hover = 0 }, Button)
end

-- is the point inside the button?
function Button:contains(mx, my)
  return mx >= self.x and mx <= self.x + self.w and my >= self.y and my <= self.y + self.h
end

-- ease the hover amount (0..1) towards whether the mouse is over the button
function Button:update(dt)
  local mx, my = UI.mouse()
  local target = self:contains(mx, my) and 1 or 0
  self.hover = self.hover + (target - self.hover) * math.min(1, dt * 12)
end

-- the button lifts and brightens on hover; its layout depends on which options are set
function Button:draw()
  local h = self.hover
  local x, y, w, ht = self.x, self.y - h * 3, self.w, self.h
  local base = self.opts.color or { 0.45, 0.07, 0.10 }
  lg.setColor(0, 0, 0, 0.35)
  lg.rectangle("fill", x + 3, y + 5 + h * 3, w, ht, 10, 10)
  lg.setColor(base[1] + h * 0.12, base[2] + h * 0.08, base[3] + h * 0.06, 1)
  lg.rectangle("fill", x, y, w, ht, 10, 10)
  lg.setColor(0.95, 0.78, 0.35, 0.6 + h * 0.4)
  lg.setLineWidth(2)
  lg.rectangle("line", x + 1, y + 1, w - 2, ht - 2, 9, 9)
  lg.setLineWidth(1)
  local size = self.opts.size or 26
  local th = UI.textHeight(size)
  local subSize = 15
  if self.opts.icon then
    -- icon on the left (e.g. a portrait), then title / subtitle / small note
    local iw = self.opts.iconW or ht
    self.opts.icon(x + 12 + iw / 2, y + ht / 2, iw)
    local tx, tw = x + iw + 20, w - iw - 28
    local sh, nh = UI.textHeight(15), UI.textHeight(12)
    local top = y + (ht - th - sh - nh) / 2
    UI.text(self.label, tx, top, size, UI.CREAM, "left", tw, true)
    if self.opts.sub then UI.text(self.opts.sub, tx, top + th, 15, UI.GOLD, "left", tw) end
    if self.opts.note then UI.text(self.opts.note, tx, top + th + sh, 12, { 0.95, 0.85, 0.65, 0.85 }, "left", tw) end
  elseif self.opts.sub then
    local sh = UI.textHeight(subSize)
    local top = y + (ht - th - sh) / 2
    UI.text(self.label, x, top, size, UI.CREAM, "center", w, true)
    UI.text(self.opts.sub, x, top + th, subSize, { 0.95, 0.85, 0.65, 0.9 }, "center", w)
  else
    UI.text(self.label, x, y + (ht - th) / 2, size, UI.CREAM, "center", w, true)
  end
end

-- returns true if the click was used
function Button:mousepressed(mx, my, b)
  if b == 1 and self:contains(mx, my) and self.onClick then
    self.onClick()
    return true
  end
  return false
end

return UI
