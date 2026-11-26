# Plano de aula — GDBD

Este plano existe para tratar dois pontos do feedback de turmas anteriores:
**atrasos no início** e **labs que estouravam o tempo**. Por isso cada bloco tem
um *timebox* e todo lab tem um ponto de parada seguro.

## Grade horária real

**6 aulas**, seguindo a **sequência da semana** (terça → quinta → sábado), ao
longo de **2 semanas**:

- **Terça e quinta: 18h30–22h** (~3h30) — teoria **mesclada** com prática.
- **Sábado: 8h–13h** (~5h) — janela longa, **mais voltada a laboratórios**.

| Aula | Dia / horário | Foco | Tema | Labs |
|---|---|---|---|---|
| 1 | Semana 1 · **terça** 18h30–22h | Teoria + prática | Catálogo (Glue Data Catalog) | 01, 02 |
| 2 | Semana 1 · **quinta** 18h30–22h | Teoria + prática | Athena/Presto + particionamento | 03, 04 |
| 3 | Semana 1 · **sábado** 8–13h | **Labs** | Processamento (Glue Job/Spark) | 05 |
| 4 | Semana 2 · **terça** 18h30–22h | Teoria + prática | Orquestração (Airflow/Step Functions) | — |
| 5 | Semana 2 · **quinta** 18h30–22h | Teoria + prática | Amazon EMR | 06 (~US$ 1) |
| 6 | Semana 2 · **sábado** 8–13h | **Labs** | Data Lake (3 camadas) | 07 (final) |

> As aulas acompanham o calendário normal da semana: **terça, quinta e sábado**,
> repetindo na semana seguinte. Os sábados (Aulas 3 e 6) são as janelas longas,
> boas para lab. Ajuste as datas ao calendário real da turma mantendo essa
> cadência.

## Dinâmica por tipo de aula

- **Terça/quinta (3h30):** blocos curtos de teoria + prática. São as janelas
  **mais apertadas** — Aulas 1 e 2 (2 labs cada) e Aula 5 (EMR, caro) são as mais
  densas. Regra: teoria enxuta, **parada segura cedo**, e o que exceder vira
  demonstração ou é retomado no sábado seguinte.
- **Sábado (5h):** janela longa. Além do lab da própria aula (Aula 3 Glue/Spark,
  Aula 6 Data Lake), ela **absorve o que transbordou** da aula anterior e dá
  espaço para **aprofundar**, não para encher tempo.

> **Balanceamento (refactor de tempo):** a carga é desigual por desenho da grade
> — as aulas mais densas caem em terça/quinta (3h30) e os sábados (5h) ficaram
> com as mais leves. A estratégia é **drenar o excesso das noturnas para os
> sábados**: nas 3h30 priorize o essencial com parada segura; nos sábados,
> consolide e aprofunde. Cada roteiro traz sua nota de gestão de tempo.

> **Atenção — Lab 06 (EMR) cai numa quinta (3h30), não no sábado.** Como é o lab
> mais pesado e historicamente problemático (~US$ 1, instâncias que podem não
> subir), rode o `dry-run.sh` **reforçado** na véspera e seja rígido com o ponto
> de parada seguro; se o cluster não subir rápido, vá direto para o plano B
> (demonstração), já que a janela de 3h30 é mais curta.

## Trabalho final

Vale **100% da nota** (os labs não valem nota, são o treino); enunciado em
[`avaliacao/trabalho.md`](../avaliacao/trabalho.md). Individual ou grupo de até 3,
na conta AWS do aluno, entrega em **15 dias corridos após a Aula 6**.

- **Aula 1:** apresente o trabalho (3 min, há um slide) e deixe claro que ele é
  **100% da nota**. Peça aos alunos que decidam individual × grupo até a Aula 2.
- **Aulas 3 e 6 (sábados):** reserve 10 min para dúvidas do trabalho.
- **Aula 6:** feche com o bloco **Trabalho final** (último slide do deck, link
  direto no sumário do site); confirme a data e o canal (Classroom).
- **Contas novas:** o Glue pode estar bloqueado (`Account is denied access`);
  avise que CTAS no Athena é rota aceita.

## Formato dos labs

Cada lab começa com uma **demo ao vivo do instrutor (~5 min)**, depois o aluno
repete **no console** pelo passo a passo, e o **script AWS CLI** (recolhido em cada
passo) fica como atalho. Os timeboxes desta agenda já incluem os 5 min de demo.

## Regras de condução (valem para todas as aulas)

- **Pontualidade.** A aula começa no horário, com tolerância máxima de 10 min.
  Avise isso explicitamente na **Aula 1**.
