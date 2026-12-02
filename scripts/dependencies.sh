# Shared dependency lists. A tool is installed only if its capability check fails.

component_dependencies() {
  case "$1" in
    nvim) printf '%s\n' git curl nvim rg jq clang-format imagemagick fd lazygit gh openmp clipboard ;;
    nvim-web) printf '%s\n' node ;;
    zsh) printf '%s\n' git zsh fzf zoxide coreutils ;;
    zprofile) printf '%s\n' zsh ;;
    p10k) printf '%s\n' git zsh ;;
    home) printf '%s\n' git git-lfs curl coreutils ;;
    vim) printf '%s\n' git vim fzf jq ;;
    tmux) printf '%s\n' tmux fzf zoxide rg lazygit perl ;;
    workmux) printf '%s\n' tmux workmux ;;
    lig) printf '%s\n' lig ;;
    ghostty|wezterm) ;;
    pi) printf '%s\n' git tmux node ;;
  esac
  case "${DOTFILES_PLATFORM}:$1" in
    macos:nvim) printf '%s\n' xcode-build-server swiftlint ;;
    fedora:vim|arch:vim) printf '%s\n' gdbus clipboard ;;
    fedora:tmux|arch:tmux) printf '%s\n' xdg-open gdbus clipboard ;;
  esac
  case "${DOTFILES_PLATFORM}:$1" in
    fedora:workmux|fedora:lig|arch:workmux|arch:lig)
      if ! dependency_ready "$1"; then printf '%s\n' curl tar sha256sum; fi ;;
  esac
}

version_at_least() {
  local version="$1" major minor patch
  [[ "${version}" =~ ([0-9]+)\.([0-9]+)(\.([0-9]+))? ]] || return 1
  major=$((10#${BASH_REMATCH[1]}))
  minor=$((10#${BASH_REMATCH[2]}))
  patch=$((10#${BASH_REMATCH[4]:-0}))
  (( major > $2 || (major == $2 && (minor > $3 || (minor == $3 && patch >= $4))) ))
}

use_wayland_clipboard() {
  [[ -n "${WAYLAND_DISPLAY:-}" || "${XDG_SESSION_TYPE:-}" == wayland ]]
}

dependency_ready() {
  local tool="$1" version prefix
  case "${tool}" in
    node)
      version="$(node --version 2>/dev/null)" && version_at_least "${version}" 22 19 0 && command -v npm >/dev/null 2>&1 ;;
    tmux)
      version="$(tmux -V 2>/dev/null)" && version_at_least "${version}" 3 8 0 ;;
    nvim)
      version="$(nvim --version 2>/dev/null)" && version_at_least "${version%%$'\n'*}" 0 11 3 ;;
    vim)
      version="$(vim --version 2>/dev/null)" && [[ "${version}" == *+packages* && "${version}" == *+job* ]] ;;
    fzf)
      version="$(fzf --version 2>/dev/null)" && version_at_least "${version}" 0 48 0 ;;
    coreutils)
      if [[ "${DOTFILES_PLATFORM}" == macos ]]; then command -v gls >/dev/null 2>&1
      else command -v sha256sum >/dev/null 2>&1; fi ;;
    imagemagick) command -v magick >/dev/null 2>&1 || command -v convert >/dev/null 2>&1 ;;
    openmp)
      case "${DOTFILES_PLATFORM}" in
        macos)
          prefix="$(brew --prefix libomp 2>/dev/null)" && [[ -r "${prefix}/lib/libomp.dylib" ]] ;;
        *)
          [[ -r /usr/lib/libgomp.so.1 || -r /usr/lib64/libgomp.so.1 ]] ||
            ldconfig -p 2>/dev/null | grep -E 'libgomp\.so\.1[[:space:]]' >/dev/null ;;
      esac ;;
    clipboard)
      if [[ "${DOTFILES_PLATFORM}" == macos ]]; then command -v pbcopy >/dev/null 2>&1
      elif use_wayland_clipboard; then command -v wl-copy >/dev/null 2>&1 && command -v wl-paste >/dev/null 2>&1
      else command -v xclip >/dev/null 2>&1; fi ;;
    *) command -v "${tool}" >/dev/null 2>&1 ;;
  esac
}

