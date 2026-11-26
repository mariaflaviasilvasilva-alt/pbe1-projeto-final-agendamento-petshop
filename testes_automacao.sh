#!/bin/bash
# Script de automação de testes da API Pet Shop
# [FLUXO] Redireciona toda a saída padrão e de erro para o arquivo de log
# Uso: ./testes_automacao.sh > resultado_execucao.log 2>&1

BASE="http://localhost:3000"
FALHAS=0

# [ERRO] Valida dependências obrigatórias (curl e jq) antes de iniciar os testes
for ferramenta in curl jq; do
  if ! command -v "$ferramenta" > /dev/null; then
    echo "ERRO: $ferramenta não está instalado."
    exit 1
  fi
done

# [ERRO] Verifica disponibilidade da API e aborta se o servidor estiver offline
if ! curl -s -o /dev/null "$BASE/clientes"; then
  echo "ERRO: servidor fora do ar. Rode 'npm start' em outro terminal."
  exit 1
fi

# [FLUXO] Função central que dispara requisições HTTP e captura status + payload
# Uso: chamar METODO ROTA STATUS_ESPERADO [CORPO_JSON]
chamar() {
  local metodo="$1" rota="$2" esperado="$3" corpo="$4"

  echo
  echo ">>> $metodo $rota"
  if [ -n "$corpo" ]; then
    echo ">>> Corpo: $corpo"
    # [FLUXO] Envia requisição HTTP com corpo JSON e anexa o código de status no final
    RESP=$(curl -s -X "$metodo" "$BASE$rota" \
      -H "Content-Type: application/json" -d "$corpo" -w "\n%{http_code}")
  else
    # [FLUXO] Envia requisição HTTP sem corpo e anexa o código de status no final
    RESP=$(curl -s -X "$metodo" "$BASE$rota" -w "\n%{http_code}")
  fi

  # [TRANSF] Separa a última linha (código HTTP) do restante da resposta (JSON)
  STATUS=$(echo "$RESP" | tail -n 1)
  CORPO=$(echo "$RESP" | sed '$d')

  echo "Status recebido: $STATUS"
  # [TRANSF] Formata e indenta o JSON bruto para leitura no log
  echo "$CORPO" | jq .

  if [ "$STATUS" = "$esperado" ]; then
    echo "Resultado: OK (esperado $esperado)"
  else
    # [ERRO] Registra divergência entre o status HTTP esperado e o recebido
    echo "Resultado: FALHOU (esperado $esperado, recebido $STATUS)"
    FALHAS=$((FALHAS + 1))
  fi
}

echo "=============================================="
echo " TESTES DA API - PET SHOP - $(date '+%d/%m/%Y %H:%M:%S')"
echo "=============================================="

echo
echo "##### 1. CADASTRAR CLIENTE #####"
# [FLUXO] Envia requisição POST para criar cliente na API
chamar POST /clientes 201 '{"nome":"Maria Souza","telefone":"11999990000","email":"maria@email.com"}'
# [TRANSF] Extrai o campo .id do JSON retornado usando jq
CLIENTE_ID=$(echo "$CORPO" | jq -r '.id')
echo "ID do cliente criado: $CLIENTE_ID"

echo
echo "##### 2. LISTAR E BUSCAR CLIENTES #####"
# [FLUXO] Consulta endpoints GET de listagem, busca por ID e filtro por query string
chamar GET /clientes 200
chamar GET "/clientes/$CLIENTE_ID" 200
chamar GET "/clientes?nome=maria" 200

echo
echo "##### 3. ATUALIZAR CLIENTE (PUT E PATCH) #####"
# [FLUXO] Envia payloads de atualização completa (PUT) e parcial (PATCH)
chamar PUT "/clientes/$CLIENTE_ID" 200 '{"nome":"Maria Souza Lima","telefone":"11988887777","email":"maria.lima@email.com"}'
chamar PATCH "/clientes/$CLIENTE_ID" 200 '{"telefone":"11977776666"}'


# Script de testes, parte 2 (agendamentos, filtros, erros, remoção)


echo
echo "##### 4. CRIAR AGENDAMENTO #####"
# [FLUXO] Envia requisição POST vinculando o agendamento ao CLIENTE_ID criado
chamar POST /agendamentos 201 "{\"clienteId\":$CLIENTE_ID,\"nomePet\":\"Thor\",\"especie\":\"Cachorro\",\"servico\":\"banho\",\"data\":\"2026-12-10\",\"horario\":\"14:00\"}"
# [TRANSF] Faz parsing do JSON para capturar o ID do agendamento criado
AGENDAMENTO_ID=$(echo "$CORPO" | jq -r '.id')
echo "ID do agendamento criado: $AGENDAMENTO_ID"

# [FLUXO] Consulta a listagem geral e a busca individual de agendamentos
chamar GET /agendamentos 200
chamar GET "/agendamentos/$AGENDAMENTO_ID" 200

echo
echo "##### 5. ATUALIZAR AGENDAMENTO (PUT E PATCH) #####"
# [FLUXO] Atualiza dados do agendamento (PUT) e altera status para CONCLUIDO (PATCH)
chamar PUT "/agendamentos/$AGENDAMENTO_ID" 200 "{\"clienteId\":$CLIENTE_ID,\"nomePet\":\"Thor\",\"especie\":\"Cachorro\",\"servico\":\"tosa\",\"data\":\"2026-12-11\",\"horario\":\"15:00\",\"status\":\"AGENDADO\"}"
chamar PATCH "/agendamentos/$AGENDAMENTO_ID" 200 '{"status":"CONCLUIDO"}'

echo
echo "##### 6. TESTAR FILTROS #####"
# [FLUXO] Testa filtragem via query parameters (?status= e ?servico=)
chamar GET "/agendamentos?status=CONCLUIDO" 200
chamar GET "/agendamentos?servico=tosa" 200
chamar GET "/agendamentos?status=CANCELADO" 200

echo
echo "##### 7. TESTAR ERROS (400 E 404) #####"
# [ERRO] Valida cenários de falha esperada: campos ausentes (400) e IDs inexistentes (404)
chamar POST /clientes 400 '{"nome":"Sem Telefone"}'
chamar POST /agendamentos 400 "{\"clienteId\":$CLIENTE_ID,\"nomePet\":\"Rex\"}"
chamar GET /clientes/9999 404
chamar GET /agendamentos/9999 404
chamar POST /agendamentos 404 '{"clienteId":9999,"nomePet":"Rex","especie":"Cachorro","servico":"banho","data":"2026-12-10","horario":"10:00"}'
chamar PUT /clientes/9999 404 '{"nome":"X","telefone":"1"}'
chamar PATCH /agendamentos/9999 404 '{"status":"CANCELADO"}'
chamar DELETE /clientes/9999 404

echo
echo "##### 8. REMOVER OS REGISTROS CRIADOS #####"
# [FLUXO] Executa limpeza via DELETE e confirma remoção com GET esperado 404
chamar DELETE "/agendamentos/$AGENDAMENTO_ID" 200
chamar DELETE "/clientes/$CLIENTE_ID" 200
# [ERRO] Confirma que o recurso removido não existe mais (404)
chamar GET "/clientes/$CLIENTE_ID" 404

echo
echo "=============================================="
if [ "$FALHAS" -eq 0 ]; then
  echo " FIM: todos os testes passaram."
else
  # [ERRO] Reporta total de falhas acumuladas na bateria de testes
  echo " FIM: $FALHAS teste(s) falharam."
fi
echo "=============================================="
