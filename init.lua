-- /init.lua
-- Ponto de entrada do disco. Só passa o controlo ao NexusOS.
local fs = require("filesystem")  -- nota: ver abaixo
local ok, err = pcall(dofile, "/boot/nexus.lua")
if not ok then
  io.stderr:write("NexusOS falhou ao arrancar: " .. tostring(err) .. "\n")
end
