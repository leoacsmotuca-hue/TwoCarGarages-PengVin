#!/usr/bin/env bash
set -euo pipefail

# Instalador completo Two-Car Garages para Linux / PengVIn (ABI v1.6+)
APP_DIR="$HOME/.local/share/TwoCarGarages"
PENGVIN_CFG="$HOME/.config/PengVIn/config.toml"
PENGVIN_DATA="$HOME/.local/share/PengVIn"

VICERPF_VER="v0.5.0"
VICERPF_URL="https://github.com/0x000NULL/vicerpf/releases/download/${VICERPF_VER}/vicerpf-${VICERPF_VER}-linux-x64.tar.gz"
EDITOR_URL="https://projects.ethanaldrich.net/gta6-save-editor/editor.html"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GARAGES_JSON="$ROOT_DIR/data/garages.json"
HELPER_JS="$ROOT_DIR/scripts/twocar.js"
PLUGIN_C="$ROOT_DIR/scripts/twocar_pengvin.c"

ok()   { echo -e "   \e[32m$1\e[0m"; }
info() { echo "   $1"; }
step() { echo ""; echo -e "\e[36m== $1\e[0m"; }
warn() { echo -e "   \e[33m$1\e[0m"; }
stop() { echo ""; echo -e "\e[31mERRO: $1\e[0m"; exit 1; }

echo "=== Instalador Two-Car Garages (Linux / PengVIn) ==="

[[ -f "$GARAGES_JSON" ]] || stop "Não encontrei data/garages.json."
[[ -f "$HELPER_JS" ]]    || stop "Não encontrei scripts/twocar.js."
[[ -f "$PLUGIN_C" ]]     || stop "Não encontrei scripts/twocar_pengvin.c."

if pgrep -fa "pengvin|game_scarlett_master" | grep -v "grep" >/dev/null 2>&1; then
  stop "Feche o GTA 6 e o PengVIn antes de instalar."
fi

for cmd in node curl tar cc; do
  command -v "$cmd" >/dev/null 2>&1 || stop "Falta o programa '$cmd' instalado no sistema."
done

# 1. Descobrir pastas no config.toml do PengVIn
step "1. Localizando GTA 6 e PengVIn"
GAME_DIR=""
PENGVIN_MODS="$PENGVIN_DATA/mods"
if [[ -f "$PENGVIN_CFG" ]]; then
  CFG_OUT="$(node -e '
    const fs = require("fs");
    const lines = fs.readFileSync(process.argv[1], "utf8").split(/\r?\n/);
    let sec = "", game = "", mods = "";
    for (const raw of lines) {
      const l = raw.trim();
      const s = /^\[([^\]]+)\]/.exec(l);
      if (s) { sec = s[1].trim(); continue; }
      const kv = /^([A-Za-z0-9_]+)\s*=\s*"([^"]*)"/.exec(l);
      if (!kv) continue;
      if (sec === "" && kv[1] === "game") game = kv[2];
      if (sec === "title" && kv[1] === "mods") mods = kv[2];
    }
    console.log(game);
    console.log(mods);
  ' "$PENGVIN_CFG")"
  GAME_DIR="$(echo "$CFG_OUT" | sed -n '1p')"
  CFG_MODS="$(echo "$CFG_OUT" | sed -n '2p')"
  if [[ -n "$CFG_MODS" ]]; then
    PENGVIN_MODS="${CFG_MODS/#\~/$HOME}"
  fi
fi

if [[ -z "$GAME_DIR" || ! -d "$GAME_DIR" ]]; then
  read -rp "   Cole o caminho completo da pasta do GTA 6: " GAME_DIR
fi

GAME_EXE="$GAME_DIR/game_scarlett_master.exe"
STORY_RPF="$GAME_DIR/pack/story000/story000.rpf"
[[ -f "$GAME_EXE" ]]  || stop "Não encontrei game_scarlett_master.exe em: $GAME_DIR"
[[ -f "$STORY_RPF" ]] || stop "Não encontrei pack/story000/story000.rpf em: $GAME_DIR"
ok "Jogo: $GAME_DIR"
ok "Pasta de mods do PengVIn: $PENGVIN_MODS"

# Achar pengvin_mod.h
INC_DIR=""
for cand in \
  "$PENGVIN_DATA/build/crates/pengvin-mod/include" \
  "$PENGVIN_DATA/src/crates/pengvin-mod/include"; do
  if [[ -f "$cand/pengvin_mod.h" ]]; then
    INC_DIR="$cand"
    break
  fi
done
if [[ -z "$INC_DIR" ]]; then
  FOUND_HDR="$(find "$HOME" -maxdepth 5 -path "*/crates/pengvin-mod/include/pengvin_mod.h" 2>/dev/null | head -n 1 || true)"
  [[ -n "$FOUND_HDR" ]] && INC_DIR="$(dirname "$FOUND_HDR")"
