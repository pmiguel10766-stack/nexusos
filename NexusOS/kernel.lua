-- /NexusOS/kernel.lua
-- Núcleo mínimo do NexusOS: carrega a configuração e arranca o hub.

local component = require("component")
local computer = require("computer")
local fs = require("filesystem")
local term = require("term")
local gpu = component.gpu

local KERNEL_VERSION = "0.1"
local CONFIG_PATH = "/NexusOS/config.cfg"
local HUB_PATH = "/NexusOS/ui/hub.lua"

local kernel = {}
kernel.version = KERNEL_VERSION
kernel.config = {}

-- Lê ficheiros do tipo chave=valor (uma por linha, ignora linhas com #).
local function loadConfig(path)
  local cfg = {}
  if not fs.exists(path) then
    return cfg
  end
  for line in io.lines(path) do
    local key, value = line:match("^%s*([%w_%.%-]+)%s*=%s*(.-)%s*$")
    if key and not line:match("^%s*#") then
      cfg[key] = value
    end
  end
  return cfg
end

-- Escreve uma linha de estado no ecrã do kernel.
local function log(msg, color)
  gpu.setForeground(color or 0xCCCCCC)
  print(msg)
end

function kernel.boot()
  term.clear()
  log("NexusOS kernel v" .. KERNEL_VERSION, 0x55FFFF)

  kernel.config = loadConfig(CONFIG_PATH)
  local name = kernel.config.server_name or "NX-01"
  log("Servidor: " .. name, 0xCCCCCC)

  if fs.exists(HUB_PATH) then
    log("A abrir hub...", 0x55FF55)
    os.sleep(0.5)
    local ok, err = pcall(dofile, HUB_PATH)
    if not ok then
      log("Erro no hub: " .. tostring(err), 0xFF5555)
    end
  else
    log("Hub ainda não instalado (" .. HUB_PATH .. ").", 0xFFAA00)
    log("Kernel em modo mínimo. Escreve 'exit' ou usa o shell.", 0xCCCCCC)
  end
end

return kernel
