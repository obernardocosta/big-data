---
layout: section
class: capa
routeAlias: aula-4
---

# Aula 4 — Orquestração

Do Apache Airflow ao AWS Step Functions

<!--
Aula 4 da GDBD. Origem: slides 106-122 do deck Google Slides.
Narrativa: problema (coordenar pipelines) -> DAG / Apache Airflow (open source)
-> trazendo para AWS (MWAA e Step Functions) -> prós/contras -> fechamento.
Ver .kiro/steering/didatica.md.

PONTUALIDADE: primeiros 30 min para dúvidas / terminar o Lab 05, enquanto os
alunos chegam. Conteúdo novo começa depois. Ver plano-de-aula.md.
-->

---

## Primeiros 30 minutos

Enquanto a turma chega:

- Dúvidas da Aula 3 (Glue Job, Spark, DPU, Parquet)?
- Quem não terminou o **Lab 05** aproveita agora.
- Lembrete: o Lab 05 tinha **custo** — confirme que todos fizeram a limpeza.

<!-- Não avance antes dos 30 min. -->

---

## Onde paramos

Já temos as peças: **catalogar** (Aula 1), **consultar** (Aula 2) e
**transformar** (Aula 3). Mas na vida real essas etapas não rodam soltas — elas
formam um **pipeline**:

```text
extrair → transformar (Glue) → catalogar (Crawler) → consultar (Athena)
```

### Quem dispara cada etapa, na ordem certa, e trata as falhas?

---

## O que você vai levar da Aula 4

Ao final, você será capaz de:

- Explicar **orquestração** e por que **tratar falhas** é o ponto central.
- Modelar um pipeline como **DAG** (Airflow) e como **máquina de estados** (Step Functions).
- Ler e escrever uma state machine em **ASL** com **Task, Choice, Parallel, Map**
  e, principalmente, **Retry/Catch**.
- Escolher entre **MWAA × Step Functions** e entre **Standard × Express**.

---

## Roteiro de hoje (Semana 2 · terça · 18h30–22h · ~3h30)

<div class="text-sm">

| Tempo | Bloco |
|---|---|
| 0:00–0:30 | Chegada: dúvidas da Aula 3 / limpeza do Lab 05 |
| 0:30–1:00 | O problema: pipelines, dependências e **falhas** |
| 1:00–1:25 | DAG + Apache Airflow (open source) |
| 1:25–1:40 | **Intervalo** |
| 1:40–2:10 | Step Functions: máquina de estados e **ASL** |
| 2:10–2:35 | Tipos de estado + **Retry/Catch** + Standard × Express |
| 2:35–3:10 | **Lab 08** — desenhar e quebrar a state machine (5 min de demo + 30 de prática) |
| 3:10–3:30 | MWAA × Step Functions, fechamento e dúvidas |

</div>

---

## O problema central

- O passo B só pode rodar **depois** que o A terminou com sucesso.
- Se o A falhar, o B **não** deve rodar — e alguém precisa ser avisado.
- Alguns passos rodam em **paralelo**, outros convergem.
- Tudo isso precisa acontecer **no horário**, todo dia, sem alguém clicando.

### Isso é **orquestração**: coordenação automatizada de processos.

---
layout: section
---

# Mundo open source

Apache Airflow

---

## DAG — a ideia central

Um pipeline é modelado como um **DAG** (Directed Acyclic Graph / grafo acíclico
dirigido):

- **Dirigido**: cada tarefa aponta para a(s) próxima(s).
- **Acíclico**: não há volta/loop — o fluxo sempre avança.

```mermaid {scale: 0.72}
flowchart LR
  E[Extrair] --> T[Transformar]
  T --> C[Catalogar]
  T --> Q[Qualidade]
  C --> L[Carregar no DW]
  Q --> L
```

Usos típicos: pipeline de **ETL**, pipeline de **Machine Learning**, fluxos
complexos de deploy.

---

## Apache Airflow

Orquestrador open source que define DAGs em **Python** e os agenda/monitora.

Componentes da arquitetura:

- **Scheduler** — agenda os workflows e submete as tarefas.
- **Executor** — manipula as tarefas em execução.
- **Workers** — executam as tasks.
- **Webserver** — interface web para o usuário.
- **DAG Directory** — onde ficam os DAGs.
- **Metadata Database** — armazena os estados.

---

## Airflow: DAG em código

O pipeline é **código versionável** — a mesma filosofia deste repositório.

