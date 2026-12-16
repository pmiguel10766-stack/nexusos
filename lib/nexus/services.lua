-- Gerenciador de serviços: cada serviço é uma coroutine agendada pelo SO
local fs = require("filesystem")
local computer = require("computer")
local compat = require("nexus.compat")

local SV = {
  list = {}, events = {}, auto = {},
  dir = "/etc/nexus/services",
  autofile = "/etc/nexus/autostart.txt",
}
local HIST = 60

local function readFile(p)
  local h = io.open(p, "rb")
  if not h then return nil end
  local s = h:read("*a")
  h:close()
  return s
end

local function writeFile(p, s)
  local dir = fs.path(p)
  if not fs.isDirectory(dir) then fs.makeDirectory(dir) end
  local h, err = io.open(p, "wb")
  if not h then return false, err end
  h:write(s)
  h:close()
  return true
end

local function push(t, v)
  t[#t + 1] = v
  if #t > HIST then table.remove(t, 1) end
end

local function emit(svc, what, status)
  table.insert(SV.events, 1, { time = os.date("%H:%M:%S"), svc = svc.id, what = what, status = status })
  while #SV.events > 60 do table.remove(SV.events) end
end

local function newSvc(id)
  return {
    id = id, name = id, desc = "", interval = 2, status = "stopped", running = false,
    load = 0, latency = 0, tickMs = 0, loadHist = {}, latHist = {}, logs = {},
  }
end

function SV.get(id)
  for _, s in ipairs(SV.list) do
    if s.id == id then return s end
  end
end

function SV.readDef(id)
  local src = readFile(fs.concat(SV.dir, id .. ".lua"))
  if not src then return nil, "arquivo ilegível" end
  local fn, err = compat.load(src, "=" .. id)
  if not fn then return nil, err end
  local ok, def = pcall(fn)
  if not ok then return nil, tostring(def) end
  if type(def) ~= "table" or type(def.run) ~= "function" then
    return nil, "o serviço deve retornar uma tabela com run()"
  end
  return def
end

local function applyDef(svc, def)
  svc.def = def
  svc.name = def.name or svc.id
  svc.desc = def.description or ""
  svc.interval = tonumber(def.interval) or 2
end

function SV.load()
  local old = {}
  for _, s in ipairs(SV.list) do old[s.id] = s end
  SV.list = {}
  if not fs.isDirectory(SV.dir) then fs.makeDirectory(SV.dir) end
  local names = {}
  for f in fs.list(SV.dir) do
    if f:sub(-4) == ".lua" then names[#names + 1] = f end
  end
  table.sort(names)
  for _, f in ipairs(names) do
    local id = f:sub(1, -5)
    local svc = old[id] or newSvc(id)
    local def, err = SV.readDef(id)
    if def then
      applyDef(svc, def)
      svc.err = nil
      if svc.status == "error" then svc.status = "stopped" end
    else
      svc.err = err
      svc.status = "error"
    end
    table.insert(SV.list, svc)
  end
end

function SV.start(svc)
  if svc.running then return false, "já está rodando" end
  if not svc.def then return false, svc.err or "sem definição válida" end
  local ctx = { state = {}, id = svc.id }
  ctx.log = function(m) push(svc.logs, os.date("%H:%M:%S") .. " " .. tostring(m)) end
  ctx.load = function(v) svc.load = math.max(0, math.min(100, v or 0)) end
  ctx.latency = function(v) svc.latency = v or 0 end
  ctx.status = function(s) svc.status = s end
  local def = svc.def
  svc.co = coroutine.create(function()
    if def.init then def.init(ctx) end
    while true do
      def.run(ctx)
      coroutine.yield()
    end
  end)
  svc.ctx = ctx
  svc.running = true
  svc.status = "healthy"
  svc.startedAt = computer.uptime()
  svc.nextAt = 0
  emit(svc, "started", "healthy")
  return true
end

function SV.stop(svc)
  if not svc.running then return end
  svc.running = false
  svc.co = nil
  svc.status = "stopped"
  svc.load = 0
  svc.latency = 0
  svc.startedAt = nil
  emit(svc, "stopped", "stopped")
end

function SV.restart(svc)
  SV.stop(svc)
  SV.start(svc)
end

-- Agenda: cada serviço roda quando seu intervalo passa; erros não derrubam o SO
function SV.tick()
  local now = computer.uptime()
  for _, svc in ipairs(SV.list) do
    if svc.running and now >= svc.nextAt then
      local c0 = os.clock()
      local ok, err = coroutine.resume(svc.co)
      svc.tickMs = (os.clock() - c0) * 1000
      if not ok then
        svc.running = false
        svc.co = nil
        svc.status = "error"
        svc.err = tostring(err)
        svc.startedAt = nil
        push(svc.logs, "ERRO: " .. svc.err)
        emit(svc, "crashed", "error")
      elseif coroutine.status(svc.co) == "dead" then
        svc.running = false
        svc.co = nil
        svc.status = "stopped"
        emit(svc, "finished", "stopped")
      end
      push(svc.loadHist, svc.load or 0)
      push(svc.latHist, svc.latency or 0)
      svc.nextAt = now + svc.interval
    end
  end
end

function SV.readAutostart()
  SV.auto = {}
  local s = readFile(SV.autofile) or ""
  for id in s:gmatch("[^\n]+") do SV.auto[id] = true end
end

function SV.saveAutostart()
  local t = {}
  for id, v in pairs(SV.auto) do
    if v then t[#t + 1] = id end
  end
  table.sort(t)
  writeFile(SV.autofile, table.concat(t, "\n"))
end

function SV.autostart()
  for _, svc in ipairs(SV.list) do
    if SV.auto[svc.id] then SV.start(svc) end
  end
end

-- Recarrega o arquivo do serviço (usado pelo editor com F9)
function SV.reload(id)
  local svc = SV.get(id)
  local was = svc and svc.running
  SV.load()
  svc = SV.get(id)
  if not svc then return false, "serviço não encontrado" end
  if svc.err then return false, svc.err end
  if was then
    SV.stop(svc)
    SV.start(svc)
  end
  return true
end

function SV.summary()
  local healthy, degraded = 0, {}
  for _, s in ipairs(SV.list) do
    if s.status == "healthy" then healthy = healthy + 1
    elseif s.status == "degraded" or s.status == "error" then degraded[#degraded + 1] = s.id end
  end
  return healthy, degraded, #SV.list
end

local TEMPLATE = [[
-- Serviço NexusOS
return {
  name = "%s",
  description = "Descreva o serviço aqui",
  interval = 2,
  init = function(ctx)
    ctx.log("iniciado")
  end,
  run = function(ctx)
    ctx.load(0)
    ctx.latency(0)
    ctx.status("healthy")
  end,
}
]]

function SV.create(id)
  local p = fs.concat(SV.dir, id .. ".lua")
  if fs.exists(p) then return false, "já existe" end
  writeFile(p, string.format(TEMPLATE, id))
  SV.load()
  return true, p
end

return SV
