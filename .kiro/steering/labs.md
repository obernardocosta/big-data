---
inclusion: always
---

# Convenções de labs (preparação e validação)

Estas regras existem para tratar o feedback de labs que falhavam ao vivo por
quota, configuração ou passo a passo não testado.

## Todo lab tem esta estrutura de pasta

```
labs/lab-NN-nome/
  README.md          # objetivo, conceito, pré-requisitos, resultado esperado, tempo
  passo-a-passo.md   # execução detalhada, com o "porquê" de cada etapa
  dry-run.sh         # valida o ambiente SEM gastar (ver abaixo)
  troubleshooting.md # erros comuns e como resolver (quota, região, permissão)
```

## Regra do dry-run (a mais importante)

Todo lab tem um `dry-run.sh` que o instrutor roda ANTES da aula para validar que
o ambiente está pronto, **sem criar recursos pagos**. O dry-run deve:

- Checar que a AWS CLI está instalada e autenticada (`aws sts get-caller-identity`).
- Confirmar a região esperada.
- Confirmar que o usuário é IAM (não root), quando o lab exigir.
- Verificar permissões/quotas relevantes via chamadas somente-leitura
  (`list`, `describe`, `get`) — nunca `create`/`run`.
- Sair com código 0 se tudo ok; !=0 listando o que falta.
- NÃO provisionar nada que gere custo. Se precisar testar criação de recurso,
  isolar atrás de uma flag explícita (ex.: `--provision`) que por padrão é off.

O objetivo é pegar o problema no dia anterior, barato, e não na frente da turma.

## Lab independente: nunca depende de recurso de lab anterior

Aluno apaga recursos entre as aulas (issue #3: a `GlueCrawlerLabRole` do Lab 02
não existia no Lab 05). Todo lab **cria o que precisa** (role, bucket, database),
com script idempotente (`get-role || create-role`), e só *reaproveita* se já existir.
README e "Pré-requisito" não podem exigir outro lab. Vale também para **configuração**:
nada de "como no Lab 03"; escreva o caminho (ex.: Athena > **Settings > Manage** >
**Location of query result**). O dry-run apenas informa
(ℹ) quando o recurso falta, pois o passo a passo o cria.

## SQL no Athena: um comando por bloco

O editor do Athena roda **um comando por execução** (issue do Lab 05: o aluno
colou DDL + SELECTs juntos e deu erro). Todo SQL de lab vai em **blocos
separados, numerados e nomeados**, com o aviso "rode uma por vez". Nunca
agrupe `CREATE`/`SELECT` num só bloco ```sql.

## Lab de integração: o aluno só liga as peças

Quando o lab junta serviços que o aluno já aprendeu (ex.: Lab 08, Step Functions),
um **script de preparação idempotente** (passo 0) cria bucket, dados, tabela,
roles e tópico; o tempo de aula vai para o conceito novo. O passo 0 é a exceção
"script como caminho principal" (preparação sem equivalente simples no console).

## Teste real obrigatório antes de commitar um lab novo

Extraia os blocos do próprio `passo-a-passo.md` (nada de testar uma cópia
diferente), rode-os numa conta de teste e confira os resultados que o texto
promete (números, status, e-mail). Depois rode a Limpeza do README e confirme que
nada ficou. Lições do Lab 08:

- Em `zsh` (Mac), `$VAR:texto` vira modificador: escreva `${REGION}:${ACCOUNT_ID}:...`
  em ARNs.
- `sed -i` difere entre Mac e Linux: use `sed -i.bak` nos exemplos.
- Falha de **SQL** no Athena com `.sync` leva ~1 min por tentativa; para demonstrar
  `Retry`/`Catch` use um erro que falha **na hora** (bucket de resultados inexistente).
- `CREATE TABLE IF NOT EXISTS ... AS SELECT` torna o passo idempotente, mas não
  refaz a tabela: para forçar, `DROP TABLE` antes.
- A **Limpeza também é testada**: no PDN Lab A o `delete-application` falhava
  porque a Application fica `STARTED` depois do job (precisa `stop` + esperar
  `STOPPED`). Confira também que o tempo do README bate com a agenda.
- **Validar pelo navegador:** o login no console sai das credenciais temporárias via
  `signin.aws.amazon.com/federation` (getSigninToken); o preview do T3 abre a URL
  longa com `window.location`. Foi assim que se achou, no PDN Lab B: seção de
  buffer **recolhida**, nome do Firehose **pré-preenchido** e o erro "unable to
  assume role" na 1ª tentativa (clicar Create de novo).
- **S3 Select foi encerrado** para contas novas ("The specified method is not
  allowed"). Para o aluno só **conferir** um Parquet, o instrutor prefere baixar o
  arquivo e abrir no [Parquet Reader](https://parquetreader.com), sem Athena
  (menos trabalho). Athena só quando a consulta é o conceito do lab.
- O Workflow Studio cria state machines novas em **JSONata** (campo `Arguments`,
  expressões `{% %}`) e nem sempre deixa trocar para JSONPath. Lab de Step
  Functions usa **JSONata**; nada de `Parameters`/`ResultPath`/`.$`.

## Montagem visual tem print do resultado esperado

Passo em que o aluno **monta algo visualmente** (ex.: Workflow Studio no Lab 08)
mostra, antes das instruções, um **print do resultado final** (`img/` na pasta do
lab, com texto alternativo). Só a tabela de blocos não deixa imaginar o desenho.

## Referência dentro do passo a passo é link clicável

Tabela que manda "cole (A)" para um bloco mais abaixo confunde o aluno (Lab 08).
Toda referência interna vira link (`[**(A)** ↓](#a-...)` apontando para um
`<a id="a-..."></a>` antes do bloco), cada bloco termina com
`[↑ voltar para a tabela](#...)`, e os blocos ficam **logo depois** da tabela.

