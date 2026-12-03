#!/bin/bash
./exportar_dataset.sh > /dev/null

# Dashboard Analítico Profissional com termgraph (Python) - Multicolorido

CSV="dataset_analitico.csv"
DADOS_TG="/tmp/petshop_termgraph.dat"

# [ERRO] Verifica se o dataset CSV existe antes de plotar
if [ ! -f "$CSV" ]; then
  echo -e "\033[1;31m[ERRO] Arquivo $CSV não encontrado. Rode ./exportar_dataset.sh primeiro.\033[0m"
  exit 1
fi

# [TRANSF] Agrega os totais por status direto do CSV
AGENDADO=$(tail -n +2 "$CSV" | grep -c '"AGENDADO"')
CONCLUIDO=$(tail -n +2 "$CSV" | grep -c '"CONCLUIDO"')
CANCELADO=$(tail -n +2 "$CSV" | grep -c '"CANCELADO"')

# [TRANSF] Monta matriz multi-série separada por vírgula para aplicar uma cor por status
cat <<INNER_EOF > "$DADOS_TG"
@ Agendado,Concluido,Cancelado
AGENDADO,${AGENDADO},0,0
CONCLUIDO,0,${CONCLUIDO},0
CANCELADO,0,0,${CANCELADO}
INNER_EOF

# [FLUXO] Renderiza o gráfico horizontal colorido no terminal
echo -e "\033[1;36m=================================================\033[0m"
echo -e "\033[1;37m VISUALIZAÇÃO TERMGRAPH - AGENDAMENTOS PET SHOP\033[0m"
echo -e "\033[1;36m=================================================\033[0m"
termgraph "$DADOS_TG" --color blue green red --width 40
