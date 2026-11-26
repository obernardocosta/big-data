#!/usr/bin/env bash
#
# dry-run do Lab 08 - Orquestracao com AWS Step Functions
#
# Valida que o ambiente esta pronto para o lab SEM criar recursos pagos.
# Somente chamadas read-only (sts/list/describe/get). Rode isto ANTES da aula.
# (So o instrutor roda o dry-run; o aluno nao.)
#
# Uso:
#   ./dry-run.sh
#   ./dry-run.sh --check-account   # 1a vez numa conta: detecta bloqueio do Glue
#   REGION=us-east-2 ./dry-run.sh
#
set -uo pipefail

REGION="${REGION:-us-east-1}"
# --check-account: sonda de bloqueio de conta no Glue (so afeta o job do
# desafio extra). Chama glue:CreateCrawler com role inexistente: sempre falha e
# nada e criado, mas por ser um "create" fica desligada por padrao.
CHECK_ACCOUNT=0
for arg in "$@"; do [ "$arg" = "--check-account" ] && CHECK_ACCOUNT=1; done
GLUE_ROLE="${GLUE_ROLE:-GlueCrawlerLabRole}"
SFN_ROLE="${SFN_ROLE:-StepFunctionsLabRole}"
ok=0
fail=0

pass() { printf '  \033[32m✅ %s\033[0m\n' "$1"; ok=$((ok+1)); }
bad()  { printf '  \033[31m❌ %s\033[0m\n' "$1"; fail=$((fail+1)); }
info() { printf '  \033[36mℹ  %s\033[0m\n' "$1"; }

echo "== Dry-run Lab 08 (Step Functions) | regiao alvo: $REGION =="
echo "   (NAO cria state machine, topico, role nem bucket; o lab custa centavos)"

# 1. AWS CLI
echo "[1/8] AWS CLI"
if command -v aws >/dev/null 2>&1; then
  pass "AWS CLI encontrada ($(aws --version 2>&1 | head -n1))"
else
  bad "AWS CLI nao encontrada. Instale a AWS CLI v2."
fi

# 2. Credencial
echo "[2/8] Credencial"
CALLER_JSON="$(aws sts get-caller-identity --output json 2>/dev/null)"
if [ -n "$CALLER_JSON" ]; then
  ARN="$(printf '%s' "$CALLER_JSON" | grep -o '"Arn"[^,]*' | cut -d'"' -f4)"
  pass "Credencial valida: $ARN"
else
  bad "Sem credencial valida. Rode 'aws configure'."
  ARN=""
fi

# 3. Usuario IAM (nao root)
echo "[3/8] Tipo de usuario (deve ser IAM, nao root)"
if [ -n "${ARN:-}" ]; then
  if printf '%s' "$ARN" | grep -q ':root'; then
    bad "Voce esta como ROOT. Use um usuario IAM para o lab."
  else
    pass "Usuario nao-root (ok)."
  fi
else
  info "Pulado (sem credencial)."
fi

# 4. Step Functions (read-only) + conflito de nome
echo "[4/8] Permissoes Step Functions (read-only)"
if SM_LIST="$(aws stepfunctions list-state-machines --region "$REGION" --query 'stateMachines[].name' --output text 2>/dev/null)"; then
  pass "states:ListStateMachines permitido."
  if printf '%s' "$SM_LIST" | tr '\t' '\n' | grep -qx "lab08-pipeline-gols"; then
    info "Ja existe uma state machine 'lab08-pipeline-gols' (de um teste anterior). Apague-a antes da aula: o passo 1 usa esse nome."
  fi
else
  bad "Sem permissao para states:ListStateMachines."
fi

# 5. Athena (CTAS e consulta final)
echo "[5/8] Permissoes Athena (read-only)"
if aws athena list-work-groups --region "$REGION" >/dev/null 2>&1; then
  pass "athena:ListWorkGroups permitido."
else
  bad "Sem permissao para Athena (athena:ListWorkGroups)."
fi

