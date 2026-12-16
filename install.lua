-- install.lua
-- Instala o NexusOS a partir do GitHub. Uso: lua /install.lua
local internet = require("internet")
local fs = require("filesystem")

local BASE = "https://raw.githubusercontent.com/pmiguel10766-stack/nexusos/main/"

-- Ficheiros a descarregar (fonte única). src = caminho no repositório, dst = destino no disco.
local FILES = {
  { src = "init.lua",              dst = "/init.lua" },
  { src = "boot/nexus.lua",        dst = "/boot/nexus.lua" },
  { src = "NexusOS/kernel.lua",    dst = "/NexusOS/kernel.lua" },
  { src = "NexusOS/ui/hub.lua",    dst = "/NexusOS/ui/hub.lua" },
  { src = "NexusOS/config.cfg",    dst = "/NexusOS/config.cfg", keep = true },
}

-- Pastas a criar (o Git não guarda pastas vazias, por isso são criadas aqui)
local DIRS = {
  "/boot",
  "/NexusOS/services/user",
  "/NexusOS/ui",
  "/NexusOS/net",
  "/NexusOS/lib",
  "/NexusOS/data/logs",
  "/NexusOS/data/backups",
}

local function ensureDir(path)
  local dir = path:match("^(.*)/[^/]+$")
  if dir and dir ~= "" and not fs.exists(dir) then
    fs.makeDirectory(dir)
  end
end

-- Descarrega um URL para um ficheiro. Devolve true ou false, mensagem.
local function download(url, dest)
  local handle, err = internet.request(url)
  if not handle then
    return false, err
  end

  local f, ferr = io.open(dest, "wb")
  if not f then
    handle:close()
    return false, "não consegui abrir " .. dest .. " (" .. tostring(ferr) .. ")"
  end

  while true do
    local chunk, reason = handle:read(math.huge)
    if chunk then
      f:write(chunk)
    else
      if reason then
        f:close()
        handle:close()
        return false, reason
      end
      break -- fim do ficheiro
    end
  end

  f:close()
  handle:close()
  return true
end

for _, d in ipairs(DIRS) do
  if not fs.exists(d) then
    fs.makeDirectory(d)
  end
end

for _, f in ipairs(FILES) do
  if f.keep and fs.exists(f.dst) then
    print("Mantido " .. f.dst .. " (já existe)")
  else
    ensureDir(f.dst)
    io.write("A descarregar " .. f.src .. " ... ")
    local ok, err = download(BASE .. f.src, f.dst)
    if ok then
      print("ok")
    else
      print("falhou")
      error("Erro ao descarregar " .. f.src .. ": " .. tostring(err))
    end
  end
end

print("NexusOS instalado. Reinicia o computador.")
