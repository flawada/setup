printc "Downloading configuration"
tmpfile=$(mktemp --suffix "_files.tar")
tmpfolder=$(mktemp -d --suffix "_files")
c curl -Lf https://raw.githubusercontent.com/flawada/setup/main/install/nixos/mango/files.tar -o "$tmpfile"
c tar -xf "$tmpfile" --strip-components=1 -C "$tmpfolder"
c rm -f "$tmpfile"
c cp -a "$tmpfolder/files/." "$HOME"

printc "Modifying configuration"
printf "adjusting username and hostname\n"
c sed -i "s/USERNAME/$USER/g" "$HOME/.nixos/configuration.nix"
# c sed -i "s/HOSTNAME/$HOSTNAME/g" "$HOME/.nixos/flake.nix"
if grep -q "0x10de" /sys/bus/pci/devices/*/vendor; then
  printf "adding nvidia modification\n"
  c cat "$tmpfolder/mod/nvidia.nix" >> "$HOME/.nixos/configuration.nix"
fi
printf "closing configuration\n"
c echo "}" >> "$HOME/.nixos/configuration.nix"
c rm -rf "$tmpfolder"

if ! [ -f "$HOME/.config/mango/wallpaper.jpg" ]; then
  printc "Downloading wallpaper & Creating user directories"
  c nix-shell -p xdg-user-dirs --run 'xdg-user-dirs-update && curl -Lfo "$(xdg-user-dir PICTURES)/wall1.jpg" https://w.wallhaven.cc/full/5y/wallhaven-5y62m9.jpg'
fi

printc "Rebuilding system"
c sudo nixos-rebuild boot --impure --accept-flake-config --flake ~/.nixos
