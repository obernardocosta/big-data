# Lab 06 — Passo a passo

> **Como usar este roteiro**
>
> 1. Assista à **demo ao vivo** do instrutor (ele mostra a criação do cluster no
>    console, passo 3, uma vez).
> 2. Repita você mesmo **no console da AWS**, seguindo as instruções de cada passo.
> 3. Travou ou está sem tempo? Os passos têm um bloco **"Prefere o terminal?"**
>    (recolhido) com o mesmo passo em **AWS CLI**. Clique para abrir. A
>    preparação (passo 1) usa o script como caminho principal, e o texto explica
>    por quê.
>
> ⚠️ **Aviso:** a AWS muda nomes de menus e botões com frequência. Se algo não
> estiver exatamente como descrito, procure pelo **objetivo** do passo, use o
> script recolhido ou abra uma issue (link no fim). Isso também ajuda os próximos alunos.

> **Custo:** o passo 3 **sobe o cluster** e aí começa a cobrança (~US$ 1 total).
> O cluster é criado com encerramento automático (transient): some sozinho ao
> acabar os steps. Ainda assim, confira a limpeza.

**Console da AWS:** <https://console.aws.amazon.com/> · região **N. Virginia
(`us-east-1`)**, confira no canto superior direito. O serviço do lab é o
[Amazon EMR](https://console.aws.amazon.com/emr/).

Os passos de script rodam no terminal ou no
[AWS CloudShell](https://us-east-1.console.aws.amazon.com/cloudshell/home?region=us-east-1)
(terminal no navegador, já com a AWS CLI e o Python). Defina as variáveis:

```bash
export BUCKET="gdbd-lab06-$(whoami)-$RANDOM"
export REGION="us-east-1"
echo "$BUCKET"   # anote este nome: você vai usá-lo nos passos seguintes
```

> **Antes de começar, confira a quota.** O cluster do lab usa 2 × `m5.xlarge`
> = 8 vCPUs. Em [Service Quotas > EC2](https://console.aws.amazon.com/servicequotas/home/services/ec2/quotas),
> procure **Running On-Demand Standard (A, C, D, H, I, M, R, T, Z) instances**
> (código `L-1216C47A`) e veja se o valor aplicado é de pelo menos 8 vCPUs.

## 1. Preparar dados e script no S3

**Porquê:** o cluster lê/escreve direto no S3 (conector S3A no EMR Spark 8.x; EMRFS nas releases 7.x). Dados e código ficam lá, o
cluster é descartável.

Este passo é **preparação**, não conceito do lab: gerar o CSV a partir do JSON
(com `curl` + Python) e escrever o `etl.py` não têm equivalente simples no
console. Por isso aqui o **script é o caminho principal** (ele também cria o
bucket no [Amazon S3](https://console.aws.amazon.com/s3/)):

```bash
aws s3 mb "s3://$BUCKET" --region "$REGION"

# CSV cru REAL: Premier League 2024/25 (openfootball, cópia no repo data)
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

cat > etl.py <<'PY'
from pyspark.sql import SparkSession
import sys
spark = SparkSession.builder.appName("lab06-emr").getOrCreate()
df = (spark.read.option("header", True).csv(sys.argv[1])
      .select("Date", "HomeTeam", "AwayTeam", "FTHG", "FTAG"))
df.write.mode("overwrite").option("compression", "gzip").parquet(sys.argv[2])
spark.stop()
PY
aws s3 cp etl.py "s3://$BUCKET/scripts/etl.py"
```

**Como saber que deu certo:** no S3, o seu bucket tem `raw/premier.csv` e
`scripts/etl.py`.

## 2. Garantir as roles de serviço do EMR

**Porquê:** o EMR precisa de duas roles padrão (uma para o serviço, outra para
as instâncias EC2). Criá-las não gera custo.

**No console:**

1. No [IAM](https://console.aws.amazon.com/iam/) > **Roles**, procure por
   `EMR_DefaultRole` e `EMR_EC2_DefaultRole`. Se as duas já existem, siga para o
   passo 3.
2. Se não existem, o assistente **Create cluster** do passo 3 oferece criá-las
   (em **Security configuration and permissions**, opções do tipo
   **Create a service role** e **Create an instance profile**, dependendo da
   versão do console). Também dá para criá-las pelo script abaixo.

**Como saber que deu certo:** as duas roles aparecem na lista de Roles do IAM.
Se acabaram de nascer, espere cerca de 20 segundos antes do passo 3 (propagação
do IAM).

<details>
<summary>⚡ Prefere o terminal (AWS CLI) ou está sem tempo? Clique para ver o script</summary>

```bash
aws emr create-default-roles

# Na 1a vez, as roles e o instance profile acabaram de nascer e levam alguns
# segundos para propagar no IAM. Sem esta pausa o create-cluster do passo 3
# falha com "Invalid InstanceProfile: EMR_EC2_DefaultRole" (visto no teste real).
sleep 20
```

</details>

## 3. Subir um cluster TRANSIENT com um step de ETL (AQUI começa o custo)

**Porquê:** este é o ponto do lab. O encerramento automático faz o cluster se
encerrar ao fim dos steps — o padrão econômico (transient). Usamos poucas
instâncias pequenas para manter perto de US$ 1.

**No console:**

1. Abra o [Amazon EMR](https://console.aws.amazon.com/emr/) e clique em
   **Create cluster** (em **EMR on EC2 > Clusters**, dependendo da versão do console).
2. **Name and applications > Name:** `lab06-emr-transient`.
3. **Amazon EMR release:** deixe `emr-spark-8.0.0` (o padrão do console). Em
   **Application bundle**, escolha **Spark**. Deixe **Spark Connect endpoint**
   desmarcado.
   > `emr-spark-8.x` é o
   > [AWS runtime for Apache Spark](https://docs.aws.amazon.com/emr/latest/ReleaseGuide/emr-spark800-release.html):
   > Spark 4.0, com YARN e HDFS por baixo, mas sem Hive, Presto/Trino, HBase e
   > Flink como aplicações (para esses, a AWS mantém a linha `emr-7.x`). O acesso
   > ao S3 passa a ser pelo conector **S3A**, no lugar do EMRFS.
4. **Cluster configuration > Uniform instance groups:** o console já vem com
   **Primary**, **Core** e um **Task - 1**, todos `r9g.xlarge`. Ajuste assim:

   | Grupo | O que fazer |
   |---|---|
   | **Primary** | troque o tipo para `m5.xlarge` |
   | **Core** | troque o tipo para `m5.xlarge` |
   | **Task - 1** | clique em **Remove instance group** (este lab não usa Task) |

   Em **Cluster scaling and provisioning**, deixe **Set cluster size manually**
   com **Core = 1** (2 instâncias no total). **Networking:** deixe a VPC e a
   subnet padrão.
5. **Steps** (adicionar o ETL): clique em **Add** e preencha:
   - **Type:** `Spark application` · **Name:** `ETL`
   - **Application location:** `s3://SEU-BUCKET/scripts/etl.py`
   - **Arguments:** `s3://SEU-BUCKET/raw/ s3://SEU-BUCKET/parquet/`
   - **Action if step fails:** `Continue`
6. **Cluster termination and node replacement > Termination option:** as opções
   são excludentes, escolha **só uma**:

   | Opção na tela | Neste cluster (passo 3) |
   |---|---|
   | Manually terminate cluster | **não** |
   | **Automatically terminate the cluster after the last step ends** | **SIM, esta** (é o que o torna *transient*) |
   | Automatically terminate cluster after idle time (recommended), com `01:00:00` | **não**: vem **marcada por padrão**; com ela o cluster fica ligado (e cobrando) até 1 h depois do step |

   > *Idle time* serve para cluster **long running** (interativo), que este lab
   > não usa. Deixe **Use termination protection** desligado.
7. **Cluster logs:** **Publish cluster-specific logs to Amazon S3** já vem
   marcado com um bucket `aws-logs-...`; troque o **Amazon S3 location** para
   `s3://SEU-BUCKET/logs/` (troque `SEU-BUCKET` pelo valor de `$BUCKET`).
8. **Segurança e permissões** (dois blocos, quase no fim da página):
   - **Security configuration and EC2 key pair:** deixe **Security
     configuration** e **Amazon EC2 key pair for SSH to the cluster** vazios:
     este lab não entra no cluster por SSH. O aviso amarelo sobre a chave pode
     ser ignorado.
   - **Identity and Access Management (IAM) roles - required:**
     - **Amazon EMR service role:** **Choose an existing service role** >
       **Service role** = `EMR_DefaultRole`.
     - **EC2 instance profile for Amazon EMR:** **Choose an existing instance
       profile** > **Instance profile** = `EMR_EC2_DefaultRole`.
     - **Custom automatic scaling role:** deixe vazio.
     - (As duas roles foram criadas no passo 2. Sem elas, o **Summary** à direita
       avisa "You must choose a service role and instance profile".)
9. Clique em **Create cluster**.


**Como saber que deu certo:** a página do cluster mostra o status **Starting** e,
depois de alguns minutos, **Running** e **Terminating/Terminated** (ao fim do step).
Anote o **Cluster ID** (`j-...`). **Se o step terminou e o cluster ficou em
Waiting**, a opção errada foi marcada (idle time): encerre já em **Terminate**.

<details>
<summary>⚡ Prefere o terminal (AWS CLI) ou está sem tempo? Clique para ver o script</summary>

```bash
CLUSTER_ID=$(aws emr create-cluster \
  --name "lab06-emr-transient" \
  --release-label emr-spark-8.0.0 \
  --applications Name=Spark \
  --instance-type m5.xlarge --instance-count 2 \
  --use-default-roles \
  --auto-terminate \
  --log-uri "s3://$BUCKET/logs/" \
  --steps "Type=Spark,Name=ETL,ActionOnFailure=CONTINUE,Args=[s3://$BUCKET/scripts/etl.py,s3://$BUCKET/raw/,s3://$BUCKET/parquet/]" \
  --region "$REGION" --query 'ClusterId' --output text)

echo "Cluster: $CLUSTER_ID"
```


</details>

## 4. Acompanhar o cluster e o step

**Porquê:** validar que o ETL rodou. Como é transient, o cluster vai para
`TERMINATING` depois do step.

**No console:**

1. No [Amazon EMR](https://console.aws.amazon.com/emr/), abra o cluster
   `lab06-emr-transient` e veja o **Status** na aba **Summary**.
2. Abra a aba **Steps** e acompanhe o step `ETL`: `Pending` → `Running` →
   `Completed`.

**Como saber que deu certo:** o step `ETL` está **Completed** e, em seguida, o
cluster vai para **Terminating** e **Terminated**. Se o step der **Failed**, veja
os logs em `s3://SEU-BUCKET/logs/` e o [troubleshooting](troubleshooting.md).

<details>
<summary>⚡ Prefere o terminal (AWS CLI) ou está sem tempo? Clique para ver o script</summary>

```bash
aws emr describe-cluster --cluster-id "$CLUSTER_ID" \
  --query 'Cluster.Status.State'

aws emr list-steps --cluster-id "$CLUSTER_ID" \
  --query 'Steps[].{Nome:Name,Estado:Status.State}'
```

</details>

## 5. Conferir a saída no S3

**No console:** no [Amazon S3](https://console.aws.amazon.com/s3/), abra o seu
bucket > pasta `parquet/`.

**Como saber que deu certo:** a pasta tem arquivos `part-...parquet` (e um
`_SUCCESS`).

<details>
<summary>⚡ Prefere o terminal (AWS CLI) ou está sem tempo? Clique para ver o script</summary>

```bash
aws s3 ls "s3://$BUCKET/parquet/" --recursive
```

</details>

## 6. (Extra/desafio) Orquestrar com Step Functions

**Porquê:** liga a Aula 4 (orquestração) ao EMR. A ideia: uma Step Function que
cria o cluster, adiciona o step e aguarda o término.

- No console do [AWS Step Functions](https://console.aws.amazon.com/states/),
  monte uma máquina de estados com os estados
  `createCluster → addStep → (sync) → terminateCluster`.
- **Desafio:** fazer funcionar **sem** solicitar o template pronto — montando a
  partir da documentação dos
  [conectores de EMR no Step Functions](https://docs.aws.amazon.com/step-functions/latest/dg/connect-emr.html).

## Limpeza

> **Não deixe cluster ligado: é ele que gera custo.** Como o cluster do passo 3 é
> transient, ele some ao fim dos steps, mas confira. Siga a seção
> [**Limpeza** do README deste lab](https://github.com/obernardocosta/big-data/blob/main/disciplinas/gdbd/labs/lab-06-emr-workshop/README.md#limpeza).

## Encontrou um problema neste lab?

Um passo não bate com o que você vê no console, um menu mudou de nome ou algo
deu erro? **Abra uma issue** e ajude a melhorar a disciplina:
[abrir issue sobre o GDBD Lab 06](https://github.com/obernardocosta/big-data/issues/new?template=problema-no-lab.yml&title=%5BGDBD+Lab+06%5D+&labels=lab).
Diga o passo, o que esperava e o que aconteceu (um print ajuda).
