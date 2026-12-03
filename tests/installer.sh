#!/usr/bin/env bash
# Run on macOS or Linux; all installs target an isolated home and repository copy.
set -euo pipefail

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "${tmp}"' EXIT
repo="${tmp}/dotfiles"
mock="${tmp}/bin"
mkdir -p "${repo}" "${mock}" "${tmp}/home"
for path in install.sh update.sh scripts home ghostty wezterm nvim zsh tmux vim lig workmux pi; do
  cp -R "${root}/${path}" "${repo}/"
done

export HOME="${tmp}/home" XDG_CONFIG_HOME="${tmp}/config" XDG_DATA_HOME="${tmp}/data"
export PATH="${mock}:/usr/bin:/bin:/usr/sbin:/sbin" MOCK_LOG="${tmp}/commands" MOCK_OS=Darwin
unset PI_CODING_AGENT_DIR NVIM_APPNAME DOTFILES_ROOT DOTFILES_GIT_NAME DOTFILES_GIT_EMAIL GIT_CONFIG_GLOBAL DOTFILES_INSTALL_YES
unset DISPLAY WAYLAND_DISPLAY XDG_SESSION_TYPE

# Exercise Linux end-to-end on either host by redirecting os-release in the fixture only.
release="${tmp}/os-release"
sed "s|/etc/os-release|${release}|" "${root}/scripts/platform.sh" > "${repo}/scripts/platform.sh"

cat > "${mock}/uname" <<'EOF'
#!/usr/bin/env bash
case "$1" in -s) echo "$MOCK_OS" ;; -m) echo "${MOCK_ARCH:-x86_64}" ;; *) exit 2 ;; esac
EOF
cat > "${mock}/package-manager" <<'EOF'
#!/usr/bin/env bash
printf '%s %s\n' "${0##*/}" "$*" >> "$MOCK_LOG"
case "${0##*/}" in
  sudo) [[ "$1" != -n ]] || shift; exec "$@" ;;
  brew) if [[ "${1:-}" == --prefix ]]; then
    [[ "${2:-}" == libomp && -n "${MOCK_LIBOMP:-}" ]] || exit 1
    printf '%s\n' "$MOCK_LIBOMP"
  fi ;;
esac
EOF
cat > "${mock}/mock-action" <<'EOF'
#!/usr/bin/env bash
printf '%s %s\n' "${0##*/}" "$*" >> "$MOCK_LOG"
case "${0##*/}:${1:-}" in
  node:--version) echo "${MOCK_NODE:-v22.19.0}" ;;
  node:-p)
    # Read the version from the fixture path, not from the package installed on the host.
    [[ "$#" == 3 && "$3" == "$HOME/.local/lib/node_modules/"*/package.json ]] || exit 2
    awk -F '"' '$2 == "version" {print $4}' "$3" ;;
  tmux:-V) echo "tmux ${MOCK_TMUX:-3.8}" ;;
  nvim:--version) echo 'NVIM v0.11.3' ;;
  gdbus:call) echo "${MOCK_PORTAL:-(<uint32 0>,)}" ;;
  fc-list:*) echo 'Other Font' ;;
  defaults:*) echo "${MOCK_APPEARANCE:-Light}" ;;
  gsettings:*) echo "'${MOCK_GNOME:-default}'" ;;
  xdg-open:*) ;;
  xclip:*|wl-copy:*|pbcopy:*) cat >> "$MOCK_LOG" ;;
  pi:update) ;;
  npm:prefix) echo "$MOCK_NPM_PREFIX" ;;
  npm:install)
    [[ "$2" == --global && "$3" == --prefix && "$4" == "$HOME/.local" && "$5" == --ignore-scripts ]] || exit 2
    prefix="$4"
    shift 5
    mkdir -p "$prefix/bin"
    for package in "$@"; do
      case "$package" in
        '@earendil-works/pi-coding-agent@latest') commands=(pi) ;;
        'typescript@^5')
          ts_dir="$prefix/lib/node_modules/typescript"
          mkdir -p "$ts_dir/lib"
          printf '{\n  "version": "%s"\n}\n' "${MOCK_NPM_TYPESCRIPT:-5.9.3}" > "$ts_dir/package.json"
          touch "$ts_dir/lib/tsserver.js"
          commands=(tsserver) ;;
        'typescript-language-server@5.3.0')
          tsls_dir="$prefix/lib/node_modules/typescript-language-server"
          mkdir -p "$tsls_dir"
          printf '{\n  "version": "5.3.0"\n}\n' > "$tsls_dir/package.json"
          commands=(typescript-language-server) ;;
        vscode-langservers-extracted) commands=(vscode-eslint-language-server vscode-json-language-server) ;;
        graphql-language-service-cli) commands=(graphql-lsp) ;;
        dockerfile-language-server-nodejs) commands=(docker-langserver) ;;
        @microsoft/compose-language-service) commands=(docker-compose-langserver) ;;
        *) exit 2 ;;
      esac
      for cmd in "${commands[@]}"; do ln -sf "$MOCK_BIN/mock-action" "$prefix/bin/$cmd"; done
    done ;;
