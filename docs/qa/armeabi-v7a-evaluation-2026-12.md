# W3.8 — Avaliar armeabi-v7a (32 bits): custo em APK × alcance

Autora: Forja (Build & Performance), 08/12/2026. **Só recomendação. Nada foi implementado nem muda no preset sem aprovação do usuário.**

## Situação atual
- Preset Android (`export_presets.cfg`): `architectures/arm64-v8a=true`; `armeabi-v7a`, `x86` e `x86_64` desligados.
- O APK do tronco (165,8 MB) carrega `lib/arm64-v8a/libgodot_android.so` (76,2 MB, build de debug) + `libc++_shared.so` (1,4 MB), guardados sem compressão dentro do APK.

## Custo medido (templates do Godot 4.7 instalados na máquina, `android_debug.apk` / `android_release.apk`)

| Template | arm64-v8a (MB) | armeabi-v7a (MB) | Custo extra de incluir v7a |
|---|---:|---:|---:|
| Debug, descomprimido | 76,2 + 1,4 | 82,5 + 1,0 | **+83,4 MB no APK** (as libs ficam sem compressão) |
| Release, descomprimido | 71,1 + 1,4 | 74,9 + 1,0 | **+75,9 MB no APK** |
| Release, comprimido (download pela Play Store, AAB com split por ABI) | 24,0 + 0,5 | 25,5 + 0,4 | **~+26 MB** só para quem baixar 32 bits; o aparelho de 64 bits não paga nada |

- Um APK único com as duas ABIs (o que o export atual gera) passaria de ~166 MB para **~242 MB (debug) / ~236 MB (release)**. Seria quase o dobro da biblioteca nativa para atender um grupo pequeno.
- Fora do APK: um segundo conjunto de `.import`/PCK não existe (as texturas ETC2/ASTC são as mesmas para as duas ABIs). O custo é só a lib nativa.
- Memória: 32 bits limita o espaço de endereço (~3 GB utilizáveis, menos na prática) e dispensa o ganho de ASTC/NEON de 64 bits; com o consumo atual do jogo (~330 MB PSS após W3.1) o limite de endereço não é problema, mas aparelhos de 1–2 GB de RAM que costumam ser só 32 bits teriam pouca folga (alvo de PSS ≤ 300 MB ainda é alto para eles).

## Alcance (estimativa, NÃO medida aqui)
- A Google Play exige 64 bits desde 2019 e os SoCs vendidos desde ~2017 têm núcleos de 64 bits. O que sobra de 32 bits puro são aparelhos Android Go de entrada, antigos ou com sistema 32-bit em hardware 64-bit. A fatia de usuários ativos nesse grupo é pequena (ordem de 1 a poucos por cento; não verifiquei com dados de distribuição atualizados — confirmar no console da Play antes de decidir).
- O Note9 (SM-N9600) e o público-alvo do relatório de QA são 64 bits. Nenhum item do relatório pede 32 bits.

## Recomendação
**Não incluir armeabi-v7a agora.** Motivos: (1) custo de +76 a +83 MB por APK universal; (2) alcance marginal e provavelmente nos aparelhos que menos aguentam o jogo (RAM baixa e GPU fraca); (3) o foco do ciclo é reduzir peso e memória, e incluir v7a vai na direção contrária; (4) mais uma ABI para testar sem aparelho 32 bits disponível.

Se mais tarde o alcance justificar:
1. Distribuir como **AAB com split por ABI** na Play Store (o usuário de 64 bits continua baixando só a lib arm64; o custo de ~26 MB vai só a quem usa 32 bits).
2. Ligar `architectures/armeabi-v7a=true` no preset Android, exportar e testar num aparelho 32 bits real (ou emulador ARM 32 bits) com as texturas comprimidas e os 3 s de carga atuais.
3. Rever a meta de memória para esse perfil de aparelho antes de prometer suporte.

Decisão pendente do usuário: aprovar (ligar a ABI) ou manter arm64 apenas (recomendado).
