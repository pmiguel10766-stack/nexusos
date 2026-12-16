-- NexusOS Server: executado com o comando `nexus` no shell do OpenOS
local component = require("component")
local computer = require("computer")
local event = require("event")
local keyboard = require("keyboard")
local fs = require("filesystem")
local unicode = require("unicode")
local T = require("nexus.tui")
local SV = require("nexus.services")
local ED = require("nexus.editor")
local FM = require("nexus.files")
local SCR = require("nexus.screens")
local C = T.C
local K = keyboard.keys
local gpu = component.gpu

local APP = { tab = 1, running = true, msg = "", err = nil, hit = {} }
local TABS = { "Monitor", "Serviços", "Editor Lua", "Arquivos/ZIP", "Rede", "Terminal" }
local FKEYS = { K.f1, K.f2, K.f3, K.f4, K.f5, K.f6 }
local HINTS = {
  "Up/Down: selecionar service  Enter: abrir  Ctrl+R: refresh  q: sair",
  "Up/Down: selecionar  Enter: iniciar/parar  R: reiniciar  A: auto-start  N: novo  E: editar  q: sair",
  "Ctrl+S: salvar  F9: validar + reiniciar serviço  Setas: mover  Backspace: apagar",
  "Enter: abrir  Backspace: subir  Z: zip  X: unzip  D: apagar  N: nova pasta  F: novo .lua  q: sair",
  "P: ping  O: abrir porta 4242  C: fechar porta  q: sair",
  "Digite um comando e Enter (help)  Ctrl+R: refresh",
}

local function log(msg)
  if not fs.isDirectory("/tmp") then fs.makeDirectory("/tmp") end
  local h = io.open("/tmp/nexus.log", "a")
  if h then
    h:write(os.date("%H:%M:%S") .. " " .. msg .. "\n")
    h:close()
  end
end

local function drawChrome()
  local W, H = T.W, T.H
  local healthy, _, total = SV.summary()
  local ram = (computer.totalMemory() - computer.freeMemory()) / computer.totalMemory() * 100
  local energy = computer.energy() / computer.maxEnergy() * 100
  T.put(2, 1, "NexusOS Server", C.cyan)
  local right = string.format("%d/%d healthy | RAM %d%% | Energy %d%% | %s",
    healthy, total, math.floor(ram), math.floor(energy), os.date("%H:%M:%S"))
  T.put(W - unicode.len(right) - 1, 1, right, C.gray)

  local x = 2
  APP.hit = {}
  for i, name in ipairs(TABS) do
    local label = " [F" .. i .. "] " .. name .. " "
    local on = i == APP.tab
    T.put(x, 2, label, on and C.sel_fg or C.gray, on and C.cyan or C.bg)
    APP.hit[i] = { x1 = x, x2 = x + unicode.len(label) - 1 }
    x = x + unicode.len(label) + 1
  end

  T.put(2, H, HINTS[APP.tab] or "", C.gray)
  local ver = _VERSION:match("%d%.%d") or "?"
  local tail = "Lua " .. ver .. "  " .. APP.msg
  T.put(W - unicode.len(tail) - 1, H, tail, C.gray)
end

local function frame()
  T.clear()
  drawChrome()
  local W, H = T.W, T.H
  if APP.tab == 1 then
    SCR.drawMonitor(W, H)
  elseif APP.tab == 2 then
    SCR.drawServices(W, H)
  elseif APP.tab == 3 then
    ED.draw(1, 3, W, H - 3)
  elseif APP.tab == 4 then
    FM.draw(1, 3, W, H - 3)
  elseif APP.tab == 5 then
    SCR.drawNet(W, H)
  elseif APP.tab == 6 then
    SCR.drawTerm(W, H)
  end
  if APP.err then T.put(2, H - 1, "ERRO: " .. APP.err:sub(1, W - 12), C.red) end
  T.flush()
end

local function openEditor(path)
  ED.open(path)
  APP.tab = 3
end

local function route(action, arg)
  if action == "edit" and arg then openEditor(arg) end
end

local function onKey(char, code)
  local ctrl = keyboard.isControlDown()
  for i, k in ipairs(FKEYS) do
    if code == k then
      APP.tab = i
      return
    end
  end
  if ctrl and (char == 18 or char == 114) then
    T.init()
    APP.msg = "atualizado"
    return
  end
  if APP.tab == 3 then
    ED.key(char, code, ctrl)
    return
  end
  if APP.tab == 4 then
    local r = FM.key(char, code)
    if r == "edit" then openEditor(FM.target) end
    return
  end
  if APP.tab == 6 then
    route(SCR.termKey(char, code))
    return
  end
  if char == 113 and not ctrl then -- q
    APP.running = false
    return
  end
  route(SCR.key(APP.tab, char, code))
end

local function onTouch(x, y)
  if y == 2 then
    for i, h in ipairs(APP.hit) do
      if x >= h.x1 and x <= h.x2 then APP.tab = i end
    end
    return
  end
  if APP.tab == 1 or APP.tab == 2 then SCR.click(x, y, T.W, APP.tab) end
end

local function loop()
  while APP.running do
    SV.tick()
    frame()
    local ev = { event.pull(0.5) }
    local name = ev[1]
    if name == "key_down" then
      onKey(ev[3], ev[4])
    elseif name == "touch" then
      onTouch(ev[3], ev[4])
    elseif name == "modem_message" then
      SCR.modem(ev)
    end
  end
end

-- Inicialização
T.init()
FM.refresh()
SV.load()
SV.readAutostart()
SV.autostart()

-- Loop protegido: erros são registrados e o servidor continua de pé
while APP.running do
  local ok, err = xpcall(loop, debug.traceback)
  if not ok then
    local msg = tostring(err)
    log(msg)
    if msg:find("interrupted") then
      APP.running = false
    else
      APP.err = msg:match("[^\n]*")
      os.sleep(1)
    end
  end
end

gpu.setBackground(0x000000)
gpu.setForeground(0xFFFFFF)
gpu.fill(1, 1, T.W, T.H, " ")
