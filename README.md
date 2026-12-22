# Dotfiles

[Português (pt-BR)](#português-pt-br) | [English (en-US)](#english-en-us)

---

## Português (pt-BR)

Arquivos de configuração pessoais para **Arch Linux** com **Hyprland**, gerenciados com [GNU Stow](https://www.gnu.org/software/stow/).

### Stack

- **SO:** Arch Linux
- **WM:** Hyprland (`hyprland.lua`)
- **Terminal:** Kitty
- **Shell:** Zsh (Oh My Zsh + Powerlevel10k)
- **Barra de status / Launcher:** Waybar & Rofi
- **Login:** SDDM (`sddm-astronaut-theme`)
- **Gerenciamento:** GNU Stow & Yay (AUR)

### Instalação

1. **Clone o repositório:**
   ```bash
   git clone https://github.com/Low043/dotfiles.git ~/.dotfiles
   cd ~/.dotfiles
   ```

2. **Execute o script unificado de instalação:**
   ```bash
   ./install.sh
   ```

O `./install.sh` é o único script necessário e funciona de forma interativa (`[Y/n]` por etapa), pulando automaticamente o que já estiver instalado ou configurado:

| Comando | O que faz |
| --- | --- |
| `./install.sh` | Modo interativo: escolhe categorias de pacotes, zram, SDDM, stow e `/etc/skel` |
| `./install.sh --all` | Executa todas as etapas sem perguntar |
| `./install.sh --list` | Lista todas as categorias, pacotes, descrições e status (`installed`/`pending`) |
| `./install.sh core shell` | Instala apenas as categorias informadas |
| `./install.sh --stow` | Aplica apenas os symlinks via Stow para o usuário atual |
| `./install.sh --sddm [arquivo]` | Configura o tema e o wallpaper do SDDM |
| `./install.sh --skel` | Instala/atualiza o template centralizado em `/etc/skel/.dotfiles` |

### Pacotes (`packages.conf`)

Todos os pacotes (essenciais e opcionais) ficam unificados em `packages.conf`, organizados por categoria (`[core]`, `[shell]`, `[desktop]`, `[sddm]`, `[dev]`, `[ai]`, `[apps]`, `[gaming]`, `[printing]`, `[theme]`, `[extras]`). Cada categoria pode ser ativada ou pulada individualmente durante a instalação.

### Multi-usuário (`/etc/skel`)

A etapa `--skel` clona o repositório limpo (com `origin` em HTTPS e **sem** arquivos não versionados como `.zshrc.secrets`) para `/etc/skel/.dotfiles` e cria symlinks relativos com GNU Stow em `/etc/skel`.

Assim, qualquer novo usuário criado com `useradd -m` já nasce com sua própria pasta `~/.dotfiles` centralizada e pronta para editar — e pode puxar atualizações quando quiser rodando `cd ~/.dotfiles && git pull`.

### Wallpapers Animados

Os wallpapers compartilhados ficam em `/usr/share/wallpapers/` (os arquivos em `system/wallpapers/` são copiados para lá automaticamente pelo `./install.sh`).

- **No Hyprland (por usuário):** edite a variável `wallpaper` em `hypr/.config/hypr/hyprland.lua`:
  ```lua
  local wallpaper = "crimson-bonsai.mp4" -- nome em /usr/share/wallpapers/, caminho completo, ou "" para desativar
  ```
  Se estiver vazio ou o arquivo não existir, o `mpvpaper` simplesmente não é iniciado.
- **No SDDM (tela de login):** execute `./install.sh --sddm` (usa o valor definido em `hyprland.lua`, ou passe outro arquivo como `./install.sh --sddm outro.mp4`).

### Segredos (`.zshrc.secrets`)

Variáveis sensíveis (chaves de API, endereços de VPN, etc.) ficam em `~/.zshrc.secrets`, fora do controle de versão e fora do `/etc/skel`. Use `zsh/.zshrc.secrets.example` como referência.

### Aplicando Alterações

- **Editar configs existentes:** edite direto dentro de `~/.dotfiles/` (os symlinks aplicam imediatamente).
- **Adicionar novos pacotes:** inclua em `packages.conf` na categoria desejada.
- **Propagar alterações para novos usuários:** rode `./install.sh --skel`.
- **Conflitos no Stow:** se um arquivo já existir no `$HOME` (e não for symlink), faça backup ou remova-o antes de rodar `./install.sh --stow`.

---

## English (en-US)

Personal configuration files for **Arch Linux** with **Hyprland**, managed with [GNU Stow](https://www.gnu.org/software/stow/).

### Stack

- **OS:** Arch Linux
- **WM:** Hyprland (`hyprland.lua`)
- **Terminal:** Kitty
- **Shell:** Zsh (Oh My Zsh + Powerlevel10k)
- **Status bar / Launcher:** Waybar & Rofi
- **Display Manager:** SDDM (`sddm-astronaut-theme`)
- **Management:** GNU Stow & Yay (AUR)

### Setup

1. **Clone the repository:**
   ```bash
   git clone https://github.com/Low043/dotfiles.git ~/.dotfiles
   cd ~/.dotfiles
   ```

2. **Run the unified installer:**
   ```bash
   ./install.sh
   ```

`./install.sh` is the single entry point for the entire setup. It runs interactively (`[Y/n]` per step) and automatically skips packages or settings that are already installed/configured:

| Command | Description |
| --- | --- |
| `./install.sh` | Interactive mode: choose package categories, zram, SDDM, stow, and `/etc/skel` |
| `./install.sh --all` | Run all steps non-interactively |
| `./install.sh --list` | List all categories, packages, descriptions, and status (`installed`/`pending`) |
| `./install.sh core shell` | Install only the specified categories |
| `./install.sh --stow` | Only symlink dotfiles for the current user via GNU Stow |
| `./install.sh --sddm [file]` | Only configure the SDDM theme and wallpaper |
| `./install.sh --skel` | Only install/update the centralized template in `/etc/skel/.dotfiles` |

### Packages (`packages.conf`)

All packages (essential and optional) live in `packages.conf`, grouped by category (`[core]`, `[shell]`, `[desktop]`, `[sddm]`, `[dev]`, `[ai]`, `[apps]`, `[gaming]`, `[printing]`, `[theme]`, `[extras]`). Each category can be enabled or skipped individually.

### Multi-User Support (`/etc/skel`)

The `--skel` step cleanly clones the repository (with an HTTPS `origin` and **without** untracked files like `.zshrc.secrets`) into `/etc/skel/.dotfiles` and runs GNU Stow with relative symlinks into `/etc/skel`.

Every new user created with `useradd -m` automatically starts with their own centralized `~/.dotfiles` directory ready to edit — and can pull updates anytime with `cd ~/.dotfiles && git pull`.

### Animated Wallpapers

Shared wallpapers live in `/usr/share/wallpapers/` (files in `system/wallpapers/` are installed there automatically by `./install.sh`).

- **Hyprland (per-user):** edit the `wallpaper` variable in `hypr/.config/hypr/hyprland.lua`:
  ```lua
  local wallpaper = "crimson-bonsai.mp4" -- filename in /usr/share/wallpapers/, full path, or "" to disable
  ```
  If left empty or the file does not exist, `mpvpaper` is not started.
- **SDDM (login screen):** run `./install.sh --sddm` (uses the value from `hyprland.lua`, or pass another file like `./install.sh --sddm other.mp4`).

### Secrets (`.zshrc.secrets`)

Sensitive variables (API keys, VPN hosts, etc.) belong in `~/.zshrc.secrets`, which is ignored by Git and never copied to `/etc/skel`. See `zsh/.zshrc.secrets.example` for reference.

### Applying Changes

- **Edit existing configs:** edit files directly inside `~/.dotfiles/` (changes apply immediately via symlinks).
- **Add new packages:** add them under the appropriate category in `packages.conf`.
- **Update template for new users:** run `./install.sh --skel`.
- **Stow conflicts:** if a non-symlink config file already exists in `$HOME`, back it up or remove it before running `./install.sh --stow`.
