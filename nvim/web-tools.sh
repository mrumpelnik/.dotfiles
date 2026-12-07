# Shared by the opt-in web installer and the Neovim updater.
nvim_web_prefix="${DOTFILES_HOME}/.local"
nvim_web_modules="${nvim_web_prefix}/lib/node_modules"
nvim_tsls_version=5.3.0
nvim_js_debug_version=1.140.1
nvim_js_debug_sha256=c72fab31bcbfdce6ad1f42adfd28eff8d4681dd3b03b5e2e6f9e72e6f9927faf
nvim_js_debug_root="${DOTFILES_HOME}/.local/share/vscode-js-debug"
nvim_js_debug_entrypoint="${nvim_js_debug_root}/js-debug/src/dapDebugServer.js"

nvim_npm_package_version() {
  node -p 'JSON.parse(require("node:fs").readFileSync(process.argv[1], "utf8")).version' \
    "${nvim_web_modules}/$1/package.json" 2>/dev/null
}

nvim_managed_typescript_ready() {
  local version
  # These are the files Neovim uses, independent of what is earlier on PATH.
  [[ -f "${nvim_web_modules}/typescript/lib/tsserver.js" &&
    -r "${nvim_web_modules}/typescript/lib/tsserver.js" &&
    -f "${nvim_web_prefix}/bin/typescript-language-server" &&
    -x "${nvim_web_prefix}/bin/typescript-language-server" ]] &&
    version="$(nvim_npm_package_version typescript)" &&
    [[ "${version}" =~ ^5\.[0-9]+\.[0-9]+$ &&
      "$(nvim_npm_package_version typescript-language-server)" == "${nvim_tsls_version}" ]]
}

nvim_has_managed_typescript() {
  # A generic TypeScript install is not evidence of opting into a language server.
  [[ -e "${nvim_web_modules}/typescript-language-server" ||
    -L "${nvim_web_modules}/typescript-language-server" ||
    -e "${nvim_web_prefix}/bin/typescript-language-server" ||
    -L "${nvim_web_prefix}/bin/typescript-language-server" ]]
}

