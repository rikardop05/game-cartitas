# Revisão W1.1–W1.3 — Pausa, voltar do Android, auto-pausa (Ponte) — Lupa, QA — 08/12/2026

Capturas: `docs/visual-reference/fluxo_input_w11_w13/` (68). Parte no aparelho: **pendente**, à espera do APK com estas mudanças. Agora (07:21) o Note9 está com o APK de teste do W3.1 (worktree da Forja), não com o tronco.

**Veredito visual: APROVADO, com 1 bloqueio de merge (chave crua `tut-skip`), 1 pedido de asset já listado e 2 nits.**

| Item | Resultado | Evidência |
|---|---|---|
| HUD: botão Pausa no lugar da engrenagem | OK. Mesmo tamanho e mesma moldura redonda da engrenagem antiga, na mesma posição, em retrato e paisagem. O diff com o antes se limita ao ícone e às partículas | `before/after_hud_*` |
| Painel da pausa | OK. Arte do painel de Configurações, título "Pausa"/"Paused", 4 linhas Continuar/Reiniciar/Opções/Sair e X. Cabe em 360x640, 360x800, 640x360 e 740x360 | `after_pause_*` |
| Confirmação em 2 toques | OK. "Toque de novo para reiniciar", "Toque de novo para sair" e "Tap again to restart" cabem na placa (fonte um pouco menor, com margem até as gemas) | `after_pause_restart_confirm_*`, `after_pause_leave_confirm_*` |
| Opções a partir da pausa | OK. O painel de Configurações abre por cima, igual ao do Level (com Ajuda e Som) | `after_pause_options_*` |
| Aviso de saída no menu raiz | OK. Toast centralizado, legível e acima da placa em retrato | `after_menu_exit_warning_*` |

## Bloqueia o merge
- **`after_pause_tutorial_*`: a linha mostra a chave crua "tut-skip".** É a chave do Localizer da Trinca, que ainda não entrou. Texto cru não pode ir para o jogador. Opções: entrar junto com a chave da Trinca, ou esconder a linha até ela existir.

## Pedido de asset (já listado pelo Ponte)
- A placa de título da pausa usa `settings_header.png`, que tem a engrenagem desenhada. Fica uma engrenagem ao lado de "Pausa". Falta uma placa de título neutra no pack. Aceito até a arte chegar.

## Nits
1. Texto do aviso de saída: PT "Toque de novo para sair do jogo" × EN "Press back again to exit". O gatilho é o voltar do Android, então o PT deveria falar do voltar (ex.: "Pressione voltar de novo para sair"), ou os dois deveriam usar o mesmo verbo.
2. 640x360: o toast "Press back again to exit" encosta no canto inferior direito da placa do menu (sobreposição de ~15 px na moldura). Subir o toast ou alinhar com a base da placa.

## Roteiro no Note9 (pendente: precisa de APK do tronco com W1.1–W1.3)
Voltar no Level abre a pausa · voltar com a pausa aberta fecha · home e retorno: a pausa continua aberta e o relógio parado · voltar no mapa leva ao menu · voltar na Coleção fecha o detalhe e depois volta · voltar no menu raiz 2x fecha o app (o 1º mostra o aviso) · voltar na tela de fim = Sair (mapa) · voltar na Carta de Herói pula a animação.

## Reenvio (07:32–07:33) — visual APROVADO, sem bloqueio
- `after_pause_tutorial_*`: a linha mostra "Pular tutorial"/"Skip tutorial" nos 4 tamanhos. **Bloqueio resolvido.**
- Nit 1: PT "Aperte voltar de novo para sair", coerente com o EN. **OK.**
- Nit 2: em 640x360 o aviso fica centralizado no espaço livre à direita da placa, sem encostar nela. Em retrato continua centralizado abaixo da placa. **OK.**
- Pendente: só o roteiro no Note9, que precisa do APK do tronco com W1.1–W1.3.
