-- nexus-net: mantém a porta 4242 aberta e envia heartbeat aos peers
return {
  name = "nexus-net",
  description = "Heartbeat NexusOS na porta 4242",
  interval = 5,
  init = function(ctx)
    local component = require("component")
    if component.isAvailable("modem") then component.modem.open(4242) end
    ctx.log("nexus-net iniciado")
  end,
  run = function(ctx)
    local component = require("component")
    if not component.isAvailable("modem") then
      ctx.status("degraded")
      ctx.load(0)
      ctx.log("sem modem")
      return
    end
    local m = component.modem
    if not m.isOpen(4242) then m.open(4242) end
    local t0 = os.clock()
    m.broadcast(4242, "NEXUS_HB", require("computer").address())
    ctx.latency((os.clock() - t0) * 1000)
    ctx.load(m.isOpen(4242) and 100 or 0)
    ctx.status("healthy")
  end,
}