install_nvim_web_tools() {
  local packages=("$@")
  if ! nvim_managed_typescript_ready; then
    packages+=('typescript@^5' "typescript-language-server@${nvim_tsls_version}")
  fi
  (( ${#packages[@]} > 0 )) || return 0

  # User-local tools, without sudo or changes to the user's npm configuration.
  npm install --global --prefix "${nvim_web_prefix}" --ignore-scripts "${packages[@]}" || return
  hash -r
  if ! nvim_managed_typescript_ready; then
    printf 'Error: expected TypeScript 5 and typescript-language-server %s in %s after installation.\n' \
      "${nvim_tsls_version}" "${nvim_web_prefix}" >&2
    return 1
  fi
}

nvim_has_managed_js_debug() {
  local release_name release_path
  [[ -L "${nvim_js_debug_root}" ]] || return 1
  release_name="$(readlink "${nvim_js_debug_root}")" || return
  [[ "${release_name}" == .vscode-js-debug.release.* &&
    "${release_name}" != .vscode-js-debug.release. && "${release_name}" != */* ]] || return 1
  release_path="${nvim_js_debug_root%/*}/${release_name}"
  if [[ ! -e "${release_path}" && ! -L "${release_path}" ]]; then
    # A missing managed release leaves its generated relative symlink dangling.
    return 0
  fi
  [[ -d "${release_path}" && ! -L "${release_path}" &&
    -f "${nvim_js_debug_root}/.dotfiles-managed" ]] &&
    grep -Fxq 'microsoft/vscode-js-debug' "${nvim_js_debug_root}/.dotfiles-managed"
}

nvim_managed_js_debug_ready() {
  local version digest
  nvim_has_managed_js_debug &&
    [[ -s "${nvim_js_debug_entrypoint}" &&
      -f "${nvim_js_debug_root}/js-debug/README.md" &&
      -f "${nvim_js_debug_root}/js-debug/LICENSE" ]] &&
    IFS= read -r version < "${nvim_js_debug_root}/.version" &&
    IFS= read -r digest < "${nvim_js_debug_root}/.asset-sha256" &&
    [[ "${version}" == "${nvim_js_debug_version}" &&
      "${digest}" == "${nvim_js_debug_sha256}" ]]
}

nvim_js_debug_download_url() {
  printf 'https://github.com/microsoft/vscode-js-debug/releases/download/v%s/js-debug-dap-v%s.tar.gz\n' \
    "${nvim_js_debug_version}" "${nvim_js_debug_version}"
}

nvim_file_sha256() {
  local path="$1" output
  if command -v shasum >/dev/null 2>&1; then
    output="$(shasum -a 256 "${path}")" || return
  elif command -v sha256sum >/dev/null 2>&1; then
    output="$(sha256sum "${path}")" || return
  else
    printf '%s\n' 'Error: shasum or sha256sum is required to verify vscode-js-debug.' >&2
    return 1
  fi
  printf '%s\n' "${output%% *}"
}

install_nvim_js_debug() (
  local target="${nvim_js_debug_root}"
  local parent="${target%/*}"
  local url work archive payload release_name release_dir current_link old_release='' actual_digest
  local release_created=false published=false

  if nvim_managed_js_debug_ready; then
    printf 'vscode-js-debug %s is already present: %s\n' "${nvim_js_debug_version}" "${target}"
    return 0
  fi
  if [[ -e "${target}" || -L "${target}" ]] && ! nvim_has_managed_js_debug; then
    printf 'Error: refusing to replace unmanaged vscode-js-debug path: %s\n' "${target}" >&2
    return 1
  fi
  if ! command -v node >/dev/null 2>&1; then
    printf '%s\n' 'Error: Node.js is required to validate vscode-js-debug.' >&2
    return 1
  fi

  mkdir -p "${parent}" || return
  work="$(mktemp -d "${parent}/.vscode-js-debug.stage.XXXXXXXX")" || return
  archive="${work}/release.tar.gz"
  payload="${work}/payload"
  release_name=".vscode-js-debug.release.${work##*.}"
  release_dir="${parent}/${release_name}"
  current_link="${work}/current"
  mkdir "${payload}" || return
  url="$(nvim_js_debug_download_url)"

  cleanup_nvim_js_debug() {
    if [[ "${release_created}" == true && "${published}" != true &&
      -d "${release_dir}" && ! -L "${release_dir}" &&
      -f "${release_dir}/.dotfiles-managed" ]] &&
      grep -Fxq 'microsoft/vscode-js-debug' "${release_dir}/.dotfiles-managed" &&
      { [[ ! -L "${target}" ]] || [[ "$(readlink "${target}")" != "${release_name}" ]]; }; then
      rm -rf -- "${release_dir}"
    fi
    rm -rf -- "${work}"
  }
  trap cleanup_nvim_js_debug EXIT

  printf 'Downloading vscode-js-debug %s (pinned SHA-256)\n' "${nvim_js_debug_version}"
  curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' \
    --output "${archive}" "${url}" || return
  actual_digest="$(nvim_file_sha256 "${archive}")" || return
  if [[ "${actual_digest}" != "${nvim_js_debug_sha256}" ]]; then
    printf 'Error: SHA-256 mismatch for vscode-js-debug %s (expected %s, got %s)\n' \
      "${nvim_js_debug_version}" "${nvim_js_debug_sha256}" "${actual_digest}" >&2
    return 1
  fi

  if ! tar -xzf "${archive}" -C "${payload}" ||
    [[ ! -s "${payload}/js-debug/src/dapDebugServer.js" ||
      ! -f "${payload}/js-debug/README.md" || ! -f "${payload}/js-debug/LICENSE" ]]; then
    printf 'Error: incomplete vscode-js-debug %s release archive\n' "${nvim_js_debug_version}" >&2
    return 1
  fi
  if ! node "${payload}/js-debug/src/dapDebugServer.js" --help > "${work}/adapter-help" 2>&1 ||
    ! grep -Fq 'Usage:' "${work}/adapter-help"; then
    printf 'Error: vscode-js-debug %s adapter entrypoint is not runnable with Node.js\n' \
      "${nvim_js_debug_version}" >&2
    return 1
  fi

  printf '%s\n' 'microsoft/vscode-js-debug' > "${payload}/.dotfiles-managed" || return
  printf '%s\n' "${nvim_js_debug_version}" > "${payload}/.version" || return
  printf '%s\n' "${nvim_js_debug_sha256}" > "${payload}/.asset-sha256" || return

  if [[ -L "${target}" ]]; then
    old_release="${parent}/$(readlink "${target}")"
  fi
  if [[ -e "${release_dir}" || -L "${release_dir}" ]]; then
    printf 'Error: refusing to replace an existing vscode-js-debug release path: %s\n' "${release_dir}" >&2
    return 1
  fi
  mv -- "${payload}" "${release_dir}" || return
  release_created=true
  ln -s "${release_name}" "${current_link}" || return
  if ! node -e 'require("node:fs").renameSync(process.argv[1], process.argv[2])' \
    "${current_link}" "${target}"; then
    printf 'Error: could not atomically publish vscode-js-debug at %s\n' "${target}" >&2
    return 1
  fi
  published=true
  if [[ -n "${old_release}" && "${old_release}" != "${release_dir}" &&
    -f "${old_release}/.dotfiles-managed" ]] &&
    grep -Fxq 'microsoft/vscode-js-debug' "${old_release}/.dotfiles-managed"; then
    rm -rf -- "${old_release}" || printf 'Warning: could not remove previous vscode-js-debug release at %s\n' \
      "${old_release}" >&2
  fi
  printf 'Installed vscode-js-debug %s: %s\n' "${nvim_js_debug_version}" "${target}"
)