esac
EOF
chmod +x "${mock}/uname" "${mock}/package-manager" "${mock}/mock-action"
export MOCK_BIN="${mock}" MOCK_NPM_PREFIX="${tmp}/unwritable-global"
printf 'not a directory\n' > "${MOCK_NPM_PREFIX}"
for cmd in brew dnf pacman sudo; do ln -s package-manager "${mock}/${cmd}"; done
for cmd in git-lfs gls node npm nvim tmux gdbus gsettings defaults fc-list xdg-open wl-copy xclip pbcopy; do
  ln -s mock-action "${mock}/${cmd}"
done

fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
assert_has() { grep -Fq -- "$2" "$1" || fail "missing '$2' in $1"; }
assert_lacks() { ! grep -Fq -- "$2" "$1" || fail "unexpected '$2' in $1"; }
expect_failure() { if "$@"; then fail "unexpected success: $*"; fi; }
assert_clean_home() { [[ -z "$(ls -A "${HOME}")" ]] || fail 'HOME was changed'; }

plan="${tmp}/plan"
config="${tmp}/selection"
printf ' # note\n ghostty \n' > "${config}"
MOCK_OS=FreeBSD expect_failure "${repo}/install.sh" --config "${config}" --yes > "${plan}" 2>&1
assert_has "${plan}" 'unsupported operating system'
assert_clean_home
[[ ! -e "${MOCK_LOG}" ]] || fail 'unsupported platform ran commands'
MOCK_OS=Linux
printf 'PRETTY_NAME=$(touch %s)\nID_LIKE=fedora\nID=ubuntu\n' "${tmp}/executed" > "${release}"
expect_failure "${repo}/install.sh" --config "${config}" --yes > "${plan}" 2>&1
assert_has "${plan}" 'ID=ubuntu'
[[ ! -e "${tmp}/executed" ]] || fail 'os-release was evaluated'
assert_clean_home

printf 'ID="fedora"\n' > "${release}"
printf 'nvim\npi\nlig\nworkmux\nvim\nghostty\n' > "${config}"
XDG_SESSION_TYPE=wayland "${repo}/install.sh" --config "${config}" --dry-run > "${plan}"
assert_has "${plan}" 'Platform: fedora'
assert_has "${plan}" 'https://github.com/raine/workmux/releases/download/v0.1.285/workmux-linux-amd64.tar.gz'
assert_has "${plan}" 'https://github.com/kevengoncalves/lig/releases/download/v1.4.5/lig-1.4.5-x86_64-unknown-linux-musl.tar.gz'
assert_has "${plan}" 'Dry run:'
assert_lacks "${plan}" 'xcode-build-server'
assert_lacks "${plan}" 'swiftlint'
for manager in brew dnf pacman; do assert_lacks "${MOCK_LOG}" "${manager} install"; done
[[ ! -e "${XDG_CONFIG_HOME}" ]] || fail 'dry run wrote config'
assert_clean_home