# 6. SNS (aviso de falha)
echo "[6/8] Permissoes SNS (read-only)"
if aws sns list-topics --region "$REGION" >/dev/null 2>&1; then
  pass "sns:ListTopics permitido."
else
  bad "Sem permissao para SNS (sns:ListTopics)."
fi

# 7. IAM e S3 (o passo 0 cria as roles e o bucket)
echo "[7/8] IAM e S3"
if aws iam list-roles --max-items 1 >/dev/null 2>&1; then
  pass "iam:ListRoles permitido."
  if aws iam get-role --role-name "$SFN_ROLE" >/dev/null 2>&1; then
    info "Role '$SFN_ROLE' ja existe (o passo 0 reaproveita e reaplica a politica)."
  else
    info "Role '$SFN_ROLE' nao existe: o passo 0 a cria (confirme iam:CreateRole e iam:PutRolePolicy)."
  fi
  if aws iam get-role --role-name "$GLUE_ROLE" >/dev/null 2>&1; then
    info "Role '$GLUE_ROLE' ja existe (sera reaproveitada)."
  else
    info "Role '$GLUE_ROLE' nao existe: o passo 0 a cria."
  fi
else
  bad "Sem permissao de IAM (iam:ListRoles): o passo 0 nao consegue criar as roles."
fi
if aws s3 ls >/dev/null 2>&1; then
  pass "s3:ListAllMyBuckets permitido."
else
  bad "Sem permissao para listar buckets S3."
fi

# 8. Glue (so para o job do passo 0 e o desafio extra)
echo "[8/8] Glue (job do desafio extra)"
if aws glue get-jobs --region "$REGION" >/dev/null 2>&1; then
  pass "glue:GetJobs permitido."
else
  bad "Sem permissao para glue:GetJobs."
fi
echo "[conta] Glue liberado para criar Crawler/Job (sonda, nao cria nada)"
if [ "$CHECK_ACCOUNT" = 1 ]; then
  PROBE_ACC="$(aws sts get-caller-identity --query Account --output text 2>/dev/null)"
  if [ -n "$PROBE_ACC" ]; then
    PROBE_OUT="$(aws glue create-crawler --name dryrun-probe-glue \
      --role "arn:aws:iam::${PROBE_ACC}:role/dryrun-probe-inexistente" \
      --database-name default --region "$REGION" \
      --targets '{"S3Targets":[{"Path":"s3://dryrun-probe-inexistente/x/"}]}' 2>&1)"
    aws glue delete-crawler --name dryrun-probe-glue --region "$REGION" >/dev/null 2>&1
    if printf '%s' "$PROBE_OUT" | grep -q "is denied access"; then
      info "Conta BLOQUEADA no Glue. O lab (CTAS no Athena) funciona; so o DESAFIO EXTRA (Glue Job/Crawler) nao."
    else
      pass "Conta liberada para criar recursos no Glue."
    fi
  else
    info "Pulado (sem credencial)."
  fi
else
  info "Bloqueio de conta no Glue NAO verificado (afeta so o desafio extra). Na 1a vez numa conta: ./dry-run.sh --check-account"
fi

echo "[extra] Dados reais (repo data) + python3 + curl"
if command -v python3 >/dev/null 2>&1; then
  pass "python3 encontrado."
else
  bad "python3 nao encontrado (usado para gerar o CSV a partir do JSON)."
fi
if curl -fs -o /dev/null "https://raw.githubusercontent.com/obernardocosta/data/main/football/premier-league/2024-25/en.1.json" 2>/dev/null; then
  pass "Fonte de dados acessivel (repo data)."
else
  bad "Fonte de dados (repo data) nao acessivel agora. O passo 0 baixa o JSON de la."
fi

echo
echo "== Resultado: $ok ok, $fail com problema =="
if [ "$fail" -gt 0 ]; then
  echo "Resolva os itens marcados com ❌ antes da aula. Veja troubleshooting.md."
  exit 1
fi
echo "Ambiente pronto para o Lab 08. Custo: centavos (o Glue Job do desafio extra, ~US\$ 0,10-0,30, so se rodar)."
