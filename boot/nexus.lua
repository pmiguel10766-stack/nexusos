-- /boot/nexus.lua
-- Arranque do NexusOS: tela de verificação e carregamento do kernel.

local component = require("component")
local computer = require("computer")
local term = require("term")
local gpu = component.gpu

local VERSION = "0.1"
local KERNEL = "/NexusOS/kernel.lua"

-- Cores (tier 2 aceita 16 cores)
local C = {
  ok = 0x55FF55,
  warn = 0xFFAA00,
  err = 0xFF5555,
  text = 0xCCCCCC,
  title = 0x55FFFF,
}

local lines = {}
local startTime = computer.uptime()
local warnings = 0
local failures = 0

local function setColor(c)
  gpu.setForeground(c)
end

local function draw()
  term.clear()
  term.setCursor(1, 1)
  setColor(C.title)
  print("NexusOS v" .. VERSION .. " — a iniciar\n")
  for _, l in ipairs(lines) do
    setColor(l.color)
    print(l.text)
  end
  setColor(C.text)
end

-- Adiciona uma linha de estado e redesenha o ecrã.
-- status: "ok", "warn" ou "err"
local function check(label, status, detail)
  local tag, color
  if status == "ok" then
    tag, color = "[ OK ]", C.ok
  elseif status == "warn" then
    tag, color = "[ ! ]", C.warn
    warnings = warnings + 1
  else
    tag, color = "[ X ]", C.err
    failures = failures + 1
  end
  table.insert(lines, {
    text = string.format("%s %-22s %s", tag, label .. " ..", detail or ""),
    color = color,
  })
  draw()
  os.sleep(0.1)
end

-- Verificações

-- 1. Biblioteca de API / componentes
check("Boot da API", "ok", "componentes carregados")

-- 2. RAM
local totalRam = computer.totalMemory()
local freeRam = computer.freeMemory()
check("Verificar RAM", "ok",
  string.format("%d KB (%d KB livres)", totalRam // 1024, freeRam // 1024))

-- 3. GPU
local w, h = gpu.getResolution()
local tier = gpu.maxResolution and select(1, gpu.maxResolution()) or "?"
check("Verificar GPU", "ok", string.format("%dx%d", w, h))

-- 4. Rede
local modem = component.isAvailable("modem") and component.modem or nil
if modem then
  check("Verificar rede", "ok", "placa de rede, porta " .. (modem.isOpen(4242) and "aberta" or "fechada"))
else
  check("Verificar rede", "warn", "sem placa de rede (modo local)")
end

-- 5. Energia
local energy = computer.energy()
local maxEnergy = computer.maxEnergy()
local pct = math.floor(energy / maxEnergy * 100)
if pct < 10 then
  check("Verificar energia", "err", pct .. "% (crítico)")
elseif pct < 25 then
  check("Verificar energia", "warn", pct .. "% (baixo)")
else
  check("Verificar energia", "ok", pct .. "%")
end

-- 6. Ficheiros essenciais
local missing = {}
for _, f in ipairs({ KERNEL, "/NexusOS/config.cfg" }) do
  if not require("filesystem").exists(f) then
    table.insert(missing, f)
  end
end
if #missing == 0 then
  check("Verificar ficheiros", "ok", "núcleo presente")
else
  check("Verificar ficheiros", "err", "em falta: " .. table.concat(missing, ", "))
end

-- Resumo
local elapsed = string.format("%.1f", computer.uptime() - startTime)
local summary
if failures > 0 then
  summary = "Falhou com " .. failures .. " erro(s). Arranque interrompido."
elseif warnings > 0 then
  summary = "Concluído com " .. warnings .. " aviso(s)."
else
  summary = "Arranque concluído"
end
table.insert(lines, { text = "", color = C.text })
table.insert(lines, { text = summary .. " em " .. elapsed .. " s", color = failures > 0 and C.err or C.title })
draw()

-- Só carrega o kernel se não houver erros críticos
if failures == 0 then
  os.sleep(1)
  local ok, err = pcall(dofile, KERNEL)
  if not ok then
    setColor(C.err)
    print("\nErro no kernel: " .. tostring(err))
  end
else
  setColor(C.text)
  print("\nPrima qualquer tecla para abrir o shell.")
  os.sleep(0)
end
