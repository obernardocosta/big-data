---
layout: section
class: capa
routeAlias: aula-3
---

# Aula 3 — Processamento de dados

Spark serverless com AWS Glue Job

<!--
Aula 3 da GDBD. Origem: slides 92-105 do deck Google Slides.
Narrativa: problema (transformar dados) -> opções de processamento na AWS ->
Spark (open source) -> AWS Glue Job (Spark serverless) -> DPU/preço ->
quando NÃO usar Spark -> prática -> fechamento. Ver .kiro/steering/didatica.md.

PONTUALIDADE: primeiros 30 min para dúvidas / terminar os Labs 03 e 04,
enquanto os alunos chegam. Conteúdo novo começa depois. Ver plano-de-aula.md.
-->

---

## Primeiros 30 minutos

Enquanto a turma chega:

- Dúvidas da Aula 2 (Athena, particionamento)?
- Quem não terminou os **Labs 03 / 04** aproveita agora.
- Confirme que todos conseguiram comparar o **"Data scanned"** com e sem
  filtro de partição — é a ponte para a aula de hoje.

<!-- Não avance antes dos 30 min. Trata o feedback de atrasos. -->

---

## Onde paramos

Até agora **catalogamos** (Aula 1) e **consultamos** (Aula 2) dados que já
estavam no formato certo. Mas dado cru raramente chega pronto:

- Colunas demais, nomes ruins, tipos errados.
- Formato pesado para consulta (CSV/JSON linha a linha).
- Vários arquivos que precisam ser juntados, limpos, reduzidos.

### Falta uma etapa: **transformar** o dado (ETL).

---

## O que você vai levar da Aula 3

Ao final, você será capaz de:

- Escolher entre **Lambda, Fargate, Glue e EMR** para processar dados.
- Relacionar **Apache Spark → AWS Glue Job** (Spark serverless) e a cobrança por **DPU**.
- Transformar CSV cru em **Parquet** e provar que a consulta fica mais barata.
- Saber **quando não** usar Spark (tarefa curta → Lambda).

---

## Roteiro de hoje (sábado · 8h–13h · ~5h)

<div class="text-sm">

Aula longa, mais voltada a **prática**. Janela boa para conduzir o lab com calma.

| Tempo | Bloco |
|---|---|
| 0:00–0:30 | Chegada: dúvidas / terminar Labs 03–04 |
| 0:30–1:15 | O problema do ETL + opções de processamento na AWS |
| 1:15–1:55 | Apache Spark → AWS Glue Job; DPU e preço |
| 1:55–2:10 | **Intervalo** |
| 2:10–3:40 | **Lab 05** — Spark serverless (Glue Job): 5 min de demo + 45 de prática, com folga |
| 3:40–4:10 | Quando **não** usar Spark (Lambda); discussão |
| 4:10–5:00 | Aprofundamento guiado (ver abaixo) + fechamento |

</div>

<!--
**Usando a folga do sábado (5h):** esta janela absorve o que transbordou da
Aula 2 — comece conferindo a **comparação de "Data scanned"** do Lab 04 (com/
sem partição). No aprofundamento (4:10–5:00), compare **CSV vs Parquet** no
Athena medindo o scan do arquivo que o Lab 05 gerou — amarra particionamento
(Aula 2) + formato colunar (Aula 3). É aprofundar, não encher tempo.
 Sábado tem 5h: use para consolidar Athena+Parquet e discutir trade-offs. -->

---

## Estudo de caso

Temos os jogos da Premier League (2024/25) em CSV, com várias colunas. O
negócio quer um dataset **enxuto e rápido de consultar**:

- Manter só `Date, HomeTeam, AwayTeam, FTHG, FTAG`.
- Salvar em **Parquet com compressão gzip** (colunar, leve, barato de escanear).
- E então responder: quantos jogos por ano? Qual mês teve mais/menos jogos?

### Como rodar essa transformação de forma distribuída e escalável?

---

## O problema central

Transformar grandes volumes não cabe numa única máquina nem num script simples.
Precisamos de **processamento distribuído** — e, de preferência, sem administrar
cluster.

```mermaid {scale: 0.74}
flowchart LR
  R[(Dados crus<br/>CSV/JSON no S3)] --> T[Transformação<br/>limpar / reduzir / reformatar]
  T --> P[(Parquet + gzip<br/>no S3)]
  P --> A[Athena consulta<br/>mais rápido e barato]
```

