-- Desenho com buffer: só envia à GPU as células que mudaram (sem flicker)
local component = require("component")
local unicode = require("unicode")
local gpu = component.gpu

local T = {}
T.C = {
  bg = 0x141517, border = 0x52525B, cyan = 0x38BDF8, amber = 0xF59E0B,
  green = 0x22C55E, red = 0xEF4444, gray = 0x71717A, text = 0xE4E4E7,
  sel_bg = 0xF4F4F5, sel_fg = 0x18181B, dim = 0x3F3F46, str = 0x86EFAC,
  kw = 0x38BDF8, num = 0xF59E0B, comment = 0x71717A,
}
local C = T.C
T.W, T.H = 160, 50
local want, have = {}, {}

-- Reinicializa o buffer e força repintura completa
function T.init()
  T.W, T.H = gpu.getResolution()
  want, have = {}, {}
  for y = 1, T.H do
    want[y], have[y] = {}, {}
    for x = 1, T.W do
      want[y][x] = { " ", C.text, C.bg }
      have[y][x] = { "\0", -1, -1 }
    end
  end
  gpu.setBackground(C.bg)
  gpu.setForeground(C.text)
  gpu.fill(1, 1, T.W, T.H, " ")
end

function T.clear(bg)
  bg = bg or C.bg
  for y = 1, T.H do
    local row = want[y]
    for x = 1, T.W do
      local c = row[x]
      c[1], c[2], c[3] = " ", C.text, bg
    end
  end
end

function T.put(x, y, text, fg, bg)
  if y < 1 or y > T.H then return end
  text = tostring(text or "")
  fg = fg or C.text
  bg = bg or C.bg
  local n = unicode.len(text)
  for i = 1, n do
    local px = x + i - 1
    if px >= 1 and px <= T.W then
      local c = want[y][px]
      c[1], c[2], c[3] = unicode.sub(text, i, i), fg, bg
    end
  end
end

function T.fill(x, y, w, h, ch, fg, bg)
  for yy = y, y + h - 1 do
    for xx = x, x + w - 1 do
      if xx >= 1 and xx <= T.W and yy >= 1 and yy <= T.H then
        local c = want[yy][xx]
        c[1], c[2], c[3] = ch or " ", fg or C.text, bg or C.bg
      end
    end
  end
end

-- Caixa arredondada com título embutido: ╭─ Título ───╮
function T.box(x, y, w, h, title, color, titleColor)
  color = color or C.border
  local top
  if title then
    local t = " " .. title .. " "
    top = "╭─" .. t .. string.rep("─", math.max(0, w - 4 - unicode.len(t))) .. "╮"
  else
    top = "╭" .. string.rep("─", w - 2) .. "╮"
  end
  T.put(x, y, top, color)
  for i = 1, h - 2 do
    T.put(x, y + i, "│", color)
    T.put(x + w - 1, y + i, "│", color)
  end
  T.put(x, y + h - 1, "╰" .. string.rep("─", w - 2) .. "╯", color)
end

local BLOCKS = { "▁", "▂", "▃", "▄", "▅", "▆", "▇", "█" }

function T.spark(vals, width, max)
  local out = {}
  local n = #vals
  for i = math.max(1, n - width + 1), n do
    local v = vals[i] or 0
    local idx = math.floor(v / max * 7) + 1
    if idx < 1 then idx = 1 end
    if idx > 8 then idx = 8 end
    out[#out + 1] = BLOCKS[idx]
  end
  return table.concat(out)
end

function T.bar(x, y, w, pct, color)
  if pct < 0 then pct = 0 end
  if pct > 100 then pct = 100 end
  local filled = math.floor(w * pct / 100 + 0.5)
  T.put(x, y, string.rep("█", filled), color)
  T.put(x + filled, y, string.rep("░", w - filled), C.dim)
end

-- Envia apenas diferenças; agrupa trechos contíguos com mesmas cores
function T.flush()
  for y = 1, T.H do
    local wr, hr = want[y], have[y]
    local x = 1
    while x <= T.W do
      local d, h = wr[x], hr[x]
      if d[1] ~= h[1] or d[2] ~= h[2] or d[3] ~= h[3] then
        local fg, bg = d[2], d[3]
        local start = x
        local buf = {}
        while x <= T.W do
          local dd, hh = wr[x], hr[x]
          if dd[2] ~= fg or dd[3] ~= bg then break end
          if dd[1] == hh[1] and dd[2] == hh[2] and dd[3] == hh[3] then break end
          buf[#buf + 1] = dd[1]
          hh[1], hh[2], hh[3] = dd[1], dd[2], dd[3]
          x = x + 1
        end
        gpu.setForeground(fg)
        gpu.setBackground(bg)
        gpu.set(start, y, table.concat(buf))
      else
        x = x + 1
      end
    end
  end
end

return T
