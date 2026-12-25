#!/bin/bash

set -euo pipefail

# COLUMNS failsafe
export COLUMNS="${COLUMNS:-0}"

# pipe exit
trap "exit 1" USR1
export SCRIPT_PID=$$

# colors
export RED='\033[0;31m'
export YELLOW='\033[0;33m'
export BLUE='\033[0;94m'
export GREEN='\033[0;32m'
export NC='\033[0m'

# functions
c() {
  while ! "$@"; do
    printf "\n%bCommand \"%b%s%b\" failed%b\n" "$RED" "$YELLOW" "$*" "$RED" "$NC" > /dev/tty
    printf "%bYou might need to fix this problem manually before proceeding%b\n\n" "$RED" "$NC" > /dev/tty
    printf "r = Retry this command\n" > /dev/tty
    printf "s = Skip this command\n" > /dev/tty
    printf "e = Exit\n" > /dev/tty
    printf "or enter a command to run\n" > /dev/tty
    while true;do
      read -rp "[r/e/s]: " p < /dev/tty
      case $p in
        [Rr]) printf "\n%bRetrying..%b\n" "$BLUE" "$NC" > /dev/tty; break ;;
        [Ss]) printf "\n%bSkipped.%b\n" "$YELLOW" "$NC" > /dev/tty; return 0 ;;
        [Ee])  printf "\n%bDone.%b\n" "$RED" "$NC" > /dev/tty; kill -s USR1 $SCRIPT_PID; exit 1 ;;
        *) $p || true ;;
      esac
    done
  done
}

export -f c

shc() {
  c bash -euo pipefail -c "$1"
}

export -f shc

printc() {
  if [[ $COLUMNS -lt 75 ]]; then
    printf "\n~ %b%s%b\n\n" "$BLUE" "$1" "$NC"
  else
    printf "\n"
    printf "%*s" "$(((COLUMNS - ${#1} - 6) / 2 ))"
    printf "┏"
    printf "━%.0s" $(seq $((${#1} + 4)))
    printf "┓\n"

    printf "━%.0s" $(seq $(((COLUMNS - ${#1} - 6) / 2 )))
    printf "┫"
    printf "  %b%s%b  " "$BLUE" "$1" "$NC"
    printf "┣"
    printf "━%.0s" $(seq $(((COLUMNS - ${#1} - 6) / 2 )))
    printf "\n"

    printf "%*s" "$(((COLUMNS - ${#1} - 6) / 2 ))"
    printf "┗"
    printf "━%.0s" $(seq $((${#1} + 4)))
    printf "┛\n\n"
  fi
}

export -f printc

#==============================================================#

clear
if [[ $COLUMNS -lt 75 ]]; then
  printf "* %bSETUP%b\n" "$BLUE" "$NC"
else
  printf "\n"
  printf "%*s" "$(( (COLUMNS - 30) / 2 ))"
  printf "%b ▄▄▄▄ ▄▄▄▄▄ ▄▄▄▄▄▄ ▄▄ ▄▄ ▄▄▄▄ %b\n" "$BLUE" "$NC"
  printf "%*s" "$(( (COLUMNS - 30) / 2 ))"
  printf "%b███▄▄ ██▄▄    ██   ██ ██ ██▄█▀%b\n" "$BLUE" "$NC"
  printf "%*s" "$(( (COLUMNS - 30) / 2 ))"
  printf "%b▄▄██▀ ██▄▄▄   ██   ▀███▀ ██   %b\n\n" "$BLUE" "$NC"
fi

printc "Checking system"
if (( EUID == 0 )); then
  printf "%bThis script must not be run as root%b\n" "$RED" "$NC"
  exit 1
fi
if [ -f /etc/os-release ]; then
  source /etc/os-release
else
  printf "%b/etc/os-release does not exist%b\n" "$RED" "$NC"
  exit 1
fi
if shc "curl -fsS https://api.github.com/repos/flawada/setup/contents/install | grep '\"name\":' | grep '\"$ID\",'> /dev/null 2>&1"; then
    printf "%b%s [supported]%b\n" "$GREEN" "$PRETTY_NAME" "$NC"
else
  printf "%b%s [unsupported]%b\n" "$RED" "$PRETTY_NAME" "$NC"
  exit 1
fi

printc "Loading scripts"
scripts=($(shc "curl -fsS https://api.github.com/repos/flawada/setup/contents/install/$ID | grep '\"name\":' | grep -v '\"README.md\",' | cut -d '\"' -f 4"))
if [ "${#scripts[@]}" -eq 0 ]; then
  printf "%bNo script found%b\n" "$RED" "$NC"
  exit 1
elif [ "${#scripts[@]}" -eq 1 ]; then
  script="${scripts[0]}"
else
  printf "%bSelect a script:%b\n" "$BLUE" "$NC"
  select script in "${scripts[@]}"; do
    if [ -n "$script" ]; then
      break
    else
      printf "%bInvalid choice%b\n" "$YELLOW" "$NC"
    fi
  done
fi
printf "%b%s [selected]%b\n" "$GREEN" "$script" "$NC"

printc "Redirecting to install"
if sudo -v; then
  tmpfile=$(mktemp --suffix "_install.sh")
  trap 'rm -f "$tmpfile"' EXIT
  c curl -fsS https://raw.githubusercontent.com/flawada/setup/main/install/$ID/$script/install.sh -o "$tmpfile"
  clear
  if [[ $COLUMNS -lt 75 ]]; then
    printf "* %bINSTALLATION%b\n" "$BLUE" "$NC"
  else
    printf "\n"
    printf "%*s" "$(( (COLUMNS - 72) / 2 ))"
    printf "%b██ ▄▄  ▄▄ ▄▄▄▄▄▄ ▄▄▄▄ ▄▄▄▄▄▄ ▄▄▄  ▄▄    ▄▄     ▄▄▄ ▄▄▄▄▄▄ ▄▄  ▄▄▄  ▄▄  ▄▄%b\n" "$BLUE" "$NC"
    printf "%*s" "$(( (COLUMNS - 72) / 2 ))"
    printf "%b██ ███▄██   ██  ███▄▄   ██  ██▀██ ██    ██    ██▀██  ██   ██ ██▀██ ███▄██%b\n" "$BLUE" "$NC"
    printf "%*s" "$(( (COLUMNS - 72) / 2 ))"
    printf "%b██ ██ ▀██   ██  ▄▄██▀   ██  ██▀██ ██▄▄▄ ██▄▄▄ ██▀██  ██   ██ ▀███▀ ██ ▀██%b\n\n" "$BLUE" "$NC"
  fi
  bash -euo pipefail "$tmpfile"
  clear
  printf "%bDone. Rebooting in 10s..%b\n" "$GREEN" "$NC"
  sleep 10
  c sudo reboot
fi
