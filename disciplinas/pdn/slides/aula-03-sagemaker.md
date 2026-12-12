---
layout: section
class: capa
routeAlias: aula-3
---

# Aula 3 — Machine Learning + dia de labs

Amazon SageMaker e mão na massa · PDN · sábado · 8h–13h

<!--
Aula 3 da PDN (sábado, ~5h). Origem: pdn_2025_parte1 (slides 11-45) e
pdn_2025_aula2. Teoria do SageMaker no começo (turma fresca) + dia de labs:
fechar Lab A (EMR Serverless), Lab C (SageMaker) e a parte Spark do Lab B.

CONDUÇÃO: primeiros 30 min para dúvidas / terminar Labs A e B.
-->

---

## O que você vai levar deste dia

- Explicar o que o **SageMaker** resolve no caminho "notebook → produção".
- Diferenciar deploy **Batch** vs **Endpoint (tempo real)** e escolher por
  custo/latência.
- Treinar e servir um modelo no **Lab C**.
- Fechar os labs do curso (EMR Serverless, streaming) e **limpar** tudo.

---

## Roteiro do dia (5h)

| Tempo | Bloco |
|---|---|
| 0:00–0:30 | Chegada: dúvidas / pendências das Aulas 1–2 |
| 0:30–1:45 | SageMaker: do notebook ao endpoint |
| 1:45–2:00 | **Intervalo** |
| 2:00–3:35 | **Lab C** — SageMaker (5 min de demo + ~1h30 de prática) |
| 3:35–4:15 | **Spark Structured Streaming** do Lab B (fecha o streaming) |
| 4:15–4:40 | **Limpeza** (apagar Endpoint!) + conferir custo |
| 4:40–5:00 | Revisão do mapa do curso + fechamento |

---
layout: section
---

# SageMaker — do notebook à produção

---

## O problema

Treinar um modelo é a parte fácil. Para ele **servir**, alguém gerencia:

servidor · Python · bibliotecas · **GPU** · treinamento · **API** · escala ·
monitoramento.

### Mesma tensão da Aula 1 (EMR) e da Aula 2 (streaming): a **infra** domina.
### O SageMaker é a resposta gerenciada para ML.

---

## As 3 etapas do processo de ML

```mermaid {scale: 0.72}
flowchart LR
  W[1 · Data Wrangling<br/>preparar dados] --> E[2 · Experimentation<br/>treinar/escalar] --> D[3 · Deployment<br/>servir + monitorar]
```

1. **Data Wrangling** — ambiente de notebooks; dados chegam com segurança.
2. **Experimentation** — treinar; escalar/distribuir algoritmos.
3. **Deployment** — APIs de inferência, versão, teste e monitoração.

---

## Amazon SageMaker, em uma frase

> Serviço da AWS que dá as ferramentas para **colocar modelos de ML em
> produção** — de ponta a ponta, pay as you go.

- Baseado em **Jupyter Notebook**, arquitetura modular.
- Treinamento distribuído: algoritmos da Amazon, Spark, Deep Learning, ou **seu
  container Docker**.
- **Training Job**, **Model Registry**, export automático para produção.

---

## O que muda, na prática

| Antes (você gerencia) | Com SageMaker |
|---|---|
| Servidor | **Notebook** gerenciado |
| Python / bibliotecas | Ambiente + frameworks |
| GPU | Infra **sob demanda** |
| Treinamento | **Training Job** |
| Modelo | **Model Registry** |
| API | **Endpoint** |
| Monitoramento | **Monitoring** |

---

## Servir o modelo: Batch vs tempo real

```mermaid {scale: 0.64}
flowchart LR
  D[(Dados no S3)] --> T[Training Job] --> M[Model Registry]
  M --> B[Batch Transform] --> OUT[(S3)]
  M --> EP[Endpoint tempo real]
  APP[App] -->|request| EP -->|predição| APP
```

- **Batch Transform** — inferência em lote; sem servidor permanente.
- **Endpoint** — tempo real; **cobra enquanto existir** (o vilão de custo).

### Escolha por **latência e custo**. Não precisa de tempo real? Use Batch.

---

## O fluxo no notebook do Lab C

<div class="text-sm">

