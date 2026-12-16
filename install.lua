-- install.lua - Instalador online do NexusOS Server (OpenComputers)
local component = require("component")
local fs = require("filesystem")

if not component.isAvailable("internet") then
  io.stderr:write("Erro: e necessario uma Internet Card instalada.\n")
  return
end

local internet = require("internet")
local BASE = "https://raw.githubusercontent.com/pmiguel10766-stack/nexusos/main/"

local FILES = {
  "boot/nexus.lua",
  "bin/nexus.lua",
  "lib/nexus/compat.lua",
  "lib/nexus/tui.lua",
  "lib/nexus/services.lua",
  "lib/nexus/zip.lua",
  "lib/nexus/editor.lua",
  "lib/nexus/files.lua",
  "lib/nexus/screens.lua",
  "etc/nexus/services/nexus-mon.lua",
  "etc/nexus/services/nexus-net.lua",
  "etc/nexus/services/nexus-redstone.lua",
}

local function download(rel)
  local url = BASE .. rel
  local dest = "/" .. rel
  local dir = fs.path(dest)
  if dir and not fs.isDirectory(dir) then
    fs.makeDirectory(dir)
  end

  local handle = internet.request(url)
  if not handle then
    return false, "falha ao conectar"
  end

  local chunks = {}
  local ok, err = pcall(function()
    for chunk in handle do
      chunks[#chunks + 1] = chunk
    end
  end)
  if not ok then
    return false, tostring(err)
  end

  local data = table.concat(chunks)
  if #data == 0 then
    return false, "arquivo vazio ou nao encontrado"
  end

  local w, ferr = io.open(dest, "wb")
  if not w then
    return false, tostring(ferr)
  end
  w:write(data)
  w:close()
  return true
end

print("Instalando NexusOS Server...")
local falhas = 0
for _, file in ipairs(FILES) do
  io.write("  Baixando /" .. file .. " ... ")
  local ok, err = download(file)
  if ok then
    print("OK")
  else
    print("ERRO: " .. tostring(err))
    falhas = falhas + 1
  end
end

if falhas == 0 then
  print("\nNexusOS Server instalado! Execute: nexus")
else
  print("\nConcluido com " .. falhas .. " erro(s).")
end
