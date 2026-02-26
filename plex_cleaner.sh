#!/bin/bash
shopt -s nullglob

# --- Add meg a mappáis elérési útját pl "/home/teneved/filmek" "/home/teneved/sorozatok" többet is megadhatsz ebben a formában ---
directories=("")

# --- Itt adhatod meg, hogy mekkora méret alatti mappákat töröljön MB ---
size_limit=200

# --- Innentől csak akkor változtass, ha tudod mit csinálsz ---
size_limit_bytes=$((size_limit * 1024 * 1024))

# Színkódok
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

# Függvény a mappák méretének kiírásához
print_main_stats() {
  # Sortörés az elején (\n)
  echo -e "\n${CYAN}--- Fő mappák mérete ---${NC}"
  for main_dir in "${directories[@]}"; do
    if [ -d "$main_dir" ]; then
      main_size=$(du -sh "$main_dir" | awk '{print $1}')
      echo -e "Mappa: ${CYAN}$main_dir${NC} | Méret: ${YELLOW}$main_size${NC}"
    else
      echo -e "${RED}Mappa nem található: $main_dir${NC}"
    fi
  done
  echo "-------------------------------------------"
}

# --- 1. INDÍTÁS ---
print_main_stats

to_delete=()
initial_total_bytes=0

echo -e "${YELLOW}Keresés a limitnél ($size_limit MB) kisebb alkönyvtárak után...${NC}"

for dir in "${directories[@]}"; do
  if [ -d "$dir" ]; then
    for subdir in "$dir"/*/; do
      [ -d "$subdir" ] || continue
      dir_size=$(du -sb "$subdir" | awk '{print $1}')
      if [ "$dir_size" -lt "$size_limit_bytes" ]; then
        to_delete+=("$subdir")
        initial_total_bytes=$((initial_total_bytes + dir_size))
      fi
    done
  fi
done

if [ ${#to_delete[@]} -eq 0 ]; then
  echo -e "${GREEN}Nem találtam a limitnél kisebb mappát. A rendszer tiszta!${NC}"
  exit 0
fi

format_size() {
    numfmt --to=iec-i --suffix=B "$1" 2>/dev/null || echo "$(( $1 / 1024 / 1024 )) MB"
}

# --- 2. LÉPÉS: Listázás ---
initial_human_total=$(format_size $initial_total_bytes)
echo -e "\nTörölhető mappák (Összesen: ${GREEN}$initial_human_total${NC}):"
echo "-------------------------------------------"

for i in "${!to_delete[@]}"; do
  size=$(du -sh "${to_delete[$i]}" | awk '{print $1}')
  printf "[%2d] ${YELLOW}%-10s${NC} %s\n" "$i" "$size" "${to_delete[$i]}"
done

echo "-------------------------------------------"
# Zöld MEGTARTANI kiemelés sortörés nélkül a végén
echo -ne "Add meg a ${GREEN}MEGTARTANI${NC} kívánt mappák sorszámait (pl. 1 3): "
read keep_indices
keep_indices=$(echo "$keep_indices" | tr ',' ' ' | tr -s ' ')

# --- 3. LÉPÉS: Szűrés ---
final_delete_list=()
final_delete_indices=() # Eredeti sorszámok tárolása
final_total_bytes=0

for i in "${!to_delete[@]}"; do
  keep=false
  for skip in $keep_indices; do
    if [[ "$skip" =~ ^[0-9]+$ ]] && [ "$i" -eq "$skip" ]; then
      keep=true
      break
    fi
  done
  if [ "$keep" = false ]; then
    final_delete_list+=("${to_delete[$i]}")
    final_delete_indices+=("$i") # Elmentjük az eredeti indexet
    current_size=$(du -sb "${to_delete[$i]}" | awk '{print $1}')
    final_total_bytes=$((final_total_bytes + current_size))
  fi
done

if [ ${#final_delete_list[@]} -eq 0 ]; then
  echo -e "${GREEN}Minden mappát megtartottál. Kilépés.${NC}"
  exit 0
fi

# --- 4. LÉPÉS: Megerősítés ---
final_human_total=$(format_size $final_total_bytes)
echo -e "\n${RED}VÉGLEGES TÖRLÉSI LISTA:${NC}"
echo -e "Várhatóan felszabadul: ${GREEN}$final_human_total${NC}"
echo "-------------------------------------------"

# Eredeti sorszámok kiírása a végleges listánál is
for idx in "${!final_delete_list[@]}"; do
    orig_idx=${final_delete_indices[$idx]}
    item=${final_delete_list[$idx]}
    size_item=$(du -sh "$item" | awk '{print $1}')
    printf "[%2d] [ %-5s ] %s\n" "$orig_idx" "$size_item" "$item"
done

echo "-------------------------------------------"
read -p "Törölhetjük a kijelölt adatokat? (i/n): " answer
answer=$(echo "$answer" | tr '[:upper:]' '[:lower:]')

case "$answer" in
    i|igen|y|yes)
        echo -e "\n${RED}Törlés folyamatban...${NC}"
        for item in "${final_delete_list[@]}"; do
            if [ -n "$item" ] && [ "$item" != "/" ]; then
                rm -rf "$item"
                echo "Törölve: $item"
            fi
        done
        echo -e "\n${GREEN}Sikeresen felszabadítottál $final_human_total helyet!${NC}"
        print_main_stats
        ;;
    *)
        echo -e "\n${YELLOW}Művelet megszakítva.${NC}"
        ;;

esac
