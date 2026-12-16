# NexusOS

Sistema operativo headless para servidores OpenComputers (Minecraft), com hub em modo texto (TUI) e gestão de serviços.

## Instalação

No computador OpenComputers, com a placa Internet instalada:

```
wget https://raw.githubusercontent.com/pmiguel10766-stack/nexusos/main/install.lua /install.lua
lua /install.lua
```

Depois reinicia o computador.

## Estrutura

- `init.lua`: ponto de entrada (BIOS)
- `boot/nexus.lua`: verificação do hardware e arranque
- `NexusOS/kernel.lua`: núcleo
- `NexusOS/ui/hub.lua`: ecrã principal
- `NexusOS/config.cfg`: configuração geral
- `install.lua`: instalador

## Notas

- Os dados em runtime ficam em `NexusOS/data/` e não são versionados.
- A configuração `config.cfg` é preservada ao reinstalar.