# Mapping and minimum-version probes, independent of whatever is installed on the host.
source "${repo}/scripts/platform.sh"
source "${repo}/scripts/dependencies.sh"
source "${repo}/scripts/releases.sh"
detect_platform
[[ "${DOTFILES_PLATFORM}" == fedora && "${DOTFILES_PACKAGE_MANAGER}" == dnf ]]
[[ "$(dependency_package node)" == $'nodejs24\nnodejs24-npm' ]]
[[ "$(dependency_package vim)" == vim-enhanced && "$(dependency_package fd)" == fd-find && "$(dependency_package nvim)" == neovim ]]
[[ "$(dependency_package clang-format)" == clang-tools-extra && "$(dependency_package imagemagick)" == ImageMagick ]]
[[ "$(XDG_SESSION_TYPE=wayland dependency_package clipboard)" == wl-clipboard ]]
[[ "$(dependency_package clipboard)" == xclip ]]
MOCK_NODE=v22.18.9 expect_failure dependency_ready node
MOCK_NODE=v22.19.0 dependency_ready node
MOCK_TMUX=3.7b expect_failure dependency_ready tmux
MOCK_TMUX=3.8a dependency_ready tmux
DOTFILES_INSTALL_YES=true install_platform_packages vim-enhanced fd-find
assert_has "${MOCK_LOG}" 'dnf install -y vim-enhanced fd-find'
printf "ID='arch'\n" > "${release}"
detect_platform
[[ "${DOTFILES_PLATFORM}" == arch && "${DOTFILES_PACKAGE_MANAGER}" == pacman ]]
[[ "$(dependency_package node)" == $'nodejs\nnpm' ]]
[[ "$(dependency_package clang-format)" == clang && "$(dependency_package openmp)" == libgomp ]]
MOCK_ARCH=aarch64 release_source lig | grep -Fq -- 'aarch64-unknown-linux-musl'
MOCK_ARCH=riscv64 expect_failure release_source workmux > "${plan}" 2>&1
# A corrupt download must be refused before a binary or directory is published.
curl() {
  while [[ "$1" != --output ]]; do shift; done
  printf 'corrupt data\n' > "$2"
}
sha256sum() { return 1; }
expect_failure install_release_dependency lig > "${plan}" 2>&1
assert_has "${plan}" 'SHA-256 mismatch'
[[ ! -e "${HOME}/.local" ]] || fail 'a corrupt release wrote to HOME'
unset -f curl sha256sum
DOTFILES_INSTALL_YES=true install_platform_packages neovim libgomp
assert_has "${MOCK_LOG}" 'pacman -S --needed --noconfirm neovim libgomp'

printf 'zsh\ntmux\n' > "${config}"
"${repo}/install.sh" --config "${config}" --dry-run > "${plan}"
assert_has "${plan}" 'Platform: arch'
assert_lacks "${plan}" 'workmux'
assert_lacks "${plan}" 'lig:'
printf 'ghostty\nghostty\n' > "${config}"
expect_failure "${repo}/install.sh" --config "${config}" --dry-run > "${plan}" 2>&1
assert_has "${plan}" 'duplicate component'
printf '$(touch %s)\n' "${tmp}/executed" > "${config}"
expect_failure "${repo}/install.sh" --config "${config}" --dry-run > "${plan}" 2>&1
assert_has "${plan}" 'invalid component'
[[ ! -e "${tmp}/executed" ]] || fail 'selection config was evaluated'
: > "${config}"
expect_failure "${repo}/install.sh" --config "${config}" --dry-run > "${plan}" 2>&1
assert_has "${plan}" 'no components'
expect_failure "${repo}/install.sh" --yes > "${plan}" 2>&1
assert_has "${plan}" 'needs --config'
printf 'ghostty\n' > "${config}"
expect_failure "${repo}/install.sh" --config "${config}" </dev/null > "${plan}" 2>&1
assert_has "${plan}" 'no terminal'

