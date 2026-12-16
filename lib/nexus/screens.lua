-- Telas: Monitor, Serviços, Rede e Terminal
local component = require("component")
local computer = require("computer")
local keyboard = require("keyboard")
local unicode = require("unicode")
local T = require("nexus.tui")
local SV = require("nexus.services")
local Z = require("nexus.zip")
local C = T.C
local K = keyboard.keys

local SCR = { sel = 1, peers = {}, term = { lines = { "NexusOS mini-shell. Digite 'help'." }, input = "" } }

local function pad(s, n)
  s = tostring(s)
  if #s > n then return s:sub(1, n) end
  return s .. string.rep(" ", n - #s)
end

local function statusColor(s)
  if s == "healthy" or s == "succeeded" or s == "started" then return C.green end
  if s == "stopped" or s == "finished" then return C.gray end
  if s == "restarted" or s == "rolled back" then return C.amber end
  return C.red
end

local function fmtUp(svc)
  if not svc.startedAt then return "--" end
  local s = math.floor(computer.uptime() - svc.startedAt)
  return string.format("%dh%02dm", math.floor(s / 3600), math.floor((s % 3600) / 60))
end

local function stats(h)
  local sum, pk = 0, 0
  for _, v in ipairs(h) do
    sum = sum + v
    if v > pk then pk = v end
  end
  local avg = #h > 0 and sum / #h or 0
  return math.floor(avg), math.floor(pk)
end

local function drawTable(x, y, w, h, auto)
  if SCR.sel > #SV.list then SCR.sel = math.max(1, #SV.list) end
  T.box(x, y, w, h, "Services", C.border)
  local cols = { { 2, "Service", 18 }, { 22, "Status", 10 }, { 34, "CPU/Tick", 10 }, { 46, "Latência", 10 }, { 58, "Uptime", 10 } }
  if auto then cols[#cols + 1] = { 70, "Auto", 6 } end
  for _, c in ipairs(cols) do T.put(x + c[1], y + 1, c[2], C.gray) end
  for i, svc in ipairs(SV.list) do
    local yy = y + 1 + i
    if yy > y + h - 3 then break end
    local sel = i == SCR.sel
    local rb = sel and C.sel_bg or C.bg
    local rf = sel and C.sel_fg or C.text
    T.fill(x + 1, yy, w - 2, 1, " ", rf, rb)
    local vals = {
      svc.name, svc.status, string.format("%.1fms", svc.tickMs or 0),
      string.format("%dms", math.floor(svc.latency or 0)), fmtUp(svc),
      SV.auto[svc.id] and "sim" or "-",
    }
    for ci, c in ipairs(cols) do
      local fg = rf
      if ci == 2 and not sel then fg = statusColor(svc.status) end
      T.put(x + c[1], yy, pad(vals[ci], c[3]), fg, rb)
    end
  end
  local healthy, deg, total = SV.summary()
  local txt = string.format("%d healthy, %d degraded", healthy, #deg)
  if #deg > 0 then txt = txt .. " (" .. table.concat(deg, ", ") .. ")" end
  T.put(x + 2, y + h - 2, txt, #deg > 0 and C.red or C.green)
end

local function detail(x, y, w, h, svc)
  T.put(x + 2, y + 1, svc.name, C.cyan)
  local badge = "[" .. svc.status .. "]"
  T.put(x + w - 2 - unicode.len(badge), y + 1, badge, statusColor(svc.status))
  T.put(x + 2, y + 2, svc.desc, C.gray)
  local avg, pk = stats(svc.loadHist)
  local pct = string.format("%d%% (avg %d%%, peak %d%%)", math.floor(svc.load or 0), avg, pk)
  T.put(x + 2, y + 4, "Uso (CPU/Carga)", C.text)
  T.put(x + w - 2 - unicode.len(pct), y + 4, pct, C.text)
  T.bar(x + 2, y + 5, w - 4, svc.load or 0, C.cyan)
  T.put(x + 2, y + 7, "Histórico de carga", C.gray)
  T.put(x + 2, y + 8, T.spark(svc.loadHist, w - 4, 100), C.cyan)
  local lavg, lpk = stats(svc.latHist)
  T.put(x + 2, y + 10, string.format("Latência (ms)  avg %d  peak %d", lavg, lpk), C.gray)
  T.put(x + 2, y + 11, T.spark(svc.latHist, w - 4, math.max(1, lpk)), C.amber)
  T.put(x + 2, y + 13, "Logs recentes", C.gray)
  local start = math.max(1, #svc.logs - (h - 17))
  for i = start, #svc.logs do
    T.put(x + 2, y + 14 + (i - start), pad(svc.logs[i], w - 4), C.text)
  end
end

local function drawEvents(x, y, w, h)
  T.box(x, y, w, h, "Recent Events & Deployments", C.border)
  local cols = { { 2, "TIME", 10 }, { 14, "SERVICE", 20 }, { 36, "EVENT", 20 }, { 58, "STATUS", 12 } }
  for _, c in ipairs(cols) do T.put(x + c[1], y + 1, c[2], C.gray) end
  for i, ev in ipairs(SV.events) do
    local yy = y + 1 + i
    if yy > y + h - 2 then break end
    T.put(x + 2, yy, pad(ev.time, 10), C.text)
    T.put(x + 14, yy, pad(ev.svc, 20), C.text)
    T.put(x + 36, yy, pad(ev.what, 20), C.text)
    T.put(x + 58, yy, pad(ev.status, 12), statusColor(ev.status))
  end
end

function SCR.drawMonitor(W, H)
  local lw = math.floor(W * 0.55)
  drawTable(1, 3, lw, 25, false)
  T.box(lw + 1, 3, W - lw, 25, "Detalhes do serviço", C.border)
  local svc = SV.list[SCR.sel]
  if svc then detail(lw + 1, 3, W - lw, 25, svc) end
  drawEvents(1, 29, W, H - 30)
end

function SCR.drawServices(W, H)
  drawTable(1, 3, W, 24, true)
  T.box(1, 27, W, H - 28, "Descrição & logs", C.border)
  local svc = SV.list[SCR.sel]
  if svc then
    T.put(3, 28, svc.name .. " — " .. svc.desc, C.cyan)
    local start = math.max(1, #svc.logs - (H - 33))
    for i = start, #svc.logs do
      T.put(3, 29 + (i - start), pad(svc.logs[i], W - 6), C.text)
    end
    if svc.err then T.put(3, H - 3, "erro: " .. tostring(svc.err):sub(1, W - 10), C.red) end
  end
end

function SCR.drawNet(W, H)
  T.box(1, 3, W, H - 4, "Rede & Modem", C.border)
  local has = component.isAvailable("modem")
  T.put(3, 5, "Modem: " .. (has and "conectado" or "não encontrado"), has and C.green or C.red)
  if has then
    local m = component.modem
    T.put(3, 6, "Endereço: " .. m.address, C.gray)
    T.put(3, 7, "Porta 4242: " .. (m.isOpen(4242) and "aberta" or "fechada"), C.text)
    T.put(3, 8, "Teclas: P ping  O abrir porta  C fechar porta", C.gray)
    T.put(3, 10, "Peers NexusOS descobertos:", C.cyan)
    local row = 11
    for addr, p in pairs(SCR.peers) do
      if row > H - 4 then break end
      T.put(3, row, pad(addr:sub(1, 8), 10) .. "  " .. pad(p.name or "?", 24)
        .. string.format("visto há %ds", math.floor(computer.uptime() - p.seen)), C.text)
      row = row + 1
    end
  end
end

function SCR.drawTerm(W, H)
  T.box(1, 3, W, H - 4, "Terminal", C.border)
  local lines = SCR.term.lines
  local rows = H - 7
  local start = math.max(1, #lines - rows + 1)
  for i = start, #lines do
    T.put(3, 4 + (i - start), pad(lines[i], W - 6), C.text)
  end
  T.put(3, H - 3, "nexus> " .. SCR.term.input .. "_", C.cyan)
end

local function say(s)
  table.insert(SCR.term.lines, s)
  while #SCR.term.lines > 200 do table.remove(SCR.term.lines, 1) end
end

-- Mini-shell: retorna "edit", caminho quando o editor deve abrir
function SCR.exec(line)
  local a = {}
  for w in line:gmatch("%S+") do a[#a + 1] = w end
  local c = a[1] or ""
  if c == "" then return end
  if c == "help" then
    say("comandos: help clear service edit zip unzip reboot shutdown")
  elseif c == "clear" then
    SCR.term.lines = {}
  elseif c == "service" then
    local sub, id = a[2], a[3]
    if sub == "list" then
      for _, s in ipairs(SV.list) do say(string.format("%-18s %s", s.id, s.status)) end
    elseif sub == "start" or sub == "stop" or sub == "restart" then
      local svc = SV.get(id or "")
      if not svc then
        say("serviço não encontrado: " .. tostring(id))
      else
        if sub == "start" then
          local ok, e = SV.start(svc)
          if not ok then say(e) end
        elseif sub == "stop" then
          SV.stop(svc)
        else
          SV.restart(svc)
        end
        say(sub .. " ok: " .. svc.id)
      end
    else
      say("uso: service list|start|stop|restart <id>")
    end
  elseif c == "edit" then
    if a[2] then return "edit", a[2] end
    say("uso: edit <arquivo>")
  elseif c == "zip" then
    local ok, r = pcall(Z.pack, a[2] or "", a[3] or "")
    say(ok and ("zip criado: " .. tostring(r) .. " entradas") or ("erro: " .. tostring(r)))
  elseif c == "unzip" then
    local ok, r = pcall(Z.extract, a[2] or "", a[3] or "")
    say(ok and ("extraídos: " .. tostring(r)) or ("erro: " .. tostring(r)))
  elseif c == "reboot" then
    computer.shutdown(true)
  elseif c == "shutdown" then
    computer.shutdown()
  else
    say("comando desconhecido: " .. c)
  end
end

function SCR.termKey(char, code)
  local t = SCR.term
  if code == K.enter then
    say("nexus> " .. t.input)
    local cmd = t.input
    t.input = ""
    return SCR.exec(cmd)
  elseif code == K.back then
    t.input = unicode.sub(t.input, 1, -2)
  elseif char and char >= 32 then
    t.input = t.input .. unicode.char(char)
  end
end

local function netKey(char)
  if not component.isAvailable("modem") then return end
  local m = component.modem
  if char == 112 then -- p
    m.broadcast(4242, "NEXUS_PING", computer.address())
  elseif char == 111 then -- o
    m.open(4242)
  elseif char == 99 then -- c
    m.close(4242)
  end
end

function SCR.key(tab, char, code)
  local n = #SV.list
  if code == K.up then
    SCR.sel = math.max(1, SCR.sel - 1)
  elseif code == K.down then
    SCR.sel = math.min(math.max(1, n), SCR.sel + 1)
  end
  local svc = SV.list[SCR.sel]
  if tab == 2 and svc then
    if code == K.enter then
      if svc.running then SV.stop(svc) else SV.start(svc) end
    elseif char == 114 then -- r
      SV.restart(svc)
    elseif char == 97 then -- a
      SV.auto[svc.id] = (not SV.auto[svc.id]) or nil
      SV.saveAutostart()
    elseif char == 101 then -- e
      return "edit", SV.dir .. "/" .. svc.id .. ".lua"
    elseif char == 110 then -- n
      local ok, p = SV.create("svc-" .. math.floor(computer.uptime()))
      if ok then return "edit", p end
    end
  elseif tab == 5 then
    netKey(char)
  end
end

function SCR.click(x, y, W, tab)
  if y < 5 then return end
  if tab == 1 and x > math.floor(W * 0.55) then return end
  if y - 4 <= #SV.list then SCR.sel = y - 4 end
end

function SCR.modem(ev)
  local payload, sender = ev[6], ev[3]
  if payload == "NEXUS_PING" and component.isAvailable("modem") then
    component.modem.send(sender, 4242, "NEXUS_PONG", "NexusOS-" .. computer.address():sub(1, 6))
  elseif payload == "NEXUS_PONG" then
    SCR.peers[sender] = { name = ev[7], seen = computer.uptime() }
  end
end

return SCR
