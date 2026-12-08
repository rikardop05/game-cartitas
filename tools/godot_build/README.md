# Slim Godot export template (Windows x86_64, release)

Template oficial 4.7 `windows_release_x86_64.exe` = 109 MB. Este build desliga 3D, Vulkan/D3D12, XR, rede,
navegacao, formatos de imagem/modelo nao usados etc. Jogo: 2D, GDScript, `gl_compatibility`.

## Pre-requisitos
- Visual Studio 2022 (Community, MSVC 14.3x) + Windows SDK
- Python 3.14 + `pip install scons --user`
- Fonte: `git clone --depth 1 -b 4.7-stable https://github.com/godotengine/godot E:/godot-src`

## Comando exato
```
python tools/godot_build/build.py E:/godot-src
```
`build.py` le `custom.py` e repassa cada opcao como `chave=valor` ao scons (equivale a
`python -m SCons -j8 target=template_release platform=windows production=yes optimize=size lto=full disable_3d=yes vulkan=no d3d12=no ... module_*_enabled=no`).
(Nota: `profile=custom.py` nao e aplicado antes dos checks de plataforma, ex. d3d12, por isso passamos via CLI.)

Saida: `E:/godot-src/bin/godot.windows.template_release.x86_64.exe`.

## Uso
No preset "Windows Desktop (Slim)" de `export_presets.cfg`, `custom_template/release` aponta para o exe acima.
O preset "Windows Desktop" original nao e alterado.

## Tempo estimado
~30-60 min numa maquina de 16 threads (lto=full domina o final). Valor real medido: ver secao "Resultado".

## Cuidados
- Se adicionar audio .ogg, fontes, JPG/WebP/TGA, regex, zip, rede etc., reative o modulo correspondente em `custom.py`
  (vorbis/ogg/jpg/webp/regex/freetype/svg/noise/mp3/godot_physics_2d seguem ligados).
- `text_server_fb` (sem HarfBuzz): sem shaping complexo (arabe/indico); latim/PT-BR ok.
- Template precisa ser a mesma versao do editor (4.7-stable).
