#!/usr/bin/env bash
set -euo pipefail

SLEEP_DROPIN="/etc/systemd/sleep.conf.d/99-server-no-sleep.conf"
LOGIND_DROPIN="/etc/systemd/logind.conf.d/99-server-no-sleep.conf"
GRUB_DEFAULT_FILE="/etc/default/grub"
GRUB_BLANK_DROPIN="/etc/default/grub.d/99-server-blank.cfg"
BLANK_SECONDS=60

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

update_grub_if_needed() {
  if command -v update-grub >/dev/null 2>&1; then
    update-grub
  elif command -v grub-mkconfig >/dev/null 2>&1 && [[ -d /boot/grub ]]; then
    grub-mkconfig -o /boot/grub/grub.cfg
  fi
}

apply_config() {
  require_root "apply"
  echo "Aplicando configuração para servidor de notebook no Debian 13..."

  mkdir -p /etc/systemd/sleep.conf.d /etc/systemd/logind.conf.d /etc/default/grub.d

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

  # Desliga/apaga o monitor no console (TTY) após 60 segundos de inatividade
  cat <<EOF > "$GRUB_BLANK_DROPIN"
GRUB_CMDLINE_LINUX_DEFAULT="\${GRUB_CMDLINE_LINUX_DEFAULT} consoleblank=${BLANK_SECONDS}"
EOF

  systemctl mask "${TARGETS[@]}"
  systemctl daemon-reload
  systemctl restart systemd-logind.service

  if [[ -f "$GRUB_DEFAULT_FILE" ]]; then
    update_grub_if_needed
  fi

  # Aplica imediatamente na sessão/TTY atual (se houver terminal ativo)
  if command -v setterm >/dev/null 2>&1 && [[ -w /dev/tty1 ]]; then
    setterm --blank 1 --powerdown 1 </dev/tty1 >/dev/tty1 2>&1 || true
  fi

  echo "Concluído! Suspensão, hibernação, tampa e apagamento de tela (${BLANK_SECONDS}s) configurados."
}

revert_config() {
  require_root "revert"
  echo "Revertendo configuração para o padrão do sistema..."

  rm -f "$SLEEP_DROPIN" "$LOGIND_DROPIN" "$GRUB_BLANK_DROPIN"
  systemctl unmask "${TARGETS[@]}" || true
  systemctl daemon-reload
  systemctl restart systemd-logind.service

  if [[ -f "$GRUB_DEFAULT_FILE" ]]; then
    update_grub_if_needed
  fi

  if command -v setterm >/dev/null 2>&1 && [[ -w /dev/tty1 ]]; then
    setterm --blank 0 --powerdown 0 </dev/tty1 >/dev/tty1 2>&1 || true
  fi

  echo "Configuração padrão restaurada."
}

show_status() {
  echo "=== Status dos targets de suspensão/hibernação ==="
  systemctl is-enabled "${TARGETS[@]}" 2>/dev/null || true

  echo ""
  echo "=== Parâmetro consoleblank no kernel ativo ==="
  if [[ -r /sys/module/drm_kms_helper/parameters/edid_firmware ]] || [[ -r /sys/module/kernel/parameters/consoleblank ]]; then
    cat /sys/module/kernel/parameters/consoleblank 2>/dev/null || true
  fi

  echo ""
  echo "=== Arquivos de configuração ativos ==="
  for f in "$SLEEP_DROPIN" "$LOGIND_DROPIN" "$GRUB_BLANK_DROPIN"; do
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
