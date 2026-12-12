---
name: criar-lab
description: Como criar um novo lab prático com README conceitual, passo a passo, dry-run de validação sem custo e troubleshooting.
---

# Skill: criar um novo lab

Use esta skill quando o instrutor pedir um novo lab prático. Siga as regras de
`.kiro/steering/labs.md` e `.kiro/steering/didatica.md`.

## Estrutura a criar

```
disciplinas/<disciplina>/labs/lab-NN-nome/
  README.md
  passo-a-passo.md
  dry-run.sh
  troubleshooting.md
```

## README.md (modelo)

Seções, nesta ordem:

1. **Por que estamos fazendo isso** — a dor de negócio / conceito.
2. **O que você aprende aqui** — objetivos de aprendizado.
3. **Pré-requisitos** — conta/perfil AWS, região, tipo de usuário, serviços.
4. **Custo estimado** — em destaque se houver custo.
5. **Tempo estimado** — o timebox.
6. **Resultado esperado** — o que o aluno deve conseguir ao fim.
7. **Ponto de parada seguro** — onde parar se o tempo acabar.
8. **Limpeza** — como remover recursos para não gerar cobrança.
9. **O que isso prova** — amarração de volta ao conceito do slide.

## dry-run.sh (modelo)

- `#!/usr/bin/env bash` + `set -euo pipefail`.
- Só chamadas somente-leitura (`sts get-caller-identity`, `list*`, `describe*`,
  `get*`). Nunca `create`/`run`/`put` que gere custo.
- Checar: CLI instalada, credencial válida, região esperada, usuário IAM (se o
  lab exigir), permissões/quotas relevantes.
- Imprimir ✅/❌ por checagem e sair !=0 se faltar algo.
- Qualquer teste que crie recurso pago fica atrás de uma flag `--provision`
  desligada por padrão.

## passo-a-passo.md

- Cada etapa importante tem um "porquê" curto (regra da didática).
- Comandos AWS CLI de preferência (reproduzível), com alternativa no console
  quando fizer sentido.

## troubleshooting.md

- Erros comuns e correção: quota insuficiente, região errada, usuário root,
  permissão negada, serviço indisponível na região. Inclua o que fazer se o
  serviço estiver fora do ar (plano B), aprendizado do incidente da AWS/GPU.

## Antes de commitar

Rode o **checklist de consistência** de `.kiro/steering/didatica.md`: o lab usa
os mesmos nomes de serviços dos slides, o slide da prática aponta para ele e o
`dry-run.sh` passa.

## Dados do lab

Use sempre dados do repositório `obernardocosta/data` (regra em
`.kiro/steering/labs.md`). Se o lab precisa de dataset novo, adicione-o lá
primeiro e use a URL raw de `main` no passo a passo e no `dry-run.sh`.

## Formato do passo a passo

Siga "Formato do passo a passo: console primeiro, script recolhido" em
`.kiro/steering/labs.md`: instruções de console visíveis, script AWS CLI em
`<details>`, slide de demo ao vivo descrevendo o que o instrutor fará, e seção
final com link para abrir issue.

## Teste real e lab de integração

Antes de commitar, extraia os blocos do `passo-a-passo.md`, rode-os numa conta de
teste e faça a Limpeza (ver `labs.md`). Lab que junta serviços já vistos usa um
passo 0 de preparação por script e deixa o aluno só ligar as peças. Em ARNs use
`${VAR}`; em `sed -i` use `-i.bak`.

## Print do resultado em montagem visual

Se o aluno monta algo no console visualmente, coloque um print do resultado
esperado (`labs/lab-NN-nome/img/`) antes das instruções do passo. Ver `labs.md`.

## Referências internas clicáveis

Se uma tabela de passos aponta para blocos de texto mais abaixo, use link com
âncora (`<a id>`) e um "↑ voltar para a tabela" depois de cada bloco. Ver `labs.md`.

## Opções excludentes no console

Tabela com todas as opções da tela, "sim/não" e qual vem por padrão. Ver `labs.md`.

## Independência entre labs

O lab cria todo recurso de que depende (ex.: `GlueCrawlerLabRole` com `get-role || create-role`), mesmo que outro lab já o crie. Nunca escreva "reutilize do Lab NN" sem o passo de criação. Ver `labs.md`.

## SQL no Athena

Um comando por bloco ```sql, numerado e nomeado, com o aviso "rode uma por vez". Ver `labs.md`.

## Lab de serviço baseado em notebook (ex.: SageMaker)

- O notebook (`.ipynb`) fica versionado em `labs/<lab>/notebook/`, com link
  clicável no passo a passo e no slide; o aluno nunca digita código do zero.
  Caminho principal: no JupyterLab, **File > Open from URL…** com a URL raw do
  GitHub (abre e já salva); upload do arquivo baixado é o plano B.
- O passo a passo traz a **saída esperada de cada célula** (do teste real) e o
  tempo medido de cada espera de máquina.
- Cada etapa do lab é uma célula (ou grupo) nomeada no notebook e na tabela de
  etapas do passo a passo (dados → treino → inferência → limpeza).
- O **tipo de problema** (classificação, regressão…) e a pergunta de negócio
  ficam explícitos no README, no slide do lab e no trabalho final.
- Prefira `boto3` + `pandas` ao SDK do serviço quando o SDK muda de versão com
  frequência; a última célula limpa tudo que custa por hora.

## Recurso reaproveitado em outro lab

- Antes de escrever a Limpeza, pergunte: algum lab seguinte usa este recurso?
  Se sim, divida em "Ao terminar a aula" e "Limpeza geral (depois da aula X)",
  com aviso **Não apague** no topo, no passo a passo e no slide de fechamento.
- No lab que reaproveita: tabela "recurso | criado em | como conferir" e um
  `<details>` "Apagou antes da hora?" com script idempotente que recria só o
  que falta (sem recriar o que cobra por hora, se der para evitar).
