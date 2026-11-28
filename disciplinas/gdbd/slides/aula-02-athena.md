---
layout: section
class: capa
routeAlias: aula-2
---

# Aula 2 — Consultando o catálogo com SQL

Do PrestoDB ao Amazon Athena (e particionamento)

<!--
Aula 2 da GDBD. Origem: slides 61-91 do deck Google Slides.
Narrativa: estudo de caso -> open source (Presto) -> trazendo para AWS ->
serviço gerenciado (Athena) -> prós/contras -> prática -> particionamento.
Ver .kiro/steering/didatica.md.

PONTUALIDADE: a partir desta aula, os primeiros 30 minutos são para dúvidas e
para terminar a atividade da aula anterior (Labs 01/02), enquanto os alunos vão
chegando. O conteúdo novo começa DEPOIS desse bloco. Ver plano-de-aula.md.
-->

---

## Primeiros 30 minutos

Enquanto a turma chega:

- Dúvidas da Aula 1 (catálogo, Glue Data Catalog, Crawler)?
- Quem não terminou os **Labs 01 / 02** aproveita agora.
- Confirme que todos têm uma tabela catalogada no Glue — vamos **consultá-la**
  hoje.

<!--
Este bloco trata o feedback de atrasos: ninguém fica para trás e o conteúdo novo
não começa antes da hora. Não avance os slides seguintes antes dos 30 min.
-->

---

## Onde paramos

Na Aula 1 criamos um **catálogo**: tabelas sobre arquivos no S3, com esquema
versionado, catalogadas manualmente (Lab 01) e automaticamente (Lab 02).

Mas catalogar é só metade do caminho. Falta a pergunta óbvia:

### Como eu de fato **consulto** esses dados?

---

## O que você vai levar da Aula 2

Ao final, você será capaz de:

- Relacionar **PrestoDB → Amazon Athena** (consulta SQL distribuída serverless).
- Rodar SQL sobre o catálogo e **ler o "Data scanned"** (o que você paga).
- Explicar **particionamento** e provar que ele **reduz scan, custo e tempo**.
- Decidir entre **Athena** e **Presto no EMR**.

---

## Roteiro de hoje (quinta · 18h30–22h · ~3h30)

<div class="text-sm">

| Tempo | Bloco |
|---|---|
| 0:00–0:30 | Chegada: dúvidas da Aula 1 / terminar Labs 01–02 |
| 0:30–0:50 | Estudo de caso + PrestoDB (open source) |
| 0:50–1:15 | Amazon Athena: serverless, catálogo, preço por TB |
| 1:15–2:05 | **Lab 03** — queries no Athena (5 min de demo + 45 de prática) |
| 2:05–2:15 | **Intervalo** |
| 2:15–2:35 | Particionamento: por que corta custo e tempo |
| 2:35–3:25 | **Lab 04** — particionamento (5 min de demo + 45 de prática) |
| 3:25–3:30 | Fechamento + o que vem na Aula 3 |

</div>

<!--
**Gestão de tempo (2 labs em 3h30):** priorize o **Lab 03** completo (é o que
prova "SQL serverless sobre o catálogo"). No **Lab 04**, o essencial é criar a
tabela particionada e rodar **uma** consulta com filtro; a **comparação de
"Data scanned" com/sem partição** pode ser demonstração sua se o tempo apertar.
Os 30 min de chegada são reais — comece a teoria só às 0:30.
-->

---

## Estudo de caso

Somos uma empresa de marketing esportivo. Com a tabela catalogada, o negócio
quer **respostas**, não arquivos:

- Quais os times que mais marcam **gols em casa** na Premier League 2024/25?
- Qual foi a **maior goleada** da temporada?
- Quantos **gols por rodada**?
- Quais jogos tiveram **mais gols no total**?

Queremos responder isso com **SQL**, sem subir servidor nenhum.

---

## O problema central

### Como rodar SQL sobre arquivos no S3, de forma distribuída e escalável?

Os dados podem ser grandes demais para uma única máquina. Precisamos de um motor
que **distribua** a consulta por várias máquinas — e, de preferência, sem termos
de administrar essas máquinas.

---
layout: section
---

# Mundo open source

PrestoDB

---