```python
with DAG("pipeline_premier", schedule="@daily", start_date=...) as dag:
    extrair   = PythonOperator(task_id="extrair",   python_callable=extrai)
    transformar = PythonOperator(task_id="transformar", python_callable=transforma)
    catalogar = PythonOperator(task_id="catalogar", python_callable=cataloga)

    extrair >> transformar >> catalogar  # define as dependências
```

<div class="text-sm opacity-70 mt-4">

Referência: [Tutorial do Apache Airflow](https://airflow.apache.org/docs/apache-airflow/stable/tutorial.html)

</div>

---
layout: section
---

# Trazendo para a AWS

Duas opções

---

## Opção 1 — Amazon MWAA

**Managed Workflows for Apache Airflow**

- É o **próprio Airflow**, gerenciado pela AWS.
- Funciona como o Amazon RDS faz para um banco: você usa, a AWS opera.
- **Ideal para migrar** Airflows existentes para a nuvem com pouco atrito.
- Cobrança **por hora** (modelo parecido com o RDS — há ambiente ligado).

<div class="text-sm opacity-70 mt-4">

Preço: [Amazon MWAA Pricing](https://aws.amazon.com/managed-workflows-for-apache-airflow/pricing/)

</div>

---
layout: section
---

# Opção 2 — AWS Step Functions

A fundo: como a máquina de estados funciona

---

## De DAG para máquina de estados

O Airflow pensa em **DAG de tarefas**. O Step Functions pensa em **máquina de
estados**: o fluxo é uma sequência de **states**, cada um faz uma coisa e decide
o próximo.

```mermaid {scale: 0.6}
stateDiagram-v2
  [*] --> Transformar
  Transformar --> Catalogar: sucesso
  Transformar --> Notificar: erro (Catch)
  Catalogar --> Consultar
  Consultar --> [*]
  Notificar --> [*]
```

- **Serverless**, pay as you go, sem ambiente ligado.
- Integra **nativamente** com Glue, Lambda, EMR, Athena, SNS… (200+ serviços).
- Interface **visual** (Workflow Studio) que gera/edita o fluxo.

---

## ASL — a máquina de estados é JSON

O fluxo é descrito em **Amazon States Language** (JSON). Cada chave em `States`
é um estado; `Next` liga um ao outro; `End` encerra.

```json
{
  "Comment": "Pipeline da Premier League",
  "StartAt": "TransformarGlue",
  "States": {
    "TransformarGlue": {
      "Type": "Task",
      "Resource": "arn:aws:states:::glue:startJobRun.sync",
      "Parameters": { "JobName": "lab05-transforma-premier" },
      "Next": "RodarCrawler"
    },
    "RodarCrawler": { "Type": "Task", "Resource": "...", "Next": "Sucesso" },
    "Sucesso": { "Type": "Succeed" }
  }
}
```

> Repare no `.sync`: o Step Functions **espera o Glue Job terminar** antes de
> seguir. É a dependência "B depois de A" declarada de forma explícita.

---

## Tipos de estado (o vocabulário)

| Estado | Para quê |
|---|---|
| **Task** | faz o trabalho (chama Glue, Lambda, EMR, Athena…) |
| **Choice** | ramifica conforme uma condição (if/else) |
| **Parallel** | roda vários ramos **ao mesmo tempo** |
| **Map** | repete um fluxo para **cada item** de uma lista |
| **Wait** | espera um tempo / até um horário |
| **Succeed / Fail** | encerra com sucesso ou erro |

Com esses blocos você monta qualquer pipeline — sem escrever o "cola" entre os
serviços.

---

## O coração da aula: Retry e Catch

Orquestração séria é **sobre o que fazer quando falha**. No Step Functions isso
é declarativo, por estado:

```json
"TransformarGlue": {
  "Type": "Task",
  "Resource": "arn:aws:states:::glue:startJobRun.sync",
  "Parameters": { "JobName": "lab05-transforma-premier" },
  "Retry": [
    { "ErrorEquals": ["States.ALL"], "MaxAttempts": 2, "BackoffRate": 2.0, "IntervalSeconds": 10 }
  ],
  "Catch": [
    { "ErrorEquals": ["States.ALL"], "Next": "NotificarFalha" }
  ],
  "Next": "RodarCrawler"
}
```

- **Retry**: tenta de novo (com *backoff*) antes de desistir — resolve falha transitória.
- **Catch**: se esgotar, **desvia** para tratar o erro (ex.: notificar via SNS).

### É isto que, no Airflow, você teria que codar na mão.

---

## Standard vs Express

Dois tipos de workflow — a escolha é de **duração e volume**:

| | **Standard** | **Express** |
|---|---|---|
| Duração | até **1 ano** | até **5 min** |
| Cobrança | por **transição de estado** | por nº de execuções + duração |
| Garantia | exactly-once | at-least-once |
| Bom para | pipelines de ETL/dados (nosso caso) | alto volume, eventos curtos |

Para orquestrar um ETL diário (Glue → Crawler → Athena), use **Standard**.

---

## Quando usar o Express? Três perguntas

Use **Express** só se as **três** respostas forem **sim**; senão (ou na dúvida), **Standard**.

| # | Pergunta | Loja com 50 mil pedidos/min | Nosso pipeline (Glue → Crawler → Athena) |
|---|---|---|---|
| 1 | Cada execução termina em **menos de 5 min**? | sim (< 1 s cada) | **não** (o Glue Job pode passar de 5 min) |
| 2 | São **milhares ou milhões** de execuções? | sim | **não** (1 por dia) |
| 3 | **Repetir** a mesma execução é inofensivo (*idempotente*)? | sim (mesmo ID só sobrescreve) | **não** (rodar o Glue duas vezes custa dinheiro) |
| | **Escolha** | **Express** (mais barato no volume) | **Standard** |

<!--
At-least-once = a AWS pode repetir um passo se algo falhar no meio. O Express
abre mão do registro durável de cada estado (por isso é rápido e barato), e o
preço é essa possível repetição. Exemplos de operação idempotente: gravar no
DynamoDB com a mesma chave, converter imagem e salvar com o mesmo nome. Não
idempotente: cobrar cartão, enviar e-mail, rodar Glue Job caro (a menos que se
use um identificador único para ignorar a repetição).
-->

---
layout: section
---

# Prática

Lab 08 — Step Functions: desenhar e quebrar o pipeline

---
routeAlias: lab-8
---

## Prática: ligar as peças no Step Functions

**Problema:** nas aulas anteriores rodamos cada etapa à mão. Agora uma **state
machine** dispara tudo na ordem certa e **trata a falha**:

- **Desenhar** o pipeline no Workflow Studio: CTAS no Athena → checar o catálogo →
  top 5 de gols em casa.
- **Quebrar de propósito** e ver o `Retry` e o `Catch` mandarem um e-mail via SNS.
- Ver na aba **Code** que o desenho **é** um JSON (ASL).

**Resultado esperado:** execução `Succeeded` com o grafo verde e uma execução
`Failed` com e-mail.

**Tempo:** 35 min (5 min de demo + 30 min de prática). Um script prepara bucket,
dados, tabela, role e tópico SNS: aqui você só **liga as peças**.

Instruções versionadas: [`labs/lab-08-step-functions/`](https://github.com/obernardocosta/big-data/tree/main/disciplinas/gdbd/labs/lab-08-step-functions) · achou um problema? [abra uma issue](https://github.com/obernardocosta/big-data/issues/new?template=problema-no-lab.yml&title=%5BGDBD+Lab+08%5D+&labels=lab)

Serviços: [Step Functions](https://aws.amazon.com/step-functions/) · [Workflow Studio](https://docs.aws.amazon.com/step-functions/latest/dg/workflow-studio.html) · [Athena CTAS](https://docs.aws.amazon.com/athena/latest/ug/ctas.html) · [SNS](https://aws.amazon.com/sns/)

<!--
Ligue ao conceito: DAG do Airflow = máquina de estados do Step Functions.
Instrutor: rode o dry-run.sh do Lab 08 ANTES da aula (ver agenda).
Nota de tempo: o lab usa os 35 min do bloco 2:35–3:10 do roteiro. Ponto de
parada seguro: depois do passo 2 (execução Succeeded); o passo 3 vira demo.
-->

---

## Mão na massa — o fluxo completo

O pipeline que vamos montar no Workflow Studio. A transformação roda um **CTAS no
Athena** (no lugar do Glue Job do exemplo "Retry e Catch"); o `Retry`/`Catch` é o mesmo:

```mermaid {scale: 0.8}
flowchart LR
  A[1 TransformarAthena<br/>Retry 2x + Catch] --> B[2 VerificarTabela]
  B --> C{3 TemTabelaNova?}
  C -- sim --> D[4 ConsultarAthena] --> S([Sucesso])
  C -- não --> W[EsperarTabela] --> B
  A -. erro .-> N[NotificarFalha<br/>SNS] --> F([Falhou])
```

<div class="text-right text-sm">

▶ Na próxima página: o mesmo fluxo ao lado do passo a passo →

</div>

---

## Mão na massa — o que cada estado faz

<div class="grid grid-cols-2 gap-6">
<div>

```mermaid {scale: 0.45}
flowchart TB
  A[1 TransformarAthena<br/>Retry 2x + Catch] --> B[2 VerificarTabela]
  B --> C{3 TemTabelaNova?}
  C -- sim --> D[4 ConsultarAthena] --> S([Sucesso])
  C -- não --> W[EsperarTabela] --> B
  A -. erro .-> N[NotificarFalha<br/>SNS] --> F([Falhou])
```

</div>
<div class="text-sm">

| # | Estado | Tipo | O que faz e o que tratar |
|---|---|---|---|
| 1 | `TransformarAthena` | Task `.sync` | CTAS: CSV vira Parquet. **Retry** 2x com *backoff* + **Catch** → `NotificarFalha` |
| 2 | `VerificarTabela` | Task | `glue:getTables`: a tabela Parquet existe no catálogo? |
| 3 | `TemTabelaNova` | Choice | existe? segue; senão `EsperarTabela` (Wait) e volta ao 2 |
| 4 | `ConsultarAthena` | Task `.sync` | top 5 de gols em casa → `Sucesso` |
| – | `NotificarFalha` | Task (SNS) | e-mail de falha → `Falhou` (Fail) |

</div>
</div>

---

## Lab 08 — o que entregar

| # | Entrega | Como saber que acertou |
|---|---|---|
| 1 | State machine `lab08-pipeline-gols` desenhada no Workflow Studio e executada | execução **Succeeded**, grafo verde, top 5 com Manchester City FC 43 e Liverpool FC 42 |
| 2 | Uma execução **com falha provocada** (bucket inexistente no input) | 3 eventos `TaskFailed` (1 + 2 retentativas), estado `Falhou` e **e-mail do SNS** na caixa |

**Desafio extra (1 ponto extra):** troque o `TransformarAthena` (CTAS) por
**Glue Job + Glue Crawler** (`startJobRun.sync`, `startCrawler`, `Wait` +
`getCrawler`) e **apresente na próxima aula**. O job `lab08-transforma-premier`
já vem criado pelo script de preparação.

<!--
Gabarito (ASL completo, o mesmo do script recolhido do passo 1 do lab):

{
  "Comment": "Lab 08 - pipeline de gols da Premier League (CSV -> Parquet -> consulta)",
  "QueryLanguage": "JSONata",
  "StartAt": "TransformarAthena",
  "TimeoutSeconds": 300,
  "States": {
    "TransformarAthena": {
      "Type": "Task",
      "Resource": "arn:aws:states:::athena:startQueryExecution.sync",
      "Arguments": {
        "QueryString": "CREATE TABLE IF NOT EXISTS lab08.premier_parquet WITH (format = 'PARQUET', parquet_compression = 'GZIP') AS SELECT date, hometeam, awayteam, CAST(fthg AS integer) AS fthg, CAST(ftag AS integer) AS ftag FROM lab08.premier_csv",
        "QueryExecutionContext": { "Database": "lab08" },
        "ResultConfiguration": {
          "OutputLocation": "{% 's3://' & $states.context.Execution.Input.bucket & '/athena-results/' %}"
        }
      },
      "Retry": [
        { "ErrorEquals": ["States.ALL"], "MaxAttempts": 2, "BackoffRate": 2, "IntervalSeconds": 5 }
      ],
      "Catch": [
        { "ErrorEquals": ["States.ALL"], "Output": "{% $states.errorOutput %}", "Next": "NotificarFalha" }
      ],
      "Next": "VerificarTabela"
    },
    "VerificarTabela": {
      "Type": "Task",
      "Resource": "arn:aws:states:::aws-sdk:glue:getTables",
      "Arguments": { "DatabaseName": "lab08", "Expression": "premier_parquet" },
      "Next": "TemTabelaNova"
    },
    "TemTabelaNova": {
      "Type": "Choice",
      "Choices": [
        { "Condition": "{% $count($states.input.TableList) > 0 %}", "Next": "ConsultarAthena" }
      ],
      "Default": "EsperarTabela"
    },
    "EsperarTabela": {
      "Type": "Wait",
      "Seconds": 5,
      "Next": "VerificarTabela"
    },
    "ConsultarAthena": {
      "Type": "Task",
      "Resource": "arn:aws:states:::athena:startQueryExecution.sync",
      "Arguments": {
        "QueryString": "SELECT hometeam, SUM(fthg) AS gols_casa FROM lab08.premier_parquet GROUP BY hometeam ORDER BY gols_casa DESC LIMIT 5",
        "QueryExecutionContext": { "Database": "lab08" },
        "ResultConfiguration": {
          "OutputLocation": "{% 's3://' & $states.context.Execution.Input.bucket & '/athena-results/' %}"
        }
      },
      "Next": "Sucesso"
    },
    "Sucesso": { "Type": "Succeed" },
    "NotificarFalha": {
      "Type": "Task",
      "Resource": "arn:aws:states:::sns:publish",
      "Arguments": {
        "TopicArn": "{% $states.context.Execution.Input.topicArn %}",
        "Message": "{% 'Pipeline de gols falhou: ' & $states.input.Error %}"
      },
      "Next": "Falhou"
    },
    "Falhou": { "Type": "Fail", "Error": "PipelineFalhou", "Cause": "Veja o historico da execucao" }
  }
}

Pontos para discutir: .sync (espera o Athena terminar), JSONata (Arguments com
{% %}; $states.context.Execution.Input lê o input da execução, então o JSON não
tem o nome do bucket), Catch com Output = $states.errorOutput (o e-mail recebe o
erro), TimeoutSeconds protegendo o loop Wait, IF NOT EXISTS = idempotência (liga
ao at-least-once do Express). A falha com bucket errado é imediata (~20 s); um erro
de SQL leva ~1 min por tentativa (o .sync confere o estado a cada ~1 min).
Desafio extra validado: startJobRun.sync + startCrawler + Wait/getCrawler
(READY) termina em Succeeded em ~4,5 min; o startCrawler não tem .sync.
-->

---

## Demo ao vivo — Lab 08 (instrutor)

<div class="text-sm">

**O que o instrutor vai fazer, passo a passo, no console:**

1. **CloudShell:** rodar o script de preparação (passo 0) e mostrar o bloco `PRONTO`
   com a role e o input da execução. Confirmar a assinatura do SNS no e-mail.
2. **Step Functions > Create state machine > Blank > Standard:** arrastar o estado
   `TransformarAthena`, marcar **Wait for task to complete** (`.sync`) e colar os
   **Arguments** (o CTAS, em JSONata).
3. **Error handling:** *Retrier* (2 tentativas, *backoff* 2.0) e *Catcher* para
   `NotificarFalha`; ligar os demais estados, inclusive o *loop* do `Wait`.
4. **Config:** nome `lab08-pipeline-gols`, role `StepFunctionsLabRole`, **Create**.
5. **Start execution** com o input do passo 0 e acompanhar a **Graph view** até
   **Succeeded**; abrir o Athena e ver o top 5.
6. **Start execution** com um bucket inexistente: ver o `Retry` e o `Catch`, e o
   **e-mail**. Abrir **Edit > Code** e mostrar que o desenho é o JSON (ASL).

Depois da demo, **você repete no console** seguindo o [passo a passo do Lab 08](https://github.com/obernardocosta/big-data/blob/main/disciplinas/gdbd/labs/lab-08-step-functions/passo-a-passo.md). Cada passo tem um script **AWS CLI** recolhido, para quem travar ou quiser acelerar.

</div>

<!--
Antes da aula: rodar o dry-run.sh do Lab 08 (e, na 1ª vez numa conta, com
--check-account) e deixar um bucket e uma state machine PRONTOS como plano B se
o Workflow Studio estiver lento. Na demo, mostre só o essencial dos passos 2–3
(os blocos repetidos podem ser copiados prontos). Nomes de menu mudam: revise no
console antes da aula.
-->

---
layout: center
---

## Apache Airflow (MWAA) ou AWS Step Functions?

| | MWAA (Airflow) | Step Functions |
|---|---|---|
| Modelo | Ambiente gerenciado (por hora) | Serverless (pay as you go) |
| Define o fluxo | Python (DAG) | ASL (JSON) / Workflow Studio |
| Portabilidade | Airflow padrão (menos lock-in) | Específico da AWS |
| Melhor para | Migrar Airflow; DAGs complexos em Python | Nascer na AWS; integração nativa |
| Operação | Menos que self-hosted, mas há ambiente | Praticamente zero |

---

## O que você leva da Aula 4

- **Orquestração é sobre dependências e falhas**, não só "rodar na ordem".
- **DAG** (Airflow) e **máquina de estados** (Step Functions) resolvem o mesmo
  problema com modelos diferentes.
- No Step Functions, **Retry/Catch** tornam o tratamento de erro **declarativo**.
- Escolha: migrar Airflow → **MWAA**; nascer na AWS → **Step Functions**
  (**Standard** para ETL).

### Próxima aula (quinta): **Amazon EMR** — o motor pesado (Hadoop/Spark
### gerenciado). Atenção: lab com custo (~US$ 1); confira a quota de vCPUs da sua conta antes.

<!-- Retome os objetivos do início. Fim da Aula 4. -->
