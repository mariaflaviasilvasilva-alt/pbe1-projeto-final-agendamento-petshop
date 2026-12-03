#!/bin/bash
./exportar_dataset.sh > /dev/null

# CORES DO DASHBOARD
AZUL='\033[1;34m'
VERDE='\033[1;32m'
VERMELHO='\033[1;31m'
RESET='\033[0m'

barra() {
    local cor="$1"
    local quantidade="$2"

    printf "%b" "$cor"

    for ((i=0; i<quantidade; i++)); do
        printf "█"
    done

    printf "%b" "$RESET"
}  

# Dashboard Analítico no Terminal - Gráfico de Barras em Bash Puro

CSV="dataset_analitico.csv"

# [ERRO] Verifica se o dataset CSV já foi gerado
if [ ! -f "$CSV" ]; then
  echo "[ERRO] Arquivo $CSV não encontrado. Rode ./exportar_dataset.sh primeiro."
  exit 1
fi

# [TRANSF] Contabiliza agendamentos por status direto do CSV (ignorando o cabeçalho)
AGENDADO=$(tail -n +2 "$CSV" | grep -c '"AGENDADO"')
CONCLUIDO=$(tail -n +2 "$CSV" | grep -c '"CONCLUIDO"')
CANCELADO=$(tail -n +2 "$CSV" | grep -c '"CANCELADO"')

# [FLUXO] Função que desenha barras coloridas
desenhar_barra() {
    local label="$1"
    local qtd="$2"
    local cor=""

    case "$label" in
        "AGENDADO") cor="$AZUL" ;;
        "CONCLUIDO") cor="$VERDE" ;;
        "CANCELADO") cor="$VERMELHO" ;;
    esac

    printf "%-12s | " "$label"

    barra "$cor" "$qtd"

    printf " (%s)\n" "$qtd"
} 

echo "================================================="
echo " DASHBOARD PET SHOP - STATUS DOS AGENDAMENTOS"
echo "================================================="
desenhar_barra "AGENDADO" "$AGENDADO"
desenhar_barra "CONCLUIDO" "$CONCLUIDO"
desenhar_barra "CANCELADO" "$CANCELADO"
echo "================================================="