Pergunta (**classificação binária**): o mandante vai vencer? Cada etapa do ML vira
uma célula do [notebook do lab](https://github.com/obernardocosta/big-data/blob/main/disciplinas/pdn/labs/lab-03-sagemaker/notebook/lab-c-sagemaker.ipynb), e cada uma tem um lugar no console para acompanhar.

| # | Etapa | Célula | O código faz | Onde acompanhar na prática |
|---|---|---|---|---|
| 1 | **Engenharia de dados** | 1a–1c | JSON → features → CSV de treino/teste | [S3](https://console.aws.amazon.com/s3/) > seu bucket > `input/` |
| 2 | **Treino** | 2 | `create_training_job` (XGBoost) | SageMaker AI > **Training > Training jobs** |
| 3 | **Deploy** | 3a–3c | modelo → endpoint serverless → Batch Transform | **Inference > Endpoints** e **Batch transform jobs** |
| 4 | **Limpeza** | 4 | apaga endpoint, configuração e modelo | **Inference > Endpoints** vazio |

Os próximos slides mostram o trecho principal de cada célula.

</div>

---

## Etapa 1 · Engenharia de dados (células 1a–1c)

```python {1-3|5-10|12-14}
# 1a · dado bruto: 380 jogos reais da Premier League (JSON do repo data)
bruto = json.load(urllib.request.urlopen(URL))
jogos = pd.DataFrame(...)            # data, mandante, visitante, gols de cada lado

# 1b · features: médias de gols SÓ com os jogos anteriores (sem vazamento)
for j in jogos.itertuples():
    linhas.append({"vitoria_mandante": int(j.gols_m > j.gols_v),   # rótulo 0/1
                   "m_gols_pro": media(pro[m]), "m_gols_contra": media(contra[m]),
                   "v_gols_pro": media(pro[v]), "v_gols_contra": media(contra[v])})
    pro[m].append(j.gols_m)          # o jogo só entra no histórico DEPOIS

# 1c · CSV sem cabeçalho e rótulo na 1ª coluna: o formato que o XGBoost exige
sobe(dados.iloc[:300], "input/train/train.csv")                    # 300 jogos
sobe(dados.iloc[300:], "input/test/test.csv", com_rotulo=False)    # 80 jogos
```

**Na prática:** o notebook imprime `380 jogos` e `treino: 300 | teste: 80`; no
[S3](https://console.aws.amazon.com/s3/), o bucket `pdn-lab03-<seunome>-<conta>` ganha a pasta `input/`.

---

## Etapa 2 · Treino: o Training Job (célula 2)

```python {1|2-4|5|6|7|8|all}
IMAGE = "683313688378.dkr.ecr.us-east-1.amazonaws.com/sagemaker-xgboost:1.7-1"
sm.create_training_job(
    TrainingJobName=JOB, RoleArn=ROLE_ARN,
    AlgorithmSpecification={"TrainingImage": IMAGE, "TrainingInputMode": "File"},
    InputDataConfig=[{"ChannelName": "train", ..., "S3Uri": f"s3://{BUCKET}/input/train/"}],
    OutputDataConfig={"S3OutputPath": f"s3://{BUCKET}/model/"},
    ResourceConfig={"InstanceType": "ml.m5.large", "InstanceCount": 1, "VolumeSizeInGB": 5},
    HyperParameters={"objective": "binary:logistic", "num_round": "50", "max_depth": "3"})
```

<div class="text-sm">

- **Imagem:** o container do XGBoost que a AWS mantém. **Role:** quem lê e grava no S3.
- **Entrada e saída:** o CSV de treino vem do S3 e o `model.tar.gz` volta para o S3.
- **Máquina:** `ml.m5.large` existe **só durante o treino** (paga por segundo).
- **Na prática:** **Training > Training jobs**: `Starting → Downloading → Training → Completed` (~3 min).

</div>

---

## Etapa 3 · Deploy: endpoint e Batch Transform (células 3a–3c)

```python {1-2|3-6|7-9|10-13}
# 3a · modelo = imagem + artefato do treino
sm.create_model(ModelName=MODELO, PrimaryContainer={"Image": IMAGE, "ModelDataUrl": ARTEFATO}, ...)
# endpoint SERVERLESS: sobe sob demanda e não cobra parado
sm.create_endpoint_config(EndpointConfigName=CFG, ProductionVariants=[{"ModelName": MODELO,
    "ServerlessConfig": {"MemorySizeInMB": 2048, "MaxConcurrency": 1}, ...}])
sm.create_endpoint(EndpointName=EP, EndpointConfigName=CFG)            # ~3 min até InService
# 3b · tempo real: as 4 features de 1 jogo → probabilidade de o mandante vencer
resp = smr.invoke_endpoint(EndpointName=EP, ContentType="text/csv", Body="1.2,1.5,1.8,0.9")
# → 0.07
# 3c · lote: os 80 jogos do S3 → S3; a máquina desliga sozinha no fim
sm.create_transform_job(TransformJobName=f"{JOB}-batch", ModelName=MODELO,
    TransformInput={... f"s3://{BUCKET}/input/test/"}, TransformOutput={... "batch-out/"},
    TransformResources={"InstanceType": "ml.m5.large", "InstanceCount": 1})
```

**Na prática:** **Inference > Endpoints** (`Creating → InService`) e **Inference >
Batch transform jobs** (~5 min). Resultado: acurácia de 57%, contra 59% de "chutar sempre 'não vence'".

---

## Etapa 4 · Limpeza (célula 4)

```python
sm.delete_endpoint(EndpointName=EP)              # o que mais cobra: primeiro
sm.delete_endpoint_config(EndpointConfigName=CFG)
sm.delete_model(ModelName=MODELO)
# → endpoints ainda ativos: nenhum
```

<div class="text-sm">

| Recurso do lab | Cobra parado? | Quem apaga |
|---|---|---|
| Training Job e Batch Transform | não: a máquina desliga sozinha no fim | ninguém |
| Endpoint serverless (o do lab) | não cobra parado, mas fica na conta | célula 4 |
| Endpoint provisionado (instância fixa) | **sim, por hora**: o vilão de custo | célula 4 |
| Notebook instance | **sim, por hora** enquanto está InService | console: **Stop** → **Stopped** → **Delete** |
| Bucket S3 | centavos por GB guardado | console: **Empty** → **Delete** |

**Na prática:** a célula imprime `endpoints ainda ativos: nenhum` e **Inference > Endpoints** fica vazio.

</div>

---

## Algoritmo pronto × sua biblioteca

<div class="grid grid-cols-2 gap-6 text-sm">
<div>

**XGBoost do SageMaker (o que o lab usa)**

```python
# você só aponta a imagem pronta da AWS
IMAGE = ".../sagemaker-xgboost:1.7-1"
sm.create_training_job(
  AlgorithmSpecification={"TrainingImage": IMAGE},
  HyperParameters={"objective": "binary:logistic",
                   "num_round": "50"}, ...)
```

- **Container:** da AWS, com o algoritmo dentro.
- **Você escreve:** dados e hiperparâmetros.
- **Dado:** no formato que o algoritmo exige
  (CSV, rótulo na 1ª coluna).
- **Inferência:** já vem pronta.

</div>
<div>

**Scikit-learn (script mode, ilustrativo)**

```python
# train.py: roda DENTRO do container de sklearn
df = pd.read_csv(os.environ["SM_CHANNEL_TRAIN"]
                 + "/train.csv", header=None)
m = LogisticRegression().fit(df.iloc[:, 1:], df[0])
joblib.dump(m, os.environ["SM_MODEL_DIR"]
                 + "/model.joblib")

# no notebook (SageMaker Python SDK)
est = SKLearn(entry_point="train.py",
              framework_version="1.2-1", role=ROLE_ARN,
              instance_type="ml.m5.large")
est.fit({"train": f"s3://{BUCKET}/input/train/"})
```

- **Container:** da AWS, só com a biblioteca.
- **Você escreve:** o script de treino (e o
  `model_fn` para carregar o modelo na inferência).

</div>
</div>

<div class="text-sm mt-2">

A infraestrutura é a mesma nos dois: Training Job, artefato no S3, endpoint ou Batch Transform.

</div>

---

## Quais bibliotecas posso usar no SageMaker?

| Opção | O que é | Exemplos |
|---|---|---|
| **Algoritmo pronto** | a AWS mantém o container com o algoritmo; você passa dados e hiperparâmetros | [XGBoost](https://docs.aws.amazon.com/sagemaker/latest/dg/xgboost.html) (o do lab) e [outros algoritmos prontos](https://docs.aws.amazon.com/sagemaker/latest/dg/algos.html) |
| **Framework (script mode)** | a AWS mantém o container com a biblioteca; você escreve o script | [Scikit-learn](https://docs.aws.amazon.com/sagemaker/latest/dg/sklearn.html), [PyTorch](https://docs.aws.amazon.com/sagemaker/latest/dg/pytorch.html), [TensorFlow](https://docs.aws.amazon.com/sagemaker/latest/dg/tf.html), [Hugging Face](https://docs.aws.amazon.com/sagemaker/latest/dg/hugging-face.html) ([lista completa](https://docs.aws.amazon.com/sagemaker/latest/dg/frameworks.html)) |
| **Seu container** | você monta a imagem Docker com o que quiser | [Containers Docker no SageMaker](https://docs.aws.amazon.com/sagemaker/latest/dg/docker-containers.html) |

> **Obs.:** o XGBoost do lab **não** é um container seu: é um algoritmo pronto da
> AWS. Da 1ª à 3ª linha, você ganha liberdade e assume mais trabalho.

---
layout: center
---

## Intervalo — 15 min

---
layout: section
---

# Dia de labs

Mão na massa (tema futebol, dados reais e atuais)

---

## Os três labs do curso

| Lab | Tema | Status ao chegar no sábado |
|---|---|---|
| **A** — EMR Serverless | Spark batch gerenciado | iniciado na Aula 1 → **fechar** |
| **B** — Streaming | Kinesis + Firehose + **Spark** | ingestão feita → **fechar a parte Spark** |
| **C** — SageMaker | treino + deploy de modelo | **fazer hoje** |

Todos usam dados **públicos e atuais** ([openfootball](https://github.com/openfootball/football.json), cópia no [repo data](https://github.com/obernardocosta/data/tree/main/football)).

<!-- Instrutor: rode o dry-run.sh de cada lab antes da aula. -->

---
routeAlias: lab-c
---

## Lab C — SageMaker (agora)

<div class="text-sm">

**Objetivo (classificação binária):** com o histórico dos dois times até a data
do jogo, prever **se o mandante vai vencer**. Dados reais da Premier League 2024/25.

| # | Etapa | Célula do [notebook](https://github.com/obernardocosta/big-data/blob/main/disciplinas/pdn/labs/lab-03-sagemaker/notebook/lab-c-sagemaker.ipynb) | Como saber que deu certo |
|---|---|---|---|
| 1 | **Engenharia de dados** | 1a–1c: jogos → features → treino/teste no S3 | `input/` no S3 (300 treino, 80 teste) |
| 2 | **Treino** | 2: Training Job (XGBoost) | **Completed** e `model.tar.gz` no S3 |
| 3 | **Deploy** | 3a–3c: Endpoint serverless + Batch Transform | probabilidade 0–1 e acurácia ~57% |
| 4 | **Limpeza** | 4 + parar a notebook instance | `endpoints ainda ativos: nenhum` |

**Tempo:** ~1h35 (5 min de demo + ~1h30). **Parada segura:** Training Job **Completed**.

Instruções: [`labs/lab-03-sagemaker/`](https://github.com/obernardocosta/big-data/tree/main/disciplinas/pdn/labs/lab-03-sagemaker) · achou um problema? [abra uma issue](https://github.com/obernardocosta/big-data/issues/new?template=problema-no-lab.yml&title=%5BPDN+Lab+03%5D+&labels=lab)

</div>

<!--
Instrutor: rode o dry-run.sh do Lab 03 ANTES da aula (credencial, região,
usuário IAM, execution role, permissões e quotas de SageMaker; read-only, não
treina nem cria endpoint). Ver .kiro/steering/labs.md.
-->

---

## Demo ao vivo — Lab C (PDN Lab 03) (instrutor)

<div class="text-sm">

**O que o instrutor vai fazer, passo a passo:**

1. **SageMaker AI > Notebooks > Create notebook instance:** `ml.t3.medium`, role `SageMakerExecutionRole`; **Open JupyterLab** e **File > Open from URL…** com o notebook do lab.
2. **Células 1a–1c (engenharia de dados):** mostrar o JSON bruto, as features "só com jogos anteriores" e o `input/` no S3.
3. **Célula 2 (treino):** disparar o Training Job e acompanhar em **Training > Training jobs** até **Completed**.
4. **Células 3a–3b (endpoint):** publicar o endpoint serverless (**Inference > Endpoints**) e perguntar a probabilidade de vitória.
5. **Célula 3c (Batch Transform):** prever os 80 jogos e comparar a acurácia com o "chute".
6. **Célula 4 (limpeza):** apagar endpoint e modelo; parar a notebook instance.

Depois da demo, **você repete** seguindo o [passo a passo do Lab C](https://github.com/obernardocosta/big-data/blob/main/disciplinas/pdn/labs/lab-03-sagemaker/passo-a-passo.md). Sem notebook? O **Plano B** faz tudo por script.

</div>

<!--
Antes da aula: rodar o dry-run.sh do Lab 03; conferir as quotas de SageMaker
(Service Quotas). Crie a notebook instance da demo uns 10 min antes (leva ~5 min
para ficar InService) e já rode as células 0 e 1. Notebook testado de ponta a
ponta em 2026-12: treino ~3 min, endpoint ~3 min, batch ~5 min. Se mostrar Endpoint,
use o serverless e apague-o ao fim da demo.
-->

---

## Fechar o streaming: Spark do Lab B

Labs A (EMR Serverless) e B (ingestão Kinesis→Firehose→S3) já foram feitos nas
Aulas 1 e 2. Falta **uma** frente — a parte Spark do Lab B:

- **Lab B — Spark Structured Streaming:** rodar, **no EMR Serverless do Lab A**,
  o job que lê o `eventos/` do S3 (que o Firehose encheu) em **micro-batches**
  (um por arquivo) e grava o placar de gols em casa. É o Spark Streaming de vocês,
  agora sobre dados da nuvem. O job leva ~2 a 3 min e para sozinho.

> Quem tiver pendência do Lab A (ex.: dependências Python) usa os 30 min de
> chegada para fechar — não é bloco planejado concorrente.

Instruções: [`labs/lab-02-streaming/`](https://github.com/obernardocosta/big-data/tree/main/disciplinas/pdn/labs/lab-02-streaming) (passo 6).

---
layout: center
---

## Limpeza geral — agora, antes de sair

<div class="text-sm">

Os labs acabaram: agora sim, apague **tudo** (na ordem do que mais cobra).

| # | O que apagar | Onde está o passo a passo |
|---|---|---|
| 1 | Endpoint, modelo e **notebook instance** do SageMaker | [Limpeza do Lab C](https://github.com/obernardocosta/big-data/blob/main/disciplinas/pdn/labs/lab-03-sagemaker/README.md#limpeza) |
| 2 | Stream e Firehose, se ainda existirem | [Limpeza do Lab B](https://github.com/obernardocosta/big-data/blob/main/disciplinas/pdn/labs/lab-02-streaming/README.md#limpeza) |
| 3 | Bucket do Lab B e a role do Firehose | [Limpeza geral do Lab B](https://github.com/obernardocosta/big-data/blob/main/disciplinas/pdn/labs/lab-02-streaming/README.md#limpeza-geral-depois-da-aula-de-sábado) |
| 4 | Application `lab-pdn-emrs`, `EMRServerlessJobRole` e bucket do Lab A | [Limpeza geral do Lab A](https://github.com/obernardocosta/big-data/blob/main/disciplinas/pdn/labs/lab-01-emr-serverless/README.md#limpeza-geral-depois-da-aula-de-sábado) |

Confira no fim: **Endpoints**, **Notebook instances**, **Data streams** e
**Firehose streams** vazios.

</div>

<!-- Reserve 15-20 min reais para a limpeza. Confira o billing depois. -->

---

## Fechamento do curso

A PDN pegou o Spark que vocês já sabiam e levou para a nuvem:

- **EMR Serverless** — Spark batch sem operar cluster.
- **Kinesis + Firehose** — streaming gerenciado, do evento ao Data Lake.
- **Spark Structured Streaming** — o processamento de vocês, sobre dados da nuvem.
- **SageMaker** — do dado ao modelo em produção.
- **Custo é arquitetura** — a decisão certa muda a conta em ordens de grandeza.

### Obrigado! Dúvidas e, a seguir, o trabalho final.

<!-- Retome os objetivos do dia e do curso. -->
