# Lab 08 — Passo a passo

> **Como usar este roteiro**
>
> 1. Assista à **demo ao vivo** do instrutor (ele mostra os passos 1 a 3 uma vez).
> 2. Repita você mesmo **no console da AWS**, seguindo as instruções de cada passo.
> 3. Travou ou está sem tempo? Os passos têm um bloco **"Prefere o terminal?"**
>    (recolhido) com o mesmo passo em **AWS CLI**. Clique para abrir. O passo 0 usa
>    o script como caminho principal, e o texto explica por quê.
>
> ⚠ **Aviso:** a AWS muda nomes de menus e botões com frequência (o Workflow Studio
> principalmente). Se algo não estiver exatamente como descrito, procure pelo
> **objetivo** do passo, use o script recolhido ou abra uma issue (link no fim).

> **Lembrete de custo:** centavos. Mesmo assim, faça a Limpeza ao final.

**Console da AWS:** <https://console.aws.amazon.com/> · região **N. Virginia
(`us-east-1`)**, confira no canto superior direito.

## 0. Preparar o ambiente (script, ~3 min)

**Porquê:** você já sabe criar bucket, tabela, role e tópico (Labs 01 a 05). Aqui
o objetivo é **ligar** essas peças com o Step Functions, então o script cria tudo
de uma vez. Ele é **idempotente**: se algo já existir (por exemplo a
`GlueCrawlerLabRole`), ele reaproveita. Este passo é **preparação** sem
equivalente simples no console (várias políticas IAM em JSON), por isso o
**script é o caminho principal**.

