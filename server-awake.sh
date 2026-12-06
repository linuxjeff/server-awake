#!/usr/bin/env bash
set -euo pipefail

SLEEP_DROPIN="/etc/systemd/sleep.conf.d/99-server-no-sleep.conf"
LOGIND_DROPIN="/etc/systemd/logind.conf.d/99-server-no-sleep.conf"
TARGETS=(
  sleep.target
  suspend.target
  hibernate.target
  hybrid-sleep.target
  suspend-then-hibernate.target
)

require_root() {
  if [[ "$EUID" -ne 0 ]]; then
    echo "Erro: execute este script como root (ex.: sudo $0 ${1:-apply})" >&2
    exit 1
  fi
}

apply_config() {
  require_root "apply"
  echo "Aplicando configuração para servidor de notebook no Debian 13..."

  mkdir -p /etc/systemd/sleep.conf.d /etc/systemd/logind.conf.d

  cat <<'EOF' > "$SLEEP_DROPIN"
[Sleep]
AllowSuspend=no
AllowHibernation=no
AllowSuspendThenHibernate=no
AllowHybridSleep=no
EOF

  cat <<'EOF' > "$LOGIND_DROPIN"
[Login]
HandleLidSwitch=ignore
HandleLidSwitchExternalPower=ignore
HandleLidSwitchDocked=ignore
HandlePowerKey=ignore
HandlePowerKeyLongPress=poweroff
IdleAction=ignore
EOF

  systemctl mask "${TARGETS[@]}"
  systemctl daemon-reload
  systemctl restart systemd-logind.service

  echo "Concluído! Suspensão, hibernação e ação ao fechar a tampa foram desativados."
}

revert_config() {
  require_root "revert"
  echo "Revertendo configuração para o padrão do sistema..."

  rm -f "$SLEEP_DROPIN" "$LOGIND_DROPIN"
  systemctl unmask "${TARGETS[@]}" || true
  systemctl daemon-reload
  systemctl restart systemd-logind.service

  echo "Configuração padrão restaurada."
}

show_status() {
  echo "=== Status dos targets de suspensão/hibernação ==="
  systemctl is-enabled "${TARGETS[@]}" 2>/dev/null || true

  echo ""
  echo "=== Arquivos de configuração ativos ==="
  for f in "$SLEEP_DROPIN" "$LOGIND_DROPIN"; do
    if [[ -f "$f" ]]; then
      echo "--- $f ---"
      cat "$f"
    else
      echo "--- $f (não criado) ---"
    fi
  done
}

case "${1:-}" in
  apply)
    apply_config
    ;;
  revert)
    revert_config
    ;;
  status)
    show_status
    ;;
  *)
    echo "Uso: sudo $0 {apply|revert|status}"
    exit 1
    ;;
esac