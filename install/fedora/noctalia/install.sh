#!/bin/bash

set -euo pipefail

clear

if [[ $COLUMNS -lt 75 ]]; then
  printf "* %bINSTALLATION%b\n\n" "$BLUE" "$NC"
else
  printf "%*s" "$(( (COLUMNS - 72) / 2 ))"
  printf "%b██ ▄▄  ▄▄ ▄▄▄▄▄▄ ▄▄▄▄ ▄▄▄▄▄▄ ▄▄▄  ▄▄    ▄▄     ▄▄▄ ▄▄▄▄▄▄ ▄▄  ▄▄▄  ▄▄  ▄▄%b\n" "$BLUE" "$NC"
  printf "%*s" "$(( (COLUMNS - 72) / 2 ))"
  printf "%b██ ███▄██   ██  ███▄▄   ██  ██▀██ ██    ██    ██▀██  ██   ██ ██▀██ ███▄██%b\n" "$BLUE" "$NC"
  printf "%*s" "$(( (COLUMNS - 72) / 2 ))"
  printf "%b██ ██ ▀██   ██  ▄▄██▀   ██  ██▀██ ██▄▄▄ ██▄▄▄ ██▀██  ██   ██ ▀███▀ ██ ▀██%b\n\n" "$BLUE" "$NC"
fi

printc "Updating system"
c sudo dnf update --refresh -y

if ! rpm -q terra-release &>/dev/null; then
  printc "Installing terra repository"
  c sudo dnf in -y --nogpgcheck --repofrompath 'terra,https://repos.fyralabs.com/terra$releasever' terra-release
fi

if ! [[ -f "/etc/yum.repos.d/_copr:copr.fedorainfracloud.org:imput:helium.repo" ]];then
  printc "Enabling wl-clip-persist copr-repository"
  c sudo dnf copr enable -y imput/helium
fi

printc "Installing noctalia packages"
c sudo dnf in -y noctalia umbriel-nightly noctalia-greeter
printc "Installing system basics"
c sudo dnf in -y xfce-polkit zsh dbus-tools
printc "Installing dotfile requirements"
c sudo dnf in -y eza tar git
printc "Installing core apps"
c sudo dnf in -y helium-bin ghostty luciole-nightly loupe helix xdg-user-dirs

if ! [[ -f "$HOME/.config/user-dirs.dirs" ]]; then
  printc "Creating user directories"
  c xdg-user-dirs-update
fi

printc "Downloading dotfiles"
c curl -Lf https://raw.githubusercontent.com/flawada/setup/main/install/fedora/noctalia/files.tar -o /tmp/files.tar
c tar -xf /tmp/files.tar --strip-components=1 -C "$HOME"

if ! [[ -d "$HOME/.zsh/zsh-autosuggestions" && -d "$HOME/.zsh/zsh-syntax-highlighting" ]]; then
  printc "Downloading zsh plugins"
  if ! [ -d "$HOME/.zsh/zsh-autosuggestions" ]; then
    c git clone --depth 1 https://github.com/zsh-users/zsh-autosuggestions "$HOME/.zsh/zsh-autosuggestions"
  fi
  if ! [ -d "$HOME/.zsh/zsh-syntax-highlighting" ]; then
    c git clone --depth 1 https://github.com/zsh-users/zsh-syntax-highlighting "$HOME/.zsh/zsh-syntax-highlighting"
  fi
fi

if ! command -v starship &> /dev/null; then
  printc "Installing starship"
  c curl -sS https://starship.rs/install.sh | sh -s -- -y
fi

# if ! [ -f "$HOME/Pictures/wallpaper" ]; then
#   printc "Downloading wallpaper"
#   c curl -Lfo "$HOME/Pictures/wallpaper" https://w.wallhaven.cc/full/3q/wallhaven-3qggkv.png
# fi

if ! [[ "$SHELL" == *"zsh"* ]]; then
  printc "Enabling zsh"
  c sudo chsh -s "$(which zsh)" "$USER"
fi

if ! grep -q -- "noctalia-greeter-session" /etc/greetd/config.toml &> /dev/null; then
  printc "Enabling login"
  c sudo tee /etc/greetd/config.toml <<EOF
[terminal]
vt = 1

[default_session]
command = "/usr/bin/noctalia-greeter-session"
user = "greetd"
EOF
# c d /var/lib/noctalia-greeter 0750 greetd greetd -
c sudo systemd-tmpfiles --create noctalia-greeter.conf
c sudo noctalia-greeter-apply-appearance --setup-system
c sudo env GREETER_USER=greetd noctalia-greeter-apply-appearance --setup-system
c sudo systemctl enable greetd
c sudo systemctl set-default graphical.target
fi

if grep -q "0x10de" /sys/bus/pci/devices/*/vendor && ! rpm -q akmods &> /dev/null; then
  printc "Nvidia option"
  printf "%bNvidia hardware detected. Install rpmfusion?\nNote: This will install modern drivers. Dont use if you have a legacy card.%b\n" "$BLUE" "$NC"
  while true; do
    read -rn 1 -p "(y/n): " yn
    printf "\n"
    case $yn in
      [Yy]* )
        c sudo dnf install -y https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm
        c sudo dnf install -y akmod-nvidia
        printf "%bCompiling driver modules.. Do not power off your machine. This can take up to 5 minutes.%b\n" "$BLUE" "$NC"
        sleep 10
        if ! sudo akmods; then
          printf "%bSomething went wrong when checking if its compiling.%b Waiting 3 minutes..%b\n" "$YELLOW" "$BLUE" "$NC"
          sleep 180
        fi
        break;;
      [Nn]* ) break;;
      * ) printf "%bInvalid.%b\n" "$YELLOW" "$NC";;
    esac
  done
fi

clear
printf "%bDone. Rebooting in 10s..%b\n" "$GREEN" "$NC"
sleep 10
c sudo reboot