"${repo}/install.sh" --config "${config}" --yes > "${plan}"
[[ "$(readlink "${XDG_CONFIG_HOME}/ghostty/config.ghostty")" == "${repo}/ghostty/shared.ghostty" ]]
assert_lacks "${XDG_CONFIG_HOME}/ghostty/config.ghostty" 'macos-titlebar-style'
assert_has "${plan}" 'CommitMono Nerd Font not found'
"${repo}/ghostty/install.sh" > "${plan}"
assert_has "${plan}" 'symlink is already correct'
[[ ! -e "${repo}/old" ]] || fail 'an idempotent run created a backup'
assert_clean_home

# WezTerm is config-only on Linux and macOS, with backup and idempotency.
printf 'wezterm\n' > "${config}"
"${repo}/install.sh" --config "${config}" --dry-run > "${plan}"
assert_has "${plan}" 'wezterm'
[[ ! -e "${XDG_CONFIG_HOME}/wezterm" ]] || fail 'WezTerm dry run wrote config'
mkdir -p "${XDG_CONFIG_HOME}/wezterm"
printf 'existing config\n' > "${XDG_CONFIG_HOME}/wezterm/wezterm.lua"
"${repo}/install.sh" --config "${config}" --yes > "${plan}"
[[ "$(readlink "${XDG_CONFIG_HOME}/wezterm/wezterm.lua")" == "${repo}/wezterm/wezterm.lua" ]]
assert_has "${plan}" 'Moving it to'
grep -Fl 'existing config' "${repo}/old/"* >/dev/null
rm -rf "${repo}/old"
"${repo}/wezterm/install.sh" > "${plan}"
assert_has "${plan}" 'symlink is already correct'
[[ ! -e "${repo}/old" ]] || fail 'WezTerm idempotent run created a backup'
MOCK_OS=Darwin
XDG_CONFIG_HOME="${tmp}/mac-config" "${repo}/install.sh" --config "${config}" --yes > "${plan}"
[[ "$(readlink "${tmp}/mac-config/wezterm/wezterm.lua")" == "${repo}/wezterm/wezterm.lua" ]]
# The default location is shared across macOS and Linux.
(env -u XDG_CONFIG_HOME "${repo}/wezterm/install.sh") > "${plan}"
[[ "$(readlink "${HOME}/.config/wezterm/wezterm.lua")" == "${repo}/wezterm/wezterm.lua" ]]
rm -rf "${HOME}/.config"
assert_clean_home
printf 'ghostty\nhome\n' > "${config}"
expect_failure "${repo}/install.sh" --config "${config}" --yes > "${plan}" 2>&1
assert_has "${plan}" 'DOTFILES_GIT_NAME'
assert_clean_home

git config --global user.name 'Existing Name'
git config --global user.email 'existing@example.invalid'
"${repo}/install.sh" --config "${config}" --yes > "${plan}"
[[ "$(git config --file "${HOME}/.gitconfig.local" user.name)" == 'Existing Name' ]]
[[ "$(git config --file "${HOME}/.gitconfig.local" user.email)" == 'existing@example.invalid' ]]
mac_ghostty="${HOME}/Library/Application Support/com.mitchellh.ghostty"
[[ "$(readlink "${mac_ghostty}/config.ghostty")" == "${repo}/ghostty/config.ghostty" ]]
[[ -r "${mac_ghostty}/shared.ghostty" ]]
assert_has "${mac_ghostty}/config.ghostty" 'macos-titlebar-style'
"${repo}/install.sh" --config "${config}" --yes > "${plan}"
assert_has "${plan}" 'symlink is already correct'
[[ "$(find "${repo}/old" -mindepth 1 -maxdepth 1 | wc -l | tr -d ' ')" == 1 ]]

