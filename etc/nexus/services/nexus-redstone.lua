-- nexus-redstone: espelha a entrada norte (2) na saída sul (3)
return {
  name = "nexus-redstone",
  description = "Espelha entrada norte na saída sul",
  interval = 1,
  init = function(ctx)
    ctx.log("nexus-redstone iniciado")
  end,
  run = function(ctx)
    local component = require("component")
    if not component.isAvailable("redstone") then
      ctx.status("degraded")
      ctx.log("redstone não encontrado")
      return
    end
    local rs = component.redstone
    local v = rs.getInput(2)
    rs.setOutput(3, v)
    ctx.load(v > 0 and 100 or 0)
    ctx.status("healthy")
  end,
}