dependency_package() {
  local tool="$1"
  case "${DOTFILES_PLATFORM}:${tool}" in
    *:rg) printf '%s\n' ripgrep ;;
    *:nvim) printf '%s\n' neovim ;;
    macos:vim) printf '%s\n' vim ;;
    macos:openmp) printf '%s\n' libomp ;;
    macos:clipboard) ;; # pbcopy is supplied by macOS
    macos:workmux) printf '%s\n' raine/workmux/workmux ;;
    macos:lig) printf '%s\n' kevengoncalves/tap/lig ;;
    fedora:vim) printf '%s\n' vim-enhanced ;;
    fedora:fd) printf '%s\n' fd-find ;;
    fedora:imagemagick) printf '%s\n' ImageMagick ;;
    fedora:clang-format) printf '%s\n' clang-tools-extra ;;
    fedora:node) printf '%s\n' nodejs24 nodejs24-npm ;;
    arch:node) printf '%s\n' nodejs npm ;;
    arch:clang-format) printf '%s\n' clang ;;
    # Arch packages libgomp separately; gcc-libs now depends on it.
    fedora:openmp|arch:openmp) printf '%s\n' libgomp ;;
    fedora:gdbus) printf '%s\n' glib2 ;;
    arch:gdbus) printf '%s\n' glib2 ;;
    *:xdg-open) printf '%s\n' xdg-utils ;;
    *:clipboard)
      if use_wayland_clipboard; then printf '%s\n' wl-clipboard
      else printf '%s\n' xclip; fi ;;
    *:sha256sum) printf '%s\n' coreutils ;;
    *) printf '%s\n' "${tool}" ;;
  esac
}

is_release_dependency() {
  [[ "${DOTFILES_PLATFORM}" != macos && ( "$1" == workmux || "$1" == lig ) ]]
}

selected_dependencies() {
  local component tool seen=' '
  for component in "$@"; do
    while IFS= read -r tool; do
      if [[ "${seen}" != *" ${tool} "* ]]; then
        printf '%s\n' "${tool}"
        seen+="${tool} "
      fi
    done < <(component_dependencies "${component}")
  done
}

show_dependencies() {
  local tool packages source
  printf '\nDependencies (separate from configuration links):\n'
  while IFS= read -r tool; do
    if dependency_ready "${tool}"; then
      printf '  %s: already available\n' "${tool}"
    elif is_release_dependency "${tool}"; then
      source="$(release_source "${tool}")" || return
      printf '  %s: %s -> %s/.local/bin/%s\n' "${tool}" "${source}" "${HOME}" "${tool}"
    else
      packages="$(dependency_package "${tool}" | tr '\n' ' ')"
      printf '  %s: %s %s\n' "${tool}" "${DOTFILES_PACKAGE_MANAGER}" "${packages% }"
    fi
  done < <(selected_dependencies "$@")
  local component
  for component in "$@"; do
    case "${component}" in
      zsh) printf '  fzf-tab checkout: https://github.com/Aloxaf/fzf-tab\n' ;;
      p10k) printf '  Powerlevel10k checkout (unless present): https://github.com/romkatv/powerlevel10k\n' ;;
      vim) printf '  Vim plugins: vim/plugins.lock\n' ;;
      nvim) printf '  Neovim plugins: lazy.nvim on first start (nvim/lazy-lock.json)\n' ;;
      pi) printf '  Pi CLI/packages: npm and pi/settings.json\n' ;;
    esac
  done
}

install_component_dependencies() {
  local tool package missing=() packages=() releases=() seen=' '
  while IFS= read -r tool; do
    if ! dependency_ready "${tool}"; then
      missing+=("${tool}")
      if is_release_dependency "${tool}"; then
        release_metadata "${tool}" >/dev/null || return
        releases+=("${tool}")
      else
        while IFS= read -r package; do
          if [[ "${seen}" != *" ${package} "* ]]; then
            packages+=("${package}")
            seen+="${package} "
          fi
        done < <(dependency_package "${tool}")
      fi
    fi
  done < <(selected_dependencies "$@")

  install_platform_packages ${packages[@]+"${packages[@]}"}
  hash -r
  for tool in ${releases[@]+"${releases[@]}"}; do
    install_release_dependency "${tool}"
  done
  for tool in ${missing[@]+"${missing[@]}"}; do
    if ! dependency_ready "${tool}"; then
      case "${tool}" in
        node) tool='Node.js >= 22.19 with npm' ;;
        nvim) tool='Neovim >= 0.11.3' ;;
        tmux) tool='tmux >= 3.8' ;;
        fzf) tool='fzf >= 0.48' ;;
      esac
      printf 'Error: %s is still unavailable or too old on PATH. Check your installed packages and PATH.\n' "${tool}" >&2
      return 1
    fi
  done
}
