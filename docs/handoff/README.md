# Passagem de bastão dos agentes (troca para Sonnet 5.5)

Quando um agente entrega uma fatia, ele escreve `docs/handoff/<Nome>.md` antes de ser trocado. O agente novo começa do zero, só com o papel e este arquivo. Por isso, escreva o que ele não teria como descobrir sozinho.

## Modelo
```
# Handoff — <Nome> (<papel>) — <data e hora>

## Estado
- Itens do plano concluídos e aprovados pela Lupa (ID, review em docs/qa/...).
- Item em andamento: onde parou e o que falta (passos concretos).
- Próximos itens da fila, na ordem.

## Arquivos
- Arquivos que você editou e que ainda não foram commitados (caminho + o que mudou).
- Arquivos compartilhados e quem mais mexe neles.

## Combinados com o time
- Acordos com outros agentes (nomes de chaves, APIs, campos de save, quem faz o quê).

## Armadilhas
- O que deu errado e como evitar (testes que oscilam, sondas, comandos, gotchas do Godot).

## Comandos úteis
- Como rodar os seus testes e capturas.
```
