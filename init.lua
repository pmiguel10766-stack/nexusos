-- /init.lua - Loader de boot para NexusOS Server (OpenComputers)
-- Compatível com Lua 5.2 e Lua 5.3

local function showMsg(lines, color)
  local gpu_addr = component.list("gpu")()
  local scr_addr = component.list("screen")()
  if not (gpu_addr and scr_addr) then return end
  local gpu = component.proxy(gpu_addr)
  gpu.bind(scr_addr)
  local w, h = gpu.getResolution()
  gpu.setBackground(0x18181B)
  gpu.setForeground(color or 0x38BDF8)
  gpu.fill(1, 1, w, h, " ")
  local y = math.max(1, math.floor((h - #lines) / 2))
  for i, line in ipairs(lines) do
    local x = math.max(1, math.floor((w - #line) / 2))
    gpu.set(x, y + i - 1, line)
  end
end

local boot_addr = computer.getBootAddress()
local fs = boot_addr and component.proxy(boot_addr)
if not fs then
  error("NexusOS: disco de boot nao encontrado.")
end

local function exists(path)
  return fs.exists(path)
end

local function loadfile_raw(file)
  local handle, err = fs.open(file, "r")
  if not handle then return nil, err end
  local buffer = ""
  repeat
    local data = fs.read(handle, math.huge)
    buffer = buffer .. (data or "")
  until not data
  fs.close(handle)
  return load(buffer, "=" .. file)
end

-- Se OpenOS estiver instalado (/lib/core/boot.lua), inicia o OpenOS
-- e executa automaticamente o /bin/nexus.lua
if exists("/lib/core/boot.lua") then
  local rom = {}
  local function invoke(method, ...)
    return component.invoke(boot_addr, method, ...)
  end
  rom.open = function(file) return invoke("open", file) end
  rom.read = function(handle) return invoke("read", handle, math.huge) end
  rom.close = function(handle) return invoke("close", handle) end
  rom.inits = function(file) return invoke("exists", file) end
  rom.isDirectory = function(path) return invoke("isDirectory", path) end

  local fn, err = loadfile_raw("/lib/core/boot.lua")
  if not fn then error("NexusOS init erro: " .. tostring(err)) end
  fn(rom)

  while true do
    local ok, s_err = xpcall(function()
      if exists("/bin/nexus.lua") then
        dofile("/bin/nexus.lua")
      else
        require("shell").execute("sh")
      end
    end, debug.traceback)
    if not ok then
      error("NexusOS erro: " .. tostring(s_err))
    end
  end
else
  -- Disco sem OpenOS: avisa na tela em vez de dar crash
  showMsg({
    "=== NexusOS Server ===",
    "",
    "OpenOS nao encontrado neste disco!",
    "",
    "O NexusOS precisa do OpenOS para rodar (filesystem, event, shell, io).",
    "1. Insira o disquete do OpenOS e execute: install",
    "2. Depois copie a pasta Nexusos/ e execute: lua install.lua",
    "3. Reinicie ou digite: nexus",
  }, 0xF59E0B)
  while true do
    computer.pullSignal(1)
  end
end
