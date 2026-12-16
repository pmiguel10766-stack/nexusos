-- install.lua
-- Instala o NexusOS a partir do GitHub. Uso: lua /install.lua
local component = require("component")
local fs = require("filesystem")

if not component.isAvailable("internet") then
  error("Sem placa Internet. Instala uma Internet Card e reinicia.")
end

local internet = component.internet

local BASE = "https://raw.githubusercontent.com/pmiguel10766-stack/nexusos/main/"

-- Ficheiros a descarregar (fonte única). src = caminho no repositório, dst = destino no disco.
local FILES = {
  { src = "boot/nexus.lua",        dst = "/boot/nexus.lua" },
  { src = "NexusOS/kernel.lua",    dst = "/NexusOS/kernel.lua" },
  { src = "NexusOS/ui/hub.lua",    dst = "/NexusOS/ui/hub.lua" },
  { src = "NexusOS/config.cfg",    dst = "/NexusOS/config.cfg", keep = true },
  -- Ficheiro de arranque por último para não substituir antes do fim
  { src = "init.lua",              dst = "/init.lua" },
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

local function closeHandle(handle)
  if handle and handle.close then
    pcall(handle.close)
  end
end

-- Descarrega um URL para um ficheiro. Devolve true ou false, mensagem.
local function download(url, dest)
  local handle, err = internet.request(url)
  if not handle then
    return false, err or "falha ao iniciar pedido HTTP"
  end

  if handle.finishConnect then
    local ok, cerr = handle.finishConnect()
    if not ok then
      closeHandle(handle)
      return false, cerr or "falha ao concluir conexão"
    end
  end

  local f, ferr = io.open(dest, "wb")
  if not f then
    closeHandle(handle)
    return false, "não consegui abrir " .. dest .. " (" .. tostring(ferr) .. ")"
  end

  while true do
    local chunk, reason = handle.read(4096)
    if chunk then
      f:write(chunk)
    else
      if reason then
        f:close()
        closeHandle(handle)
        return false, reason
      end
      break -- fim do ficheiro
    end
  end

  f:close()
  closeHandle(handle)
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
