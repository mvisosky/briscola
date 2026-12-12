-- Virtual-resolution layout, crisp scaled text, and simple buttons.
local lg = love.graphics

local UI = {}
UI.VW, UI.VH = 1280, 800
UI.scale, UI.ox, UI.oy = 1, 0, 0
UI.left, UI.top, UI.right, UI.bottom = 0, 0, 1280, 800
UI.extraX = 0       -- extra horizontal virtual margin per side on widescreen mobile displays
UI.extraY = 0       -- extra vertical virtual margin per side on tall portrait phones
UI.portrait = false -- true on portrait mobile phones (720x1280 virtual space)
UI.phoneFactor = 0  -- 1 on phones (<= 450dp short side), 0 on tablets (>= 600dp) and desktop
UI.mobile = (love.system and (love.system.getOS() == "Android" or love.system.getOS() == "iOS")) or false

local fontCache = {}

local function fontScale()
  return UI.scale * (lg.getDPIScale and lg.getDPIScale() or 1)
end

-- Fit the virtual screen inside the window (or safe area on mobile), centred, keeping its shape.
function UI.resize(w, h)
  local prevScale = fontScale()
  local sx, sy, sw, sh = 0, 0, w, h
  if UI.mobile and love.window and love.window.getSafeArea then
    local ax, ay, aw, ah = love.window.getSafeArea()
    if aw and ah and aw > 0 and ah > 0 then
      sx, sy, sw, sh = ax, ay, aw, ah
    end
  end
  UI.portrait = UI.mobile and (sh > sw) or false
  if UI.portrait then UI.VW, UI.VH = 720, 1280 else UI.VW, UI.VH = 1280, 800 end
  UI.scale = math.min(sw / UI.VW, sh / UI.VH)
  UI.ox = sx + (sw - UI.VW * UI.scale) / 2
  UI.oy = sy + (sh - UI.VH * UI.scale) / 2
  if UI.mobile then
    UI.left = (0 - UI.ox) / UI.scale
    UI.top = (0 - UI.oy) / UI.scale
    UI.right = (w - UI.ox) / UI.scale
    UI.bottom = (h - UI.oy) / UI.scale
    local safeLeft = (sx - UI.ox) / UI.scale
    local safeTop = (sy - UI.oy) / UI.scale
    local safeRight = (sx + sw - UI.ox) / UI.scale
    local safeBottom = (sy + sh - UI.oy) / UI.scale
    UI.extraX = UI.portrait and 0 or math.min(180, math.max(0, math.min(-safeLeft, safeRight - UI.VW)))
    UI.extraY = UI.portrait and math.min(180, math.max(0, math.min(-safeTop, safeBottom - UI.VH))) or 0
    local shortDp = math.min(sw, sh)
    UI.phoneFactor = math.max(0, math.min(1, (600 - shortDp) / 150))
  else
    UI.left, UI.top, UI.right, UI.bottom = 0, 0, UI.VW, UI.VH
    UI.extraX = 0
    UI.extraY = 0
    UI.phoneFactor = 0
  end
  if math.abs(fontScale() - prevScale) > 1e-4 or next(fontCache) == nil then
    fontCache = {}
  end
end

-- Clip drawing to a virtual-coordinate rectangle, or clear scissor when x is nil.
function UI.setScissor(x, y, w, h)
  if not x then lg.setScissor() return end
  lg.setScissor(
    math.floor(UI.ox + x * UI.scale),
    math.floor(UI.oy + y * UI.scale),
    math.max(0, math.ceil(w * UI.scale)),
    math.max(0, math.ceil(h * UI.scale))
  )
end

-- window pixels -> virtual coordinates
function UI.toVirtual(x, y)
  return (x - UI.ox) / UI.scale, (y - UI.oy) / UI.scale
end

-- mouse position in virtual coordinates
function UI.mouse()
  return UI.toVirtual(love.mouse.getPosition())
end

-- a font rasterised at the real on-screen physical pixel size
function UI.font(size)
  local px = math.max(8, math.floor(size * fontScale() + 0.5))
  local f = fontCache[px]
  if not f then
    f = lg.newFont(px, "normal", 1)
    fontCache[px] = f
  end
  return f
