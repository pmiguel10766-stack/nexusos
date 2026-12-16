-- nexus-mon: monitora RAM e energia do computador
return {
  name = "nexus-mon",
  description = "Monitor de RAM e energia",
  interval = 2,
  init = function(ctx)
    ctx.log("nexus-mon iniciado")
  end,
  run = function(ctx)
    local computer = require("computer")
    local t0 = os.clock()
    local total = computer.totalMemory()
    local free = computer.freeMemory()
    ctx.latency((os.clock() - t0) * 1000)
    ctx.load((total - free) / total * 100)
    local energy = computer.energy() / computer.maxEnergy() * 100
    if energy < 20 then
      ctx.status("degraded")
      ctx.log("energia baixa: " .. math.floor(energy) .. "%")
    else
      ctx.status("healthy")
    end
  end,
}
