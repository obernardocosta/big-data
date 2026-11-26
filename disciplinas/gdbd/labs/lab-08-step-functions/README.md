# Lab 08 — Orquestrando o pipeline com AWS Step Functions

## Por que estamos fazendo isso

Nos Labs 01 a 05 você rodou cada etapa **à mão**: catalogar, consultar,
transformar. Na vida real alguém precisa disparar cada etapa **na ordem certa** e
decidir o que fazer **quando uma delas falha**. No mundo open source esse papel é
do **Apache Airflow** (DAG em Python). Na AWS, o equivalente serverless é o
**AWS Step Functions** (máquina de estados em JSON/ASL).

Neste lab você **liga as peças que já conhece**: desenha o pipeline visualmente
no Workflow Studio, vê ele rodar, quebra de propósito para ver `Retry` e `Catch`
funcionando, e depois **exporta o JSON** para versionar no Git. O desenho e o
código são a mesma coisa.

## O que você aprende aqui

- Montar uma **state machine** com `Task`, `Choice`, `Wait`, `Succeed` e `Fail`.
- Que o sufixo `.sync` faz o Step Functions **esperar** a tarefa terminar.
- **Retry** (tentar de novo com *backoff*) e **Catch** (desviar para tratar o erro,
  aqui com e-mail via SNS).
- Que o **Workflow Studio** (visual) e o **ASL** (JSON) são duas visões da mesma
  coisa, e que o JSON é o que vai para o **Git**.
- Por que um pipeline precisa ser **idempotente** (rodar duas vezes sem estrago).

## Como este lab funciona

1. O instrutor faz uma **demo ao vivo** no console.
2. Um **script de preparação** (passo 0) cria tudo o que você já aprendeu a criar
   (bucket, dados, tabela, role, tópico SNS). Aqui o foco é **ligar as peças**, não
   recriá-las.
