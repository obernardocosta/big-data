# Lab 06 — Amazon EMR workshop

## Por que estamos fazendo isso

Nos slides vimos o EMR como o **cluster Hadoop/Spark gerenciado** da AWS. Aqui
você sobe um cluster, roda um ETL em Spark e (extra) orquestra os passos com
**Step Functions**. É onde computação e armazenamento se **desacoplam** na
prática: o cluster processa, os dados ficam no S3.

> **Este é o lab mais sensível do curso.** Em turma anterior ele falhou por
> **indisponibilidade de instâncias** na região. O instrutor valida o ambiente
> na véspera e tem um plano B pronto (ver [troubleshooting](troubleshooting.md)).
> Se o seu cluster não subir, avise na hora e não insista sozinho.

## O que você aprende aqui

- Por que o cluster **transient** (sobe, roda o job e desliga) é o padrão econômico, e quando um **long running** faria sentido.
- Papéis de **Master / Core / Task Node** e por que Task Node combina com Spot.
- **Dados no S3, cluster efêmero** (conector S3A no EMR Spark 8.x; EMRFS no 7.x): por que desacoplar storage e computação.
- Boas práticas de particionamento, formato e escala vistas em aula.

## Como este lab funciona

1. O instrutor faz uma **demo ao vivo** no console.
2. Você repete no **console**, seguindo o [passo a passo](passo-a-passo.md).
3. Cada passo tem o **script AWS CLI** recolhido, para travas ou para ganhar tempo.
   A preparação (gerar o CSV e o `etl.py`) usa o script como caminho principal.
4. Encontrou algo errado? [Abra uma issue](https://github.com/obernardocosta/big-data/issues/new?template=problema-no-lab.yml&title=%5BGDBD+Lab+06%5D+&labels=lab).

## Dados do lab

Dados **reais e atuais** da Premier League 2024/25 ([openfootball](https://github.com/openfootball/football.json), cópia no [repo data](https://github.com/obernardocosta/data/tree/main/football)).
O passo a passo gera o CSV cru a partir do JSON; o cluster EMR roda o ETL Spark
sobre ele.

## Pré-requisitos

| Item | Valor |
|---|---|
| Conta AWS | com acesso ao Console e à AWS CLI |
| Tipo de usuário | **IAM** (não use o usuário root) |
| Região | `us-east-1` (tenha uma região alternativa pronta — ver plano B) |
| Serviços | Amazon EMR, Amazon S3, Amazon EC2, IAM (e Step Functions no extra) |
| Pré-requisito | roles de serviço do EMR (`EMR_DefaultRole`, `EMR_EC2_DefaultRole`) |
| Ferramentas | AWS CLI v2 configurada (ou o AWS CloudShell) |

## Custo estimado

> **Custo aproximado: US$ 1.** O EMR cobra pelas **instâncias EC2 enquanto o
> cluster está de pé** (+ um fee do EMR). Um cluster pequeno e transient por
> ~30–60 min fica em torno de **US$ 1**. **Não deixe o cluster ligado.**

## Tempo estimado

**45 minutos**: ~5 min de demo ao vivo do instrutor + ~40 min de prática no console
(o cluster leva ~10 min para subir, rodar o step e desligar).
Os scripts AWS CLI (recolhidos em cada passo) servem para acelerar se o tempo apertar.

## Resultado esperado

Um cluster EMR transient que executa um ETL em Spark, grava Parquet no S3 e
**desliga sozinho** (e, no extra, uma Step Function orquestrando os steps).

## Ponto de parada seguro

Se o tempo acabar (ou instâncias não subirem), pare após o cluster ficar
`WAITING`/`RUNNING` e um step simples concluir. O **extra de Step Functions** é
opcional. Se o cluster não subir, **vá direto ao plano B** (demonstração) — não
queime tempo de aula tentando provisionar.

## Limpeza

**Encerre os clusters primeiro: é o que gera custo.**

**No console:**

1. [Amazon EMR](https://console.aws.amazon.com/emr/) > **Clusters**: se o
   `lab06-emr-transient` ainda estiver ativo (por exemplo, em **Waiting**),
   selecione-o e clique em **Terminate**. Confirme que o status final é **Terminated** e que não
   há nenhum cluster ativo (filtro **Active**).
2. [Amazon S3](https://console.aws.amazon.com/s3/): abra o seu bucket, **Empty** e
   depois **Delete**.
3. Se fez o extra: [AWS Step Functions](https://console.aws.amazon.com/states/),
   apague a máquina de estados que criou.

<details>
<summary>⚡ Prefere o terminal (AWS CLI)? Clique para ver o script</summary>

```bash
# ENCERRE O CLUSTER (é o que gera custo)
aws emr terminate-clusters --cluster-ids <CLUSTER_ID>

# confirme que terminou
aws emr describe-cluster --cluster-id <CLUSTER_ID> \
  --query 'Cluster.Status.State'

# confira que nada ficou ligado
aws emr list-clusters --active --query 'Clusters[].Id'

aws s3 rb s3://SEU-BUCKET/ --force
# remova a Step Function do extra, se criou
```

</details>

## O que isso prova

Que dá para rodar Hadoop/Spark de forma gerenciada e **econômica** desacoplando
cluster (efêmero) de armazenamento (S3 durável). É a base de processamento
pesada que alimenta o Data Lake da última aula.
