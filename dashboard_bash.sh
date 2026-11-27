S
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

# [FLUXO] Função que desenha barras proporcionais no terminal
desenhar_barra() {
  local label="$1"
  local qtd="$2"
  local barra=""
  for ((i=0; i<qtd; i++)); do
    barra="${barra}█"
  done
  printf "%-12s | %-25s (%d)\n" "$label" "$barra" "$qtd"
}

echo "================================================="
echo " DASHBOARD PET SHOP - STATUS DOS AGENDAMENTOS"
echo "================================================="
desenhar_barra "AGENDADO" "$AGENDADO"
desenhar_barra "CONCLUIDO" "$CONCLUIDO"
desenhar_barra "CANCELADO" "$CANCELADO"
echo "================================================="
