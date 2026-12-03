# Padrões de Gráficos, Animações e Efeitos (`projeto-anime`)

Ao criar ou melhorar animações, habilidades e VFX neste projeto, siga sempre estes padrões visuais e técnicos:

## 1. Regras Base de Código Luau & Rojo
- Todos os arquivos `.luau` devem iniciar com `--!strict`.
- **Zero `ParticleEmitter`**: todo VFX deve usar geometria 3D pura (`Part`, `Cylinder`, `Ball`, `Wedge`, `Highlight`) reaproveitando o pool/scheduler do `AnimeVFX` sempre que possível.
- **Zero forward references**: declare tipos e helpers locais antes dos pontos de chamada.
- Antes de encerrar alterações em scripts, validar `rojo build -o "projeto-anime.rbxlx"`, `rojo sourcemap -o sourcemap.json`, `git diff --check`, ausência de `ParticleEmitter` e presença de `--!strict` em 100% dos `.luau`.

## 2. Fluidez e Ritmo das Animações R15 (`src/shared/AnimationPacks/`)
- **Evitar movimentos lineares/travados ("quadrados")**: usar curvas de aceleração e desaceleração (`EaseOutCubic`, `EaseOutQuint`, `EaseInOutSine` ou curvas de potência como `1 - ((1 - u) ^ 2.2)`).
- Toda skill precisa de 3 momentos claros:
  1. **Antecipação/Windup rápido e expressivo** (torção de `Root` + `Waist`, peso na perna de apoio, preparação dos braços).
  2. **Golpe/Giro explosivo** com inclinação centrífuga do corpo, contrapeso dos braços e `Neck` acompanhando a direção do ataque.
  3. **Recuperação suave (`Idle`)** no fim da duração para nunca dar "pop" seco de volta à pose neutra.

## 3. Qualidade Geométrica de Membros e Silhueta (`src/client/*VFX.luau`)
- **Nunca usar blocos retangulares genéricos** para representar braços, pernas ou pés esticados.
- Medir proporções, cores e materiais reais do personagem R15 (ex.: `measureArmParts`, `measureLegParts`, `createClonedFootPart`) e ocultar temporariamente os membros originais substituídos usando controle por token (`hideLimbForToken` / `releaseTokenHides`).
- **Extensões curvas / em chicote**: usar múltiplos segmentos arredondados (`Enum.PartType.Cylinder` + juntas `Enum.PartType.Ball`) com atraso elástico ao longo da curva e arco vertical suave em vez de barras retas rígidas.

## 4. Camadas de VFX Circulares, Vento e Impacto (`AnimeVFX` + `init.client.luau`)
- Compor ataques com múltiplas camadas sincronizadas:
  - **Fita de rastro contínua** seguindo o histórico real da ponta do golpe (`tipPos`), com camada externa translúcida + núcleo `Neon` fino afunilando até a cauda.
  - **Arcos crescentes e vórtices circulares**: combinar múltiplos `AnimeVFX.SpawnCrescentSlash` em planos levemente inclinados, `SpawnShockwaveRing` de pressão, `SpawnDustBurst` no solo, `SpawnSparkShards` e `FlashCharacterRim`.
- Sincronizar câmera e áudio com o frame exato do impacto/estalo em `src/client/init.client.luau` (`CombatSFX`, `shakeCamera`, `kickFOV`, `FlashSpeedLines`, `PlayImpactFrame`).
- Garantir coerência com destruição de estruturas via `DestructionService.TriggerImpact` quando aplicável às variações base e despertadas (`Awakened`).
