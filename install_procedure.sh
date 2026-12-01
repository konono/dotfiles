#!/bin/bash
set -euo pipefail

# ============================================================
# dotfiles setup script
# ============================================================

# ------------------------------------------------------------
# 1. Homebrew
# ------------------------------------------------------------
if ! command -v brew &>/dev/null; then
  echo "Installing Homebrew..."
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi

if [[ -f /opt/homebrew/bin/brew ]]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
elif [[ -f /usr/local/bin/brew ]]; then
  eval "$(/usr/local/bin/brew shellenv)"
fi

# ------------------------------------------------------------
# 2. ghq + dotfiles
# ------------------------------------------------------------
brew install ghq
ghq get https://github.com/konono/dotfiles
DOTFILES_DIR="$(ghq root)/github.com/konono/dotfiles"
echo "dotfiles directory: $DOTFILES_DIR"

# ------------------------------------------------------------
# 3. Homebrew packages (Brewfile)
# ------------------------------------------------------------
echo "Installing Homebrew packages..."
# brew を使わずに入れた Cursor があると cask "cursor" のインストールが失敗するため、
# 既存のアプリをそのまま brew の管理下に置く
if [[ -d /Applications/Cursor.app ]] && ! brew list --cask cursor &>/dev/null; then
  brew install --cask --adopt cursor
fi
brew bundle install --file="$DOTFILES_DIR/Brewfile"

# ------------------------------------------------------------
# 4. GitHub CLI authentication
# ------------------------------------------------------------
echo "Setting up GitHub CLI..."
if ! gh auth status &>/dev/null; then
  echo "gh is not authenticated. Running gh auth login..."
  gh auth login
fi
GITHUB_TOKEN="$(gh auth token 2>/dev/null || true)"
export GITHUB_TOKEN

# ------------------------------------------------------------
# 5. mise (tool version manager)
# ------------------------------------------------------------
echo "Setting up mise..."
mkdir -p ~/.config/mise
ln -sf "$DOTFILES_DIR/mise/config.toml" ~/.config/mise/config.toml
ln -sf "$DOTFILES_DIR/mise/settings.toml" ~/.config/mise/settings.toml
eval "$(mise activate bash --shims)"
mise install --yes

# ------------------------------------------------------------
# 6. Symlinks
# ------------------------------------------------------------
echo "Creating symlinks..."
mkdir -p ~/.config

# Home directory
ln -sf "$DOTFILES_DIR/zsh/.zshrc" ~/.zshrc
ln -sf "$DOTFILES_DIR/tmux/.tmux.conf" ~/.tmux.conf
ln -sf "$DOTFILES_DIR/dirc/.dirc" ~/.dirc
ln -sfn "$DOTFILES_DIR/vim" ~/.vim

# ~/.config directories
ln -sfn "$DOTFILES_DIR/nvim" ~/.config/nvim
ln -sfn "$DOTFILES_DIR/peco/.config/peco" ~/.config/peco
ln -sfn "$DOTFILES_DIR/yazi" ~/.config/yazi
ln -sfn "$DOTFILES_DIR/zellij" ~/.config/zellij
ln -sfn "$DOTFILES_DIR/ghostty" ~/Library/Application\ Support/com.mitchellh.ghostty

# copyq (individual files)
mkdir -p ~/.config/copyq
shopt -s nullglob
for f in "$DOTFILES_DIR"/copyq/.config/copyq/*.ini; do
  ln -sf "$f" ~/.config/copyq/"$(basename "$f")"
done
shopt -u nullglob

# ------------------------------------------------------------
# 7. sleepwatcher (sleep/wake hooks)
# ------------------------------------------------------------
echo "Setting up sleepwatcher..."
ln -sf "$DOTFILES_DIR/sleepwatcher/.sleep" ~/.sleep
ln -sf "$DOTFILES_DIR/sleepwatcher/.wakeup" ~/.wakeup
chmod +x ~/.sleep ~/.wakeup
brew services start sleepwatcher

# ------------------------------------------------------------
# 8. macOS defaults
# ------------------------------------------------------------
echo "Configuring macOS defaults..."
defaults write com.apple.finder CreateDesktop false
killall Finder 2>/dev/null || true

# ------------------------------------------------------------
# 9. zellij plugins
# ------------------------------------------------------------
echo "Downloading zellij plugins..."
mkdir -p ~/.config/zellij/plugins
if [[ ! -f ~/.config/zellij/plugins/zjstatus.wasm ]]; then
  curl -fsSL -o ~/.config/zellij/plugins/zjstatus.wasm \
    "$(gh api repos/dj95/zjstatus/releases/latest --jq '.assets[] | select(.name == "zjstatus.wasm") | .browser_download_url')"
fi

# ------------------------------------------------------------
# 10. Python + pynvim (for neovim)
# ------------------------------------------------------------
echo "Setting up Python for neovim..."
# python は mise の設定に含まれていないため、uv が管理する python を使う
# (未インストールなら uv が自動でダウンロードする)
uv venv --allow-existing ~/.config/nvim/venv --python 3.14
uv pip install --python ~/.config/nvim/venv/bin/python pynvim

# ------------------------------------------------------------
# 11. uv tools (Python CLI tools)
# ------------------------------------------------------------
echo "Installing Python CLI tools via uv..."
uv tool install awscli
uv tool install awxkit --with "setuptools<70"
uv tool install workday-calc

# ------------------------------------------------------------
# 12. sheldon plugins
# ------------------------------------------------------------
echo "Setting up sheldon plugins..."
SHELDON_CONFIG_DIR="$DOTFILES_DIR/zsh/sheldon" sheldon lock

# ------------------------------------------------------------
# 13. iTerm2
# ------------------------------------------------------------
echo "Configuring iTerm2..."
defaults write com.googlecode.iterm2 LoadPrefsFromCustomFolder -bool true
defaults write com.googlecode.iterm2 PrefsCustomFolder -string "$DOTFILES_DIR/iTerm2"

# ------------------------------------------------------------
# 14. Monego font (Monaco + bold support)
# ------------------------------------------------------------
echo "Installing Monego font..."
mkdir -p ~/Library/Fonts
if ! find ~/Library/Fonts -name "Monego-Regular.*" -print -quit 2>/dev/null | grep -q .; then
  MONEGO_TMP="$(mktemp -d)"
  git clone --depth 1 https://github.com/cseelus/monego.git "$MONEGO_TMP"
  cp "$MONEGO_TMP"/Monego/*.otf ~/Library/Fonts/
  rm -rf "$MONEGO_TMP"
fi

# ------------------------------------------------------------
# 15. Cache directories
# ------------------------------------------------------------
mkdir -p ~/.zsh/cache

echo "Done. Restart your shell: exec zsh"
