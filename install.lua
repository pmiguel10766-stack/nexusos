-- Instala a árvore do NexusOS na raiz do OpenOS.
-- Uso: lua install.lua [pasta_de_origem]
local fs = require("filesystem")
local shell = require("shell")

local args = { ... }
local src = args[1] or shell.getWorkingDirectory()

local function copy(from, to)
  if fs.isDirectory(from) then
    if not fs.isDirectory(to) then fs.makeDirectory(to) end
    for name in fs.list(from) do
      local clean = name:gsub("/$", "")
      copy(fs.concat(from, clean), fs.concat(to, clean))
    end
  else
    local r = io.open(from, "rb")
    local data = r:read("*a")
    r:close()
    local w = io.open(to, "wb")
    w:write(data)
    w:close()
    print("  " .. to)
  end
end

for _, dir in ipairs({ "boot", "bin", "lib", "etc" }) do
  local from = fs.concat(src, dir)
  if fs.exists(from) then
    print("Instalando " .. dir .. "/")
    copy(from, "/" .. dir)
  end
end

print("NexusOS Server instalado. Execute: nexus")
