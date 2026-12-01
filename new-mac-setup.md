# Setup de la nueva MacBook

Lo que hay que instalar para que estos dotfiles funcionen. Sale de revisar
los configs del repo (`fish`, `rex`, `yabai`, `skhd`, `sketchybar`, `borders`,
`hammerspoon`, `karabiner`, `lazygit`, `nvim`, `claude`, `sc-im`, `.gitconfig`) y
de compararlos con lo que hay instalado en la Mac actual (29/11/2026).

Fuera de alcance: kitty, ghostty, tmux, vscode, wezterm, zathura, opencode, peco.

---

## 0. Base

```sh
xcode-select --install          # git, clang (nvim-treesitter compila los parsers con él)
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

## 1. Homebrew: taps

```sh
brew tap asmvik/formulae        # yabai y skhd (antes koekeishiya/formulae; el repo se movió)
brew tap felixkratz/formulae    # sketchybar y borders
brew tap nikolaeu/numi          # numi-cli
```

## 2. Homebrew: fórmulas

### Requeridas por los dotfiles

| Paquete | La usan |
| --- | --- |
| `fish` | Shell por defecto. Rex lanza las sesiones con `fish --interactive --login` y el lazygit flotante de Rex edita con `fish -N` (`rex/lazygit/lazygit.yml`) |
| `neovim` | Editor (necesita la 0.12+; la Mac actual tiene la 0.12.6) |
| `asmvik/formulae/yabai` | Tiling WM |
| `asmvik/formulae/skhd` | Atajos de yabai |
| `felixkratz/formulae/sketchybar` | Barra de estado |
| `felixkratz/formulae/borders` | JankyBorders (`borders/bordersrc`) |
| `jq` | yabai, skhd (`focus-display.sh`), sketchybar, scripts de Rex |
| `cliclick` | `skhd/focus-display.sh` (mover el cursor entre displays) |
| `expect` | `unbuffer`, para la sesión `calendar` de Rex (`unbuffer cal -y \| less -R`) |
| `lazygit` | Git TUI (float de Rex, `lg`) |
| `git-delta` | Pager de `.gitconfig` y diffs de lazygit |
| `gh` | lazygit lee su token (`hosts.yml`) para mostrar los PRs; requiere `gh auth login` |
| `sc-im` | Hoja de cálculo (sesión `spreadsheet` de Rex, `rex/sessions/spreadsheet.fish`) |
| `eza` | Funciones `f`, `l`, `llt` |
| `ripgrep` | Grep del picker de snacks.nvim |
| `fd` | Archivos del picker de snacks.nvim |
| `nikolaeu/numi/numi-cli` | Plugin `nvumi` de nvim |
| `pngpaste` | Plugin `img-clip` de nvim |
| `ghostscript` | `pdfreader.lua` (CVs) |
| `poppler` | `pdfreader.lua` (CVs) |
| `pipx` | `rendercv` (ver sección 6); trae su propio Python |

```sh
brew install fish neovim asmvik/formulae/yabai asmvik/formulae/skhd \
  felixkratz/formulae/sketchybar felixkratz/formulae/borders \
  jq cliclick expect lazygit git-delta gh sc-im eza ripgrep fd \
  nikolaeu/numi/numi-cli pngpaste ghostscript poppler pipx
```

## 3. Homebrew: casks (apps y fuentes)

```sh
brew install --cask hammerspoon karabiner-elements brave-browser \
  font-hack-nerd-font font-iosevka font-jetbrains-mono