## PrestoDB

> "Presto é um sistema distribuído que roda em um cluster de máquinas. Permite
> análise em grandes volumes de dados e consulta usando SQL ANSI."

- Roda em um **cluster** de máquinas "baratas" trabalhando juntas.
- Análise **distribuída** sobre grandes volumes.
- SQL ANSI — ninguém precisa aprender uma linguagem nova.

<!--
Origem open source: Presto nasceu no Facebook. É o motor de consulta; o catálogo
(Aula 1) continua sendo o Hive Metastore. Um completa o outro.
-->

---

## Arquitetura do PrestoDB

```mermaid {scale: 0.6}
flowchart LR
  Client[Cliente SQL] -->|REST API| Coord[Presto Coordinator]
  Coord -.->|resultado| Client
  Coord -->|planeja e distribui| W1
  Coord --> W2
  Coord --> W3
  subgraph Workers["Workers (trocam dados)"]
    direction TB
    W1[Worker 1] <--> W2[Worker 2] <--> W3[Worker 3]
  end
  W1 --> F[(Fontes de dados<br/>S3 / HDFS)]
  W2 --> F
  W3 --> F
```

- **Coordinator**: planeja a consulta e devolve o resultado ao cliente (1 por cluster).
- **Workers**: executam os pedaços da consulta, leem as fontes e trocam dados entre si.

---

## Coordinator e Workers

**Coordinator**
- Planejamento das consultas; comunicação via REST API.
- Em produção, roda em máquina dedicada.
- 1 Coordinator, 1 ou mais Workers.

**Worker**
- Processa os pedaços da consulta indicados pelo Coordinator.
- Recupera os dados das fontes e troca dados com outros Workers.
- Se registra no Coordinator, à disposição para executar.

---
layout: section
---

# Trazendo para a AWS

Três formas de rodar SQL distribuído

---

## Opção 1 — Presto em EC2 "na mão"

- Subir instâncias EC2 e configurar o Presto você mesmo.
- Custo de AWS baixo, mas **custo de implementação e monitoramento alto**.

### Na prática: não é utilizado.

---

## Opção 2 — Presto dentro do Amazon EMR

- O EMR sobe um cluster com Presto já configurado.
- Custo de AWS médio; implementação e monitoramento médios.

### Algumas empresas usam — veremos EMR em detalhe mais adiante.

---

## Opção 3 — Amazon Athena

- Serviço **totalmente gerenciado**: você não vê servidor nenhum.
- Custo de AWS **apenas pelo que escanear**.
- Custo de implementação e monitoramento **baixo**.
- Preço: **US$ 5 por TB escaneado**.

### É a opção mais utilizada.

<!--
Guarde o "US$ 5 por TB escaneado": é o gancho direto para particionamento no fim
da aula — menos dados escaneados = consulta mais barata E mais rápida.
-->

---
layout: center
---

## PrestoDB → Amazon Athena

O mesmo motor de consulta (Presto/Trino), só que **serverless**.

---

## Amazon Athena

- Serviço de **consulta distribuída em SQL**, serverless, baseado em Presto/Trino.
- Lê direto do **S3** e usa o **Glue Data Catalog** como catálogo (o da Aula 1!).
- Precisa de **dois lugares no S3**:
  - **Bucket de dados** — onde estão os arquivos das tabelas.
  - **Bucket de query results** — onde o Athena grava o resultado das consultas.

```mermaid {scale: 0.72}
flowchart LR
  U[Analista] -->|SQL| A[Amazon Athena]
  GC[Glue Data Catalog] -->|esquema/tabelas| A
  A -->|lê| D[(S3: dados)]
  A -->|grava resultado| R[(S3: query results)]
```

---

## Presto no EMR vs Amazon Athena

| | Presto no EMR | Amazon Athena |
|---|---|---|
| Custo | Fixo (mesmo parado) | Pay as you go |
| Infraestrutura | Você mantém | Zero |
| Subir no ar | Demora mais | Rápido |
| Escala / resiliência | Sua preocupação | Da AWS |
| Consultas longas (>30 min) | Melhor | Pior |
| Vendor lock-in | Menor | Maior |