fi
[[ -n "$INC_DIR" ]] || stop "Não encontrei pengvin_mod.h. Atualize o PengVIn para o canal nightly/unstable."
ok "SDK do PengVIn: $INC_DIR"

# 2. Baixar vicerpf Linux
step "2. Preparando ferramenta vicerpf ($VICERPF_VER)"
TOOLS_DIR="$APP_DIR/tools/vicerpf-$VICERPF_VER"
VICERPF_BIN="$(find "$TOOLS_DIR" -type f -name vicerpf 2>/dev/null | head -n 1 || true)"
if [[ -z "$VICERPF_BIN" ]]; then
  mkdir -p "$TOOLS_DIR"
  TAR_FILE="$TOOLS_DIR/vicerpf.tar.gz"
  info "Baixando vicerpf para Linux..."
  curl -fL "$VICERPF_URL" -o "$TAR_FILE" || stop "Falha ao baixar vicerpf."
  tar -xzf "$TAR_FILE" -C "$TOOLS_DIR" || stop "Falha ao extrair vicerpf."
  rm -f "$TAR_FILE"
  VICERPF_BIN="$(find "$TOOLS_DIR" -type f -name vicerpf | head -n 1 || true)"
  [[ -n "$VICERPF_BIN" ]] || stop "Binário vicerpf não encontrado."
  chmod +x "$VICERPF_BIN"
fi
ok "vicerpf pronto"

NAMES_FILE="$APP_DIR/twocar-names.txt"
mkdir -p "$APP_DIR"
printf "data/itemdatabase/catalog_sp\nlevels/americas/script_data\ncatalog_sp\nrealestate_data\n" > "$NAMES_FILE"
export VICERPF_NAMES="$NAMES_FILE"

# 3. Gerar arquivos das garagens
step "3. Gerando arquivos das garagens de 2 carros"
WORK="$APP_DIR/build"
rm -rf "$WORK"
mkdir -p "$WORK"

ORIG="$WORK/orig"
"$VICERPF_BIN" extract "$STORY_RPF" -p data/itemdatabase/catalog_sp.rpf -o "$ORIG" --exe "$GAME_EXE"
"$VICERPF_BIN" extract "$STORY_RPF" -p levels/americas/script_data.rpf -o "$ORIG" --exe "$GAME_EXE"

ORIG_CAT="$ORIG/story000.rpf/data/itemdatabase/catalog_sp.rpf"
ORIG_REA="$ORIG/story000.rpf/levels/americas/script_data.rpf"
[[ -f "$ORIG_CAT" && -f "$ORIG_REA" ]] || stop "Falha ao extrair os arquivos de story000.rpf."

"$VICERPF_BIN" convert "$ORIG_CAT/catalog_sp.zmt" -o "$WORK/catalog" --exe "$GAME_EXE"
"$VICERPF_BIN" convert "$ORIG_REA/realestate_data.zmt" -o "$WORK/realestate" --exe "$GAME_EXE"

CAT_XML="$(find "$WORK/catalog" -type f -name '*.zmt.xml' | head -n 1 || true)"
REA_XML="$(find "$WORK/realestate" -type f -name '*.zmt.xml' | head -n 1 || true)"
[[ -f "$CAT_XML" && -f "$REA_XML" ]] || stop "Falha ao converter arquivos .zmt."

EDITS="$WORK/edits"
node "$HELPER_JS" build "$CAT_XML" "$REA_XML" "$GARAGES_JSON" "$EDITS"

EDIT_CAT="$EDITS/pack/story000/story000.rpf/data/itemdatabase/catalog_sp.rpf/catalog_sp.zmt.xml"
EDIT_REA="$EDITS/pack/story000/story000.rpf/levels/americas/script_data.rpf/realestate_data.zmt.xml"

MINI="$WORK/mini"
MINI_MOD="$WORK/mini-mod"
PACKED="$WORK/packed"
mkdir -p "$MINI" "$MINI_MOD/catalog_sp.rpf" "$MINI_MOD/script_data.rpf"
cp "$ORIG_CAT" "$ORIG_REA" "$MINI/"
cp "$EDIT_CAT" "$MINI_MOD/catalog_sp.rpf/"
cp "$EDIT_REA" "$MINI_MOD/script_data.rpf/"

"$VICERPF_BIN" mod pack "$MINI" "$MINI_MOD" -o "$PACKED" --exe "$GAME_EXE"
NEW_CAT="$PACKED/catalog_sp.rpf"
NEW_REA="$PACKED/script_data.rpf"
[[ -f "$NEW_CAT" && -f "$NEW_REA" ]] || stop "Falha ao reempacotar os arquivos."