```

| Cask | Para qué |
| --- | --- |
| `hammerspoon` | `hammerspoon/init.lua` (hyper/shift + click a cmd + click, workaround del touchpad Clevetura) |
| `karabiner-elements` | `karabiner/karabiner.json` |
| `brave-browser` | Navegador (Karabiner tiene reglas para Brave, Chrome y Safari) |
| `font-hack-nerd-font` | Iconos Nerd Font: sketchybar (batería, volumen, reloj…), lazygit (`nerdFontsVersion: "3"`) y nvim |
| `font-iosevka` | Fuente de las etiquetas de sketchybar (`Iosevka:Bold:15.5`) |
| `font-jetbrains-mono` | Fuente de la terminal de Rex (`Workspace.terminalFontName`) |

### Apps que se instalan a mano

- **Rex**: desde superlogical.com. El CLI `rex` viene dentro de la app. Después,
  `rex skill setup` instala la skill y el hook `SessionStart` en Claude Code.
- **Mousecape**: la versión con soporte para Tahoe
  (<https://github.com/AdamWawrzynkowskiGF/Mousecape-TahoeSupport/releases>) y
  los cursores de `cursorIcons/`.
- **Claude Code**: instalador nativo (`curl -fsSL https://claude.ai/install.sh | bash`),
  queda en `~/.local/bin/claude`.

## 4. Fish: plugins (Fisher)

`fish/fish_plugins` ya tiene la lista. Fisher instala todo con:

```fish
curl -sL https://raw.githubusercontent.com/jorgebucaran/fisher/main/functions/fisher.fish | source && fisher update
```

Instala `tide@v6`, `z`, `autopair.fish`, `nvm.fish` y el propio `fisher`. Luego
corre `tide configure` (o restaura `fish_variables`, que está en `.gitignore`).

## 5. Node (nvm.fish) y paquetes globales

`config.fish` define `nvm_default_version lts`:

```fish
nvm install lts
npm install -g @tailwindcss/language-server vscode-langservers-extracted \
  tree-sitter-cli typescript ts-node-dev
```

| Paquete | La usa |
| --- | --- |
| `@tailwindcss/language-server` | LSP `tailwindcss` (Mason no lo instala) |
| `vscode-langservers-extracted` | LSP `eslint` (`lsp/init.lua`) |
| `tree-sitter-cli` | nvim-treesitter (`treesitter.lua`) |
| `typescript`, `ts-node-dev` | code_runner.nvim (`code-runner.lua`, archivos TS) |

Copilot (`copilot.lua`) también necesita Node.

## 6. Python (pipx)

```sh
pipx install rendercv      # pdfreader.lua lo ejecuta en **/CV/*_CV.yaml
```

## 7. Neovim

El config es un repo aparte (`/nvim` está en `.gitignore` de este repo):

```sh
git clone https://github.com/sergiornelas/nvim.git ~/.config/nvim
```

Al abrir nvim por primera vez:

- lazy.nvim se instala solo y baja los plugins (`lazy-lock.json` fija las versiones).
- Mason instala solo `css-lsp`, `html-lsp`, `json-lsp`, `lua-language-server`,
  `markdownlint`, `prettierd`, `stylua`, `tsc` y `yaml-language-server`.
  `marksman` está habilitado en `lsp/init.lua` pero no en `ensure_installed`:
  instálalo con `:MasonInstall marksman`.
- nvim-treesitter instala los parsers (necesita `tree-sitter-cli` y clang).
- `real-icons` corre `:RealIconsInstallPack material`.
- `:Copilot auth` para volver a loguear Copilot (`github-copilot/` está en
  `.gitignore`).

## 8. Colocar los configs

La mayoría se lee directo de `~/.config/<app>`. Estos van en otro lado:

```sh
git clone https://github.com/sergiornelas/MacOS-dotfiles.git ~/.config

# Hammerspoon
ln -s ~/.config/hammerspoon ~/.hammerspoon

# Git
cp ~/.config/.gitconfig ~/.gitconfig
printf 'node_modules/\n**/.claude/settings.local.json\ndooing.json\n' > ~/.gitignore_global

# Atajos de texto de macOS
mkdir -p ~/Library/KeyBindings
cp ~/.config/DefaultKeyBinding.dict ~/Library/KeyBindings/DefaultKeyBinding.Dict

# lazygit: sin XDG_CONFIG_HOME, en macOS lee de Application Support (Rex también:
# `lazygit --print-config-dir`)
mkdir -p ~/Library/Application\ Support/lazygit
ln -sf ~/.config/lazygit/config.yml ~/Library/Application\ Support/lazygit/config.yml

# Claude Code
mkdir -p ~/.claude
cp ~/.config/claude/settings.json ~/.config/claude/keybindings.json \
   ~/.config/claude/statusline-command.sh ~/.claude/
cp ~/.config/claude/CLAUDE_.md ~/.claude/CLAUDE.md
```

