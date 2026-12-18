#!/bin/bash

set -euo pipefail

clear

if [[ $COLUMNS -lt 75 ]]; then
  printf "* %bINSTALLATION%b\n" "$BLUE" "$NC"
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

nvidia=false
if grep -q "0x10de" /sys/bus/pci/devices/*/vendor && ! rpm -q akmod-nvidia &>/dev/null; then
  printc "Nvidia option"
  printf "%bNvidia hardware detected. Install proprietary drivers?\nNote: This will install modern drivers. Dont use if you have a legacy card.%b\n" "$BLUE" "$NC"
  while true; do
    read -rn 1 -p "(y/n): " yn
    printf "\n"
    case $yn in
      [Yy]* )
        nvidia=true
        if bootctl status 2>/dev/null | grep -q "Secure Boot: enabled" && [ ! -f /etc/pki/akmods/certs/public_key.der ]; then
          printf "%bSecure Boot detected. Setting up MOK signing key..%b\n" "$BLUE" "$NC"
          c sudo dnf install -y kmodtool akmods mokutil openssl
          c sudo kmodgenca -a
          c sudo mokutil --import /etc/pki/akmods/certs/public_key.der
        fi
        c sudo dnf install -y https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm
        c sudo dnf install -y akmod-nvidia
        break;;
      [Nn]* ) break;;
      * ) printf "%bInvalid choice%b\n" "$YELLOW" "$NC";;
    esac
  done
fi

if ! rpm -q terra-release &>/dev/null; then
  printc "Installing terra repository"
  c sudo dnf in -y --nogpgcheck --repofrompath 'terra,https://repos.fyralabs.com/terra$releasever' terra-release
fi

if ! [[ -f "/etc/yum.repos.d/_copr:copr.fedorainfracloud.org:imput:helium.repo" ]];then
  printc "Enabling helium copr-repository"
  c sudo dnf copr enable -y imput/helium
fi

printc "Installing requirements"
c sudo dnf in -y noctalia umbriel noctalia-greeter google-noto-emoji-fonts xdg-user-dirs fish tar eza
printc "Installing core apps"
c sudo dnf in -y helium-bin ghostty luciole helix

if ! command -v starship &>/dev/null; then
  printc "Installing starship"
  c curl -sS https://starship.rs/install.sh | sh -s -- -y
fi

printc "Downloading dotfiles"
c curl -Lf https://raw.githubusercontent.com/flawada/setup/main/install/fedora/noctalia/files.tar -o /tmp/files.tar
c tar -xf /tmp/files.tar --strip-components=1 -C "$HOME"
c rm -f /tmp/files.tar

if ! [[ -f "$HOME/.config/user-dirs.dirs" ]]; then
  printc "Creating user directories"
  c xdg-user-dirs-update && echo done.
fi

if ! [ -f "$(xdg-user-dir PICTURES)/wall1.jpg" ]; then
  printc "Downloading wallpapers"
  c curl -Lfo "$(xdg-user-dir PICTURES)/wall1.jpg" https://w.wallhaven.cc/full/21/wallhaven-21oqrg.jpg
  c curl -Lfo "$(xdg-user-dir PICTURES)/wall2.jpg" https://w.wallhaven.cc/full/po/wallhaven-pomle9.jpg
  c curl -Lfo "$(xdg-user-dir PICTURES)/wall3.png" https://w.wallhaven.cc/full/p9/wallhaven-p9j7ee.png
  c curl -Lfo "$(xdg-user-dir PICTURES)/wall4.png" https://w.wallhaven.cc/full/3q/wallhaven-3qggkv.png
  c curl -Lfo "$(xdg-user-dir PICTURES)/wall5.png" https://w.wallhaven.cc/full/ly/wallhaven-lyje9y.png
  c curl -Lfo "$(xdg-user-dir PICTURES)/wall6.jpg" https://w.wallhaven.cc/full/p9/wallhaven-p9gr2p.jpg
  c curl -Lfo "$(xdg-user-dir PICTURES)/wall7.png" https://w.wallhaven.cc/full/w5/wallhaven-w56l67.png
fi

if ! [[ "$SHELL" == *"fish"* ]]; then
  printc "Enabling fish shell"
  c sudo chsh -s "$(which fish)" "$USER"
fi

if ! grep -q -- "noctalia-greeter-session" /etc/greetd/config.toml &>/dev/null; then
  printc "Enabling login"
  c sudo tee /etc/greetd/config.toml <<EOF
[terminal]
vt = 1

[default_session]
command = "/usr/bin/noctalia-greeter-session"
user = "greetd"
EOF
  sudo tee /var/lib/noctalia-greeter/greeter.toml <<EOF
[keyboard]
numlock = true
EOF
  #c sudo systemd-tmpfiles --create noctalia-greeter.conf #not needed anymore on fedora
  #c sudo env GREETER_USER=greetd noctalia-greeter-apply-appearance --setup-system #not needed anymore on fedora
  c sudo noctalia-greeter passwordless-sync enable "$USER"
  c sudo systemctl enable greetd
  c sudo systemctl set-default graphical.target
fi

if ! grep -q -- "defaultyes" /etc/dnf/dnf.conf &>/dev/null; then
  printc "Last touches"
  c sudo grub2-editenv /boot/grub2/grubenv set menu_auto_hide=1
  c sudo tee /etc/dnf/dnf.conf <<EOF
[main]
defaultyes=True
EOF
fi

if $nvidia; then
  clear
  printf "%bWaiting for NVIDIA kernel module to finish building..%b\n" "$BLUE" "$NC"
  for i in {1..30}; do
    if modinfo -F version nvidia &>/dev/null; then
      break
    fi
    sleep 10
  done
  if ! modinfo -F version nvidia &>/dev/null; then
    printf "%bModule build timeout out reached. Run \"sudo akmods --force\" before rebooting to ensure a successful installation.%b\n" "$RED" "$NC"
    exit 1
  fi
fi

clear
printf "%bDone. Rebooting in 10s..%b\n" "$GREEN" "$NC"
sleep 10
c sudo reboot
