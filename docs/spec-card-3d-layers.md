# Spec: cartas em 3D real (moldura 3D + fundo + personagem)

Branch: `feat/card-3d-layers`. Revisao, arte e commit: Orquestrador (Claude Code).

## Pedido do usuario

A moldura aprovada entra no jogo como **modelo 3D real** renderizado pelo Godot, em **todas** as
cartas (decisao do usuario: 3D real em todas). Fundo de papel e personagem recortado entram como
planos dentro da cena 3D, o personagem saltando a frente da moldura. O verso das cartas (tabuleiro
e Memoria) recebe o mesmo tratamento: moldura 3D + veludo novo + emblema recortado.
**Nenhum efeito existente pode sumir**: tilt por ponteiro, hover scale, shine, foil holografico da
Clearing Zone, sway, dim de profundidade, sombra, giroscopio, flip de revelacao, Coringa camaleao,
cartas veladas, Memoria, Colecao, mapa, Como Jogar, revelacao de carta.

## Assets (gerados pelo Orquestrador, ja no branch)

| Arquivo | Conteudo |
| --- | --- |
| `assets/cards/3d/card_3d.glb` | Nos `Frame` (moldura low-poly, 15,5k tris, UV em atlas), `Paper`, `CharBack`, `CharFront` (planos com UV no espaco 1914 px da arte). 1 m = 1000 px da arte; carta centrada na origem; frente para +Z. Medidas em `card_3d_info.json` (moldura z -28..226 mm; papel z 35; CharBack z 39; CharFront z 229). |
| `assets/cards/3d/frame_albedo.png`, `frame_normal.png`, `frame_orm.png` | Texturas da moldura (baked da moldura aprovada de 2,3 M tris; a oclusao ja esta no albedo). ORM: R 1, G rugosidade, B metal. Normal em espaco tangente, convencao OpenGL (Blender). |
| `assets/cards/layers/card_<face>_bg.png` | Fundo da janela (papel; no verso, veludo azul com halo e flores-de-lis). Canvas 1914, transparente fora da janela. |
| `assets/cards/layers/card_<face>_char.png` | Personagem (no verso, o emblema). Canvas 1914, registro exato com o bg e com os UV dos planos. |
| `assets/cards/card_<face>.png` | Composicao achatada (render frontal aprovado). Fallback sem 3D (headless/testes) e silhueta da sombra 2D. |

Faces (16): boar, cat, cat_mage, duck, frog, gem, heart, joker, leaf, mouse, owl, rhino, sacer,
whale, wolf, **back**.

`CharFront` usa as linhas 0..1516 da textura do personagem e fica a frente de toda a moldura;
`CharBack` usa as linhas 1440..1914, logo acima do papel e atras da barra inferior (a base reta do
personagem some atras da barra e nao abre fresta quando a carta inclina). Os UV dos planos ja
estao certos: basta pôr a textura da face no material.

## Arquitetura

### `scenes/cards/card_3d.tscn` + `scripts/ui/cards/card_3d.gd` (class_name `Card3D`, Node3D)

- Instancia `card_3d.glb`. `Frame`: `ORMMaterial3D` com as 3 texturas, iluminado. `Paper`,
  `CharBack`, `CharFront`: material unshaded (preserva a pintura) com a textura da face, alpha
  scissor ou blend no personagem, sem cull.
- Shader espacial (`scripts/ui/cards/card_3d_fx.gdshader`, como next_pass ou embutido) com
  **shine** (faixa diagonal que segue o tilt; mesma formula de `card_juice.gdshader`) e **holo**
  (foil arco-iris; mesma formula), forca total na moldura e `inner_strength` 0,3 no papel e no
  personagem. A mascara agora e a propria geometria.
- API: `set_face(face: String)`, `set_tilt(x_deg: float, y_deg: float)` (rotacao real do no),
  `set_shine(v: float)`, `set_holo(v: float, phase: float)`,
  `set_sway(amount_deg: float, phase: float, speed: float)`,
  `flip_to(face: String, seconds: float) -> Signal` (giro real em Y: 0 a 90 graus, troca a face,
  90 a 0; o sinal dispara no fim).

### `scripts/ui/cards/card_render_3d.gd` (class_name `CardRender3D`, autoload `CardRender3D`)

SubViewports com `own_world_3d`, `transparent_bg`, MSAA 4x, camera em perspectiva (FOV inicial 30,
carta inteira com as pontas enquadrada no viewport quadrado, mesma area util do PNG achatado para
nao mudar o tamanho aparente das cartas) e luz: `DirectionalLight3D` de cima a esquerda + ambiente,
ajustados para o repouso ficar o mais proximo possivel do achatado `card_<face>.png`.

