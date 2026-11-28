# Projeto Anime (Battlegrounds)

Protótipo de jogo estilo Battlegrounds no Roblox (R6) usando [Rojo](https://rojo.space/).

## Como abrir e sincronizar no Roblox Studio

1. Gere o arquivo inicial do place (opcional na primeira vez):
   ```powershell
   rojo build -o "projeto-anime.rbxlx"
   ```
2. Abra o `projeto-anime.rbxlx` no Roblox Studio.
3. No terminal, dentro da pasta do projeto, inicie o servidor do Rojo:
   ```powershell
   rojo serve
   ```
4. No Roblox Studio, abra o plugin **Rojo** e clique em **Connect**.

## Estrutura

- `src/shared/` -> `ReplicatedStorage.Shared` (constantes, configs de personagens como o Natsu)
- `src/server/` -> `ServerScriptService.Server` (máquina de estados, combate M1, block, hitboxes e dummy)
- `src/client/` -> `StarterPlayerScripts.Client` (inputs de combate, dash, sprint e HUD básica)
