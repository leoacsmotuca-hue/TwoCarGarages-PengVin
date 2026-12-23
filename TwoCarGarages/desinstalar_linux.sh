#!/usr/bin/env bash
set -euo pipefail

PENGVIN_CFG="$HOME/.config/PengVIn/config.toml"
PENGVIN_MODS="$HOME/.local/share/PengVIn/mods"

if [[ -f "$PENGVIN_CFG" ]] && command -v node >/dev/null 2>&1; then
  CFG_MODS="$(node -e '
    const fs = require("fs");
    let sec = "";
    for (const raw of fs.readFileSync(process.argv[1], "utf8").split(/\r?\n/)) {
      const l = raw.trim();
      const s = /^\[([^\]]+)\]/.exec(l);
      if (s) { sec = s[1].trim(); continue; }
      const kv = /^mods\s*=\s*"([^"]*)"/.exec(l);
      if (sec === "title" && kv) { console.log(kv[1]); break; }
    }
  ' "$PENGVIN_CFG" || true)"
  if [[ -n "$CFG_MODS" ]]; then
    PENGVIN_MODS="${CFG_MODS/#\~/$HOME}"
  fi
fi

rm -rf "$PENGVIN_MODS/twocar-garages"

STATE_TOML="$PENGVIN_MODS/.pengvin/state.toml"
if [[ -f "$STATE_TOML" ]] && command -v node >/dev/null 2>&1; then
  node -e '
    const fs = require("fs");
    const p = process.argv[1];
    const s = fs.readFileSync(p, "utf8").replace(/^\s*twocar-garages\s*=.*\r?\n?/gm, "");
    fs.writeFileSync(p, s);
  ' "$STATE_TOML"
fi

echo "Two-Car Garages removido do PengVIn!"
echo "Os backups dos seus saves continuam em: $HOME/.local/share/TwoCarGarages/save-backups"
