# C# no projeto: manter o editor .NET ou trocar o MCP?

Status: recomendação (2026-12). Nada foi removido do projeto.

## Situação encontrada

- O jogo é 100% GDScript: **nenhum `.cs` versionado** (`git ls-files | grep .cs` = 0).
- `project.godot` (versionado) declara a feature `"C#"` e a seção `[dotnet] project/assembly_name`, e habilita o plugin `res://addons/godot_mcp/plugin.cfg`.
- Esse plugin (Godot-MCP, Ivan Murzak, 230 arquivos `.cs`) é escrito em C#: **só carrega no editor .NET** (`Godot/Godot_v4.7-stable_mono_win64`). `addons/`, `CartitasInfinity.csproj` e `CartitasInfinity.sln` estão no `.gitignore` (arquivos locais, gerados pelo editor .NET).
- Consequência em quem **não** usa o editor .NET (CI Linux, `Godot_v4.7-stable_win64_console.exe`, export): a feature `C#` e o `[dotnet]` são ignorados sem erro; o plugin ausente vira, no máximo, um aviso de "plugin não encontrado" no editor. CI, testes headless e `export_demo.sh` rodam normalmente com o binário padrão (confirmado: toda a bateria roda com o console padrão).
- O export já exclui `addons/*`, `*.cs`, `*.csproj`, `*.sln` (`export_presets.cfg`), então o jogo exportado não carrega nada de C#.

## Opções

| Opção | Custo | Risco |
|---|---|---|
| **A. Manter o editor .NET só para dev local (recomendada)** | zero | O editor .NET é maior (~+100 MB) e pede o SDK .NET para compilar o plugin; a feature `C#` continua em `project.godot`. |
| B. Trocar por um MCP em GDScript/externo (ex.: addon puro GDScript ou servidor que fale com o editor via TCP) | migrar as ferramentas usadas (`rql-*`, `screenshot-*`, `script-*`, `runtime-errors-get`) e retestar o fluxo dos agentes | Perde o conjunto de ferramentas atual; esforço sem ganho para o jogo. |
| C. Remover `C#`/`[dotnet]` de `project.godot` | trivial | **Quebra o plugin**: o editor .NET deixa de gerar/compilar o assembly (`CartitasInfinity`) que o Godot-MCP precisa. Só faça junto com a opção B. |

## Recomendação

1. **Manter A**: use o editor .NET apenas na máquina de desenvolvimento (onde o MCP é necessário) e o binário padrão para CI, testes headless e export. Nada a mudar no repositório.
2. Não remover `C#`/`[dotnet]` de `project.godot` enquanto o plugin for usado (opção C isolada quebra o MCP).
3. Só considerar B se o editor .NET passar a atrapalhar (tamanho, SDK, cold start) ou se o plugin ficar sem manutenção; nesse caso migre primeiro e depois remova `C#`/`[dotnet]` e `addons/godot_mcp` de uma vez.
4. Manter `addons/`, `*.csproj` e `*.sln` no `.gitignore`, para o repositório não depender de .NET.
