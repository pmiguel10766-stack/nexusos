-- Gerenciador de arquivos e ZIP
local fs = require("filesystem")
local computer = require("computer")
local keyboard = require("keyboard")
local T = require("nexus.tui")
local Z = require("nexus.zip")
local C = T.C
local K = keyboard.keys

local FM = { cwd = "/", sel = 1, top = 1, rows = 10, entries = {}, msg = "", target = nil }

local function fileSize(p)
  local h = io.open(p, "rb")
  if not h then return nil end
  local n = h:seek("end") or 0
  h:close()
  return n
end

local function fmtSize(n)
  if type(n) ~= "number" then return "?" end
  if n < 1024 then return n .. " B" end
  return string.format("%.1f KB", n / 1024)
end

local function parentOf(p)
  if p == "/" then return "/" end
  local r = p:match("^(.*)/[^/]+/?$")
  if not r or r == "" then return "/" end
  return r
end

local function byName(a, b) return a.name < b.name end

function FM.refresh()
  local dirs, files = {}, {}
  local ok = pcall(function()
    for name in fs.list(FM.cwd) do
      local clean = name:gsub("/$", "")
      local full = fs.concat(FM.cwd, clean)
      if fs.isDirectory(full) then
        dirs[#dirs + 1] = { name = clean, dir = true, full = full }
      else
        files[#files + 1] = { name = clean, dir = false, full = full, size = fileSize(full) }
      end
    end
  end)
  FM.entries = {}
  if not ok then FM.msg = "erro ao listar " .. FM.cwd end
  table.sort(dirs, byName)
  table.sort(files, byName)
  for _, e in ipairs(dirs) do FM.entries[#FM.entries + 1] = e end
  for _, e in ipairs(files) do FM.entries[#FM.entries + 1] = e end
  FM.sel = math.max(1, math.min(FM.sel, #FM.entries))
end

function FM.zip(e)
  if not fs.isDirectory("/home/backups") then fs.makeDirectory("/home/backups") end
  local base = e.name:gsub("%.zip$", "")
  local dest = "/home/backups/" .. base .. "-" .. math.floor(computer.uptime()) .. ".zip"
  local ok, r = pcall(Z.pack, e.full, dest)
  FM.msg = ok and ("zip criado: " .. dest .. " (" .. r .. " entradas)") or ("erro: " .. tostring(r))
  FM.refresh()
end

function FM.unzip(path)
  local dest = fs.concat(FM.cwd, (path:match("([^/]+)%.zip$") or "extraido"))
  local ok, r = pcall(Z.extract, path, dest)
  FM.msg = ok and ("extraídos " .. r .. " arquivos em " .. dest) or ("erro: " .. tostring(r))
  FM.refresh()
end

function FM.draw(x, y, w, h)
  FM.rows = h - 4
  if FM.sel < FM.top then FM.top = FM.sel end
  if FM.sel >= FM.top + FM.rows then FM.top = FM.sel - FM.rows + 1 end
  T.box(x, y, w, h, "Arquivos: " .. FM.cwd, C.border)
  T.put(x + 2, y + 1, "Nome", C.gray)
  T.put(x + w - 22, y + 1, "Tamanho", C.gray)
  T.put(x + w - 10, y + 1, "Tipo", C.gray)
  for r = 1, FM.rows do
    local idx = FM.top + r - 1
    local e = FM.entries[idx]
    if not e then break end
    local yy = y + 1 + r
    local sel = idx == FM.sel
    local rb = sel and C.sel_bg or C.bg
    local rf = sel and C.sel_fg or C.text
    T.fill(x + 1, yy, w - 2, 1, " ", rf, rb)
    T.put(x + 2, yy, (e.dir and "▸ " or "  ") .. e.name, rf, rb)
    T.put(x + w - 22, yy, e.dir and "-" or fmtSize(e.size), rf, rb)
    T.put(x + w - 10, yy, e.dir and "pasta" or "arquivo", rf, rb)
  end
  local proxy = fs.get(FM.cwd)
  local okU, used = proxy and pcall(proxy.spaceUsed)
  local okT, total = proxy and pcall(proxy.spaceTotal)
  local disk = (okU and okT) and ("Disco: " .. fmtSize(used) .. " / " .. fmtSize(total)) or ""
  T.put(x + 2, y + h - 2, disk .. "   " .. FM.msg, C.gray)
end

-- Retorna "edit" quando um arquivo deve abrir no editor
function FM.key(char, code)
  local n = #FM.entries
  local e = FM.entries[FM.sel]
  if code == K.up then
    FM.sel = math.max(1, FM.sel - 1)
  elseif code == K.down then
    FM.sel = math.min(math.max(1, n), FM.sel + 1)
  elseif code == K.back then
    FM.cwd = parentOf(FM.cwd)
    FM.sel, FM.top = 1, 1
    FM.refresh()
  elseif code == K.enter and e then
    if e.dir then
      FM.cwd = e.full
      FM.sel, FM.top = 1, 1
      FM.refresh()
    elseif e.name:sub(-4) == ".zip" then
      FM.unzip(e.full)
    else
      FM.target = e.full
      return "edit"
    end
  elseif char == 122 and e then -- z
    FM.zip(e)
  elseif char == 120 and e and e.name:sub(-4) == ".zip" then -- x
    FM.unzip(e.full)
  elseif char == 100 and e then -- d
    local ok, err = pcall(fs.remove, e.full)
    FM.msg = ok and "apagado" or ("erro: " .. tostring(err))
    FM.refresh()
  elseif char == 110 then -- n
    local p = fs.concat(FM.cwd, "nova_pasta_" .. math.floor(computer.uptime()))
    fs.makeDirectory(p)
    FM.msg = "pasta criada"
    FM.refresh()
  elseif char == 102 then -- f
    local p = fs.concat(FM.cwd, "novo_" .. math.floor(computer.uptime()) .. ".lua")
    local h = io.open(p, "wb")
    if h then h:close() end
    FM.target = p
    FM.refresh()
    return "edit"
  end
end

return FM
