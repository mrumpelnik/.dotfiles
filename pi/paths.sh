# Mirror Pi's expansion of a leading ~ in PI_CODING_AGENT_DIR.
pi_agent_dir="${PI_CODING_AGENT_DIR:-${DOTFILES_HOME}/.pi/agent}"
case "${pi_agent_dir}" in
  '~') pi_agent_dir="${DOTFILES_HOME}" ;;
  '~/'*) pi_agent_dir="${DOTFILES_HOME}/${pi_agent_dir:2}" ;;
esac
