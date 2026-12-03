# Shared by the opt-in web installer and the Neovim updater.
nvim_web_prefix="${DOTFILES_HOME}/.local"
nvim_web_modules="${nvim_web_prefix}/lib/node_modules"
nvim_tsls_version=5.3.0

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
