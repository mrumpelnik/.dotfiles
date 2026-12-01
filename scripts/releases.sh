# Pinned Linux release archives. SHA-256 values are from upstream's .sha256 assets.
release_metadata() {
  local tool="$1" arch asset member digest
  arch="$(uname -m)"
  case "${tool}:${arch}" in
    workmux:x86_64|workmux:amd64)
      asset=workmux-linux-amd64.tar.gz
      digest=ce5370950ac103ae081a4d36281ddabefdc6724c602116219c2853d0627e0eb5 ;;
    workmux:aarch64|workmux:arm64)
      asset=workmux-linux-arm64.tar.gz
      digest=a477c1e45084c9f03e3030e62007c3823048eb93f8ca8c5b27931db0c69db7ab ;;
    lig:x86_64|lig:amd64)
      asset=lig-1.4.5-x86_64-unknown-linux-musl.tar.gz
      digest=ea0fb408a3e7d37f8c174101aecb28e42dca13504bbcc5fbd49a7aa62103fef2 ;;
    lig:aarch64|lig:arm64)
      asset=lig-1.4.5-aarch64-unknown-linux-musl.tar.gz
      digest=50e01c17999a2087b71f02ce763db4b5836f4944e27ff5e784f50819f03d4fa4 ;;
    *) printf 'Error: no %s release binary for %s; put a compatible build on PATH.\n' "${tool}" "${arch}" >&2; return 1 ;;
  esac
  case "${tool}" in
    workmux) printf '%s %s %s\n' "https://github.com/raine/workmux/releases/download/v0.1.285/${asset}" workmux "${digest}" ;;
    lig)
      member="${asset%.tar.gz}/lig"
      printf '%s %s %s\n' "https://github.com/kevengoncalves/lig/releases/download/v1.4.5/${asset}" "${member}" "${digest}" ;;
  esac
}

release_source() {
  local metadata
  metadata="$(release_metadata "$1")" || return
  printf '%s\n' "${metadata%% *}"
}

install_release_dependency() (
  local tool="$1" metadata url member digest tmp staged= target
  metadata="$(release_metadata "${tool}")" || return
  read -r url member digest <<< "${metadata}"
  target="${HOME}/.local/bin/${tool}"
  if [[ -e "${target}" || -L "${target}" ]]; then
    printf 'Error: refusing to replace existing %s. Move it aside or make it executable.\n' "${target}" >&2
    return 1
  fi
  tmp="$(mktemp -d)"
  trap 'rm -rf -- "${tmp}"; if [[ -n "${staged}" ]]; then rm -f -- "${staged}"; fi' EXIT
  printf 'Downloading %s (pinned SHA-256)\n' "${url}"
  curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' --output "${tmp}/release.tar.gz" "${url}" || return
  printf '%s  %s\n' "${digest}" "${tmp}/release.tar.gz" | sha256sum --check --status || {
    printf 'Error: SHA-256 mismatch for %s\n' "${url}" >&2
    return 1
  }
  mkdir -p "${HOME}/.local/bin"
  staged="$(mktemp "${target}.XXXXXXXX")"
  if ! tar -xOzf "${tmp}/release.tar.gz" "${member}" > "${staged}" || [[ ! -s "${staged}" ]]; then
    printf 'Error: missing or empty %s in %s\n' "${member}" "${url}" >&2
    return 1
  fi
  chmod 755 "${staged}" || return
  # Publish without overwriting an installation that appeared during the download.
  ln -T -- "${staged}" "${target}" || return
  printf 'Installed %s\n' "${target}"
)