- **Primeiros 30 min a partir da Aula 2.** No início da Aula 2 em diante, os
  primeiros 30 minutos são para dúvidas e para terminar a atividade da aula
  anterior, enquanto os alunos vão chegando. Isso **não** atrasa conteúdo novo —
  o conteúdo começa depois desse bloco.
- **Respeite o timebox do lab.** Se o tempo estourar, use o *ponto de parada
  seguro* do lab (está no `README.md` de cada lab) e siga em frente. Prefira um
  lab bem conduzido a vários corridos.
- **Dry-run na véspera.** Rode o `dry-run.sh` de cada lab no dia anterior. Ele é
  read-only e não gera custo; é o que evita o ambiente falhar na frente da turma.

## Estrutura padrão de uma aula

Cada tópico segue a narrativa didática do curso:

1. Estudo de caso / problema de negócio
2. Como o mundo open source resolve (Hive, Presto, Airflow, Hadoop…)
3. Trazendo para a AWS (open source → serviço gerenciado)
4. O serviço gerenciado (o que é, como cobra, integrações)
5. Prós e contras / quando usar
6. Prática (lab)
7. Fechamento: "open source → serviço AWS" e dúvidas

## Aula 1 — Catálogo de Dados (Semana 1 · terça, 18h30–22h)

Primeira aula: sem o bloco de 30 min. Janela de ~3h30, teoria + prática.

| Tempo | Bloco |
|---|---|
| 0:00–0:15 | Abertura: apresentação, combinados, **aviso de pontualidade** |
| 0:15–0:45 | Estudo de caso + o problema de "arquivos soltos vs tabelas" |
| 0:45–1:20 | Open source: Hive Metastore → AWS: Glue Data Catalog |
| 1:20–1:45 | O serviço: bancos, tabelas, esquema, cobrança; prós e contras |
| 1:45–2:00 | Intervalo |
| 2:00–2:25 | **Lab 01 — Glue Data Catalog** (timebox 20 min: 5 de demo + 15 de prática) |
| 2:25–2:40 | Gancho: "catalogar à mão não escala" → Crawler |
| 2:40–3:15 | **Lab 02 — Glue Crawler** (timebox 35 min: 5 de demo + 30 de prática) |
| 3:15–3:30 | Fechamento: open source → AWS; dúvidas; o que vem na Aula 2 |

Pontos de parada seguro: Lab 01 após criar e ver a tabela (passo 4); Lab 02
assim que o Crawler criar a tabela (passo 5). O resto vira demonstração.

## Aulas 2–6 (migradas)

A partir da Aula 2, **reserve os primeiros 30 min** para dúvidas / término da
atividade anterior, enquanto os alunos chegam.

| Aula | Dia · horário | Tópico | Labs (timebox, incluindo 5 min de demo ao vivo) |
|---|---|---|---|
| 2 | Sem. 1 · quinta 18h30–22h | Athena/Presto + particionamento | 03 (50 min), 04 (50 min) |
| 3 | Sem. 1 · **sábado 8–13h** | Processamento — Glue Job / Spark serverless | 05 (50 min, custo) |
| 4 | Sem. 2 · terça 18h30–22h | Orquestração — Airflow → MWAA / Step Functions | 08 (45 min, centavos; desafio extra com Glue vale 1 ponto) |
| 5 | Sem. 2 · quinta 18h30–22h | Amazon EMR — Hadoop/Spark gerenciado | 06 (65 min, custo ~US$ 1) |
| 6 | Sem. 2 · **sábado 8–13h** | Data Lake — amarrando tudo (3 camadas) | 07 (65 min, lab final) |

> **Aula 2 (a mais apertada):** com os labs em formato console + demo (50 + 50
> min), a teoria foi enxugada para caber nas 3h30 (ver tabela do slide da aula:
> 0:30–1:15 teoria, Lab 03 1:15–2:05, Lab 04 2:35–3:25). Se um lab estourar, use o
> ponto de parada seguro e termine nos primeiros 30 min da Aula 3.

Nas aulas de **terça/quinta** (3h30), intercale teoria e os labs. Nas de
**sábado** (5h, Aulas 3 e 6), use a janela longa para conduzir o lab por inteiro.

> Nota de preparação: o **Lab 06 (EMR)** foi o que falhou numa turma anterior
> (indisponibilidade de instâncias na região) e cai numa **quinta (3h30)**. Ele tem
> um `dry-run.sh` **reforçado** que checa capacidade/quota de EC2; rode-o na
> véspera e tenha o plano B (trocar tipo/região ou demonstrar) pronto — a janela
> noturna é mais curta, então não insista se o cluster não subir.