- `static_texture(face: String) -> Texture2D`: render em repouso a 512 px, copiado uma vez para
  `ImageTexture` **com mipmaps**, cacheado por face. Enquanto nao esta pronto, ou sem renderer
  (headless dos testes), devolve o PNG achatado. Sinal `static_ready(face: String)`.
  Pre-aquecer as 16 faces na tela de loading (`scripts/ui/loading_screen.gd`).
- `acquire_live(face: String, px: Vector2i) -> CardLiveView` e `release_live(view)`: viewport vivo
  (UPDATE_ALWAYS) com um `Card3D`; `view.texture` (ViewportTexture) e os mesmos setters do Card3D.
  Pool com teto 12, tamanhos em buckets de 64 px ate 512.
- `shared_live(face: String, px: Vector2i) -> CardLiveView`: um viewport vivo por face, para o
  giroscopio (todas as cartas do tabuleiro inclinam igual).

### Telas

- `UiHelpers.card_texture(type)` devolve `CardRender3D.static_texture(type)`;
  `CardBackArt.back_texture()` e `joker_texture()` idem (faces back e joker). Memoria, Colecao,
  mapa, Como Jogar e revelacao passam a mostrar o render 3D. `UiHelpers.shadow_texture` continua
  com o PNG achatado (nunca `get_image` em ViewportTexture).
- LevelScreen: hover/tilt (`_juice_begin`/`_juice_update`/`_juice_end_now`) troca a arte por um
  live e move `set_tilt`/`set_shine` com as mesmas constantes `JUICE_*`; Clearing Zone
  (`_apply_zone_juice`/`_sync_zone_juice`) usa live com `set_sway(ZONE_SWAY_DEG, ...)` e
  `set_holo(ZONE_HOLO, ...)`; giroscopio (`_ensure_gyro_card_material`/`_update_gyro_card_material`)
  usa `shared_live` por face; flips de revelacao (`scale:x` perto das linhas 4834 e 4882) e
  `_flip_power_ghost` usam `flip_to` com os mesmos tempos. Dim de profundidade, Coringa camaleao e
  veladas seguem sobre a textura. `card_juice.gdshader` fica como fallback sem `CardRender3D`.
- Memoria: flips com `flip_to`.

### Performance (Note9, gl_compatibility)

Estaticas custam zero por frame. Lives: hover 1 + zona ate 7 + giroscopio ate 16 faces. Viewports
vivos so existem enquanto animam. Medir FPS e draw calls no PC (monitor de performance) e
reportar.

## Divisao

- **Granito**: `Card3D`, `card_3d.tscn`, materiais, shader fx, `CardRender3D` (autoload, estatico,
  live, pool, pre-aquecimento no loading), `UiHelpers.card_texture` e `CardBackArt`.
- **Brasa**: LevelScreen (hover, zona, giroscopio, flips, camaleao, veladas), programando contra a
  API acima.
- **Onix**: imports (glb; texturas da moldura com mipmaps e VRAM comprimida; layers com mipmaps e
  `size_limit` 512), Memoria (flip 3D), conferencia de Colecao, mapa, Como Jogar, revelacao; testes
  `tests/test_card_render_3d.gd` registrado no runner (16 faces com bg/char/achatado; fallback em
  headless; Card3D instancia e expoe a API; shader compila).

## Entrega

Capturas em `docs/qa/card-3d/` a 1920x1080 e 1080x1920: repouso lado a lado com o achatado, hover
com tilt forte, Clearing Zone com foil, flip no meio do giro, verso, Memoria. Entregar e parar: sem
bateria completa ate o Orquestrador aprovar.

## Decisoes tomadas em autonomia (para revisao do usuario)

1. Estatico = render 3D real em repouso, copiado para textura com mipmaps (custo zero por frame);
   viewport vivo so quando a carta se move. Visualmente identico a render continuo.
2. Papel e personagem sem iluminacao (preservam a pintura); a moldura e iluminada de verdade.
3. Sombra da carta segue 2D (silhueta do achatado).
4. Verso: emblema e flores-de-lis do verso original, veludo novo gerado no ComfyUI e recolorido com a
   paleta do original, halo dourado seguindo o contorno do emblema.
5. Primeira tentativa (camadas 2D) guardada em `art_src/3d/split/patch_2d/` e revertida.
