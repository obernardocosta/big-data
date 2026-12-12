# PDN Lab 02 (Lab B) — Streaming: Kinesis + Firehose + Spark

## Por que estamos fazendo isso

Vocês acabaram de ver **Spark Streaming**. Na Aula 2 vimos o equivalente
gerenciado na AWS: **Kinesis Data Streams** (ingestão) + **Firehose** (entrega).
Neste lab você monta um pipeline de streaming de verdade e consome o **mesmo
stream de duas formas**, fechando a ponte "Spark Streaming → streaming na nuvem":

```
produtor (eventos de jogos reais) → Kinesis Data Stream
        ├─ Firehose → S3        (gerenciado, sem código)
        └─ Spark Structured Streaming lê o S3 em micro-batches → agregados
```

## O que você aprende aqui

- Como um **Data Stream** organiza dados em **shards** e como produzir eventos.
- Como o **Firehose** faz *buffering* e entrega no S3 com zero código.
- Como o **Spark Structured Streaming** processa o que aterrissa no S3 em
  **micro-batches** — o mesmo Spark Streaming, agora sobre dados da nuvem.
- Por que o padrão "Firehose aterrissa, Spark processa" é comum em produção.

## Como este lab funciona

1. O instrutor faz uma **demo ao vivo** no console.
2. Você repete no **console**, seguindo o [passo a passo](passo-a-passo.md). Os
   passos de código (produtor e job Spark) usam o **script como caminho principal**.
3. Os demais passos têm o **script AWS CLI** recolhido, para travas ou para ganhar tempo.
4. Encontrou algo errado? [Abra uma issue](https://github.com/obernardocosta/big-data/issues/new?template=problema-no-lab.yml&title=%5BPDN+Lab+02%5D+&labels=lab).

## Dados do lab

Eventos derivados de **jogos reais e atuais** da Premier League 2024/25
([openfootball](https://github.com/openfootball/football.json), cópia no [repo data](https://github.com/obernardocosta/data/tree/main/football)):

```
https://raw.githubusercontent.com/obernardocosta/data/main/football/premier-league/2024-25/en.1.json
```

Um produtor lê esses jogos e os **reproduz como um stream** de eventos (um gol/
partida por vez), simulando tempo real a partir de dados abertos e recentes.

## Pré-requisitos

| Item | Valor |
|---|---|
| Conta AWS | Console + AWS CLI |
| Tipo de usuário | **IAM** (não use root) |
| Região | `us-east-1` (ajuste se necessário) |
| Serviços | Kinesis Data Streams, Kinesis Data Firehose, S3, IAM, EMR Serverless |
| Pré-requisito | role do Firehose (S3) e a Application EMR Serverless do Lab A |
| Ferramentas | AWS CLI v2; Python 3 (produtor) |

## Custo estimado

> **Centavos a ~US$ 0,50.** 1 shard por ~1h (frações de dólar), Firehose por GB
> (mínimo aqui) e um job Spark curto no EMR Serverless. **O shard cobra enquanto
> o stream existir** — faça a **Limpeza**.

## Tempo estimado

- **Aula 2:** ~1h05 (~5 min de demo ao vivo + ~1h de prática) para Kinesis +
  Firehose → S3. O produtor leva ~2 min e os arquivos aparecem no S3 ~1 min depois.
- **Sábado (Aula 3):** ~40 min para a parte **Spark**, reusando o EMR Serverless do
  Lab A.

## Resultado esperado

1. Eventos produzidos aparecendo no S3 via **Firehose**.
2. Um job **Spark Structured Streaming** lendo esse S3 e gravando **agregados**
   (ex.: gols por time) de forma incremental.

## Ponto de parada seguro

- **Aula 2:** pare quando os eventos aparecerem no S3 (fim do Firehose).
- **Sábado:** pare quando o Spark gravar o primeiro micro-batch de agregados.

## Limpeza

> ⚠ **Ao terminar a aula 2, apague só o stream e o Firehose** (o shard cobra por
> hora, mesmo sem tráfego). **Não apague o seu bucket**: os eventos em
> `eventos/` são a entrada do Spark no sábado
> ([passo 6](https://github.com/obernardocosta/big-data/blob/main/disciplinas/pdn/labs/lab-02-streaming/passo-a-passo.md#6-sábado-spark-structured-streaming-lendo-o-s3)). A Application e a
> role do Lab A também ficam. O resto vai na **limpeza geral, depois da aula de
> sábado**.

### Ao terminar a aula 2: stream e Firehose

**No console:**

1. [Amazon Data Firehose](https://console.aws.amazon.com/firehose/): selecione
   `lab-pdn-firehose` e clique em **Delete**.
2. [Amazon Kinesis](https://console.aws.amazon.com/kinesis/) > **Data streams**:
   selecione `lab-pdn-stream` e clique em **Actions > Delete** (ou **Delete**).

**Como saber que deu certo:** as listas de **Data streams** e de **Firehose
streams** ficam vazias. O seu bucket continua com a pasta `eventos/`.

<details>
<summary>⚡ Prefere o terminal (AWS CLI)? Clique para ver o script</summary>

```bash
aws firehose delete-delivery-stream --delivery-stream-name lab-pdn-firehose
aws kinesis delete-stream --stream-name lab-pdn-stream --enforce-consumer-deletion

# confira que nada ficou (as duas listas devem vir vazias)
aws kinesis list-streams --query StreamNames
aws firehose list-delivery-streams --query DeliveryStreamNames
```

</details>

### Limpeza geral (depois da aula de sábado)

Faça esta parte só depois da Aula 3, quando o Spark do passo 6 já rodou.

**No console:**

1. [Amazon S3](https://console.aws.amazon.com/s3/): selecione o seu bucket, clique
   em **Empty** e depois em **Delete**.
2. A Application EMR Serverless e a `EMRServerlessJobRole` são do Lab A: veja a
   [Limpeza geral do PDN Lab 01](https://github.com/obernardocosta/big-data/blob/main/disciplinas/pdn/labs/lab-01-emr-serverless/README.md#limpeza-geral-depois-da-aula-de-sábado).
3. [IAM](https://console.aws.amazon.com/iam/) > **Roles**: apague a role que o
   console criou para o Firehose (nome começa com `KinesisFirehoseServiceRole-lab-pdn`)
   ou a `FirehoseLabRole`, se usou o script. Em **Policies**, apague também a
   `KinesisFirehoseServicePolicy-lab-pdn-...` que o console criou junto.

<details>
<summary>⚡ Prefere o terminal (AWS CLI)? Clique para ver o script</summary>

```bash
aws s3 rb "s3://$BUCKET" --force        # esvazia e apaga o bucket

# role criada pelo script do passo 3
aws iam detach-role-policy --role-name FirehoseLabRole \
  --policy-arn arn:aws:iam::aws:policy/AmazonS3FullAccess
aws iam detach-role-policy --role-name FirehoseLabRole \
  --policy-arn arn:aws:iam::aws:policy/AmazonKinesisReadOnlyAccess
aws iam delete-role --role-name FirehoseLabRole
# a Application EMR Serverless e a EMRServerlessJobRole: limpeza geral do Lab A
```

</details>

## O que isso prova

Que o streaming que vocês viram em Spark tem um **equivalente gerenciado** na
AWS, e que os dois mundos se combinam: o Firehose aterrissa os dados e o **Spark
Structured Streaming** os processa em micro-batches — sem servidor de streaming
para operar.
