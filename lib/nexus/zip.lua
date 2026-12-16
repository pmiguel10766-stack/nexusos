-- ZIP: escrita em modo Store (ou Deflate se houver Data Card) e leitura/extração
local fs = require("filesystem")
local component = require("component")
local compat = require("nexus.compat")

local Z = {}
local function hasData() return component.isAvailable("data") end

local function readAll(path)
  local h, err = io.open(path, "rb")
  if not h then return nil, err end
  local parts = {}
  while true do
    local chunk = h:read(4096)
    if not chunk then break end
    parts[#parts + 1] = chunk
  end
  h:close()
  return table.concat(parts)
end

local function writeAll(path, data)
  local dir = fs.path(path)
  if not fs.isDirectory(dir) then fs.makeDirectory(dir) end
  local h, err = io.open(path, "wb")
  if not h then error(err) end
  h:write(data)
  h:close()
end

local function deflate(s)
  if not hasData() then return nil end
  local ok, r = pcall(function() return component.data.deflate(s) end)
  if ok and r and #r < #s then return r end
  return nil
end

-- entries: { {name=..., data=...}, ... }
function Z.build(entries)
  local body, cd = {}, {}
  local offset = 0
  for _, e in ipairs(entries) do
    local raw, name = e.data, e.name
    local crc = compat.crc32(raw)
    local method, payload = 0, raw
    local c = deflate(raw)
    if c then method, payload = 8, c end
    local lh = "PK\3\4" .. compat.u16(20) .. compat.u16(0) .. compat.u16(method)
      .. compat.u16(0) .. compat.u16(0x21) .. compat.u32(crc)
      .. compat.u32(#payload) .. compat.u32(#raw) .. compat.u16(#name)
      .. compat.u16(0) .. name
    local ch = "PK\1\2" .. compat.u16(20) .. compat.u16(20) .. compat.u16(0)
      .. compat.u16(method) .. compat.u16(0) .. compat.u16(0x21) .. compat.u32(crc)
      .. compat.u32(#payload) .. compat.u32(#raw) .. compat.u16(#name)
      .. compat.u16(0) .. compat.u16(0) .. compat.u16(0) .. compat.u16(0)
      .. compat.u32(0) .. compat.u32(offset) .. name
    body[#body + 1] = lh .. payload
    cd[#cd + 1] = ch
    offset = offset + #lh + #payload
  end
  local cdata = table.concat(cd)
  local n = #cd
  local eocd = "PK\5\6" .. compat.u16(0) .. compat.u16(0) .. compat.u16(n)
    .. compat.u16(n) .. compat.u32(#cdata) .. compat.u32(offset) .. compat.u16(0)
  return table.concat(body) .. cdata .. eocd
end

local function collect(path, rel, out)
  if fs.isDirectory(path) then
    for name in fs.list(path) do
      local clean = name:gsub("/$", "")
      collect(fs.concat(path, clean), rel .. "/" .. clean, out)
    end
  else
    out[#out + 1] = { name = rel, data = readAll(path) or "" }
  end
end

function Z.pack(src, dest)
  local entries = {}
  local base = src:match("([^/]+)/?$") or "root"
  collect(src, base, entries)
  writeAll(dest, Z.build(entries))
  return #entries
end

local function findEOCD(d)
  for i = #d - 21, 1, -1 do
    if d:sub(i, i + 3) == "PK\5\6" then return i end
  end
end

function Z.list(path)
  local d = readAll(path)
  if not d then error("não foi possível ler " .. path) end
  local e = findEOCD(d)
  if not e then error("não é um zip válido") end
  local count = compat.rd16(d, e + 10)
  local p = compat.rd32(d, e + 16) + 1
  local out = {}
  for _ = 1, count do
    if d:sub(p, p + 3) ~= "PK\1\2" then break end
    local nlen, elen, clen = compat.rd16(d, p + 28), compat.rd16(d, p + 30), compat.rd16(d, p + 32)
    out[#out + 1] = {
      name = d:sub(p + 46, p + 45 + nlen),
      method = compat.rd16(d, p + 10),
      csize = compat.rd32(d, p + 20),
      usize = compat.rd32(d, p + 24),
      loff = compat.rd32(d, p + 42) + 1,
    }
    p = p + 46 + nlen + elen + clen
  end
  return out, d
end

local function entryData(d, ent)
  local p = ent.loff
  local start = p + 30 + compat.rd16(d, p + 26) + compat.rd16(d, p + 28)
  return d:sub(start, start + ent.csize - 1)
end

function Z.extract(path, dest)
  local ents, d = Z.list(path)
  if not fs.isDirectory(dest) then fs.makeDirectory(dest) end
  local n = 0
  for _, ent in ipairs(ents) do
    local name = ent.name
    if not name:find("%.%.") and name:sub(1, 1) ~= "/" then
      local out = fs.concat(dest, name)
      if name:sub(-1) == "/" then
        if not fs.isDirectory(out) then fs.makeDirectory(out) end
      else
        local data = entryData(d, ent)
        if ent.method == 8 then
          if not hasData() then error("entrada deflate: requer Data Card") end
          data = component.data.inflate(data)
        elseif ent.method ~= 0 then
          error("método não suportado: " .. ent.method)
        end
        writeAll(out, data)
        n = n + 1
      end
    end
  end
  return n
end

return Z
