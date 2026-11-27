# Lab 08 — Troubleshooting

Erros comuns e como resolver. Não achou o seu caso aqui? [Abra uma issue](https://github.com/obernardocosta/big-data/issues/new?template=problema-no-lab.yml&title=%5BGDBD+Lab+08%5D+&labels=lab)
com o passo, o erro e um print.

## O e-mail do SNS não chega (passo 3)

- O SNS só entrega depois que você **confirma a assinatura**: abra o e-mail
  "AWS Notification - Subscription Confirmation" e clique em **Confirm
  subscription**. Olhe também o **spam**.
- Confira em [SNS](https://console.aws.amazon.com/sns/) > **Subscriptions**: o
  status deve ser **Confirmed**, não *Pending confirmation*. Se o e-mail estiver
  errado, apague a assinatura e rode de novo só o `aws sns subscribe` do passo 0
  com o e-mail certo.
- Mesmo sem e-mail, a execução do passo 3 tem de terminar em **Failed** no estado
  `Falhou`. Se isso aconteceu, o `Retry`/`Catch` funcionou e o e-mail é só a
  entrega.

## "StateMachineAlreadyExists" ao criar a state machine

- Já existe uma `lab08-pipeline-gols` (de um teste anterior). Apague-a em
  [Step Functions](https://console.aws.amazon.com/states/) > **State machines** >
  **Delete**, ou use outro nome.

## "is not authorized to perform: athena:StartQueryExecution" (ou `glue:`/`s3:`/`sns:`)

- Quem chama os serviços durante a execução é a **role do Step Functions**
  (`StepFunctionsLabRole`), **não** o seu usuário. A política em linha
  `Lab08Pipeline` dessa role precisa permitir a ação. Rode de novo o item 6 do
  passo 0 (ele reaplica a política) e espere ~15 s para o IAM propagar.
- Confirme que, na aba **Config** do Workflow Studio, a role escolhida é a
  `StepFunctionsLabRole`, e não uma role nova gerada automaticamente.

## O bloco não tem o campo "Arguments" (aparece "API Parameters")

- A state machine está em **JSONPath** (o modo antigo), e o lab usa **JSONata**
  (`Arguments` e expressões `{% ... %}`). Isso acontece se você abriu uma state
  machine antiga ou colou um JSON sem `"QueryLanguage": "JSONata"`.
- **Solução:** na aba **Code**, apague tudo e cole o JSON do bloco recolhido do
  passo 1 (ele começa com `"QueryLanguage": "JSONata"`). Volte para **Design**: os
  blocos passam a mostrar **Arguments**.
- Confira também que o bloco é **Athena StartQueryExecution** (aba **Actions**),
  e não um bloco genérico: o painel só mostra os campos da API depois de escolher
  a ação.

## "The value for the field ... must be a valid JSONata expression" ao salvar

- Toda expressão precisa começar com `{%` e terminar com `%}`, **sem espaço** antes
  ou depois e com as aspas simples do texto dentro (`'s3://'`). Copie os blocos
  (A) a (E) do passo a passo de novo em vez de digitar.

## `TransformarAthena` falha com "Unable to verify/create output bucket"

- O `bucket` do **Input** da execução está errado (ou é o bucket de propósito
  inexistente do passo 3). Use o JSON que o passo 0 imprimiu. Se perdeu, o nome do
  bucket está em [S3](https://console.aws.amazon.com/s3/) (`gdbd-lab08-...`) e o
  `topicArn` em [SNS](https://console.aws.amazon.com/sns/) > **Topics**.

## A falha demora minutos (passo 3 ou depois de mexer no SQL)

- Quando o erro é **de SQL** (por exemplo, tabela de origem digitada errada), o
  Athena aceita a consulta e só falha na execução. O `.sync` confere o estado a
  cada ~1 minuto, então **cada tentativa leva cerca de 1 min** (3 tentativas,
  ~3 min no total). Quando o erro é **de bucket** (passo 3), a falha é imediata
  (~20 s no total). Por isso o passo 3 usa o bucket errado.
- Se um SQL errado prender a execução, **Stop execution** e corrija o texto.

## `TemTabelaNova` sempre vai para `EsperarTabela` (ou dá erro na Condition)

- A **Condition** do `Choice` lê a saída do `VerificarTabela`:
  `{% $count($states.input.TableList) > 0 %}`. Confira que o `VerificarTabela`
  **não** tem nada no campo **Output** (deixe o padrão, que passa o resultado do
  Glue adiante) e que a `Expression` dele é `premier_parquet`.

## A execução termina em `TimedOut` ou o grafo fica preso em `EsperarTabela`

- A tabela `premier_parquet` não apareceu no catálogo, então o *loop*
  `EsperarTabela` ↔ `VerificarTabela` não sai. Veja se o `TransformarAthena` ficou
  verde. O **Timeout** de 300 s (aba **Config**) existe justamente para encerrar
  esse *loop* em vez de rodar para sempre.

## `TransformarAthena` fica verde mas a tabela de saída está vazia / desatualizada

- O `CREATE TABLE IF NOT EXISTS` **não refaz** a tabela se ela já existe (é o que
  torna o passo idempotente). Para forçar uma nova carga, apague a tabela e rode
  de novo (um comando por vez no Athena):

  ```sql
  DROP TABLE IF EXISTS lab08.premier_parquet;
  ```

## "Account <id> is denied access" ao criar o Glue Job (ou o Crawler)

- **Não é permissão IAM**: é um bloqueio no nível da conta, comum em contas novas
  (ver o troubleshooting do [Lab 05](../lab-05-glue-spark/troubleshooting.md)). O
  lab principal (CTAS no Athena) **não usa Glue Job nem Crawler** e funciona
  normalmente. Só o **desafio extra** fica indisponível até a AWS liberar o Glue
  (caso gratuito em *AWS Support > Account and billing*).

## "User is not authorized to perform: iam:PassRole" ao criar o Glue Job

- Para criar o job você precisa de `iam:PassRole` sobre a role do Glue. Sem isso o
  `create-job` do passo 0 falha (o script avisa e segue; só o desafio extra é
  afetado).

## Fechei o CloudShell e perdi as variáveis (`$BUCKET`, `$TOPIC_ARN`...)

- Recrie só as variáveis (não rode o passo 0 de novo, ele criaria outro bucket):

  ```bash
  export REGION="us-east-1"
  export ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
  export BUCKET="gdbd-lab08-..."   # nome do seu bucket (console do S3)
  export TOPIC_ARN="arn:aws:sns:${REGION}:${ACCOUNT_ID}:lab08-falhas"
  export SM_ARN="arn:aws:states:${REGION}:${ACCOUNT_ID}:stateMachine:lab08-pipeline-gols"
  ```

## O Workflow Studio está diferente do roteiro

- A AWS muda nomes de aba e de botão (por exemplo **Code** × **Definition**). Procure pelo **objetivo** do passo. Sempre dá
  para criar a state machine pelo script recolhido do passo 1 e voltar ao
  console para **ver o grafo**.