---
layout: section
---

# Opções de processamento na AWS

Do mais simples ao mais pesado

---

## Quatro formas de processar dados

| Serviço | Linguagem/motor | Quando |
|---|---|---|
| **AWS Lambda** | Python | tarefas curtas, event-driven, sem estado pesado |
| **ECS Fargate / EC2** | Python (contêiner) | processo longo, controle do ambiente |
| **AWS Glue** | **Spark** | ETL distribuído serverless |
| **Amazon EMR** | Spark / Hadoop | cluster gerenciado, cargas grandes/contínuas |

Hoje focamos no **AWS Glue** (Spark serverless). EMR vem na próxima aula.

---
layout: section
---

# Mundo open source

Apache Spark

---

## Apache Spark

- Motor de **processamento distribuído** em memória, padrão de mercado para ETL
  e análise de grandes volumes.
- Divide o trabalho entre vários executores que processam partições dos dados em
  paralelo.
- APIs em Scala, Java, **Python (PySpark)** e SQL.

No mundo open source, você sobe e administra o cluster Spark (Hadoop/YARN,
dimensionamento, resiliência). É poderoso, mas o **TCO** é alto — o mesmo gancho
da Aula 1.

---
layout: section
---

# Trazendo para a AWS

AWS Glue Job

---

## AWS Glue — Spark serverless

- É como um **AWS Lambda para Spark**: você entrega o job, a AWS roda.
- **Pay as you go** — sem cluster ligado parado.
- Escreve jobs em **PySpark/Scala** ou gera por **interface visual (low-code)**.
- Mesmo serviço que hospeda o **Data Catalog** e o **Crawler** das aulas anteriores.

<!--
Amarre: o Glue já apareceu como catálogo (Aula 1). Aqui é a face de
processamento do mesmo serviço. Reduz carga cognitiva.
-->

---

## Unidade de cobrança: DPU

Glue cobra por **DPU** (Data Processing Unit):

- 1 DPU ≈ **4 vCPU e 16 GB** de memória.
- Mínimo **2 DPU**, máximo **100 DPU**, padrão **5 DPU**.
- Você paga por **DPU-hora** enquanto o job roda.

---

## Preço na prática

Exemplo: um job de **15 minutos** usando **6 DPUs**.

```text
6 DPUs  ×  1/4 de hora  ×  US$ 0,44/DPU-hora  ≈  US$ 0,66
```

Pouco mais de **meio dólar** por uma transformação pesada e distribuída — sem
subir nem manter cluster nenhum.

<div class="text-sm opacity-70 mt-6">

