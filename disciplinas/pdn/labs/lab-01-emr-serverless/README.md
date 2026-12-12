# PDN Lab 01 (Lab A) — EMR Serverless (PySpark)

## Por que estamos fazendo isso

Na Aula 1 vimos que o **EMR Serverless** roda Spark **sem** você gerenciar
cluster: a abstração vira recurso (vCPU/RAM) e cada job tem sua **RuntimeRole**.
Neste lab você cria uma **Application**, submete um **job PySpark** e observa o
modelo serverless na prática — o passo
natural depois do EMR tradicional da GDBD.

## O que você aprende aqui

- Criar uma **Application** EMR Serverless (tipo Spark).
- Submeter um **job run** com uma **RuntimeRole** por job (menor privilégio).
- (Desafio extra, 1 ponto extra) Empacotar e enviar **dependências Python** para o job.
- (Extra) Rodar uma **Hive query** no EMR Serverless.

## Como este lab funciona

1. O instrutor faz uma **demo ao vivo** no console.
2. Você repete no **console**, seguindo o [passo a passo](passo-a-passo.md).
3. Cada passo tem o **script AWS CLI** recolhido, para travas ou para ganhar tempo.
4. Encontrou algo errado? [Abra uma issue](https://github.com/obernardocosta/big-data/issues/new?template=problema-no-lab.yml&title=%5BPDN+Lab+01%5D+&labels=lab).

## Dados do lab

Usamos dados **públicos e atuais** da Premier League (temporada 2024/25) do
projeto open source **openfootball** (domínio público), copiado no repo **[data](https://github.com/obernardocosta/data)**:

```
https://raw.githubusercontent.com/obernardocosta/data/main/football/premier-league/2024-25/en.1.json
```

O job PySpark lê esse JSON de jogos reais e calcula agregados (ex.: gols por
time). O dado é baixado do nosso repo de dados (**data**), uma cópia exata da fonte aberta.

## Pré-requisitos

| Item | Valor |
|---|---|
| Conta AWS | com acesso ao Console e à AWS CLI |
| Tipo de usuário | **IAM** (não use o usuário root) |
| Região | `us-east-1` (ajuste se sua turma usar outra) |
| Serviços | Amazon EMR Serverless, Amazon S3, IAM |
| Pré-requisito | uma **RuntimeRole** (job role) com acesso ao S3 do lab |
| Ferramentas | AWS CLI v2 configurada |
| Base oficial | [aws-samples/emr-serverless-samples](https://github.com/aws-samples/emr-serverless-samples) |

## Custo estimado

> **Centavos a ~US$ 0,50.** O EMR Serverless cobra por **vCPU-hora** e
> **GB-hora** enquanto o job roda — jobs pequenos deste lab custam frações de
> dólar e **não há cluster ocioso** cobrando. Ainda assim, faça a **Limpeza**.

## Tempo estimado

**1h25**: ~5 min de demo ao vivo do instrutor + ~1h20 de prática no console (é o
lab principal da Aula 1; inclui pré-requisitos). O job em si leva **~3 min**
(boa parte é o provisionamento sob demanda). Os scripts AWS CLI (recolhidos
em cada passo) servem para acelerar se o tempo apertar.

## Resultado esperado

Um job PySpark concluído (`SUCCESS`) numa Application EMR Serverless, com a saída
gravada no S3. A saída é o total de gols em
casa por time (dados reais 2024/25): no topo, **Manchester City FC 43**,
**Liverpool FC 42** e **Newcastle United FC 40**.

## Ponto de parada seguro

Se o tempo acabar, pare com o **job PySpark** concluído. O **desafio de
dependências Python** (ponto extra) e o **extra de Hive** são opcionais.

## Limpeza

> ⚠ **Não apague nada ao terminar a aula 1.** A Application `lab-pdn-emrs`, a
> role `EMRServerlessJobRole` e o seu bucket são **reaproveitados no sábado**, no
> [passo 6 do Lab B](https://github.com/obernardocosta/big-data/blob/main/disciplinas/pdn/labs/lab-02-streaming/passo-a-passo.md#6-sábado-spark-structured-streaming-lendo-o-s3) (Spark Streaming).
> Parados, eles não cobram: a Application só cobra enquanto um job roda, e o
> bucket custa centavos por GB. Quem apagou antes da hora encontra no passo 6 como
> recriar em ~5 min.

**Ao terminar a aula 1:** só confira em **EMR Serverless > `lab-pdn-emrs` > Job
runs** que nenhum job ficou rodando (se ficou, **Cancel**).

### Limpeza geral (depois da aula de sábado)

Faça esta parte só depois da Aula 3, quando o Spark do Lab B já rodou.

**No console:**

1. [Amazon EMR](https://console.aws.amazon.com/emr/) > **EMR Serverless**: abra a
   Application `lab-pdn-emrs`, cancele jobs em andamento (**Job runs**), clique em
   **Actions > Stop** e espere o estado **Stopped** (a AWS não deixa apagar uma
   Application **Started**); só então **Actions > Delete**.
2. [Amazon S3](https://console.aws.amazon.com/s3/): selecione o seu bucket, clique
   em **Empty** e depois em **Delete**.
3. [IAM](https://console.aws.amazon.com/iam/) > **Roles**: apague a
   `EMRServerlessJobRole`.

<details>
<summary>⚡ Prefere o terminal (AWS CLI)? Clique para ver o script</summary>

```bash
# a Application precisa estar STOPPED (ou CREATED) para ser apagada: depois de
# um job ela fica STARTED. Pare, espere e so entao apague.
APP_ID=$(aws emr-serverless list-applications \
  --query 'applications[?name==`lab-pdn-emrs`].id' --output text)
aws emr-serverless stop-application --application-id "$APP_ID"
while [ "$(aws emr-serverless get-application --application-id "$APP_ID" \
  --query application.state --output text)" != "STOPPED" ]; do sleep 5; done
aws emr-serverless delete-application --application-id "$APP_ID"

aws s3 rb "s3://$BUCKET" --force   # esvazia e apaga o bucket
# a RuntimeRole do lab (tambem usada no Lab B)
aws iam detach-role-policy --role-name EMRServerlessJobRole \
  --policy-arn arn:aws:iam::aws:policy/AmazonS3FullAccess
aws iam delete-role --role-name EMRServerlessJobRole
```

</details>

## O que isso prova

Que dá para rodar Spark em escala **sem operar cluster**: a Application sobe
capacidade sob demanda e a solta depois, e a **RuntimeRole por job** aplica menor
privilégio de verdade. É o EMR da GDBD, sem o peso operacional.