end

-- Draw text in virtual coordinates. align: "left" | "center" | "right"; width optional.
function UI.text(str, x, y, size, color, align, width, shadow)
  local f = UI.font(size)
  -- undo the screen + DPI scale so the physical-pixel font is drawn 1:1
  local fs = fontScale()
  lg.push()
  lg.translate(x, y)
  lg.scale(1 / fs)
  lg.setFont(f)
  local w = (width or 0) * fs
  if shadow then
    lg.setColor(0, 0, 0, (color and color[4] or 1) * 0.55)
    if width then lg.printf(str, 2 * fs, 2 * fs, w, align or "left") else lg.print(str, 2 * fs, 2 * fs) end
  end
  if color then lg.setColor(color) else lg.setColor(1, 1, 1, 1) end
  if width then lg.printf(str, 0, 0, w, align or "left") else lg.print(str, 0, 0) end
  lg.pop()
  lg.setColor(1, 1, 1, 1)
end

-- text measurements in virtual units
function UI.textHeight(size) return UI.font(size):getHeight() / fontScale() end
function UI.textWidth(str, size) return UI.font(size):getWidth(str) / fontScale() end
function UI.wrapLines(str, size, width)
  local _, wrapped = UI.font(size):getWrap(str, width * fontScale())
  return #wrapped
end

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
  local pad = UI.mobile and 8 or 0
  return mx >= self.x - pad and mx <= self.x + self.w + pad and my >= self.y - pad and my <= self.y + self.h + pad
end

-- ease the hover amount (0..1) towards whether the pointer is over the button
function Button:update(dt)
  local target = 0
  if UI.mobile and love.touch then
    local touches = love.touch.getTouches()
    if #touches > 0 then
      for _, id in ipairs(touches) do
        local tx, ty = UI.toVirtual(love.touch.getPosition(id))
        if self:contains(tx, ty) then target = 1 break end
      end
    elseif love.mouse.isDown(1) then
      local mx, my = UI.mouse()
      if self:contains(mx, my) then target = 1 end
    end
  elseif not UI.mobile or love.mouse.isDown(1) then
    local mx, my = UI.mouse()
    if self:contains(mx, my) then target = 1 end
  end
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
  local subSize = self.opts.subSize or 15
  local noteSize = self.opts.noteSize or 12
  if self.opts.icon and self.opts.iconTop then
    -- portrait tile layout: portrait centered at top, then title / subtitle / note stacked beneath
    local iw = self.opts.iconW or math.floor(ht * 0.42)
    local ih = iw * 7 / 6
    self.opts.icon(x + w / 2, y + 14 + ih / 2, iw)
    local tx, tw = x + 10, w - 20
    local top = y + 18 + ih
    UI.text(self.label, tx, top, size, UI.CREAM, "center", tw, true)
    if self.opts.sub then UI.text(self.opts.sub, tx, top + th + 2, subSize, UI.GOLD, "center", tw) end
    if self.opts.note then
      local sh = self.opts.sub and (UI.textHeight(subSize) + 2) or 0
      UI.text(self.opts.note, tx, top + th + sh + 4, noteSize, { 0.95, 0.85, 0.65, 0.85 }, "center", tw)
    end
  elseif self.opts.icon then
    -- icon on the left (e.g. a portrait), then title / subtitle / small note
    local iw = self.opts.iconW or ht
    self.opts.icon(x + 12 + iw / 2, y + ht / 2, iw)
    local tx, tw = x + iw + 20, w - iw - 28
    local sh = self.opts.sub and UI.textHeight(subSize) or 0
    local nh = self.opts.note and (UI.wrapLines(self.opts.note, noteSize, tw) * UI.textHeight(noteSize)) or 0
    local top = y + (ht - th - sh - nh) / 2
    UI.text(self.label, tx, top, size, UI.CREAM, "left", tw, true)
    if self.opts.sub then UI.text(self.opts.sub, tx, top + th, subSize, UI.GOLD, "left", tw) end
    if self.opts.note then UI.text(self.opts.note, tx, top + th + sh, noteSize, { 0.95, 0.85, 0.65, 0.85 }, "left", tw) end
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
