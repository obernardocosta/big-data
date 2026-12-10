# PDN Lab 01 (Lab A) — Troubleshooting

Erros comuns e como resolver. Não achou aqui? [Abra uma issue](https://github.com/obernardocosta/big-data/issues/new?template=problema-no-lab.yml&title=%5BPDN+Lab+01%5D+&labels=lab)
com o passo, o erro e um print.

## "is not authorized to perform: iam:PassRole" ao submeter o job

- Para submeter um job com uma **RuntimeRole**, seu usuário precisa de
  `iam:PassRole` sobre essa role. É o erro mais comum do EMR Serverless.

## O job falha com "AccessDenied" lendo o script ou gravando a saída

- A **RuntimeRole** (não o seu usuário) acessa o S3 durante o job. Garanta que
  ela tem leitura em `scripts/` e **escrita** em `out/`. No lab usamos
  `AmazonS3FullAccess`; em produção, restrinja ao bucket.

## A `EMRServerlessJobRole` não aparece em **Runtime role** ao submeter o job

- O console só lista roles cuja **trust policy** confia em
  `emr-serverless.amazonaws.com`. Confira em [IAM](https://console.aws.amazon.com/iam/)
  > **Roles** > `EMRServerlessJobRole` > aba **Trust relationships**. Se a role
  não existe ou confia em outro serviço, rode no
  [CloudShell](https://us-east-1.console.aws.amazon.com/cloudshell/home?region=us-east-1)
  o script recolhido do **passo 2** (cria a role com a trust certa e o S3).
- Depois de criar, **recarregue a página** do Submit job run (a lista não se
  atualiza sozinha).

## "The specified role cannot be assumed by EMR Serverless"

- A trust policy da RuntimeRole precisa permitir o principal
  `emr-serverless.amazonaws.com`. Confira o `trust-emrs.json` do passo 2.

## O job fica em "PENDING"/"SCHEDULED" antes de rodar

- Normal: a Application aloca capacidade sob demanda. Em jobs pequenos, boa parte
  do tempo é esse provisionamento. Acompanhe com
  `aws emr-serverless get-job-run --application-id <APP> --job-run-id <ID>
   --query 'jobRun.state'`.

## O job falha por falta de uma lib Python

- É o desafio do passo 6 (opcional, ponto extra). Empacote as dependências (virtualenv + `venv-pack`) e
  referencie via `--archives`/`spark.archives`, ou use `--py-files`. Siga o
  exemplo **Python Dependencies** em `emr-serverless-samples`.

## "ValidationException: release label"

- Use um `--release-label` válido (ex.: `emr-spark-8.0.0`). Versões muito antigas ou
  inexistentes são recusadas. Consulte as versões disponíveis na região.

## Como ver os logs do job

- Configure um destino de logs (S3/CloudWatch) na Application ou no job run, e
  veja `stdout`/`stderr` do driver lá. Sem destino de log, o diagnóstico fica
  limitado ao `stateDetails` do `get-job-run`.

## "must be in of the following statuses [CREATED, STOPPED]" ao apagar a Application

- Depois de um job, a Application fica **Started** (ela só para sozinha após ~15
  min ociosa). Clique em **Actions > Stop**, espere **Stopped** e então
  **Delete**. No terminal, o script da Limpeza já faz `stop-application` e espera.

## "The specified method is not allowed against this resource" ao abrir o Parquet no S3

- É o **S3 Select** ("Query with S3 Select"), que a AWS encerrou para contas
  novas. Não é erro do job. Baixe o `part-...parquet` e abra no
  [Parquet Reader](https://parquetreader.com) (passo 5).

## Tenho medo de custo esquecido

- O EMR Serverless **não deixa cluster ocioso cobrando** — a cobrança é por
  recurso **durante o job**. Ainda assim, apague a Application e o bucket na
  limpeza. Confira: `aws emr-serverless list-applications`.

## Plano B — EMR Serverless indisponível ou sem orçamento

1. Troque a região e confira a quota em
   [Service Quotas](https://console.aws.amazon.com/servicequotas/) (EMR Serverless).
2. Sem orçamento, conduza como **demonstração** a partir de um job já executado
   (mostre `get-job-run` em `SUCCESS` e a saída no S3) e os exemplos do
   repositório oficial. O conceito (Spark sem cluster + RuntimeRole por job) é
   aprendido mesmo sem submeter ao vivo.