"${repo}/update.sh" --clean > "${plan}" 2>&1
assert_has "${plan}" 'Skipping Pi'
assert_has "${plan}" 'Skipping Neovim'
assert_has "${plan}" 'Skipping Vim'
assert_has "${plan}" 'Skipping fzf-tab'
[[ ! -e "${HOME}/.vim" && ! -e "${HOME}/.pi" && ! -e "${XDG_DATA_HOME}" ]]
ln -s "${repo}/nvim" "${XDG_CONFIG_HOME}/nvim"
for cmd in typescript-language-server tsserver; do ln -s mock-action "${mock}/${cmd}"; done
"${repo}/nvim/update.sh" > "${plan}" 2>&1
assert_has "${plan}" 'start Neovim once'
[[ ! -e "${XDG_DATA_HOME}" ]]
assert_lacks "${MOCK_LOG}" 'npm install'

# The managed fallback is installed even if other TypeScript tools take precedence on PATH.
export MOCK_LIBOMP="${tmp}/libomp"
mkdir -p "${MOCK_LIBOMP}/lib"
touch "${MOCK_LIBOMP}/lib/libomp.dylib"
for cmd in rg jq clang-format magick fd lazygit gh xcode-build-server swiftlint; do
  ln -s mock-action "${mock}/${cmd}"
done
"${repo}/nvim/install.sh" > "${plan}"
assert_lacks "${MOCK_LOG}" 'npm install'
"${repo}/nvim/install.sh" --web > "${plan}"
npm_install="npm install --global --prefix ${HOME}/.local --ignore-scripts"
managed_pair='typescript@^5 typescript-language-server@5.3.0'
assert_has "${MOCK_LOG}" "${npm_install} vscode-langservers-extracted graphql-language-service-cli dockerfile-language-server-nodejs @microsoft/compose-language-service ${managed_pair}"
assert_has "${plan}" 'Web language servers are ready.'
typescript_dir="${HOME}/.local/lib/node_modules/typescript"
tsls_dir="${HOME}/.local/lib/node_modules/typescript-language-server"
[[ -f "${typescript_dir}/lib/tsserver.js" && -x "${HOME}/.local/bin/typescript-language-server" ]]
assert_has "${typescript_dir}/package.json" '"5.9.3"'
assert_has "${tsls_dir}/package.json" '"5.3.0"'
"${repo}/nvim/install.sh" --web > "${plan}"
[[ "$(grep -c '^npm install ' "${MOCK_LOG}")" == 1 ]] || fail 'a healthy --web rerun used npm'

# TS6 is identifiable even when its tsserver.js exists and the PATH commands work.
printf '{\n  "version": "6.0.0"\n}\n' > "${typescript_dir}/package.json"
"${repo}/nvim/install.sh" --web > "${plan}"
assert_has "${typescript_dir}/package.json" '"5.9.3"'
[[ "$(grep -Fxc "${npm_install} ${managed_pair}" "${MOCK_LOG}")" == 1 ]] || fail 'TS6 repair was not targeted'

# Update repairs TS6 even before lazy.nvim is installed, but does not update other npm packages.
printf '{\n  "version": "6.0.0"\n}\n' > "${typescript_dir}/package.json"
"${repo}/nvim/update.sh" > "${plan}" 2>&1
assert_has "${plan}" 'start Neovim once'
assert_has "${typescript_dir}/package.json" '"5.9.3"'
assert_has "${tsls_dir}/package.json" '"5.3.0"'
[[ "$(grep -Fxc "${npm_install} ${managed_pair}" "${MOCK_LOG}")" == 2 ]] || fail 'managed update was not targeted'
assert_lacks "${MOCK_LOG}" 'npm update'
mkdir -p "${XDG_DATA_HOME}/nvim/lazy/lazy.nvim"
"${repo}/nvim/update.sh" > "${plan}"
assert_has "${MOCK_LOG}" 'nvim --headless +Lazy! update +qa'
[[ "$(grep -c '^npm install ' "${MOCK_LOG}")" == 3 ]] || fail 'a healthy read-only check used npm'

