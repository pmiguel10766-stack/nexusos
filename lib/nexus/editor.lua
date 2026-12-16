-- Editor Lua: numeração, realce de sintaxe, cursor, Ctrl+S e F9 (validar + reiniciar serviço)
local fs = require("filesystem")
local keyboard = require("keyboard")
local unicode = require("unicode")
local compat = require("nexus.compat")
local T = require("nexus.tui")
local SV = require("nexus.services")
local C = T.C
local K = keyboard.keys

local ED = { lines = { "" }, cx = 1, cy = 1, top = 1, rows = 10, path = nil, dirty = false, msg = "" }

local KW = {}
for w in ("and break do else elseif end false for function goto if in local nil not or repeat return then true until while"):gmatch("%a+") do
  KW[w] = true
end

local function tokens(s)
  local out, i, n = {}, 1, #s
  while i <= n do
    local c = s:sub(i, i)
    if s:sub(i, i + 1) == "--" then
      out[#out + 1] = { s:sub(i), C.comment }
      break
    elseif c == '"' or c == "'" then
      local j = i + 1
      while j <= n and s:sub(j, j) ~= c do
        if s:sub(j, j) == "\\" then j = j + 1 end
        j = j + 1
      end
      local e = math.min(j, n)
      out[#out + 1] = { s:sub(i, e), C.str }
      i = e + 1
    elseif c:match("[%a_]") then
      local w = s:match("^[%w_]+", i)
      out[#out + 1] = { w, KW[w] and C.kw or C.text }
      i = i + #w
    elseif c:match("%d") then
      local w = s:match("^[%w%.]+", i)
      out[#out + 1] = { w, C.num }
      i = i + #w
    else
      local w = s:match("^[^%w_\"'%-]+", i) or c
      out[#out + 1] = { w, C.text }
      i = i + #w
    end
  end
  return out
end

local function clamp()
  local L = ED.lines
  ED.cy = math.max(1, math.min(ED.cy, #L))
  ED.cx = math.max(1, math.min(ED.cx, unicode.len(L[ED.cy]) + 1))
  if ED.cy < ED.top then ED.top = ED.cy end
  if ED.cy >= ED.top + ED.rows then ED.top = ED.cy - ED.rows + 1 end
end

function ED.open(path)
  ED.path = path
  local h = io.open(path, "rb")
  local src = ""
  if h then
    src = h:read("*a") or ""
    h:close()
  end
  ED.lines = {}
  for line in (src .. "\n"):gmatch("(.-)\r?\n") do ED.lines[#ED.lines + 1] = line end
  if #ED.lines == 0 then ED.lines = { "" } end
  ED.cx, ED.cy, ED.top = 1, 1, 1
  ED.dirty = false
  ED.msg = "aberto"
end

function ED.check()
  local fn, err = compat.load(table.concat(ED.lines, "\n"), "=" .. (ED.path or "buffer"))
  return fn ~= nil, err
end

function ED.save()
  if not ED.path then
    ED.msg = "sem arquivo: abra pelo gerenciador de arquivos"
    return false
  end
  local dir = fs.path(ED.path)
  if not fs.isDirectory(dir) then fs.makeDirectory(dir) end
  local h, err = io.open(ED.path, "wb")
  if not h then
    ED.msg = "erro ao salvar: " .. tostring(err)
    return false
  end
  h:write(table.concat(ED.lines, "\n"))
  h:close()
  ED.dirty = false
  local ok, serr = ED.check()
  ED.msg = ok and "salvo" or ("salvo com erro de sintaxe: " .. tostring(serr))
  return ok
end

function ED.reload()
  if not ED.save() then return end
  local id = ED.path and ED.path:match("^/etc/nexus/services/([^/]+)%.lua$")
  if not id then
    ED.msg = "sintaxe ok (arquivo não é um serviço)"
    return
  end
  local ok, err = SV.reload(id)
  ED.msg = ok and "serviço recarregado e reiniciado" or ("falha: " .. tostring(err))
end

local function insert(ch)
  local L, line = ED.lines, ED.lines[ED.cy]
  L[ED.cy] = unicode.sub(line, 1, ED.cx - 1) .. ch .. unicode.sub(line, ED.cx)
  ED.cx = ED.cx + unicode.len(ch)
  ED.dirty = true
end

function ED.key(char, code, ctrl)
  local L = ED.lines
  if ctrl and (char == 19 or char == 115) then ED.save() return end
  if code == K.f9 then ED.reload() return end
  local line = L[ED.cy]
  if code == K.up then
    ED.cy = ED.cy - 1
  elseif code == K.down then
    ED.cy = ED.cy + 1
  elseif code == K.left then
    if ED.cx > 1 then
      ED.cx = ED.cx - 1
    elseif ED.cy > 1 then
      ED.cy = ED.cy - 1
      ED.cx = unicode.len(L[ED.cy]) + 1
    end
  elseif code == K.right then
    if ED.cx <= unicode.len(line) then
      ED.cx = ED.cx + 1
    elseif ED.cy < #L then
      ED.cy = ED.cy + 1
      ED.cx = 1
    end
  elseif code == K.home then
    ED.cx = 1
  elseif code == K["end"] then
    ED.cx = unicode.len(line) + 1
  elseif code == K.enter then
    L[ED.cy] = unicode.sub(line, 1, ED.cx - 1)
    table.insert(L, ED.cy + 1, unicode.sub(line, ED.cx))
    ED.cy = ED.cy + 1
    ED.cx = 1
    ED.dirty = true
  elseif code == K.back then
    if ED.cx > 1 then
      L[ED.cy] = unicode.sub(line, 1, ED.cx - 2) .. unicode.sub(line, ED.cx)
      ED.cx = ED.cx - 1
      ED.dirty = true
    elseif ED.cy > 1 then
      local prev = L[ED.cy - 1]
      ED.cx = unicode.len(prev) + 1
      L[ED.cy - 1] = prev .. line
      table.remove(L, ED.cy)
      ED.cy = ED.cy - 1
      ED.dirty = true
    end
  elseif code == K.delete then
    if ED.cx <= unicode.len(line) then
      L[ED.cy] = unicode.sub(line, 1, ED.cx - 1) .. unicode.sub(line, ED.cx + 1)
      ED.dirty = true
    elseif ED.cy < #L then
      L[ED.cy] = line .. L[ED.cy + 1]
      table.remove(L, ED.cy + 1)
      ED.dirty = true
    end
  elseif code == K.tab then
    insert("  ")
  elseif char and char >= 32 and not ctrl then
    insert(unicode.char(char))
  end
  clamp()
end

function ED.draw(x, y, w, h)
  ED.rows = h - 1
  clamp()
  T.put(x + 1, y, " " .. (ED.path or "[sem arquivo]") .. (ED.dirty and " ●" or "") .. "   " .. ED.msg, C.cyan)
  for r = 1, ED.rows do
    local ln = ED.top + r - 1
    local line = ED.lines[ln]
    if not line then break end
    local yy = y + r
    T.put(x, yy, string.format("%4d ", ln), ln == ED.cy and C.text or C.gray)
    local cx = x + 5
    for _, t in ipairs(tokens(line)) do
      T.put(cx, yy, t[1], t[2])
      cx = cx + unicode.len(t[1])
    end
    if ln == ED.cy then
      local ch = unicode.sub(line, ED.cx, ED.cx)
      if ch == "" then ch = " " end
      T.put(x + 5 + unicode.len(unicode.sub(line, 1, ED.cx - 1)), yy, ch, C.sel_fg, C.cyan)
    end
  end
end

return ED