3. Você repete a parte visual no **console**, seguindo o [passo a passo](passo-a-passo.md).
4. Cada passo tem o **script AWS CLI** recolhido, para travas ou para ganhar tempo.
5. Encontrou algo errado? [Abra uma issue](https://github.com/obernardocosta/big-data/issues/new?template=problema-no-lab.yml&title=%5BGDBD+Lab+08%5D+&labels=lab).

## Dados do lab

Mesmos dados dos labs anteriores: jogos reais da Premier League 2024/25
([openfootball](https://github.com/openfootball/football.json), cópia no
[repo data](https://github.com/obernardocosta/data/tree/main/football)). O script
de preparação baixa o JSON e gera o CSV cru.

## Pré-requisitos

| Item | Valor |
|---|---|
| Conta AWS | com acesso ao Console e ao [AWS CloudShell](https://us-east-1.console.aws.amazon.com/cloudshell/home?region=us-east-1) (ou AWS CLI) |
| Tipo de usuário | **IAM** (não use o usuário root) |
| Região | `us-east-1` (ajuste se sua turma usar outra) |
| Serviços | [AWS Step Functions](https://aws.amazon.com/step-functions/), [Amazon Athena](https://aws.amazon.com/athena/), [AWS Glue](https://aws.amazon.com/glue/) (Data Catalog), [Amazon SNS](https://aws.amazon.com/sns/), [Amazon S3](https://aws.amazon.com/s3/), IAM |
| Pré-requisito | **nenhum lab anterior**: o passo 0 cria tudo (reaproveita a `GlueCrawlerLabRole` se ela já existir) |
| Ferramentas | um e-mail seu que você consiga abrir na hora (para o SNS) |

## Custo estimado

**Centavos.** O Step Functions Standard tem
[franquia gratuita](https://aws.amazon.com/step-functions/pricing/) de 4.000
transições por mês; o Athena cobra por dado escaneado (poucos KB aqui). O
**desafio extra** com o Glue Job custa cerca de **US$ 0,10–0,30** se você rodar.
Faça a **Limpeza** ao final.

## Tempo estimado

**45 minutos**: ~5 min de demo ao vivo do instrutor + ~40 min de prática
(passo 0 por script, ~3 min; desenho visual e execução, ~20 min; quebrar de
propósito, ~5 min; exportar e versionar o JSON, ~10 min).

## Resultado esperado

- Uma state machine `lab08-pipeline-gols` que **executa até `Succeed`** (grafo todo
  verde) e devolve os 5 times que mais marcaram em casa.
- Uma execução com **falha provocada** que passa por `Retry`, cai no `Catch` e
  **manda um e-mail** pelo SNS.
- O arquivo **`pipeline.asl.json`** exportado e versionado no Git, com um *diff*
  mostrando uma alteração sua.

## Ponto de parada seguro

Se o tempo acabar, pare **depois do passo 2** (a state machine rodou até
`Succeed`). Os passos 3 (falha provocada) e 4 (exportar o JSON) viram
demonstração do instrutor. Faça a **Limpeza** antes de sair.

## Desafio extra (1 ponto extra)

Troque o estado `TransformarAthena` (CTAS) por **Glue Job + Glue Crawler**:
`glue:startJobRun.sync` com o job `lab08-transforma-premier` (o passo 0 já o cria)
e depois `startCrawler` para catalogar o Parquet que o job grava em
`s3://SEU-BUCKET/parquet-glue/`. Quem fizer funcionar e **apresentar na próxima
aula** ganha **1 ponto extra**. Detalhes no [passo a passo](passo-a-passo.md#desafio-extra).

## Limpeza

Apague na ordem abaixo para não deixar nada cobrando ou assinando e-mail.

**No console:**

1. [Step Functions](https://console.aws.amazon.com/states/) > **State machines**:
   selecione `lab08-pipeline-gols` e clique em **Delete**.
2. [Amazon SNS](https://console.aws.amazon.com/sns/) > **Topics**: apague
   `lab08-falhas` (a assinatura some junto).
3. [Glue](https://console.aws.amazon.com/glue/) > **Data Catalog > Databases**: apague
   o database `lab08` (e, se fez o desafio extra, o crawler e o job
   `lab08-transforma-premier`).
4. [Amazon S3](https://console.aws.amazon.com/s3/): abra o seu bucket, **Empty** e
   depois **Delete**.
5. [IAM](https://console.aws.amazon.com/iam/) > **Roles**: apague
   `StepFunctionsLabRole`. A `GlueCrawlerLabRole` pode ficar se você for
   reutilizá-la.

<details>
<summary>⚡ Prefere o terminal (AWS CLI)? Clique para ver o script</summary>

```bash
# defina as variáveis do passo 0 (BUCKET, REGION, ACCOUNT_ID) antes
aws stepfunctions delete-state-machine \
  --state-machine-arn "arn:aws:states:${REGION}:${ACCOUNT_ID}:stateMachine:lab08-pipeline-gols"
aws sns delete-topic --topic-arn "arn:aws:sns:${REGION}:${ACCOUNT_ID}:lab08-falhas"
aws glue delete-database --name lab08
aws glue delete-job --job-name lab08-transforma-premier 2>/dev/null
aws glue delete-crawler --name lab08-crawler 2>/dev/null
aws s3 rb "s3://$BUCKET" --force
aws iam delete-role-policy --role-name StepFunctionsLabRole --policy-name Lab08Pipeline
aws iam delete-role --role-name StepFunctionsLabRole
```

</details>

## O que isso prova

Que **orquestração é sobre dependências e falhas**, não só "rodar na ordem": o
`Retry` e o `Catch` tornam o tratamento de erro **declarativo**, sem escrever
código de cola. Prova também a ponte com o mundo open source: o que no Airflow é
um DAG em Python, aqui é uma **máquina de estados** que você **desenha** e
**versiona como código**. Mesmo problema, dois modelos.