Regra prática: consultas **ad hoc e curtas (<30 min)** → Athena. Cluster
permanente com consultas longas e reaproveitamento → considerar EMR.

---
layout: section
---

# Prática

Lab 03 — Rodando queries no Amazon Athena

---
routeAlias: lab-3
---

## Prática: queries no Athena

**Problema:** responder as perguntas de negócio sobre os dados catalogados no
Lab 01/02 (jogos reais 2024/25), usando SQL no Athena:

- Times que mais marcam em casa.
- Maior goleada da temporada.
- Gols por rodada; jogos com mais gols.

**Resultado esperado:** executar as consultas SQL sobre os arquivos do catálogo.

**Tempo:** 50 min (5 min de demo + 45 min de prática)

Dados: [repo `data`](https://github.com/obernardocosta/data/tree/main/football/premier-league/2024-25) (cópia do openfootball, Premier League 2024/25).

Instruções versionadas: [`labs/lab-03-athena-queries/`](https://github.com/obernardocosta/big-data/tree/main/disciplinas/gdbd/labs/lab-03-athena-queries) · achou um problema? [abra uma issue](https://github.com/obernardocosta/big-data/issues/new?template=problema-no-lab.yml&title=%5BGDBD+Lab+03%5D+&labels=lab)

<!--
Ligue cada query ao conceito: o Athena usa o Glue Data Catalog (Aula 1) para
saber onde estão os dados. Rode o dry-run.sh do lab ANTES da aula.
-->

---

## Demo ao vivo — Lab 03 (instrutor)

<div class="text-sm">

**O que o instrutor vai fazer, passo a passo, no console:**

1. **Glue > Data Catalog > Tables:** mostrar que a tabela `jogos` (Lab 01/02) está no catálogo.
2. **Athena > Query editor > Settings > Manage:** configurar o **Location of query result** com o bucket de results.
3. **Editor:** escolher o database `futebol` e rodar "times que mais marcam em casa".
4. **Resultado:** mostrar as linhas, o **Run time** e o **Data scanned**.
5. **Pergunta para a turma:** quanto isso custou? (US$ 5/TB escaneado, e este número vai cair no Lab 04).
6. **Mais perguntas:** rodar a maior goleada e os jogos com mais gols.

Depois da demo, **você repete no console** seguindo o [passo a passo do Lab 03](https://github.com/obernardocosta/big-data/blob/main/disciplinas/gdbd/labs/lab-03-athena-queries/passo-a-passo.md). Cada passo tem um script **AWS CLI** recolhido, para quem travar ou quiser acelerar.

</div>

<!--
Antes da aula: rodar o dry-run.sh do Lab 03; deixar pronto o bucket de results
da demo (ou usar o workgroup primary já configurado) e a tabela futebol.jogos
catalogada. Use nomes diferentes dos alunos ou limpe o local de resultados ao
fim da demo para os alunos configurarem do zero.
-->

---
layout: center
---

## Intervalo — 15 min

---
layout: section
---

# Particionamento

Pagando menos e consultando mais rápido

---

## O gancho: US$ 5 por TB escaneado

O Athena cobra pelo volume **escaneado**. Se toda consulta lê a tabela inteira,
você paga pela tabela inteira — toda vez.

### E se a consulta pudesse ler só o pedaço que importa?

É isso que o **particionamento** faz.

---

## Tabela particionada

Em vez de uma pasta única com todos os arquivos, organizamos os dados em
**subpastas por coluna de partição** (ex.: ano, mês, dia):

```text
s3://bucket/tabela/year=2022/month=07/day=01/file.csv
s3://bucket/tabela/year=2022/month=08/day=01/file.csv
```

O nome da pasta (`year=2022`) vira uma **coluna** na tabela. Filtrar por ela faz
o Athena ler **só as pastas correspondentes**.

---

## Particionamento no S3 — visualizando o scan

```mermaid {scale: 0.62}
flowchart TB
  subgraph tabela
    direction TB
    Y[year=2022]
    Y --> M1[month=01]
    Y --> M2[month=02]
    M1 --> D1[day=01]
    M1 --> D2[day=02]
  end
  Q["SELECT ... WHERE year=2022 AND month=01 AND day=01"] -.lê só.-> D1
```

- Consulta por **janeiro** → lê só `month=01`.
- Consulta pelo **1º de janeiro** → lê só `month=01/day=01`.
- Menos dados escaneados = **mais barato e mais rápido**.

---

## Implementando no S3

1. Suba os arquivos no S3 já no formato particionado:
   - `s3://.../tabela/year=2022/month=07/day=01/file.csv`
   - `s3://.../tabela/year=2022/month=08/day=01/file.csv`
2. Crie um **Crawler** apontando para a **raiz** da tabela (`s3://.../tabela/`).
3. O Crawler detecta `year`, `month`, `day` como **colunas de partição**.
4. Consulte no Athena **filtrando pelas colunas de partição** e observe o scan
   cair.

<!--
É a mesma mecânica do Lab 02 (Crawler), agora com a pasta estruturada em
partições. O "porquê" é o custo por TB escaneado.
-->

---
routeAlias: lab-4
---

## Prática: particionando

**Problema:** reorganizar os dados em partições (até o nível de ano) e provar que
consultas filtrando a partição **escaneiam menos dados**.

**Resultado esperado:** consultas que usam a partição no `WHERE` escaneiam menos
dados (compare o "Data scanned" no Athena, com e sem filtro).

**Tempo:** 50 min (5 min de demo + 45 min de prática)

Dados: [repo `data`](https://github.com/obernardocosta/data/tree/main/football/premier-league/2024-25) (cópia do openfootball, Premier League 2024/25).

Instruções versionadas: [`labs/lab-04-particionamento/`](https://github.com/obernardocosta/big-data/tree/main/disciplinas/gdbd/labs/lab-04-particionamento) · achou um problema? [abra uma issue](https://github.com/obernardocosta/big-data/issues/new?template=problema-no-lab.yml&title=%5BGDBD+Lab+04%5D+&labels=lab)

<!--
Instrutor: rode o dry-run.sh do lab ANTES da aula (use --check-account se o
script tiver essa flag). Ver .kiro/steering/labs.md.
-->

---

## Demo ao vivo — Lab 04 (instrutor)

<div class="text-sm">

**O que o instrutor vai fazer, passo a passo, no console:**

1. **S3:** abrir o bucket já preparado e mostrar a árvore `tabela/year=2024/month=08/...` (a partição é o **nome da pasta**).
2. **Glue > Crawlers > Create crawler:** nome `crawler-particionado`, fonte S3 na **raiz** `tabela/`, role `GlueCrawlerLabRole`, destino `futebol_part`, **On demand**.
3. **Run:** rodar o Crawler até **Ready**.
4. **Tables > tabela:** mostrar `year` e `month` marcadas como **Partition** no esquema.
5. **Athena:** rodar `WHERE year='2024' AND month='08'` e anotar o **Data scanned**.
6. **Athena:** rodar a mesma consulta **sem** filtro e comparar os dois **Data scanned**.

Depois da demo, **você repete no console** seguindo o [passo a passo do Lab 04](https://github.com/obernardocosta/big-data/blob/main/disciplinas/gdbd/labs/lab-04-particionamento/passo-a-passo.md). Cada passo tem um script **AWS CLI** recolhido, para quem travar ou quiser acelerar.

</div>

<!--
Antes da aula: rodar o dry-run.sh do Lab 04; deixar pronto o bucket com a árvore
particionada (passo 1 do passo a passo, por script) e a role GlueCrawlerLabRole.
Se a conta bloquear o Crawler ("Account ... is denied access"), faça a demo pelo
Plano B (CREATE EXTERNAL TABLE + MSCK REPAIR TABLE no Athena). Use nomes
diferentes dos alunos ou apague tudo ao fim da demo.
-->

---

## O que você leva da Aula 2

- **Open source → AWS:** PrestoDB → **Amazon Athena** (mesmo motor, serverless).
- O Athena reusa o **Glue Data Catalog** da Aula 1: catálogo e consulta se encaixam.
- **Particionamento** ataca direto o custo por TB escaneado: menos scan, menos
  custo, mais velocidade.

### Próxima aula (sábado, 8h): **processar/transformar** os dados com
### AWS Glue Job (Spark serverless).

<!-- Retome os objetivos do início. Fim da Aula 2. -->