CHECK="$WORK/check"
"$VICERPF_BIN" convert "$NEW_CAT/catalog_sp.zmt" -o "$CHECK" --exe "$GAME_EXE"
"$VICERPF_BIN" convert "$NEW_REA/realestate_data.zmt" -o "$CHECK" --exe "$GAME_EXE"
BACK_CAT="$(find "$CHECK" -type f -name 'catalog_sp.zmt.xml' | head -n 1 || true)"
BACK_REA="$(find "$CHECK" -type f -name 'realestate_data.zmt.xml' | head -n 1 || true)"

node -e '
const fs = require("fs");
const norm = f => fs.readFileSync(f, "utf8").replace(/\r/g, "").replace(/^\s*<!--.*-->\s*\n/gm, "");
if (norm(process.argv[1]) !== norm(process.argv[2])) process.exit(1);
if (norm(process.argv[3]) !== norm(process.argv[4])) process.exit(1);
' "$BACK_CAT" "$EDIT_CAT" "$BACK_REA" "$EDIT_REA" || stop "Verificação dos arquivos gerados falhou."
ok "Arquivos gerados e conferidos!"

# 4. Compilar plugin nativo e instalar no PengVIn
step "4. Compilando e instalando plugin no PengVIn"
MOD_DIR="$PENGVIN_MODS/twocar-garages"
mkdir -p "$MOD_DIR/story000/data/itemdatabase" "$MOD_DIR/story000/levels/americas"
cp -f "$NEW_CAT" "$MOD_DIR/story000/data/itemdatabase/catalog_sp.rpf"
cp -f "$NEW_REA" "$MOD_DIR/story000/levels/americas/script_data.rpf"

cc -shared -fPIC -O2 -Wall -Wextra -I"$INC_DIR" "$PLUGIN_C" -o "$MOD_DIR/libtwocar_garages.so" || \
  stop "Falha ao compilar o plugin em C."

cat > "$MOD_DIR/mod.toml" << 'EOF'
name = "Two-Car Garages"
version = "1.1.0"
author = "DarthPotato (PengVIn)"
description = "Faz 11 garagens de 1 carro comportarem 2 carros no modo historia."
library = "libtwocar_garages.so"
enabled = true
abi = "1.6"
EOF

STATE_TOML="$PENGVIN_MODS/.pengvin/state.toml"
mkdir -p "$(dirname "$STATE_TOML")"
node -e '
const fs = require("fs");
const p = process.argv[1];
let s = fs.existsSync(p) ? fs.readFileSync(p, "utf8") : "[enabled]\n";
if (/^\s*twocar-garages\s*=/m.test(s)) {
  s = s.replace(/^\s*twocar-garages\s*=.*$/m, "twocar-garages = true");
} else if (/^\[enabled\]/m.test(s)) {
  s = s.replace(/^\[enabled\]\s*$/m, "[enabled]\ntwocar-garages = true");
} else {
  s += "\n[enabled]\ntwocar-garages = true\n";
}
fs.writeFileSync(p, s);
' "$STATE_TOML"
ok "Plugin instalado e ativado em: $MOD_DIR"

# 5. Atualizar saves com backup automático
step "5. Atualizando garagens nos saves"
SAVES_DIR=""
for cand in "$PENGVIN_DATA/saves/7952987A" "$PENGVIN_DATA/saves"; do
  if [[ -d "$cand" ]]; then
    SAVES_DIR="$cand"
    break
  fi
done

if [[ -n "$SAVES_DIR" ]]; then
  STAMP="$(date +%Y%m%d-%H%M%S)"
  BACKUP_DIR="$APP_DIR/save-backups/saves-$STAMP"
  mkdir -p "$APP_DIR/save-backups"
  cp -a "$SAVES_DIR" "$BACKUP_DIR"
  ok "Backup dos saves criado em: $BACKUP_DIR"

  HTML_FILE="$APP_DIR/editor.html"
  CORE_DIR="$APP_DIR/savecore"
  info "Baixando motor do editor de saves..."
  curl -fL "$EDITOR_URL" -o "$HTML_FILE" || stop "Falha ao baixar editor de saves."
  node "$HELPER_JS" extract-core "$HTML_FILE" "$CORE_DIR"
  node "$HELPER_JS" saves "$CORE_DIR" "$SAVES_DIR" "$GARAGES_JSON" --write || warn "Algum save foi mantido intacto."
  ok "Saves atualizados!"
else
  warn "Pasta de saves do PengVIn não encontrada (pulando esta etapa)."
fi

echo ""
echo -e "\e[32m=== Tudo pronto! Pode abrir o GTA 6 pelo PengVIn. ===\e[0m"
