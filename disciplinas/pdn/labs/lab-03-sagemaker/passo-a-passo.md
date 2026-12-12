# PDN Lab 03 (Lab C) — Passo a passo

> **Como usar este roteiro**
>
> 1. Assista à **demo ao vivo** do instrutor (ele roda o notebook e mostra cada
>    etapa no console do SageMaker).
> 2. Repita você mesmo: abra o **notebook do lab** no SageMaker (passo 2) e rode
>    as células, acompanhando no **console**.
> 3. Travou ou está sem tempo? O **Plano B** no fim refaz o ciclo inteiro por
>    script, no CloudShell.
>
> ⚠️ **Aviso:** a AWS muda nomes de menus e botões com frequência. Se algo não
> estiver exatamente como descrito, procure pelo **objetivo** do passo, use o
> script recolhido ou abra uma issue (link no fim). Isso também ajuda os próximos alunos.

> **Custo:** Training Job cobra por segundo de instância; **o Endpoint cobra
> enquanto estiver no ar**. Use instâncias pequenas e **apague o Endpoint** ao
> final.

**Console da AWS:** <https://console.aws.amazon.com/> · região **N. Virginia
(`us-east-1`)**, confira no canto superior direito. Console do serviço:
[Amazon SageMaker](https://console.aws.amazon.com/sagemaker/).

O lab segue o **notebook do lab** (passos 2 a 6), testado de ponta a ponta no
console e no JupyterLab em 2026-12-12: ~5 min para a notebook instance ficar
pronta + ~12 min rodando o notebook inteiro (a maior parte é espera de máquina).

## Modo turma (conta do instrutor) — use este se recebeu usuário e senha

**Porquê:** conta AWS nova vem com quota **0** para treinar no SageMaker, e o
pedido de aumento leva dias. Por isso o instrutor libera um acesso temporário
na conta dele, já com quota. Seu usuário só enxerga os **seus** recursos, só usa
instâncias pequenas e expira sozinho no fim do curso.

1. Entre no link de login que você recebeu, com seu usuário e senha. O seu
   usuário (ex.: `pdn-2026-2-a07`) é o **prefixo obrigatório** de tudo que você
   criar.
2. Confira a região no canto superior direito: **N. Virginia (`us-east-1`)**. O
   console costuma abrir em Ohio (`us-east-2`).
3. **Pule o passo 1** (a sua role já existe: `<seu-usuario>-SageMakerRole`) e
   siga o **passo 2** com estes valores, que são as travas do seu acesso:

| Campo de **Create notebook instance** | Valor no modo turma |
|---|---|
| **Notebook instance name** | `<seu-usuario>-labc` (ex.: `pdn-2026-2-a07-labc`) |
| **Notebook instance type** | `ml.t3.medium` |
| **Additional configuration > Lifecycle configuration** | `<turma>-autostop` (ex.: `pdn-2026-2-autostop`): **obrigatória**, desliga o notebook sozinho em 3 h |
| **IAM role** | `<seu-usuario>-SageMakerRole` |

4. No notebook, **não precisa trocar `ALUNO`**: a 1ª célula percebe o modo turma
   pela sua role e imprime `modo turma | bucket: <turma>-sagemaker-<conta>/<seu-usuario>/`.
   Siga os passos 3 a 6 normalmente.

**Sem notebook?** Faça o mesmo ciclo pelo **Plano B**, no
[AWS CloudShell (us-east-1)](https://us-east-1.console.aws.amazon.com/cloudshell/home?region=us-east-1).
Cole a linha `TURMA_BUCKET` que o instrutor passou e, em seguida:

```bash
# seu nome de usuario vira o prefixo de tudo que voce criar
export ALUNO="$(aws sts get-caller-identity --query Arn --output text | cut -d/ -f2)"
export REGION="us-east-1"
export ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
export SM_ROLE="$ALUNO-SageMakerRole"   # a sua role
export BUCKET="$TURMA_BUCKET/$ALUNO"     # sua pasta no bucket da turma
echo "Aluno: $ALUNO | dados em s3://$BUCKET"
```

> Se aparecer `AccessDenied` / `not authorized`: confira se o nome do recurso
> começa com o seu usuário, se o notebook é `ml.t3.medium` com a lifecycle
> configuration da turma, se o treino é `ml.m5.large` e se o endpoint é
> serverless. São as travas que mantêm o lab barato.

**Fora do modo turma** (na sua própria conta), siga a partir daqui. Se for usar o
terminal ou o CloudShell, defina as variáveis:

```bash
export BUCKET="pdn-lab03-$(whoami)-$RANDOM"
export REGION="us-east-1"
export ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
export SM_ROLE="SageMakerExecutionRole"
```

## 1. Pré-requisitos: bucket e execution role

**Porquê:** o SageMaker usa uma **execution role** para ler dados e gravar
artefatos de modelo no S3. É ela que o Training Job e o Endpoint assumem.

**No console:**

1. **Bucket:** não precisa criar. O notebook cria o seu
   (`pdn-lab03-<seunome>-<conta>`) na 1ª célula.
2. Abra o [IAM](https://console.aws.amazon.com/iam/) > **Roles > Create role**.
3. **Trusted entity type:** **AWS service**; em **Use case**, escolha
   **SageMaker** (ou **SageMaker - Execution**, dependendo da versão do
   console). Avance.
4. Confirme/adicione as policies `AmazonSageMakerFullAccess` e
   `AmazonS3FullAccess`. Avance.
5. **Role name:** `SageMakerExecutionRole`. Clique em **Create role**.
6. Aguarde ~15 segundos antes de usar a role: role recém-criada leva alguns
   segundos para propagar no IAM.

**Como saber que deu certo:** a role `SageMakerExecutionRole` aparece em
**Roles**, com as duas policies anexadas.

<details>
<summary>⚡ Prefere o terminal (AWS CLI) ou está sem tempo? Clique para ver o script</summary>

```bash
# bucket: só para o Plano B (no caminho do notebook, a 1a célula cria o seu)
aws s3 mb "s3://$BUCKET" --region "$REGION"

cat > trust-sm.json <<'JSON'
{ "Version": "2012-10-17",
  "Statement": [{ "Effect": "Allow",
    "Principal": {"Service": "sagemaker.amazonaws.com"},
    "Action": "sts:AssumeRole" }] }
JSON
aws iam create-role --role-name "$SM_ROLE" \
  --assume-role-policy-document file://trust-sm.json
aws iam attach-role-policy --role-name "$SM_ROLE" \
  --policy-arn arn:aws:iam::aws:policy/AmazonSageMakerFullAccess
aws iam attach-role-policy --role-name "$SM_ROLE" \
  --policy-arn arn:aws:iam::aws:policy/AmazonS3FullAccess

# role recem-criada leva alguns segundos para propagar no IAM; sem esta pausa
# o primeiro Training Job falha com "The AWS Access Key Id you provided does
# not exist in our records" (visto no teste real)
sleep 15
```

</details>

**O que vamos construir (classificação binária):** dado o histórico dos dois
times até a data do jogo, **o mandante vai vencer?** Você passa pelas **3 etapas
do ML** da aula, cada uma num serviço:

| # | Etapa | O que você faz | Onde |
|---|---|---|---|
| 1 | **Engenharia de dados** | baixa os jogos reais, cria as features, separa treino/teste e sobe no S3 | notebook + S3 |
| 2 | **Treino** | dispara um **Training Job** (XGBoost do SageMaker) | SageMaker > Training jobs |
| 3 | **Deploy** | publica um **Endpoint** e pergunta a ele; roda um **Batch Transform** | SageMaker > Endpoints / Batch transform |
| 4 | **Limpeza** | apaga endpoint, modelo e para o notebook | notebook + console |

Tudo isso está no **notebook do lab**:
[`lab-c-sagemaker.ipynb`](https://github.com/obernardocosta/big-data/blob/main/disciplinas/pdn/labs/lab-03-sagemaker/notebook/lab-c-sagemaker.ipynb). O tempo de espera do lab é de máquina subindo
(~5 min o notebook, ~3 min o treino, ~3 min o endpoint, ~5 min o batch):
enquanto espera, acompanhe no console.

## 2. Abrir o notebook no SageMaker

**Porquê:** o notebook é o "laboratório" do cientista de dados: uma máquina
pequena com Python e acesso ao S3 e ao SageMaker, de onde você comanda as
máquinas grandes (treino e deploy) sem administrar servidor.

**No console:**

1. Abra o [Amazon SageMaker AI](https://console.aws.amazon.com/sagemaker/home?region=us-east-1)
   e, no menu lateral, vá em **Applications and IDEs > Notebooks** >
   **Create notebook instance**.
2. **Notebook instance name:** `labc-seunome` · **Notebook instance type:**
   `ml.t3.medium` (já vem selecionado; é a menor, o treino pesado roda em outra
   máquina). **Platform identifier:** deixe o padrão (*Amazon Linux 2023,
   Jupyter Lab 4*).
3. **Permissions and encryption > IAM role:** escolha `SageMakerExecutionRole`
   (a role do passo 1; se ela já existe, o console costuma trazê-la
   selecionada). Deixe o resto padrão e clique em **Create notebook instance**
   (no fim da página).
4. Espere o status sair de **Pending** para **InService** (~5 min; o botão de
   atualizar da lista mostra o novo status) e clique em **Open JupyterLab**. Ele
   abre numa aba nova.
5. **Traga o notebook do lab:** no JupyterLab, menu **File > Open from URL…**,
   cole a URL abaixo e clique em **Open**. O notebook abre e já fica salvo no
   painel de arquivos da esquerda.

   ```
   https://raw.githubusercontent.com/obernardocosta/big-data/main/disciplinas/pdn/labs/lab-03-sagemaker/notebook/lab-c-sagemaker.ipynb
   ```

   Não funcionou? Baixe o arquivo pelo [link do notebook](https://raw.githubusercontent.com/obernardocosta/big-data/main/disciplinas/pdn/labs/lab-03-sagemaker/notebook/lab-c-sagemaker.ipynb)
   (**Salvar como…** `lab-c-sagemaker.ipynb`) e envie com o botão **Upload
   Files** (seta para cima, no painel de arquivos).
6. O kernel **conda_python3** é escolhido sozinho (canto superior direito do
   notebook). Se aparecer **No Kernel**, clique ali e escolha **conda_python3**.
7. Na 1ª célula, troque `ALUNO = "pdn"` pelo seu nome (minúsculas, sem espaço
   nem acento, ex.: `"maria"`): ele vira o prefixo do bucket e dos jobs.

**Como rodar:** célula por célula com **Shift+Enter** (recomendado: você lê o
porquê de cada etapa). Sem tempo? **Run > Run All Cells** roda tudo em ~12 min,
inclusive a limpeza do fim. Enquanto uma célula roda, o número dela vira `[*]`.

**Como saber que deu certo:** a 1ª célula (**0. Configuração**) imprime
`conta própria | bucket: pdn-lab03-<seunome>-<conta>/ | role: arn:aws:iam::<conta>:role/SageMakerExecutionRole`
(no modo turma: `modo turma | bucket: <turma>-sagemaker-<conta>/<seu-usuario>/`).

## 3. Etapa 1: engenharia de dados (células 1a a 1c)

**Porquê:** modelo bom começa em dado bem preparado. Aqui o JSON bruto dos jogos
vira uma **tabela de features**. Repare no cuidado principal: as médias de gols
usam só os jogos **anteriores** a cada partida, senão o modelo "cola" o
resultado (vazamento de dados).

**No notebook:** rode as células **1a** (carrega 380 jogos), **1b** (cria as 4
features e o rótulo `vitoria_mandante`) e **1c** (300 jogos de treino, 80 de
teste, em CSV sem cabeçalho e com o rótulo na 1ª coluna, como o XGBoost espera).

**Como saber que deu certo:** a 1a imprime `380 jogos` (o 1º é Manchester United
FC 1 x 0 Fulham FC, em 2024-08-16), a 1b mostra `0: 225` e `1: 155` (o mandante
venceu 155 dos 380 jogos) e a 1c imprime `treino: 300 | teste: 80` e lista
`input/test/test.csv` e `input/train/train.csv`.
No [S3](https://console.aws.amazon.com/s3/), o seu bucket tem a pasta `input/`.

## 4. Etapa 2: treino (Training Job)

**Porquê:** o SageMaker sobe uma máquina **só durante o treino**, roda o XGBoost
(contêiner pronto da AWS), grava o modelo (`model.tar.gz`) no S3 e desliga. Você
paga só os segundos de treino.

**No notebook:** rode a célula **2**. Ela cria o job e mostra o status a cada
30 s: `Starting → Downloading → Training → Completed` (~3 min).

**No console (enquanto espera):** [SageMaker AI](https://console.aws.amazon.com/sagemaker/home?region=us-east-1)
> **Training** > **Training jobs**: o job `seunome-labc-...` aparece
**InProgress** e depois **Completed**. Abra-o e veja a instância (`ml.m5.large`),
os hiperparâmetros e o caminho do modelo no S3.

**Como saber que deu certo:** a célula termina em `Completed` e imprime
`modelo: s3://.../model.tar.gz`.

## 5. Etapa 3: deploy (Endpoint e Batch Transform)

**Porquê:** um modelo só gera valor quando responde. Os dois jeitos da aula:
**Endpoint** (tempo real, uma pergunta por vez; usamos o **serverless**, que não
cobra parado) e **Batch Transform** (prevê um arquivo inteiro e desliga sozinho).

**No notebook:**

1. Célula **3a**: registra o modelo e publica o endpoint (~3 min até `InService`).
   No console: **Inference > Endpoints**.
2. Célula **3b**: pergunta ao endpoint a probabilidade de o mandante vencer o 1º
   jogo do teste.
3. Célula **3c**: Batch Transform com os 80 jogos de teste (~5 min) e cálculo da
   acurácia. No console: **Inference > Batch transform jobs**.

**Como saber que deu certo:** a 3b imprime algo como `P(mandante vence) = 0.07 |
resultado real = 0.0` e a 3c imprime `acurácia no teste: 57% | chutar sempre 'não
vence': 59%` (valores do teste real) e, logo abaixo, a linha
`trabalho final (bonus.sagemaker): "training_job": ..., "transform_job": ..., "acuracia_teste": 0.57`,
pronta para copiar no `entrega.json` de quem fizer o bônus do trabalho final.

> **Para discutir com a turma:** a acurácia fica perto de "chutar sempre a classe
> mais comum". O lab prova a **infraestrutura** (preparar, treinar, servir);
> melhorar o modelo (mais features, mais temporadas) é engenharia de dados de novo.

## 6. Etapa 4: limpeza no notebook

**No notebook:** rode a célula **4**: apaga endpoint, configuração e modelo.

**Como saber que deu certo:** imprime `endpoints ainda ativos: nenhum`. Depois
faça a **Limpeza** do fim deste roteiro (notebook instance e bucket).

## Plano B: o mesmo ciclo só por script (sem notebook)

**Porquê:** o mesmo ciclo dados → Training Job → deploy, sem notebook (se a
notebook instance não subir ou faltar tempo). Útil também para o instrutor
validar a conta na véspera. Custo medido: centavos (treino de ~2 min em
`ml.m5.large`, endpoint **serverless**, que não cobra parado).

Este caminho é **todo por script** (gerar o dataset com `curl` + Python e criar
Training Job, modelo e endpoint por CLI não têm equivalente simples no console),
então o **script é o caminho principal**. Rode no terminal ou no
[AWS CloudShell](https://us-east-1.console.aws.amazon.com/cloudshell/home?region=us-east-1).
Em paralelo, **acompanhe tudo no console do SageMaker**: **Training jobs**,
**Models**, **Endpoints** e **Batch transform jobs** (menus em **Training** e
**Inference**, dependendo da versão do console).

```bash
# dataset: o mandante venceu (1/0)? features = media de gols pro/contra de
# cada time nos jogos ANTERIORES (dados reais 2024/25, openfootball via repo data)
curl -s https://raw.githubusercontent.com/obernardocosta/data/main/football/premier-league/2024-25/en.1.json \
  | python3 -c "
import json,sys,csv,collections
ms=sorted(json.load(sys.stdin)['matches'],key=lambda m:m['date'])
gf=collections.defaultdict(list); ga=collections.defaultdict(list)
avg=lambda l: sum(l)/len(l) if l else 1.4
rows=[]
for m in ms:
    ft=(m.get('score') or {}).get('ft')
    if not ft: continue
    h,a=m['team1'],m['team2']
    rows.append([1 if ft[0]>ft[1] else 0, round(avg(gf[h]),3), round(avg(ga[h]),3), round(avg(gf[a]),3), round(avg(ga[a]),3)])
    gf[h].append(ft[0]); ga[h].append(ft[1]); gf[a].append(ft[1]); ga[a].append(ft[0])
csv.writer(open('train.csv','w')).writerows(rows[:300])            # rotulo na 1a coluna
csv.writer(open('test.csv','w')).writerows([r[1:] for r in rows[300:]])
"
aws s3 cp train.csv "s3://$BUCKET/input/train/train.csv"
aws s3 cp test.csv  "s3://$BUCKET/input/test/test.csv"

# Training Job com o XGBoost nativo do SageMaker
export IMAGE="683313688378.dkr.ecr.us-east-1.amazonaws.com/sagemaker-xgboost:1.7-1"
export JOB="${ALUNO:-pdn}-labc-$(date +%H%M%S)"   # no modo turma: <seu-usuario>-labc-...
aws sagemaker create-training-job --training-job-name "$JOB" \
  --algorithm-specification TrainingImage=$IMAGE,TrainingInputMode=File \
  --role-arn "arn:aws:iam::${ACCOUNT_ID}:role/$SM_ROLE" \
  --input-data-config "[{\"ChannelName\":\"train\",\"ContentType\":\"text/csv\",\"DataSource\":{\"S3DataSource\":{\"S3DataType\":\"S3Prefix\",\"S3Uri\":\"s3://$BUCKET/input/train/\",\"S3DataDistributionType\":\"FullyReplicated\"}}}]" \
  --output-data-config "S3OutputPath=s3://$BUCKET/model/" \
  --resource-config InstanceType=ml.m5.large,InstanceCount=1,VolumeSizeInGB=5 \
  --stopping-condition MaxRuntimeInSeconds=900 \
  --hyper-parameters objective=binary:logistic,num_round=50,max_depth=3
```

**Espere o treino terminar** (~3 min: `Starting → Downloading → Training →
Uploading → Completed`). No console, veja o status em **Training jobs**. Pelo
terminal, repita até ver `Completed`:

```bash
aws sagemaker describe-training-job --training-job-name "$JOB" \
  --query '[TrainingJobStatus,SecondaryStatus]'
```

Com o treino concluído, registre o modelo e suba o endpoint:

```bash
# Modelo + endpoint SERVERLESS (cobra por requisicao, nao por hora)
ART=$(aws sagemaker describe-training-job --training-job-name "$JOB" \
  --query ModelArtifacts.S3ModelArtifacts --output text)
aws sagemaker create-model --model-name "$JOB-model" \
  --execution-role-arn "arn:aws:iam::${ACCOUNT_ID}:role/$SM_ROLE" \
  --primary-container "Image=$IMAGE,ModelDataUrl=$ART"
aws sagemaker create-endpoint-config --endpoint-config-name "$JOB-cfg" \
  --production-variants "VariantName=v1,ModelName=$JOB-model,ServerlessConfig={MemorySizeInMB=2048,MaxConcurrency=1}"
aws sagemaker create-endpoint --endpoint-name "$JOB-ep" --endpoint-config-name "$JOB-cfg"
```

**Espere o endpoint** ficar `InService` (~3 min; repita). No console, veja em
**Endpoints**:

```bash
aws sagemaker describe-endpoint --endpoint-name "$JOB-ep" --query EndpointStatus
```

```bash
# Predicao em tempo real: probabilidade de vitoria do mandante
head -1 test.csv > amostra.csv
aws sagemaker-runtime invoke-endpoint --endpoint-name "$JOB-ep" \
  --content-type text/csv --body fileb://amostra.csv pred.json && cat pred.json

# (opcional) Batch Transform: as 80 predicoes de uma vez, sem endpoint
aws sagemaker create-transform-job --transform-job-name "$JOB-batch" \
  --model-name "$JOB-model" \
  --transform-input "DataSource={S3DataSource={S3DataType=S3Prefix,S3Uri=s3://$BUCKET/input/test/}},ContentType=text/csv,SplitType=Line" \
  --transform-output "S3OutputPath=s3://$BUCKET/batch-out/" \
  --transform-resources InstanceType=ml.m5.large,InstanceCount=1
```

**Como saber que deu certo:** o `pred.json` traz a probabilidade de vitória do
mandante; no console, o Endpoint aparece **InService** e o Batch Transform
(opcional) **Completed**, com a saída em `batch-out/` no S3.

> **Para discutir com a turma:** com só essas 4 features o modelo acerta ~57%,
> o mesmo que "chutar sempre a classe mais comum". O lab prova a
> **infraestrutura** (treinar, servir, escalar a zero); melhorar o modelo
> (mais features, mais temporadas) é o exercício seguinte.

Limpeza deste caminho: `delete-endpoint --endpoint-name "$JOB-ep"`,
`delete-endpoint-config --endpoint-config-name "$JOB-cfg"` e
`delete-model --model-name "$JOB-model"`, mais o bucket (passo 6).

## Limpeza (faça antes de sair!)

**Porquê:** o **Endpoint** é o maior risco de custo do curso — ele cobra parado.

Siga a seção
[**Limpeza** do README deste lab](https://github.com/obernardocosta/big-data/blob/main/disciplinas/pdn/labs/lab-03-sagemaker/README.md#limpeza),
que traz o passo a passo no console (e o script recolhido). Apague **primeiro o
Endpoint** (a célula 4 do notebook já faz isso), depois **pare e apague a notebook
instance** (**Notebooks > selecione > Actions > Stop**, espere *Stopped*, **Actions
> Delete**: ela cobra por hora ligada) e por fim o bucket.

> ⚠️ **Modo turma:** o bucket é compartilhado. Confirme com o instrutor a regra de
> limpeza da sua turma e **nunca apague pastas de outros alunos**; apague só o que
> você criou.

<details>
<summary>⚡ Prefere o terminal (AWS CLI) ou está sem tempo? Clique para ver o script</summary>

```bash
# usa os nomes do Plano B ($JOB; no notebook e o mesmo JOB impresso na celula 2). Se criou pelo console, troque pelos nomes que deu.
aws sagemaker delete-endpoint        --endpoint-name "$JOB-ep"
aws sagemaker delete-endpoint-config --endpoint-config-name "$JOB-cfg"
aws sagemaker delete-model           --model-name "$JOB-model"
aws sagemaker list-endpoints --query 'Endpoints[].EndpointName'   # deve voltar []
aws s3 rm "s3://$BUCKET/" --recursive
```

</details>

## Encontrou um problema neste lab?

Um passo não bate com o que você vê no console, um menu mudou de nome ou algo
deu erro? **Abra uma issue** e ajude a melhorar a disciplina:
[abrir issue sobre o PDN Lab 03](https://github.com/obernardocosta/big-data/issues/new?template=problema-no-lab.yml&title=%5BPDN+Lab+03%5D+&labels=lab).
Diga o passo, o que esperava e o que aconteceu (um print ajuda).
