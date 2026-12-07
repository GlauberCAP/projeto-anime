# Padrões de Gráficos, Animações e Efeitos (`Multiversal War`)

Ao criar ou melhorar animações, habilidades e VFX neste projeto, siga sempre estes padrões visuais e técnicos:

## 1. Regras Base de Código Luau, Rojo & Git
- Todos os arquivos `.luau` devem iniciar com `--!strict`.
- **VFX nativo (proibido chutar `rbxassetid://...`)**: é permitido usar `ParticleEmitter`, `Beam`, `Trail` e geometria 3D suave reaproveitando `AnimeVFX`. Nunca invente `rbxassetid://...` aleatórios (ficam invisíveis); use apenas texturas nativas garantidas (`smoke_main.dds`, `sparkles_main.dds` e textura padrão com `VelocityParallel` + `Squash`), evite `Part`/`WedgePart` chapados para cortes/estrelas de M1 básico e respeite `AnimeVFX.IsPerformanceMode()`.
- **Zero forward references**: declare tipos e helpers locais antes dos pontos de chamada.
- **Nomes livres de copyright**: textos visíveis (`DisplayName`, `Anime`, `ShortLabel`, `Localization.luau`, HUD) usam os nomes fictícios em inglês sem alterar `Id`s internos (`"Natsu"`, `"FairyTail"`, etc.) usados em DataStore, atributos e remotes.
- **Git (`commit` + `push`)**: todo pedido de `commit` deve incluir `git push` para `origin` junto, salvo pedido explícito de commit apenas local.
- Antes de encerrar alterações em scripts, validar `rojo build -o "Multiversal War.rbxlx"`, `rojo sourcemap -o sourcemap.json`, `git diff --check` e presença de `--!strict` em 100% dos `.luau`.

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

## 5. Padrão de Chamas do Natsu (`src/client/NatsuVFX.luau` + `AnimeVFX` + `StatusEffectVFX`)
- **Gradiente de calor em 4 camadas**:
  - Núcleo branco incandescente `FIRE_WHITE` `(255, 250, 220)`, núcleo dourado `FIRE_CORE` `(255, 240, 155)`, chama média laranja `FIRE_MID` `(255, 130, 28)` e borda externa vermelha/carmesim `FIRE_OUTER` `(235, 55, 15)`.
- **Chamas esculpidas em geometria 3D (`Wedge` + `Neon`)**:
  - Usar `AnimeVFX.SpawnFlameTongues` (subida com giro, afunilamento e interpolação `core -> outer`) e `AnimeVFX.SpawnFlameWedgeBurst` para jatos cônicos contínuos (`Roar`), evitando blocos estáticos.
  - Em golpes de punho (`AttachHandFire`), combinar núcleo esférico interno (`Sphere`, `FIRE_CORE`) + coroa externa pontuda (`SpecialMesh` `MeshType.Wedge`, `FIRE_OUTER`) + `PointLight` quente + `AttachLimbTrail`.
  - Em impactos e bursts (`SpawnEnemyFlameTrail`, `SpawnIronFistDash`), somar `SpawnShockwaveRing` inclinados bicolores, `SpawnCelBurst`, `SpawnSparkShards`, pós-imagens (`SpawnAfterimage`), `FlashCharacterRim`, `PlayImpactFrame` e fogo contínuo no queimado (`StatusEffectVFX.luau`).
- **Áudio em ataques contínuos de fogo**: ticks contínuos (`Roar`, queimadura) usam chiado/chama (`CombatSFX.PlayNatsuBurnTick`) sem repetir som de soco em cada tick.

## 6. Padrão do Shunpo do Ichigo — Skill 1 (`ShunpoStrike`: `IchigoVFX` + `IchigoSkills` + `IchigoStyle`)
- **Desaparecimento autêntico com "riscos pretos"** (`IchigoVFX.SpawnShunpoBlink` / `hideCharacterTemporarily` / `spawnShunpoStreaks`):
  - Na partida, ocultar temporariamente partes, `Decal`/`Texture` e o `Highlight` (`AnimeCelOutline`) durante `vanishDuration`, restaurando tudo de forma idempotente ao reaparecer.
  - Deixar na origem (`VanishPos`) **`14` riscos pretos finos e afiados** (`Color3.fromRGB(5, 5, 8)`, `SmoothPlastic`, mix horizontal/vertical com leves inclinações que se esticam, afinam e derivam rápido) + **anel preto circular no solo** expandindo rapidamente.
- **Velocidade, pós-reaparição e corte bicolor** (`IchigoSkills.ExecuteShunpoStrike`, `IchigoStyle.GetSkillImpactPose`):
  - Ritmo instantâneo (`windupTime = 0.08`, `dashTime = 0.14`, `DashSpeed = 175`, `StopOnHit = false` atravessando o trajeto) com `kickFOV(9, 0.20)`.
  - Ao reaparecer, armar o `Trail` da `ZangetsuSword` (`AttachSwordTrail`), encaixar a pose de corte torcido (`Root` `46°`, `Waist` `42°`) e disparar `AnimeVFX.SpawnCrescentSlash` conforme a forma (**Shikai**: núcleo `(235, 250, 255)` + borda `(65, 195, 255)`; **Bankai / HollowMask**: núcleo negro `(12, 8, 14)`/`(18, 12, 22)` + borda carmesim `(225, 28, 52)`/`(235, 28, 56)`), com áudio seco de dash e corte (`PlayDash` + `PlaySwing`).

## 7. Regras de Nomenclatura, Anti-Copyright e Tradução
- **Proibido usar nomes oficiais (Anti-Copyright)**: nunca utilizar nomes oficiais protegidos por direitos autorais/de imagem (personagens, mapas, vilas, clãs, títulos de animes, etc.) dentro do código, UI, assets ou nomes de instâncias. Quando o usuário citar nomes oficiais no chat, trata-se apenas de referência visual/conceitual. Caso o usuário cite um nome oficial e esqueça de informar qual nome usar no jogo, **perguntar ao usuário** antes de definir o nome.
- **Tradução para inglês de nomes entre aspas (`"..."`)**: como o jogo é todo em inglês, sempre que o usuário escrever um nome entre aspas (`"..."`), traduzi-lo para o inglês ao usar no jogo e no código (ex.: `"Aldeia"` → `"Village"`).
