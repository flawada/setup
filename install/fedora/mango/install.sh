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

if ! [[ -f "/etc/yum.repos.d/_copr:copr.fedorainfracloud.org:leloubil:wl-clip-persist.repo" ]];then
  printc "Enabling wl-clip-persist copr-repository"
  c sudo dnf copr enable -y leloubil/wl-clip-persist
fi

if ! [[ -f "/etc/yum.repos.d/_copr:copr.fedorainfracloud.org:imput:helium.repo" ]];then
  printc "Enabling helium copr-repository"
  c sudo dnf copr enable -y imput/helium
fi

printc "Installing mangowm"
c sudo dnf in -y mangowm
printc "Installing system basics"
c sudo dnf in -y xdg-desktop-portal xdg-desktop-portal-wlr xorg-x11-server-Xwayland xfce-polkit fish dbus-tools
printc "Installing requirements"
c sudo dnf in -y mako waybar wlogout blueman-manager pavucontrol nmtui xdg-terminal-exec playerctl wlsunset swaybg gtklock rofi wl-clip-persist eza tar git
printc "Installing core apps"
c sudo dnf in -y helium-bin ghostty loupe helix thunar thunar-archive-plugin file-roller xdg-user-dirs

if ! [[ -f "$HOME/.config/user-dirs.dirs" ]]; then
  printc "Creating user directories"
  c xdg-user-dirs-update && echo done.
fi

printc "Downloading dotfiles"
c curl -Lf https://raw.githubusercontent.com/flawada/setup/main/install/fedora/mango/files.tar -o /tmp/files.tar
c tar -xf /tmp/files.tar --strip-components=1 -C "$HOME"
c rm -f /tmp/files.tar
KBLAYOUT=$(localectl status | grep "X11 Layout" | awk '{print $3}')
c sed -i "s/KBLAYOUT/$KBLAYOUT/" ~/.config/mango/config.toml
for d in /sys/class/drm/card*-*; do
  [ -f "$d/status" ] && [ "$(cat "$d/status")" = connected ] && [ -s "$d/modes" ] || continue

  mode=$(head -n 1 "$d/modes")
  MONWIDTH=${mode%x*}
  MONHEIGHT=${mode#*x}
  
  MONNAME=${d##*/}
  MONNAME=${MONNAME#card*-}

  c cat <<EOF >> ~/.config/mango/config.toml
[[rule.monitor_rule]]
name = "$MONNAME"
width = $MONWIDTH
height = $MONHEIGHT
refresh = 60
#x = 0
#y = 0
#scale = 1

EOF
done

#if ! [ -d "$HOME/.config/ghostty/shaders" ]; then
#  printc "Downloading ghostty cursor shaders"
#  c git clone https://github.com/sahaj-b/ghostty-cursor-shaders ~/.config/ghostty/shaders
#fi
 
if ! command -v starship &> /dev/null; then
  printc "Installing starship"
  c curl -sS https://starship.rs/install.sh | sh -s -- -y
fi

if ! [ -d "$HOME/.themes/Graphite-Dark" ]; then
  printc "Downloading graphite-gtk-theme"
  sassc=false
  if ! rpm -q sassc &>/dev/null; then
    c sudo dnf in -y sassc
    sassc=true
  fi
  c git clone --depth 1 https://github.com/vinceliuice/Graphite-gtk-theme
  c cd Graphite-gtk-theme
  c ./install.sh -c dark
  c cd ..
  c rm -rf Graphite-gtk-theme
  if $sassc; then
    c sudo dnf rm -y sassc
  fi
fi

if ! [ -f "$HOME/.config/mango/wallpaper" ]; then
  printc "Downloading wallpaper"
  c curl -Lfo "$HOME/.config/mango/wallpaper" https://w.wallhaven.cc/full/3q/wallhaven-3qggkv.png
fi

if ! [[ "$SHELL" == *"fish"* ]]; then
  printc "Enabling fish shell"
  c sudo chsh -s "$(which fish)" "$USER"
fi

if ! grep -q -- "--login" /etc/systemd/system/getty@tty1.service.d/override.conf &> /dev/null; then
  printc "Enabling autologin"
  GETTY_CONF=$(printf '[Service]\nExecStart=\nExecStart=-/usr/sbin/agetty --autologin %s --noclear %%I $TERM\nTTYVTDisallocate=no\n' "$USER")
  c sudo systemctl edit getty@tty1.service --stdin <<< "$GETTY_CONF"
  c sudo systemctl disable kmsconvt@tty1.service
  c sudo systemctl enable getty@tty1.service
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
printf "%bDone. rebooting in 10s..%b\n" "$GREEN" "$NC"
sleep 10
c sudo reboot
