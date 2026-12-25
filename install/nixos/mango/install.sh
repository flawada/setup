printc "Downloading configuration"
tmpfile=$(mktemp --suffix "_files.tar")
tmpfolder=$(mktemp -d --suffix "_files")
c curl -Lf https://raw.githubusercontent.com/flawada/setup/main/install/nixos/mango/files.tar -o "$tmpfile"
c tar -xf "$tmpfile" --strip-components=1 -C "$tmpfolder"
c rm -f "$tmpfile"
c cp -r "$tmpfolder/files/" "$HOME"

printc "Modifying configuration"
printf "adjusting username and hostname\n"
#sed -i "s/USERNAME/$USER/g" "$HOME/.nixos/configuration.nix"
sed -i "s/HOSTNAME/$HOSTNAME/g" "$HOME/.nixos/flake.nix"
if grep -q "0x10de" /sys/bus/pci/devices/*/vendor; then
  printf "adding nvidia modification\n"
  cat "$tmpfolder/mod/nvidia.nix" >> "$HOME/.nixos/configuration.nix"
fi
printf "closing configuration\n"
echo "}" >> "$HOME/.nixos/configuration.nix"
c rm -f "$tmpfolder"

if ! [ -f "$HOME/.config/mango/wallpaper.jpg" ]; then
  printc "Downloading wallpaper & Running one time user settings"
  c nix-shell -p xdg-user-dirs --run xdg-user-dirs-update
  c curl -Lfo "$HOME/.config/mango/wallpaper.png" https://w.wallhaven.cc/full/xe/wallhaven-xe7ylv.png
fi

if ! [ -d "$HOME/.themes/Graphite-Dark" ]; then
  printc "Downloading Graphite-gtk-theme"
  c nix-shell -p git --run "git clone --depth 1 https://github.com/vinceliuice/Graphite-gtk-theme /tmp/Graphite-gtk-theme"
  c nix-shell -p sassc --run "cd /tmp/Graphite-gtk-theme && ./install.sh -n Graphite -c dark -l"
  c rm -f ~/.local/share/applications/org.gnome.GTK4ThemeSwitcher.desktop ~/.local/bin/gnome-theme-switcher
fi

if ! [ -d "$HOME/.config/ghostty/shaders" ]; then
  printc "Downloading ghostty cursor shaders"
  c nix-shell -p git --run "git clone --depth 1 https://github.com/sahaj-b/ghostty-cursor-shaders ~/.config/ghostty/shaders"
fi

printc "Rebuilding system"
c sudo nixos-rebuild boot --impure --flake ~/.nixos