Abra o [AWS CloudShell](https://us-east-1.console.aws.amazon.com/cloudshell/home?region=us-east-1)
(terminal no navegador, já com AWS CLI, Python e Git). **Troque o e-mail** e rode:

```bash
export REGION="us-east-1"
export EMAIL="seu-email@exemplo.com"      # TROQUE: precisa ser um e-mail que você abre agora
export BUCKET="gdbd-lab08-$(whoami)-$RANDOM"
export ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
export GLUE_ROLE="GlueCrawlerLabRole"
export SFN_ROLE="StepFunctionsLabRole"
export AWS_DEFAULT_REGION="$REGION"
echo "$BUCKET"   # anote este nome: você vai usá-lo nos passos seguintes

# roda uma consulta no Athena e espera terminar
rodar_athena() {
  local qid state
  qid=$(aws athena start-query-execution --query-string "$1" \
    --result-configuration "OutputLocation=s3://$BUCKET/athena-results/" \
    --query QueryExecutionId --output text) || return 1
  while :; do
    state=$(aws athena get-query-execution --query-execution-id "$qid" \
      --query 'QueryExecution.Status.State' --output text)
    case "$state" in
      SUCCEEDED) return 0 ;;
      FAILED|CANCELLED) echo "Athena $state: $1"; return 1 ;;
    esac
    sleep 1
  done
}

# 1) bucket + CSV cru (jogos reais da Premier League 2024/25, copia no repo data)
aws s3 mb "s3://$BUCKET" --region "$REGION"
curl -s https://raw.githubusercontent.com/obernardocosta/data/main/football/premier-league/2024-25/en.1.json \
  | python3 -c "
import json,sys,csv
dados=json.load(sys.stdin); w=csv.writer(sys.stdout)
w.writerow(['Date','HomeTeam','AwayTeam','FTHG','FTAG'])
for m in dados['matches']:
    ft=(m.get('score') or {}).get('ft') or [None,None]
    w.writerow([m.get('date'),m.get('team1'),m.get('team2'),ft[0],ft[1]])
" > premier.csv
aws s3 cp premier.csv "s3://$BUCKET/raw/premier.csv"

# 2) database e tabela CSV no catalogo (Athena/Glue Data Catalog)
rodar_athena "CREATE DATABASE IF NOT EXISTS lab08"
rodar_athena "CREATE EXTERNAL TABLE IF NOT EXISTS lab08.premier_csv (Date string, HomeTeam string, AwayTeam string, FTHG string, FTAG string) ROW FORMAT DELIMITED FIELDS TERMINATED BY ',' LOCATION 's3://$BUCKET/raw/' TBLPROPERTIES ('skip.header.line.count'='1')"

# 3) role do Glue (cria so se nao existir) + escrita no S3 do lab
if ! aws iam get-role --role-name "$GLUE_ROLE" >/dev/null 2>&1; then
  cat > trust-glue.json <<'JSON'
{ "Version": "2012-10-17",
  "Statement": [{ "Effect": "Allow",
    "Principal": {"Service": "glue.amazonaws.com"},
    "Action": "sts:AssumeRole" }] }
JSON
  aws iam create-role --role-name "$GLUE_ROLE" --assume-role-policy-document file://trust-glue.json
  aws iam attach-role-policy --role-name "$GLUE_ROLE" \
    --policy-arn arn:aws:iam::aws:policy/service-role/AWSGlueServiceRole
  aws iam attach-role-policy --role-name "$GLUE_ROLE" \
    --policy-arn arn:aws:iam::aws:policy/AmazonS3ReadOnlyAccess
fi
cat > s3-write-lab.json <<'JSON'
{ "Version": "2012-10-17",
  "Statement": [{ "Effect": "Allow",
    "Action": ["s3:GetObject","s3:PutObject","s3:DeleteObject","s3:ListBucket"],
    "Resource": ["arn:aws:s3:::gdbd-lab*", "arn:aws:s3:::gdbd-lab*/*"] }] }
JSON
aws iam put-role-policy --role-name "$GLUE_ROLE" \
  --policy-name GlueLabS3Write --policy-document file://s3-write-lab.json

# 4) Glue Job simples (so sera usado no DESAFIO EXTRA; criar nao gera custo)
cat > transforma.py <<'PY'
import sys
from pyspark.context import SparkContext
from awsglue.context import GlueContext
from awsglue.utils import getResolvedOptions
args = getResolvedOptions(sys.argv, ["INPUT", "OUTPUT"])
spark = GlueContext(SparkContext()).spark_session
df = (spark.read.option("header", True).csv(args["INPUT"])
      .select("Date", "HomeTeam", "AwayTeam", "FTHG", "FTAG"))
df.write.mode("overwrite").option("compression", "gzip").parquet(args["OUTPUT"])
PY
aws s3 cp transforma.py "s3://$BUCKET/scripts/transforma.py"
sleep 15   # propagacao do IAM (role nova leva alguns segundos)
aws glue get-job --job-name lab08-transforma-premier >/dev/null 2>&1 \
  || aws glue create-job --name lab08-transforma-premier \
       --role "arn:aws:iam::${ACCOUNT_ID}:role/$GLUE_ROLE" \
       --glue-version "4.0" --number-of-workers 2 --worker-type G.1X \
       --command "Name=glueetl,ScriptLocation=s3://$BUCKET/scripts/transforma.py,PythonVersion=3" \
       --default-arguments "{\"--INPUT\":\"s3://$BUCKET/raw/\",\"--OUTPUT\":\"s3://$BUCKET/parquet-glue/\"}" \
  || echo "⚠ Nao consegui criar o Glue Job (conta bloqueada no Glue?). So afeta o desafio extra."

# 5) topico SNS que recebe o aviso de falha + assinatura por e-mail
export TOPIC_ARN="$(aws sns create-topic --name lab08-falhas --query TopicArn --output text)"
aws sns subscribe --topic-arn "$TOPIC_ARN" --protocol email --notification-endpoint "$EMAIL"

# 6) role que o STEP FUNCTIONS assume (trust + permissoes minimas do lab)
cat > trust-sfn.json <<'JSON'
{ "Version": "2012-10-17",
  "Statement": [{ "Effect": "Allow",
    "Principal": {"Service": "states.amazonaws.com"},
    "Action": "sts:AssumeRole" }] }
JSON
aws iam get-role --role-name "$SFN_ROLE" >/dev/null 2>&1 \
  || aws iam create-role --role-name "$SFN_ROLE" --assume-role-policy-document file://trust-sfn.json
cat > policy-sfn.json <<JSON
{ "Version": "2012-10-17",
  "Statement": [
    { "Effect": "Allow",
      "Action": ["athena:StartQueryExecution","athena:GetQueryExecution","athena:GetQueryResults","athena:StopQueryExecution","athena:GetWorkGroup"],
      "Resource": "*" },
    { "Effect": "Allow",
      "Action": ["glue:GetDatabase","glue:GetDatabases","glue:GetTable","glue:GetTables","glue:GetPartitions","glue:CreateTable","glue:DeleteTable","glue:StartJobRun","glue:GetJobRun","glue:GetJobRuns","glue:BatchStopJobRun","glue:StartCrawler","glue:GetCrawler"],
      "Resource": "*" },
    { "Effect": "Allow",
      "Action": ["s3:GetObject","s3:PutObject","s3:ListBucket","s3:GetBucketLocation","s3:AbortMultipartUpload","s3:ListMultipartUploadParts"],
      "Resource": ["arn:aws:s3:::gdbd-lab*", "arn:aws:s3:::gdbd-lab*/*"] },
    { "Effect": "Allow", "Action": "sns:Publish", "Resource": "$TOPIC_ARN" } ] }
JSON
aws iam put-role-policy --role-name "$SFN_ROLE" \
  --policy-name Lab08Pipeline --policy-document file://policy-sfn.json
sleep 15   # propagacao do IAM

echo
echo "==== PRONTO. Guarde estes valores ===="
echo "Role do Step Functions: arn:aws:iam::${ACCOUNT_ID}:role/$SFN_ROLE"
echo "Input da execucao:      {\"bucket\": \"$BUCKET\", \"topicArn\": \"$TOPIC_ARN\"}"
echo ">>> ABRA SEU E-MAIL e clique em 'Confirm subscription' (AWS Notification)."
```

**Como saber que deu certo:** o script termina imprimindo o bloco `PRONTO`, com a
role e o **Input da execução** (um JSON com `bucket` e `topicArn`; copie-o). No
[SNS](https://console.aws.amazon.com/sns/) > **Subscriptions**, a assinatura do
seu e-mail aparece como **Confirmed** depois que você clica no link do e-mail.
No [Athena](https://console.aws.amazon.com/athena/), o database `lab08` tem a
tabela `premier_csv`.

> **Se você fechar o CloudShell:** as variáveis somem. Os passos seguintes
> mostram os valores que você precisa (o `bucket` e o `topicArn` estão no Input
> que o script imprimiu).

## 1. Desenhar a state machine no Workflow Studio

**Porquê:** este é o coração do lab. Você **desenha** o pipeline (o mesmo do slide
"Mão na massa") e o Step Functions guarda isso como uma máquina de estados. É o
equivalente ao DAG do Airflow, só que visual.

**No console:**

1. Abra o [AWS Step Functions](https://console.aws.amazon.com/states/) >
   **State machines** > **Create state machine**. Em **Template**, escolha
   **Blank** e em **Type**, **Standard** (o do nosso ETL, como vimos na aula).
2. Antes de arrastar os blocos, confira o painel de qualquer bloco de tarefa: ele
   deve ter o campo **API Parameters** (modo **JSONPath**, o que este lab usa).
   Se aparecer **Arguments**, o Studio está em **JSONata** (outra sintaxe) e nem
   sempre dá para trocar pela aba **Config**. Solução que não depende do menu:
   abra a aba **Code**, apague tudo, cole o JSON do bloco recolhido "⚡ Prefere o
   terminal" mais abaixo (ele não tem o campo `QueryLanguage`, então é JSONPath)
   e volte para **Design**: o grafo aparece pronto e os blocos passam a mostrar
   **API Parameters**. Dali em diante, os passos 3 em diante valem igual.
3. No Workflow Studio, em **Design**, use a busca da aba **Actions** (ou **Flow**)
   para arrastar cada bloco abaixo para o canvas, **nesta ordem**, ligando um ao
   próximo. Selecione cada bloco e preencha o painel da direita:

| # | Bloco (busque por) | **State name** | O que configurar |
|---|---|---|---|
| 1 | Athena **StartQueryExecution** | `TransformarAthena` | marque **Wait for task to complete** (é o `.sync`); cole os *API Parameters* (A); em **Output** escolha **Discard result and keep original input**; em **Error handling** crie 1 *Retrier* e 1 *Catcher* (B) |
| 2 | AWS Glue **GetTables** | `VerificarTabela` | cole os *API Parameters* (C); em **Output**, marque **Add original input to output using ResultPath** e use `$.verificacao` |
| 3 | **Choice** (aba Flow) | `TemTabelaNova` | regra 1: variável `$.verificacao.TableList[0]`, operador **is present**, próximo `ConsultarAthena`; **Default rule** → `EsperarTabela` |
| 4 | **Wait** (aba Flow) | `EsperarTabela` | **Seconds** `5`; próximo: volte para `VerificarTabela` (isso cria o *loop*) |
| 5 | Athena **StartQueryExecution** | `ConsultarAthena` | marque **Wait for task to complete**; cole os *API Parameters* (D); **Output** > **Add original input to output using ResultPath** `$.consulta` |
| 6 | **Succeed** (aba Flow) | `Sucesso` | fim do caminho feliz (depois de `ConsultarAthena`) |
| 7 | Amazon SNS **Publish** | `NotificarFalha` | cole os *API Parameters* (E); próximo: `Falhou` |
| 8 | **Fail** (aba Flow) | `Falhou` | **Error** `PipelineFalhou`, **Cause** `Veja o historico da execucao` |

4. No topo, abra a aba **Config**: **State machine name** `lab08-pipeline-gols`;
   em **Permissions** escolha **Choose an existing role** > `StepFunctionsLabRole`
   (a que o passo 0 criou). Em **Additional configuration**, defina **Timeout**
   `300` segundos (se o `Wait` em *loop* nunca terminar, a execução não fica
   rodando para sempre). Clique em **Create**.

**(A) API Parameters do `TransformarAthena`** (o CTAS: CSV vira Parquet; o
`IF NOT EXISTS` deixa o passo **idempotente**: rodar duas vezes não quebra):

```json
{
  "QueryString": "CREATE TABLE IF NOT EXISTS lab08.premier_parquet WITH (format = 'PARQUET', parquet_compression = 'GZIP') AS SELECT date, hometeam, awayteam, CAST(fthg AS integer) AS fthg, CAST(ftag AS integer) AS ftag FROM lab08.premier_csv",
  "QueryExecutionContext": { "Database": "lab08" },
  "ResultConfiguration": {
    "OutputLocation.$": "States.Format('s3://{}/athena-results/', $.bucket)"
  }
}
```

> **Por que `OutputLocation.$`?** O `.$` no final do nome diz "o valor vem do
> **input** da execução" (`$.bucket`), em vez de ficar escrito fixo. Assim o JSON
> não tem o nome do *seu* bucket e pode ir para o Git.

**(B) Error handling do `TransformarAthena`:**

| | Campo | Valor |
|---|---|---|
| Retrier | Errors | `States.ALL` |
| | Interval (s) / Max attempts / Backoff rate | `5` / `2` / `2.0` |
| Catcher | Errors | `States.ALL` |
| | Fallback state | `NotificarFalha` |
| | ResultPath | `$.erro` |

**(C) API Parameters do `VerificarTabela`:**

```json
{ "DatabaseName": "lab08", "Expression": "premier_parquet" }
```

**(D) API Parameters do `ConsultarAthena`:**

```json
{
  "QueryString": "SELECT hometeam, SUM(fthg) AS gols_casa FROM lab08.premier_parquet GROUP BY hometeam ORDER BY gols_casa DESC LIMIT 5",
  "QueryExecutionContext": { "Database": "lab08" },
  "ResultConfiguration": {
    "OutputLocation.$": "States.Format('s3://{}/athena-results/', $.bucket)"
  }
}
```

**(E) API Parameters do `NotificarFalha`:**

```json
{
  "TopicArn.$": "$.topicArn",
  "Message.$": "States.Format('Pipeline de gols falhou: {}', $.erro.Error)"
}
```

**Como saber que deu certo:** o grafo mostra o fluxo do slide "Mão na massa" (o
`TransformarAthena` com uma seta pontilhada para `NotificarFalha`, o *loop*
`EsperarTabela` voltando para `VerificarTabela`) e a state machine
`lab08-pipeline-gols` aparece em **State machines**.

<details>
<summary>⚡ Prefere o terminal (AWS CLI) ou está sem tempo? Clique para ver o script</summary>

Cria a mesma state machine a partir do JSON (ASL) pronto. Rode no CloudShell, na
mesma sessão do passo 0:

```bash
cat > pipeline.asl.json <<'JSON'
{
  "Comment": "Lab 08 - pipeline de gols da Premier League (CSV -> Parquet -> consulta)",
  "StartAt": "TransformarAthena",
  "TimeoutSeconds": 300,
  "States": {
    "TransformarAthena": {
      "Type": "Task",
      "Resource": "arn:aws:states:::athena:startQueryExecution.sync",
      "Parameters": {
        "QueryString": "CREATE TABLE IF NOT EXISTS lab08.premier_parquet WITH (format = 'PARQUET', parquet_compression = 'GZIP') AS SELECT date, hometeam, awayteam, CAST(fthg AS integer) AS fthg, CAST(ftag AS integer) AS ftag FROM lab08.premier_csv",
        "QueryExecutionContext": { "Database": "lab08" },
        "ResultConfiguration": { "OutputLocation.$": "States.Format('s3://{}/athena-results/', $.bucket)" }
      },
      "ResultPath": null,
      "Retry": [
        { "ErrorEquals": ["States.ALL"], "MaxAttempts": 2, "BackoffRate": 2.0, "IntervalSeconds": 5 }
      ],
      "Catch": [
        { "ErrorEquals": ["States.ALL"], "ResultPath": "$.erro", "Next": "NotificarFalha" }
      ],
      "Next": "VerificarTabela"
    },
    "VerificarTabela": {
      "Type": "Task",
      "Resource": "arn:aws:states:::aws-sdk:glue:getTables",
      "Parameters": { "DatabaseName": "lab08", "Expression": "premier_parquet" },
      "ResultPath": "$.verificacao",
      "Next": "TemTabelaNova"
    },
    "TemTabelaNova": {
      "Type": "Choice",
      "Choices": [
        { "Variable": "$.verificacao.TableList[0]", "IsPresent": true, "Next": "ConsultarAthena" }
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
      "Parameters": {
        "QueryString": "SELECT hometeam, SUM(fthg) AS gols_casa FROM lab08.premier_parquet GROUP BY hometeam ORDER BY gols_casa DESC LIMIT 5",
        "QueryExecutionContext": { "Database": "lab08" },
        "ResultConfiguration": { "OutputLocation.$": "States.Format('s3://{}/athena-results/', $.bucket)" }
      },
      "ResultPath": "$.consulta",
      "Next": "Sucesso"
    },
    "Sucesso": { "Type": "Succeed" },
    "NotificarFalha": {
      "Type": "Task",
      "Resource": "arn:aws:states:::sns:publish",
      "Parameters": {
        "TopicArn.$": "$.topicArn",
        "Message.$": "States.Format('Pipeline de gols falhou: {}', $.erro.Error)"
      },
      "Next": "Falhou"
    },
    "Falhou": { "Type": "Fail", "Error": "PipelineFalhou", "Cause": "Veja o historico da execucao" }
  }
}
JSON

export SM_ARN=$(aws stepfunctions create-state-machine \
  --name lab08-pipeline-gols --type STANDARD \
  --role-arn "arn:aws:iam::${ACCOUNT_ID}:role/$SFN_ROLE" \
  --definition file://pipeline.asl.json \
  --query stateMachineArn --output text)
echo "$SM_ARN"
```

</details>

## 2. Executar e ver o grafo ficar verde

**Porquê:** é aqui que a orquestração "aparece": o Step Functions chama o Athena,
**espera** terminar (`.sync`), decide com o `Choice` e segue. Você enxerga cada
estado mudar de cor em tempo real.

**No console:**

1. Em [Step Functions](https://console.aws.amazon.com/states/) > **State
   machines** > `lab08-pipeline-gols`, clique em **Start execution**.
2. No campo **Input**, cole o JSON que o passo 0 imprimiu (`Input da execucao`),
   no formato `{"bucket": "...", "topicArn": "..."}`. Clique em **Start execution**.
3. Acompanhe a aba **Graph view**: cada estado fica azul (rodando) e depois verde.
4. Quando terminar, clique no estado `ConsultarAthena` e veja **Output**:
   `consulta.QueryExecution.Statistics.DataScannedInBytes` mostra quanto o
   Athena escaneou no Parquet (algumas centenas de bytes).
5. Para ver as linhas, abra o [Athena](https://console.aws.amazon.com/athena/) >
   **Query editor** > aba **Recent queries** e clique na última consulta
   (`SELECT hometeam, SUM(fthg) ...`).

**Como saber que deu certo:** o **Status** da execução é **Succeeded**, todos os
estados do caminho feliz estão verdes (`TransformarAthena`, `VerificarTabela`,
`TemTabelaNova`, `ConsultarAthena`, `Sucesso`), a tabela `premier_parquet` existe
no database `lab08` e o Athena listou o top 5 (Manchester City FC 43 e Liverpool
FC 42 no topo). **Rode uma segunda execução:** ela também termina em
`Succeeded`. Isso é **idempotência**: o `IF NOT EXISTS` evita refazer ou quebrar.

<details>
<summary>⚡ Prefere o terminal (AWS CLI) ou está sem tempo? Clique para ver o script</summary>

```bash
export SM_ARN="arn:aws:states:${REGION}:${ACCOUNT_ID}:stateMachine:lab08-pipeline-gols"
EXEC_ARN=$(aws stepfunctions start-execution --state-machine-arn "$SM_ARN" \
  --input "{\"bucket\": \"$BUCKET\", \"topicArn\": \"$TOPIC_ARN\"}" \
  --query executionArn --output text)
while [ "$(aws stepfunctions describe-execution --execution-arn "$EXEC_ARN" \
  --query status --output text)" = "RUNNING" ]; do sleep 2; done
aws stepfunctions describe-execution --execution-arn "$EXEC_ARN" \
  --query status --output text                    # SUCCEEDED

# top 5 do ultimo SELECT
QID=$(aws athena list-query-executions --max-items 1 --query 'QueryExecutionIds[0]' --output text)
aws athena get-query-results --query-execution-id "$QID" \
  --query 'ResultSet.Rows[*].Data[*].VarCharValue' --output text
```

</details>

## 3. Quebrar de propósito: ver Retry e Catch funcionando

**Porquê:** orquestração séria é **sobre o que fazer quando falha**. Vamos errar de
propósito para ver o `Retry` tentar de novo (com *backoff*) e o `Catch` desviar
para `NotificarFalha`, que manda o e-mail. Não precisa mexer na state machine: o
erro vem do **input**.

**No console:**

1. Em `lab08-pipeline-gols`, clique em **Start execution**.
2. No **Input**, use o mesmo JSON do passo 2, mas troque o `bucket` por um que
   **não existe**:

   ```json
   {"bucket": "bucket-que-nao-existe-gdbd", "topicArn": "COLE-O-topicArn-DO-PASSO-0"}
   ```

3. Na **Graph view**, veja `TransformarAthena` falhar (o Athena não consegue
   gravar o resultado num bucket inexistente) e o fluxo seguir por
   `NotificarFalha` até `Falhou`. Leva uns 20 segundos.
4. Na aba **Events** (histórico), conte os eventos `TaskFailed` do estado:
   **1 tentativa + 2 retentativas = 3 falhas**, com a espera aumentando entre
   elas (o `Retry` do slide).
5. **Abra seu e-mail:** chegou a mensagem *"Pipeline de gols falhou:
   Athena.InvalidRequestException"*.

**Como saber que deu certo:** a execução terminou em **Failed** com o estado
`Falhou`, o histórico mostra **3 `TaskFailed`** com intervalo de ~5 s e depois
~10 s (o *backoff*), e o e-mail do SNS chegou. A execução do passo 2 (bucket
certo) continua dando **Succeeded**: o pipeline falha só quando deve.

<details>
<summary>⚡ Prefere o terminal (AWS CLI) ou está sem tempo? Clique para ver o script</summary>

```bash
export SM_ARN="arn:aws:states:${REGION}:${ACCOUNT_ID}:stateMachine:lab08-pipeline-gols"
EXEC_ARN=$(aws stepfunctions start-execution --state-machine-arn "$SM_ARN" \
  --input "{\"bucket\": \"bucket-que-nao-existe-gdbd\", \"topicArn\": \"$TOPIC_ARN\"}" \
  --query executionArn --output text)
while [ "$(aws stepfunctions describe-execution --execution-arn "$EXEC_ARN" \
  --query status --output text)" = "RUNNING" ]; do sleep 2; done
aws stepfunctions describe-execution --execution-arn "$EXEC_ARN" \
  --query '[status, error]' --output text        # FAILED  PipelineFalhou
# conta as falhas de TransformarAthena (deve dar 3: 1 tentativa + 2 retries)
aws stepfunctions get-execution-history --execution-arn "$EXEC_ARN" \
  --query "length(events[?type=='TaskFailed'])"
```

</details>

## 4. Exportar o JSON e versionar no Git

**Porquê:** o desenho que você fez **é** código. Exportar o ASL permite guardar a
state machine no Git, ver **o que mudou** entre versões (*diff*) e implantar de
novo em outra conta. Esse é o ganho de "visual primeiro, código depois".

**No console:**

1. Em `lab08-pipeline-gols`, clique em **Edit**. No Workflow Studio, abra a aba
   **Code** (ou **Definition**) e copie todo o JSON. Se preferir, use
   **Actions > Export** (os nomes mudam; procure por "Export" ou "Download JSON").
2. No CloudShell, crie o arquivo e **cole** o JSON:

   ```bash
   cat > pipeline.asl.json
   # cole o JSON, tecle Enter e depois Ctrl+D
   ```

3. Versione no Git e faça uma alteração sua (aumente as tentativas de `2` para `3`):

   ```bash
   git init -q && git config user.email "voce@exemplo.com" && git config user.name "Aluno"
   git add pipeline.asl.json && git commit -qm "v1: pipeline de gols (Athena CTAS)"
   sed -i.bak 's/"MaxAttempts": 2/"MaxAttempts": 3/' pipeline.asl.json
rm -f pipeline.asl.json.bak   # o sed deixa uma copia de seguranca
   git diff
   ```

4. **Implante** o JSON alterado: no console, **Edit** > aba **Code**, cole o novo
   conteúdo e **Save**. Rode uma execução para confirmar que ainda dá **Succeeded**.

**Como saber que deu certo:** o `git diff` mostra **uma linha** trocada
(`"MaxAttempts": 2` para `3`). Isso é o que o Git passa a dar a você: a história
do pipeline, linha a linha, em vez de "cliquei em não sei o quê". A execução
seguinte continua em **Succeeded**.

<details>
<summary>⚡ Prefere o terminal (AWS CLI) ou está sem tempo? Clique para ver o script</summary>

```bash
aws stepfunctions describe-state-machine --state-machine-arn "$SM_ARN" \
  --query definition --output text | python3 -m json.tool > pipeline.asl.json

git init -q && git config user.email "voce@exemplo.com" && git config user.name "Aluno"
git add pipeline.asl.json && git commit -qm "v1: pipeline de gols (Athena CTAS)"

sed -i.bak 's/"MaxAttempts": 2/"MaxAttempts": 3/' pipeline.asl.json
rm -f pipeline.asl.json.bak   # o sed deixa uma copia de seguranca
git diff

# implanta a nova versao e confirma
aws stepfunctions update-state-machine --state-machine-arn "$SM_ARN" \
  --definition file://pipeline.asl.json
EXEC_ARN=$(aws stepfunctions start-execution --state-machine-arn "$SM_ARN" \
  --input "{\"bucket\": \"$BUCKET\", \"topicArn\": \"$TOPIC_ARN\"}" \
  --query executionArn --output text)
while [ "$(aws stepfunctions describe-execution --execution-arn "$EXEC_ARN" \
  --query status --output text)" = "RUNNING" ]; do sleep 2; done
aws stepfunctions describe-execution --execution-arn "$EXEC_ARN" --query status --output text
```

</details>

## Desafio extra

**Vale 1 ponto extra.** Troque o `TransformarAthena` (CTAS) por **Glue Job +
Glue Crawler** e **apresente na próxima aula**. O passo 0 já criou o job
`lab08-transforma-premier`, que lê `s3://SEU-BUCKET/raw/` e grava Parquet em
`s3://SEU-BUCKET/parquet-glue/`.

| # | Estado novo | Tipo | O que faz | Dica |
|---|---|---|---|---|
| 1 | `TransformarGlue` | Task | roda o Glue Job e **espera** | recurso `arn:aws:states:::glue:startJobRun.sync`, `JobName` = `lab08-transforma-premier`, com o mesmo `Retry`/`Catch` |
| 2 | `RodarCrawler` | Task | cataloga o Parquet do job | crie antes um Crawler (Lab 02) em `parquet-glue/`, database `lab08`; recurso `arn:aws:states:::aws-sdk:glue:startCrawler` |
| 3 | `EsperarCrawler` | Wait + Task | espera o crawler terminar | o `startCrawler` **não** tem `.sync`: use `Wait` + `aws-sdk:glue:getCrawler` num *loop* até `READY` |

**Como saber que acertou:** a execução termina em **Succeeded** e a consulta final
lê a tabela que o **Crawler** criou (não mais a do CTAS). Apresente o grafo e o
JSON na próxima aula. ⚠ Rodar o Glue Job custa cerca de US$ 0,10–0,30.

## Limpeza

Terminou? Apague o que criou para não gerar cobrança: siga a seção
[**Limpeza** do README deste lab](https://github.com/obernardocosta/big-data/blob/main/disciplinas/gdbd/labs/lab-08-step-functions/README.md#limpeza).

## Encontrou um problema neste lab?

Um passo não bate com o que você vê no console, um menu mudou de nome ou algo
deu erro? **Abra uma issue** e ajude a melhorar a disciplina:
[abrir issue sobre o GDBD Lab 08](https://github.com/obernardocosta/big-data/issues/new?template=problema-no-lab.yml&title=%5BGDBD+Lab+08%5D+&labels=lab).
Diga o passo, o que esperava e o que aconteceu (um print ajuda).