## Opção excludente no console: diga qual marcar e qual vem por padrão

Quando a tela tem opções excludentes (ex.: **Termination option** do EMR), liste
**todas** numa tabela com "sim/não" e avise qual vem **marcada por padrão**. No
Lab 06 os alunos deixaram o padrão (*idle time*, 1 h) e o cluster transient não
desligou. Diga também como perceber o erro depois (ex.: ficou em Waiting →
Terminate).

## Pré-requisitos sempre explícitos

O README do lab lista, no topo: conta/perfil AWS, região, tipo de usuário,
serviços envolvidos, custo estimado e tempo. Se o lab tem custo, deixar o número
em destaque (ex.: "Custo aproximado: US$ 1").

## Recurso reaproveitado por outro lab: limpeza geral, não ao fim da aula

Se um lab seguinte reaproveita um recurso (ex.: a Application e a role do PDN
Lab A e o bucket com `eventos/` do Lab B, usados no Spark do sábado), a Limpeza
do lab tem **duas partes**: "Ao terminar a aula" (só o que cobra parado, ex.:
stream do Kinesis) e "Limpeza geral (depois da aula X)". Um aviso **Não apague**
fica no topo da Limpeza, no "Custo" do passo a passo e no slide de fechamento da
aula. O lab que reaproveita tem uma tabela "o que este passo reaproveita" e um
bloco recolhido para recriar o que foi apagado. Motivo: alunos seguiram a
Limpeza e chegaram no sábado sem a Application e sem os eventos.

## Ponto de parada seguro

Todo lab indica onde parar se o tempo acabar e como limpar os recursos criados
(seção "Limpeza") para evitar cobrança depois da aula.

## Dados dos labs: sempre do nosso repositório

Nenhum lab baixa dado de fonte de terceiros. Todo dataset fica versionado, em
formato raw, no repositório
[obernardocosta/data](https://github.com/obernardocosta/data),
e os labs e dry-runs apontam para a URL
`https://raw.githubusercontent.com/obernardocosta/data/main/<caminho>`.

- Dataset novo: copiar para o repo de dados (`tema/dataset/versao/`), com
  `README.md` (origem, licença, SHA-256, data) e só então usar no lab.
- O `dry-run.sh` testa essa URL (HTTP 200).
- Ao mudar um dataset ou lab, retestar todo bloco que consome o dado
  (download + geração do CSV) antes de commitar.

## Formato do passo a passo: console primeiro, script recolhido

Todo `passo-a-passo.md` segue este formato (piloto: GDBD Lab 01):

1. **Demo ao vivo antes do lab**: o slide da prática é seguido de um slide
   "Demo ao vivo" que descreve, em passos, o que o instrutor vai fazer no console.
2. **Cada passo** tem: **Porquê**, **No console** (objetivo, caminho de menu,
   valores a preencher), **Como saber que deu certo** e, recolhido, o script:

   ```html
   <details>
   <summary>⚡ Prefere o terminal (AWS CLI) ou está sem tempo? Clique para ver o script</summary>

   (bloco bash)

   </details>
   ```
3. **Exceção**: passos de preparação sem equivalente simples no console (gerar
   CSV, política IAM longa, esperar cluster) mantêm o **script como caminho
   principal**, dizendo por quê.
   **Criar role de serviço** entra nessa exceção quando o console trava (PDN Lab A:
   o use case do serviço some e a policy não anexa). Script idempotente
   (`get-role || create-role`) + "como saber" pela aba **Trust relationships**.
4. **Fim do passo a passo**: seção "Encontrou um problema neste lab?" com link
   para abrir issue (template `problema-no-lab.yml`, label `lab`).
5. As instruções de console vêm da documentação oficial da AWS e **precisam ser
   revisadas pelo instrutor no console** antes da aula (nomes de menu mudam).
   Melhor fonte: **PDF/print da tela real** (ex.: "Imprimir > Salvar como PDF" da
   página do console). No Lab 06 (2026-11) o print mostrou padrões que a doc não
   tinha: release `emr-spark-8.0.0`, `r9g.xlarge` e um grupo Task já incluso.
   Escreva "o console já vem com X; troque para Y", não só o valor final.

## Regras adicionais do formato (decididas pelo instrutor)

- **O `dry-run.sh` é só do instrutor.** O aluno nunca roda dry-run. Nenhum texto
  voltado ao aluno (passo-a-passo, README, troubleshooting, texto visível dos
  slides) pede para rodar o dry-run. Ele só aparece nas notas do instrutor
  (`<!-- ... -->`), na agenda e nos docs internos (`.kiro/`, README da raiz).
- **Limpeza com link direto.** Onde o passo a passo manda limpar, use link
  absoluto para a seção: `[**Limpeza** do README deste lab](https://github.com/obernardocosta/big-data/blob/main/disciplinas/<disciplina>/labs/<lab>/README.md#limpeza)`.
- **A Limpeza do README também é console primeiro**, com o script recolhido em
  `<details>`, igual aos passos.

## Labs com notebook

Lab cujo serviço é usado por notebook (ex.: SageMaker) tem o `.ipynb` versionado
em `labs/<lab>/notebook/`, testado de ponta a ponta na AWS antes da aula, com a
última célula de limpeza. O tipo de problema (classificação/regressão) e a
pergunta de negócio aparecem no README, no slide e no enunciado do trabalho.
