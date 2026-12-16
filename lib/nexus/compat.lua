-- Compatibilidade Lua 5.2 / 5.3 (sem operadores exclusivos da 5.3)
local C = {}

C.unpack = table.unpack or unpack

function C.load(src, name)
  return load(src, name or "=nexus", "t", _G)
end

-- XOR aritmético (funciona em 5.2 e 5.3 sem bit32)
local function bxor(a, b)
  local r, p = 0, 1
  while a > 0 or b > 0 do
    if (a % 2) ~= (b % 2) then r = r + p end
    a = math.floor(a / 2)
    b = math.floor(b / 2)
    p = p * 2
  end
  return r
end
C.bxor = bxor

local CRC = {}
for i = 0, 255 do
  local c = i
  for _ = 1, 8 do
    if c % 2 == 1 then
      c = bxor(math.floor(c / 2), 0xEDB88320)
    else
      c = math.floor(c / 2)
    end
  end
  CRC[i] = c
end

function C.crc32(s)
  local c = 0xFFFFFFFF
  for i = 1, #s do
    c = bxor(CRC[bxor(c % 256, s:byte(i))], math.floor(c / 256))
  end
  return bxor(c, 0xFFFFFFFF)
end

function C.u16(v)
  return string.char(v % 256, math.floor(v / 256) % 256)
end

function C.u32(v)
  return C.u16(v % 65536) .. C.u16(math.floor(v / 65536) % 65536)
end

function C.rd16(s, i)
  return s:byte(i) + s:byte(i + 1) * 256
end

function C.rd32(s, i)
  return C.rd16(s, i) + C.rd16(s, i + 2) * 65536
end

return C