Tabela de preços: [AWS Glue Pricing](https://aws.amazon.com/glue/pricing/)

</div>

---
layout: center
---

## O Glue com Spark é ideal para **todo** processamento na AWS?

Nem sempre. Spark tem custo de inicialização e brilha no distribuído — mas nem
toda carga precisa disso.

---

## Nem tudo precisa de Spark

- Caso real: **Nielsen processa 55 TB por dia com AWS Lambda** — sem Spark.
- Para tarefas curtas, event-driven e paralelizáveis em pedaços pequenos, o
  Lambda pode ser **mais simples e mais barato**.
- Regra prática:
  - Transformação distribuída, joins grandes, muitos GB/TB por job → **Glue/Spark**.
  - Pedaços pequenos, por evento, sem estado pesado → **Lambda**.

<div class="text-right text-lg mt-6 opacity-80">

▶ Veja o vídeo da Nielsen na próxima página <carbon-arrow-right class="inline" />

</div>

<!--
A lição é escolher a ferramenta pelo formato da carga, não por moda. Isso
conecta de volta à tabela das "quatro formas de processar".
-->

---
routeAlias: nielsen
---

## Caso real: Nielsen e os 55 TB por dia

<div class="flex justify-center">
  <Youtube id="Jkx6kVbDpL4" width="640" height="360" />
</div>

<div class="text-sm opacity-70 mt-2 text-center">

Vídeo: [Nielsen: Processing 55TB of Data Per Day with AWS Lambda](https://www.youtube.com/watch?v=Jkx6kVbDpL4) (This is My Architecture, AWS) · Artigo: [AWS Architecture Blog](https://aws.amazon.com/blogs/architecture/nielsen-processing-55tb-of-data-per-day-with-aws-lambda/)

</div>

<!--
Vídeo de ~10 min: dá play aqui no slide (ou abra o link se a rede bloquear o
embed). Pergunta para a turma: o que, na carga da Nielsen, justifica Lambda e
não Spark? (eventos pequenos, paralelizáveis, escala de 1 a 6 TB/h).
-->

---
layout: section
---

# Prática

Lab 05 — Spark serverless com AWS Glue Job

---
routeAlias: lab-5
---

## Prática: Spark serverless

**Problema:** transformar os dados da Premier League (2024/25):

- Manter só `Date, HomeTeam, AwayTeam, FTHG, FTAG`.
- Salvar em **Parquet + gzip**.
- Responder: quantos jogos por ano? Qual mês teve mais/menos jogos (via Athena)?

**Resultado esperado:** executar consultas no Athena sobre o **arquivo
transformado** (Parquet), mais rápido e barato que sobre o CSV cru.

**Tempo:** 50 min (5 min de demo + 45 min de prática)

Dados: [repo `data`](https://github.com/obernardocosta/data/tree/main/football/premier-league/2024-25) (cópia do openfootball, Premier League 2024/25).

Instruções versionadas: [`labs/lab-05-glue-spark/`](https://github.com/obernardocosta/big-data/tree/main/disciplinas/gdbd/labs/lab-05-glue-spark) · achou um problema? [abra uma issue](https://github.com/obernardocosta/big-data/issues/new?template=problema-no-lab.yml&title=%5BGDBD+Lab+05%5D+&labels=lab)

<!--
Ligue ao conceito: Parquet (colunar) + partição reduz o "Data scanned" da
Aula 2. Instrutor: rode o dry-run.sh do lab ANTES da aula.
-->

---

## Demo ao vivo — Lab 05 (instrutor)

<div class="text-sm">

**O que o instrutor vai fazer, passo a passo, no console:**

1. **S3:** abrir o bucket já preparado e mostrar `raw/premier.csv` (CSV cru, jogos reais).
2. **Glue > ETL jobs > Script editor (Spark):** mostrar o código PySpark: lê o CSV, mantém 5 colunas e grava **Parquet + gzip**.
3. **Job details:** conferir `lab05-transforma-premier`, role `GlueCrawlerLabRole`, **Glue 4.0**, **G 1X** e **2 workers** (as 2 DPU).
4. **Run:** executar o job com `--INPUT` (`raw/`) e `--OUTPUT` (`parquet/`) e acompanhar **Runs** até `Succeeded`.
5. **S3:** abrir `parquet/` e comparar o tamanho com o CSV.
6. **Athena:** rodar a mesma consulta em `premier_csv` e `premier_parquet` e comparar o **Data scanned**.

Depois da demo, **você repete no console** seguindo o [passo a passo do Lab 05](https://github.com/obernardocosta/big-data/blob/main/disciplinas/gdbd/labs/lab-05-glue-spark/passo-a-passo.md). Cada passo tem um script **AWS CLI** recolhido, para quem travar ou quiser acelerar.

</div>

<!--
Antes da aula: rodar o dry-run.sh do Lab 05; deixar pronto um bucket com
raw/premier.csv, scripts/transforma.py e a política GlueLabS3Write na role
(passos 1, 2 e 2b, por script) e, de preferência, um job já criado e uma
execução anterior concluída, para a demo não esperar o cold start. Ao fim da
demo, apagar o job, as tabelas e o bucket da demo (ou usar nomes diferentes).
-->

---

## O que você leva da Aula 3

- **Open source → AWS:** Apache Spark → **AWS Glue Job** (Spark serverless).
- Cobrança por **DPU-hora**: ETL distribuído por centavos, sem cluster parado.
- **Escolha a ferramenta pela carga:** Spark para distribuído pesado; Lambda
  para pedaços curtos (Nielsen: 55 TB/dia sem Spark).
- Transformar para **Parquet** fecha o ciclo com a Aula 2: consulta mais barata.

### Próxima aula (Semana 2, terça): **orquestração** — quem dispara esse
### pipeline, na ordem certa, tratando falhas.

<!-- Retome os objetivos do início. Fim da Aula 3. -->