Antes de migrar:

- **Rex**: la fuente y otros ajustes de la app no están en `~/.config/rex`,
  están en los defaults de macOS. Para llevártelos:
  `defaults export com.superlogical.rex ~/rex-prefs.plist` y en la Mac nueva
  `defaults import com.superlogical.rex ~/rex-prefs.plist`.

## 9. Servicios y permisos

```sh
yabai --start-service
skhd --start-service
brew services start sketchybar
brew services start borders
```

- **Accesibilidad** (System Settings > Privacy & Security > Accessibility):
  yabai, skhd, Hammerspoon, Karabiner (más su driver/extensión del sistema) y
  Mousecape.
- **Scripting addition de yabai** (`yabairc` corre `sudo yabai --load-sa`):
  1. Desactivar SIP parcialmente y, en Apple Silicon, `sudo nvram boot-args=-arm64e_preview_abi`.
     Guía: <https://github.com/asmvik/yabai/wiki/Disabling-System-Integrity-Protection>
  2. Agregar la regla de sudoers (los comentarios de `yabairc` tienen el paso
     a paso) y repetirla cada vez que se actualice yabai:

     ```sh
     echo "$(whoami) ALL=(root) NOPASSWD: sha256:$(shasum -a 256 $(which yabai) | cut -d " " -f 1) $(which yabai) --load-sa" \
       | sudo tee /private/etc/sudoers.d/yabai
     ```

## 10. Ajustes de macOS

```sh
defaults write -g InitialKeyRepeat -int 14
defaults write -g KeyRepeat -int 1
defaults write -g ApplePressAndHoldEnabled -bool false
```

- **Shell por defecto**: System Settings > Users & Groups > (clic derecho en tu
  usuario) > Advanced Options > Login shell. Usa `/opt/homebrew/bin/fish`
  (agrégalo a `/etc/shells`). Ese symlink no cambia al actualizar fish, a
  diferencia de la ruta `Cellar/fish/<versión>` que apunta CLAUDE.md, que hay
  que actualizar en cada upgrade (por eso yabai dejó de funcionar en
  septiembre de 2025).
- **Desktop & Dock**: "Displays have separate Spaces" activado y
  "Automatically rearrange Spaces based on most recent use" desactivado.
- **Keyboard Shortcuts > Spotlight**: "Show Spotlight search" activado (lo usa
  la regla de Karabiner left_shift + space).
- **Mission Control**: los atajos "Switch to Desktop N" (los usan skhd y yabai).

## 11. Navegador

- Extensiones: Vimium C (`browserExtensions/vimium.json`), Surfingkeys
  (`browserExtensions/surfing-keys.js`) y New Tab Redirect.
- Atajos de extensiones: `brave://extensions/shortcuts`.
- DNS: `https://family.cloudflare-dns.com/dns-query` (ver `info.md`).

## 12. Datos que no están en el repo

- `~/notes/` (sesión `notes` de Rex) y `~/notes/data/spreadsheet.sc`
  (sesión `spreadsheet`).
- `~/scratchFiles/scratch.js` (code_runner, `<leader>J`).
- `~/Desktop/harley/.gitconfig` (el `includeIf` de trabajo en `.gitconfig`).
- Llaves SSH y `gh auth login`.
- `fish/fish_variables` (prompt de tide, colores, historial de `z` en
  `~/.local/share/z`), si no quieres reconfigurarlos.
