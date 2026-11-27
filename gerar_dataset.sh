#!/bin/bash
# Mini-Pipeline ETL Analítico - Pet Shop
# Extrai dados da API (Extract), limpa/agrega métricas (Transform) e exporta CSV (Load)

BASE="http://localhost:3000"
ARQUIVO_CLIENTES="dataset_clientes.csv"
ARQUIVO_AGENDAMENTOS="dataset_agendamentos.csv"
ARQUIVO_LOG="resultado_execucao.log"

# [ERRO] Valida se curl e jq estão disponíveis no ambiente
for ferramenta in curl jq; do
  if ! command -v "$ferramenta" > /dev/null; then
     echo "ERRO: $ferramenta não está instalado."
     exit 1
  fi
done

# [ERRO] Valida se a API está online antes de iniciar a ingestão
if ! curl -s -o /dev/null "$BASE/clientes"; then
   echo "ERRO: API offline em $BASE. Inicie o servidor antes de rodar o ETL."
   exit 1
fi

echo "=============================================="
echo " INICIANDO PIPELINE ETL - $(date '+%d/%m/%Y %H:%M:%S')"
echo "=============================================="

# ----------------------------------------------
#              1. EXTRACT ([FLUXO])
# ----------------------------------------------
# [FLUXO] Consome os dados brutos em JSON dos endpoints da API
JSON_CLIENTES=$(curl -s "$BASE/clientes")
JSON_AGENDAMENTOS=$(curl -s "$BASE/agendamentos")

# ----------------------------------------------
#  2. TRANSFORM & LOAD ([TRANSF] -> [FLUXO])
# ----------------------------------------------
# [TRANSF] Converte JSON de clientes para CSV padronizando strings em maiúsculas -> [FLUXO] Salva arquivo

echo "$JSON_CLIENTES" | jq -r '
(["ID","NOME","TELEFONE","EMAIL"] | @csv),
(.[] | [
  .id,
  (.nome | ascii_upcase),
  .telefone,
  (.email // "NAO_INFORMADO")
] | @csv)
' > "$ARQUIVO_CLIENTES"

# [TRANSF] Converte JSON de agendamentos para CSV normalizando espécie, serviço e status -> [FLUXO] Salva arquivo
echo "$JSON_AGENDAMENTOS" | jq -r '
(["ID","CLIENTE_ID","NOME_PET","ESPECIE","SERVICO","DATA","HORARIO","STATUS"] | @csv),
(.[] | [
  .id,
  .clienteId,
  (.nomePet | ascii_upcase),
  (.especie | ascii_upcase),
  (.servico | ascii_upcase),
   .data,
   .horario,
  (.status | ascii_upcase)
] | @csv)
' > "$ARQUIVO_AGENDAMENTOS"
 
# ----------------------------------------------
# 3. MÉTRICAS ESTATÍSTICAS NO TERMINAL ([TRANSF])
# ----------------------------------------------
# [TRANSF] Agrega contagens de clientes e status dos agendamentos com jq
TOTAL_CLIENTES=$(echo "$JSON_CLIENTES" | jq 'length')
TOTAL_AGEND=$(echo "$JSON_AGENDAMENTOS" | jq 'length')
QTD_AGENDADO=$(echo "$JSON_AGENDAMENTOS" | jq '[.[] | select(.status == "AGENDADO")] | length')
QTD_CONCLUIDO=$(echo "$JSON_AGENDAMENTOS" | jq '[.[] | select(.status == "CONCLUIDO")] | length')
QTD_CANCELADO=$(echo "$JSON_AGENDAMENTOS" | jq '[.[] | select(.status == "CANCELADO")] | length')

echo
echo "--- RESUMO ANALÍTICO DA BASE ---"
echo "Total de Clientes: $TOTAL_CLIENTES"
echo "Total de Agendamentos: $TOTAL_AGEND"
echo " -> AGENDADO: $QTD_AGENDADO"
echo " -> CONCLUIDO: $QTD_CONCLUIDO"
echo " -> CANCELADO: $QTD_CANCELADO"

# [TRANSF] Analisa o arquivo de log da automação para contabilizar respostas HTTP (200/201 vs 400/404)
if [ -f "$ARQUIVO_LOG" ]; then
  ERROS_400=$(grep -c "Status recebido: 400" "$ARQUIVO_LOG")
  ERROS_404=$(grep -c "Status recebido: 404" "$ARQUIVO_LOG")
  echo
  echo "--- AUDITORIA DE LOGS ($ARQUIVO_LOG) ---"
  echo "Ocorrências HTTP 400 (Bad Request): $ERROS_400"
  echo "Ocorrências HTTP 404 (Not Found): $ERROS_404"
fi

echo
echo "--- ARQUIVOS EXPORTADOS (LOAD) ---"
echo "1. $ARQUIVO_CLIENTES"
echo "2. $ARQUIVO_AGENDAMENTOS"
echo "==============================================" 
