# PDN Lab 02 (Lab B) — Troubleshooting

Não achou seu erro aqui? [Abra uma issue](https://github.com/obernardocosta/big-data/issues/new?template=problema-no-lab.yml&title=%5BPDN+Lab+02%5D+&labels=lab)
com o passo, o erro e um print.

## "Your Firehose stream was not created ... Firehose is unable to assume role"

- Acontece na **1ª tentativa pelo console**: ele cria a role
  `KinesisFirehoseServiceRole-...` e já tenta usá-la antes de o IAM propagar.
  Espere ~15 s e clique em **Create Firehose stream** de novo (visto no teste
  real; a 2ª tentativa funciona). Pelo script, o `sleep 15` antes do
  `create-delivery-stream` cuida disso; se ainda falhar, rode-o de novo.

## Os arquivos demoram ~5 min para aparecer no S3

- O **Buffer interval** ficou no padrão (300 s). A seção **Buffer hints...** vem
  **recolhida** no console: abra-a e use 1 MiB / 60 s (passo 3, item 6).

## O Spark Streaming (passo 6) falha com "does not support Complete output mode"

- O sink de arquivo (Parquet) só aceita `append`, e agregação sem watermark exige
  `complete`. O `stream_job.py` do passo a passo usa `foreachBatch` para regravar
  o placar a cada micro-batch. Se você copiou uma versão antiga, atualize.
- Se o job termina sem ler nada: o Firehose grava em `eventos/AAAA/MM/DD/HH/`, e
  o file source não desce em subpastas. O script usa o glob `*/*/*/*/`.

## Os eventos não aparecem no S3

- **É buffering, não erro.** O Firehose entrega por tamanho (~1 MB) ou tempo
  (~60s, como configurado). Com poucos eventos, o gatilho é o **tempo** — espere
  ~1 min e liste de novo.
- Confirme que o Firehose tem a fonte apontando para o **ARN do stream** certo e
  que a **role do Firehose** (a que o console criou, ou a `FirehoseLabRole` se você usou o script) tem acesso ao bucket.

## "AccessDenied" / o Firehose não grava no S3

- Quem grava é a **role do Firehose**, não o seu usuário. Essa role (criada pelo
  console em **Create or update IAM role**, ou a `FirehoseLabRole` do script)
  precisa de escrita no bucket (`AmazonS3FullAccess` no lab) e leitura do Kinesis
  (`AmazonKinesisReadOnlyAccess`). Para criá-la, seu usuário precisa de
  `iam:PassRole`.

## O produtor falha com "ProvisionedThroughputExceeded"

- Você excedeu a capacidade do shard (1 MB/s ou 1000 reg/s). O produtor já usa
  `time.sleep(0.2)`; aumente o intervalo ou adicione shards (lembre do custo).

## "ResourceInUseException" ao criar o stream

- Já existe um stream com esse nome (reexecução). Apague antes:
  `aws kinesis delete-stream --stream-name lab-pdn-stream --enforce-consumer-deletion`.

## O produtor não conecta / `boto3` ausente

- Instale: `python3 -m pip install boto3`. Confirme credencial com
  `aws sts get-caller-identity` (o boto3 usa a mesma credencial da CLI).

## A fonte de dados (repo data) não respondeu

- Pode ser rede/proxy. Tenha um JSON de backup local e aponte o produtor para o
  arquivo (troque a leitura da URL por `open('jogos.json')`). Se a fonte
  estiver fora do ar, avise o instrutor.

## (Spark) O job Structured Streaming não produz agregados

- Confirme que **há arquivos** em `eventos/` (o Firehose já entregou) antes de
  rodar o Spark. Sem arquivos, o stream fica ocioso.
- O **checkpoint** precisa de um caminho limpo por execução. Se reexecutar, use
  um novo prefixo de `checkpointLocation` ou limpe o anterior.
- `outputMode("complete")` recalcula o agregado inteiro a cada micro-batch — ok
  para o lab; em produção, considere `update` + sink adequado.

## (Spark) O job encerra sozinho

- É esperado: o `trigger(availableNow=True)` processa os arquivos que já estão em
  `eventos/` (um micro-batch por arquivo) e **para sozinho**, para não deixar job
  de streaming consumindo recurso. Chegaram arquivos novos depois? Rode o job de
  novo **sem apagar** o `checkpoint/`: ele processa só os novos.

## (Spark) O job deu Success mas não processou nada / `agregados/` vazio

- O `checkpoint/` de uma rodada anterior marca os arquivos como já lidos. Para
  recomeçar do zero, apague `checkpoint/` e `agregados/` e rode de novo.

## Tenho medo de custo esquecido

- **O shard cobra por hora enquanto o stream existir**, mesmo sem tráfego. Apague
  stream e Firehose na limpeza. Confira: `aws kinesis list-streams` e
  `aws firehose list-delivery-streams`.

## Plano B — sem orçamento / serviço indisponível

1. Troque a região e confira as quotas em
   [Service Quotas](https://console.aws.amazon.com/servicequotas/) (Kinesis, Firehose).
2. Sem orçamento, conduza como **demonstração**: produza alguns eventos, mostre o
   S3 populado e rode o Spark sobre um `eventos/` já existente. O conceito
   (ingestão gerenciada + Spark em micro-batches) é aprendido sem manter o stream
   ligado por muito tempo.
