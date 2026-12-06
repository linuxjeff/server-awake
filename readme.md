# Server Awake (`server-awake.sh`)

Utilitário em Bash para configurar notebooks rodando **Debian 13 (Trixie)** como servidores dedicados, impedindo a suspensão ou hibernação do sistema (inclusive ao fechar a tampa) e configurando o desligamento automático da tela após 60 segundos de inatividade.

---

## Funcionalidades

* **Bloqueio de energia e suspensão:** Desativa `sleep`, `suspend`, `hibernate`, `hybrid-sleep` e `suspend-then-hibernate` via `systemd` (`sleep.conf.d` e `systemctl mask`).
* **Controle da tampa e botões:** Ignora o fechamento da tampa do notebook (na bateria, na tomada ou em dock) e evita desligamento acidental no toque curto do botão Power (mantendo o desligamento forçado no toque longo via `logind.conf.d`).
* **Economia de tela (60s):** Configura o parâmetro `consoleblank=60` no GRUB e aplica `setterm` no `tty1` para apagar o monitor no console após 60 segundos sem uso.
* **Reversível e auditável:** Permite restaurar os padrões do sistema ou inspecionar o estado atual da configuração a qualquer momento.

---

## Pré-requisitos

* Sistema operacional **Debian 13** (ou derivado com `systemd` e `GRUB`).
* Permissão de superusuário (`root` ou `sudo`).
* Ambiente em modo texto/console (TTY) para o funcionamento completo do `consoleblank`.

---

## Instalação

1. Salve o script como `server-awake.sh` no diretório desejado (por exemplo, `/usr/local/sbin/server-awake.sh`).
2. Conceda permissão de execução ao arquivo:

```bash
chmod +x /usr/local/sbin/server-awake.sh
```

---

## Uso

Execute o script sempre com privilégios de `root`:

### 1. Aplicar configurações
Ativa o modo servidor, bloqueia a suspensão/hibernação e configura o desligamento do monitor em 60 segundos:

```bash
sudo ./server-awake.sh apply
```

> **Nota:** Para que o parâmetro `consoleblank=60` seja carregado diretamente pelo kernel no boot, recomenda-se reiniciar o sistema após a primeira aplicação.

### 2. Verificar status
Exibe o estado dos targets do `systemd`, o valor atual de `consoleblank` no kernel e o conteúdo dos arquivos drop-in criados:

```bash
sudo ./server-awake.sh status
```

### 3. Reverter alterações
Remove os arquivos de configuração criados, desfaz o mask dos targets do `systemd`, atualiza o GRUB e restaura o comportamento padrão da tela:

```bash
sudo ./server-awake.sh revert
```

---

## Arquivos Gerenciados pelo Script

Durante a execução do comando `apply`, os seguintes arquivos são criados e gerenciados:

| Arquivo | Finalidade |
| :--- | :--- |
| `/etc/systemd/sleep.conf.d/99-server-no-sleep.conf` | Proíbe suspensão e hibernação no nível do `systemd-sleep`. |
| `/etc/systemd/logind.conf.d/99-server-no-sleep.conf` | Configura o `systemd-logind` para ignorar a tampa e ociosidade. |
| `/etc/default/grub.d/99-server-blank.cfg` | Adiciona `consoleblank=60` aos parâmetros de inicialização do kernel. |

---

## Observações Importantes

* **Sessões Gráficas (X11/Wayland):** O parâmetro `consoleblank=60` atua apenas no console virtual (TTY). Caso o notebook utilize interface gráfica ou gerenciador de login (GDM, LightDM, SDDM), o tempo de desligamento da tela deverá ser ajustado nas configurações do respectivo ambiente desktop ou via DPMS.
* **Retroiluminação (Backlight):** Em alguns modelos de notebook, o blanking do console interrompe o sinal de vídeo, mas o controle de brilho físico do painel LCD depende do suporte do driver DRM/KMS do hardware.