# A valid package manifest alone cannot certify a usable fallback.
rm "${typescript_dir}/lib/tsserver.js"
"${repo}/nvim/update.sh" > "${plan}"
[[ -f "${typescript_dir}/lib/tsserver.js" ]]
[[ "$(grep -Fxc "${npm_install} ${managed_pair}" "${MOCK_LOG}")" == 3 ]] || fail 'missing tsserver.js was not repaired'

printf '{\n  "version": "5.4.0"\n}\n' > "${tsls_dir}/package.json"
MOCK_NPM_TYPESCRIPT=6.0.0 expect_failure "${repo}/nvim/update.sh" > "${plan}" 2>&1
assert_has "${plan}" 'expected TypeScript 5 and typescript-language-server 5.3.0'
assert_has "${tsls_dir}/package.json" '"5.3.0"'
[[ "$(grep -Fxc "${npm_install} ${managed_pair}" "${MOCK_LOG}")" == 4 ]] || fail 'incompatible language server was not repaired'
"${repo}/nvim/update.sh" > "${plan}"
assert_has "${typescript_dir}/package.json" '"5.9.3"'

mkdir -p "${tmp}/explicit-home"
HOME="${tmp}/explicit-home" DOTFILES_GIT_NAME='Explicit Name' DOTFILES_GIT_EMAIL='explicit@example.invalid' \
  "${repo}/home/install.sh" > "${plan}"
[[ "$(git config --file "${tmp}/explicit-home/.gitconfig.local" user.name)" == 'Explicit Name' ]]

printf 'pi\n' > "${config}"
MOCK_OS=Linux "${repo}/install.sh" --config "${config}" --yes > "${plan}"
assert_has "${MOCK_LOG}" "npm install --global --prefix ${HOME}/.local --ignore-scripts @earendil-works/pi-coding-agent@latest"
assert_has "${MOCK_LOG}" 'pi update --all'
[[ -L "${HOME}/.pi/agent/settings.json" && -x "${HOME}/.local/bin/pi" ]]
MOCK_OS=Linux "${repo}/pi/update.sh" > "${plan}"
assert_has "${plan}" 'Updating Pi'

# Never call the real desktop or open any links during the tests.
MOCK_OS=Linux MOCK_PORTAL='(<uint32 1>,)' "${repo}/tmux/tmux-desktop.sh" dark
MOCK_OS=Linux MOCK_PORTAL='(<uint32 2>,)' MOCK_GNOME=prefer-dark expect_failure "${repo}/tmux/tmux-desktop.sh" dark
MOCK_OS=Linux MOCK_GNOME=prefer-dark "${repo}/tmux/tmux-desktop.sh" dark
MOCK_OS=Linux "${repo}/tmux/tmux-desktop.sh" open '/tmp/space name'
assert_has "${MOCK_LOG}" 'xdg-open /tmp/space name'
MOCK_OS=Linux expect_failure "${repo}/tmux/tmux-desktop.sh" open --help
printf 'clipboard-wayland\n' | MOCK_OS=Linux WAYLAND_DISPLAY=wayland-1 "${repo}/tmux/tmux-desktop.sh" copy
printf 'clipboard-x11\n' | MOCK_OS=Linux DISPLAY=:0 "${repo}/tmux/tmux-desktop.sh" copy
assert_has "${MOCK_LOG}" 'clipboard-wayland'
assert_has "${MOCK_LOG}" 'clipboard-x11'

printf 'Installer integration tests passed.\n'
