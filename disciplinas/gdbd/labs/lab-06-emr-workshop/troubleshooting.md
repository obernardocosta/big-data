# Lab 06 — Troubleshooting

Este é o lab mais sensível do curso. O instrutor valida o ambiente na véspera,
mas capacidade e quota variam na hora. Não achou o seu caso aqui?
[Abra uma issue](https://github.com/obernardocosta/big-data/issues/new?template=problema-no-lab.yml&title=%5BGDBD+Lab+06%5D+&labels=lab)
com o passo, o erro e um print.

## O cluster fica em "STARTING" e depois falha / instâncias não sobem

**Este foi o incidente de uma turma anterior.** Causas e saídas:

- **Capacidade insuficiente na região/AZ** (`Insufficient capacity`): a AWS não
  tem a instância naquele momento. Soluções:
  1. Troque o **tipo de instância** (ex.: `m5.xlarge` → `m4.xlarge` → `m5a.xlarge`).
  2. Troque a **região** (`us-east-1` → `us-east-2` → `sa-east-1`) e tente de novo
     (confira a quota na nova região em [Service Quotas](https://console.aws.amazon.com/servicequotas/home/services/ec2/quotas)).
  3. Não use Spot para o Master/Core neste lab (Spot some sob demanda); deixe
     Spot só para Task Node, se usar.
- **Quota de vCPU estourada**: peça aumento em Service Quotas (código
  `L-1216C47A`) com antecedência — não dá para resolver na hora da aula.

## "You must specify a key pair" / não consigo SSH

- O SSH é **opcional** neste lab. Para usar, informe um par de chaves existente
  (`--ec2-attributes KeyName=...`) e libere a **porta 22** no Security Group
  **só para o seu IP** (nunca `0.0.0.0/0`).

## Não consigo conectar no EMR Notebooks

- **Você está como root.** O EMR Notebooks **exige usuário IAM**. Entre com um
  usuário IAM com as permissões de EMR/EC2/S3.

## "EMR_DefaultRole is invalid" / roles ausentes

- Rode `aws emr create-default-roles` (não gera custo) antes de criar o cluster.
  Isso cria `EMR_DefaultRole` e `EMR_EC2_DefaultRole`.

## O step de Spark falhou (step FAILED)

- Veja os logs em `s3://SEU-BUCKET/logs/` (configurado via `--log-uri`) ou no
  console do EMR. Erros comuns: caminho de entrada/saída errado, colunas que não
  batem com o CSV, saída já existente (use `mode("overwrite")`).

## Tenho medo de esquecer o cluster ligado

- Use `--auto-terminate` (cluster transient): ele se encerra ao fim dos steps.
- Confira o estado: `aws emr list-clusters --active`. Se houver algo ativo:
  `aws emr terminate-clusters --cluster-ids <ID>`.
- **O custo vem das instâncias enquanto o cluster está de pé** — terminar o
  cluster estanca a cobrança.

## Plano B — não subiu a tempo (regra do feedback)

Se, mesmo com a preparação, o cluster não subir no horário da aula:

1. **Não queime tempo de aula** tentando provisionar.
2. Conduza como **demonstração**: mostre a criação no console, explique
   Master/Core/Task, transient vs long running e as boas práticas, usando uma
   saída já capturada e os logs de uma execução anterior.
3. O extra de **Step Functions** também pode ser demonstrado a partir de um
   diagrama/template pronto.

O objetivo pedagógico (desacoplar computação de storage, cluster efêmero) é
alcançado mesmo sem subir o cluster ao vivo. Essa é a lição da preparação prévia.

## A tela de criação do cluster está diferente do roteiro

- **Segurança em dois blocos:** o console separa **Security configuration and EC2
  key pair** (chave SSH) de **Identity and Access Management (IAM) roles -
  required** (`EMR_DefaultRole` e `EMR_EC2_DefaultRole`). É só onde fica cada
  campo; os valores são os mesmos do passo 3.
- **Vem `r9g.xlarge` e um grupo Task - 1:** são os padrões novos do console.
  Troque Primary e Core para `m5.xlarge` (o tipo que o dry-run confere) e remova o
  Task - 1.
- **Release `emr-spark-8.0.0`:** é a padrão do console e a que o lab usa (Spark
  4.0). Ela não traz Hive, Presto ou Hue como aplicações; se você escolheu
  `emr-7.x` por engano, o lab também roda, mas volte ao padrão para ficar igual à
  turma.
- **ANSI SQL ligado por padrão (Spark 4):** um `CAST` de texto inválido para número
  agora **dá erro** em vez de virar `NULL`. Se o `spark-sql` do passo 5b falhar
  com `CAST_INVALID_INPUT`, confira o CSV (cabeçalho duplicado, linha vazia) ou use
  `TRY_CAST`.

## O step terminou, mas o cluster do passo 3 continua em "Waiting"

- Em **Termination option** ficou a opção padrão, **Terminate cluster after idle
  time (recommended)** (1 h, o padrão), em vez de **Automatically terminate the
  cluster after the last step ends**. O cluster
  só desligaria 1 h depois, cobrando. **Encerre agora** (cluster > **Terminate**)
  e, na próxima vez, escolha só *after the last step ends* (o passo 3 tem a tabela).
