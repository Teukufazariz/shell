# .bashrc

[[ $- == *i* ]] && source -- ~/.local/share/blesh/ble.sh --attach=none

# Aliases
alias ssh='TERM=xterm-256color ssh'
alias sd="cd && cd \"\$(fd --type directory | fzf)\""
alias scd="cd \"\$(fd --type directory | fzf)\""
alias fd=fdfind
alias l="lazygit"

# Exports
export EDITOR=nvim
export VISUAL=nvim
export SUDO_EDITOR=nvim
export PATH=$PATH:/usr/local/go/bin

# fzf keybindings
source /usr/share/doc/fzf/examples/key-bindings.bash

# lazygit — cd on exit
lg() {
  export LAZYGIT_NEW_DIR_FILE=~/.lazygit/newdir
  lazygit "$@"
  if [ -f $LAZYGIT_NEW_DIR_FILE ]; then
    cd "$(cat $LAZYGIT_NEW_DIR_FILE)"
    rm -f $LAZYGIT_NEW_DIR_FILE >/dev/null
  fi
}

[[ ! ${BLE_VERSION-} ]] || ble-attach
