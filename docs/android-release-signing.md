# Assinatura de release do Android (W3.4)

O APK de hoje é assinado com a chave **debug** do Android SDK. Ela serve para testar, mas não para distribuir: uma loja exige que todas as atualizações venham **da mesma chave de release**. Se essa chave for perdida, o app não pode mais ser atualizado com o mesmo `package/unique_name` (`com.cartitas.clawandcrown`).

## Regras

- A keystore (`.jks`) fica **fora do repositório**, por exemplo em `%USERPROFILE%\keys\clawandcrown-release.jks`. O script recusa uma keystore dentro do projeto.
- A senha **nunca** vai para arquivo versionado: nem `export_presets.cfg`, nem `.godot/export_credentials.cfg`, nem script. Ela entra por variável de ambiente na hora do export.
- Guarde **duas cópias de backup** da keystore e da senha em lugares diferentes (gerenciador de senhas + mídia offline).
- Só o dono do projeto gera a chave. Agentes não criam keystore.

## 1. Criar a chave (uma vez só, feita pelo usuário)

Com o JDK instalado (`keytool` vem com ele, ex.: `C:\Program Files\Microsoft\jdk-17...\bin\keytool.exe`):

```bash
keytool -genkeypair -v \
  -keystore "$USERPROFILE/keys/clawandcrown-release.jks" \
  -alias clawandcrown \
  -keyalg RSA -keysize 4096 -validity 10000
```

O `keytool` pede a senha e os dados do certificado (nome, organização, país). Use a **mesma senha** para a keystore e para a chave: o export do Godot usa uma senha só.

## 2. Variáveis de ambiente

Defina as três variáveis só na sessão do terminal em que for exportar. Não grave a senha no `.bashrc`. O `read -s` lê a senha sem mostrar na tela e sem deixar no histórico:

```bash
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$USERPROFILE/keys/clawandcrown-release.jks"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="clawandcrown"
read -s -p "Senha da keystore: " GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD; echo
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
```

O Godot 4 lê essas três variáveis direto no `--export-release`. Por isso o preset `Android` não guarda caminho nem senha.

## 3. Exportar e verificar

```bash
bash tools/export_android_release.sh            # gera build/android/ClawAndCrown-release.apk
```

O script:
1. confere as três variáveis e se a keystore existe fora do repositório;
2. exporta o preset `Android` em modo release;
3. roda `apksigner verify --verbose --print-certs` (do `Android/Sdk/build-tools`);
4. **falha** se a assinatura não verificar ou se o certificado ainda for o `CN=Android Debug`.

Critério de aceite do W3.4: a saída mostra `Verified using v2 scheme (APK Signature Scheme v2): true` (ou v3) e o DN do certificado de release.

Atenção: o exportador Android do Godot consulta o `adb`. Não rode o export enquanto outra pessoa ou agente estiver usando um aparelho por adb.

## 4. A cada versão publicada

- A versão visível vem de `application/config/version` no `project.godot` (fonte única, W3.3).
- Antes de cada envio para a loja, **aumente `version/code`** no preset `Android` (`export_presets.cfg`). A loja recusa um `versionCode` repetido.

## 5. Instalar por cima do build debug

Um APK assinado com a chave de release **não instala por cima** do APK atual, assinado com a chave debug (o Android recusa uma assinatura diferente). Na primeira vez é preciso rodar `adb uninstall com.cartitas.clawandcrown`, **o que apaga o save do aparelho**. Os APKs de hoje são exportados em modo release (não depuráveis), então `adb shell run-as` não consegue copiar o save. Num aparelho de teste, aceite começar do zero.
