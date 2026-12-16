-- /NexusOS/ui/hub.lua
-- Ecrã principal do NexusOS (versão mínima: cabeçalho, serviços, eventos e menu).

local component = require("component")
local computer = require("computer")
local event = require("event")
local term = require("term")
local gpu = component.gpu

local W, H = gpu.getResolution()

local C = {
  title = 0x55FFFF,
  text = 0xCCCCCC,
  ok = 0x55FF55,
  warn = 0xFFAA00,
  err = 0xFF5555,
  dim = 0x777777,
  sel = 0x000000,
  selBg = 0xCCCCCC,
}

local hub = {}
hub.tab = 1
hub.selected = 1
hub.running = true

-- Dados de exemplo; mais tarde virão dos serviços reais.
hub.services = {
  { name = "logs",      state = "ativo",  cpu = 4 },
  { name = "watchdog",  state = "ativo",  cpu = 9 },
  { name = "backups",   state = "parado", cpu = 0 },
  { name = "ae2",       state = "ativo",  cpu = 28 },
}

hub.events = {
  { time = "12:40", src = "watchdog", msg = "arranque concluído", level = "ok" },
}

local TABS = {
  "[1] Estado", "[2] Serviços", "[3] Logs",
  "[4] Rede", "[5] Utilizadores", "[6] Novo",
}

local function put(x, y, text, color, bg)
  gpu.setForeground(color or C.text)
  gpu.setBackground(bg or 0x000000)
  gpu.set(x, y, text)
end

local function fill(x, y, w, h, char)
  gpu.fill(x, y, w, h, char or " ")
end

local function ramPercent()
  local total = computer.totalMemory()
  local free = computer.freeMemory()
  return math.floor((total - free) / total * 100)
end

local function energyPercent()
  return math.floor(computer.energy() / computer.maxEnergy() * 100)
end

local function bar(pct, width)
  local filled = math.floor(pct / 100 * width)
  return string.rep("█", filled) .. string.rep("░", width - filled)
end

local function drawHeader()
  gpu.setBackground(0x000000)
  fill(1, 1, W, 3)
  put(2, 1, "NexusOS", C.title)
  put(12, 1, "servidor: " .. (hub.server or "NX-01"), C.text)
  put(W - 9, 1, os.date("%H:%M:%S"), C.text)
  put(2, 2, "RAM " .. ramPercent() .. "%  [" .. bar(ramPercent(), 12) .. "]", C.text)
  put(30, 2, "ENRG " .. energyPercent() .. "%  [" .. bar(energyPercent(), 12) .. "]", C.text)
  put(2, 3, string.rep("─", W - 2), C.dim)
end

local function drawServices()
  put(2, 5, "Serviços", C.title)
  put(2, 6, string.format("%-14s %-8s %5s", "Nome", "Estado", "CPU"), C.dim)
  for i, s in ipairs(hub.services) do
    local y = 6 + i
    local isSel = (i == hub.selected)
    local color = s.state == "ativo" and C.ok or C.dim
    local bg = isSel and C.selBg or 0x000000
    local fg = isSel and C.sel or color
    put(2, y, string.format("%-14s %-8s %4d%%", s.name, s.state, s.cpu), fg, bg)
  end
end

local function drawEvents()
  local y = 15
  put(2, y, "Eventos", C.title)
  for i, e in ipairs(hub.events) do
    if i > 4 then break end
    local color = e.level == "err" and C.err or (e.level == "warn" and C.warn or C.ok)
    put(2, y + i, string.format("%s  %-10s %s", e.time, e.src, e.msg), color)
  end
end

local function drawMenu()
  local y = H - 2
  fill(1, y, W, 2)
  local x = 2
  for i, label in ipairs(TABS) do
    local active = (i == hub.tab)
    put(x, y, label, active and C.title or C.text, active and 0x333333 or 0x000000)
    x = x + #label + 2
  end
  put(2, y + 1, "↑↓ selecionar   1-6 secção   Ctrl+R atualizar   q sair", C.dim)
end

function hub.draw()
  gpu.setBackground(0x000000)
  fill(1, 1, W, H)
  drawHeader()
  drawServices()
  drawEvents()
  drawMenu()
end

local function handleKey(_, _, char, code)
  if char == string.byte("q") then
    hub.running = false
  elseif char >= string.byte("1") and char <= string.byte("6") then
    hub.tab = char - string.byte("0")
  elseif code == 200 then -- seta cima
    hub.selected = math.max(1, hub.selected - 1)
  elseif code == 208 then -- seta baixo
    hub.selected = math.min(#hub.services, hub.selected + 1)
  end
  hub.draw()
end

function hub.run()
  term.clear()
  hub.draw()
  while hub.running do
    local name, a, b, c, d = event.pull(1)
    if name == "key_down" then
      handleKey(a, b, c, d)
    elseif name == nil then
      hub.draw() -- atualização periódica (a cada segundo sem tecla)
    end
  end
  term.clear()
end

hub.run()

return hub
