#!/bin/sh
# Installs Koan on Linux the way this system installs things, so that newer versions come with its own updates:
#   curl -fsSL https://kadenthomp36.github.io/koan-updates/install.sh | sh
#   curl -fsSL https://kadenthomp36.github.io/koan-updates/install.sh | sh -s -- --appimage    one file in your own folder, no password; it updates itself
#   curl -fsSL https://kadenthomp36.github.io/koan-updates/install.sh | sh -s -- --remove      takes Koan away again, with the source of its updates
#
# Run again it brings the newest version, and puts back a source of updates that has gone missing. What's fetched is compared with
# the checksums below before anything is done with it. (Made by KoanDesktop/packaging/release/website.py.)
set -eu

version=0.1.2
site=https://kadenthomp36.github.io/koan-updates
files=https://github.com/KadenThomp36/koan-updates/releases/download/desktop-v0.1.2
repository=https://github.com/KadenThomp36/koan-updates/releases/download/linux
deb=koan-browser_0.1.2_amd64.deb deb_sum=cb318dbe35e8cdd7cc0034d6fd63cf94d9ac6a070d77ab0ebe8304d63d99aa18
rpm=koan-browser-0.1.2-1.x86_64.rpm rpm_sum=10b33aa8bddf04f90c7a2e8ff354ce3b0dab3afbab7b0f23b6e3ee53ad2c1d12
appimage=Koan-0.1.2-x86_64.AppImage appimage_sum=66029a5349c908728d17aca82c15a848dfcc5e0603939a6e1b141be2ee19d72e
key_sum=1dfe69c7bc0508fb2ba715823010485afffc2d18cc9bb7e5182778fd961d8b15
fingerprint=7B600F9947728A2EA2973477AFBFB8A5D89F0310

say() { printf '%s\n' "$*"; }
stop() { printf '%s\n' "$*" >&2; exit 1; }
has() { command -v "$1" >/dev/null 2>&1; }
# What it does as the system's keeper is shown, so that nobody types a password for something unseen.
root() {
  if [ "$(id -u)" = 0 ]; then printf '  %s\n' "$*" >&3; "$@"; return; fi
  for by in sudo doas run0 pkexec; do has "$by" && break; by=; done
  [ -n "$by" ] || stop "Installing takes an administrator, and there's no sudo here. As root, run this again; or, for yourself alone: curl -fsSL $site/install.sh | sh -s -- --appimage"
  printf '  %s %s\n' "$by" "$*" >&3; "$by" "$@"
}
# For steps that say a lot nobody needs. If one fails, what it said is all there is to go by.
quietly() { "$@" > "$tmp/said" 2>&1 || { cat "$tmp/said" >&2; stop "That didn't work, so Koan isn't installed."; }; }

fetch() { # <address> <file> <its SHA-256>
  if has curl; then
    if [ -t 2 ]; then curl -fL --proto-redir '=https' --retry 3 --progress-bar -o "$2" "$1"; else curl -fsSL --proto-redir '=https' --retry 3 -o "$2" "$1"; fi
  else wget -q -O "$2" "$1"; fi || stop "Koan couldn't be fetched from $1."
  printf '%s  %s\n' "$3" "$2" | sha256sum -c - >/dev/null 2>&1 || { rm -f "$2"; stop "What came from $1 isn't what it should be, so it wasn't used. Try again in a few minutes."; }
}

# MARK: Each system's way

with_apt() {
  say "Koan $version, installed by apt and updated with the rest of the system."
  fetch "$files/$deb" "$tmp/$deb" "$deb_sum"
  root apt-get update -qq || say "Some of this system's lists of packages couldn't be fetched. Going on with what's there."
  # --reinstall: the same version may be there without the source of its updates, which is a file of the package.
  root env DEBIAN_FRONTEND=noninteractive apt-get install -y -q --reinstall "$tmp/$deb" </dev/null
}

with_dnf() {
  say "Koan $version, installed by dnf and updated with the rest of the system."
  fetch "$files/$rpm" "$tmp/$rpm" "$rpm_sum"
  fetch "$site/koan-packages.asc" "$tmp/koan-packages.asc" "$key_sum"
  quietly root rpm --import "$tmp/koan-packages.asc"
  if [ "$(rpm -q --qf '%{VERSION}' koan-browser 2>/dev/null)" = "$version" ]; then root dnf reinstall -y -q "$tmp/$rpm"; else root dnf install -y -q "$tmp/$rpm"; fi
  # dnf keeps the key of a source's list apart from those of packages, and would ask about it at the next update.
  root dnf -y -q makecache --repo=koan-browser >/dev/null 2>&1 || :
}

with_pacman() {
  say "Koan $version, installed by pacman and updated with the rest of the system."
  conf=/etc/pacman.conf
  fetch "$site/koan-packages.asc" "$tmp/koan-packages.asc" "$key_sum"
  quietly root pacman-key --add "$tmp/koan-packages.asc"
  quietly root pacman-key --lsign-key "$fingerprint"
  if ! grep -q '^\[koan\]' "$conf"; then
    say "  Koan's source of updates goes to the end of $conf."
    printf '\n[koan]\nSigLevel = Required\nServer = %s\n' "$repository" > "$tmp/source"
    root sh -c "cat '$tmp/source' >> $conf"
  fi
  # Omarchy writes that file anew now and then, and has a place for what's to be put back.
  if [ -d "$HOME/.config/omarchy/hooks" ]; then
    mkdir -p "$HOME/.config/omarchy/hooks/pre-refresh-pacman.d"
    cat > "$HOME/.config/omarchy/hooks/pre-refresh-pacman.d/koan" <<HOOK
#!/bin/bash
# Koan's source of updates, put back after \`omarchy refresh pacman\` has written a new $conf.
# From $site/install.sh, which takes it away with --remove.
grep -q '^\[koan\]' $conf || printf '\n[koan]\nSigLevel = Required\nServer = %s\n' '$repository' | sudo tee -a $conf >/dev/null
HOOK
  fi
  # Koan's own list alone: with all of them fresh and the system as it was, pacman would install half an upgrade.
  { awk '/^\[/ { mine = ($0 == "[options]") } mine' "$conf"; printf '\n[koan]\nSigLevel = Required\nServer = %s\n' "$repository"; } > "$tmp/pacman.conf"
  quietly root pacman --config "$tmp/pacman.conf" -Sy
  [ -e /var/lib/pacman/sync/core.db ] || quietly root pacman -Sy
  root pacman -S --noconfirm koan/koan-browser-bin
}

with_appimage() {
  if (has rpm && rpm -q koan-browser || has dpkg-query && dpkg-query -W koan-browser || has pacman && pacman -Qq koan-browser-bin) >/dev/null 2>&1; then
    stop "There's a Koan here already, from a package. Two would be in each other's way: curl -fsSL $site/install.sh | sh -s -- --remove"
  fi
  # Ubuntu, from 23.10 on, lets only programs it knows build a sandbox. Koan never runs without one, and a file of one's own can't be made known.
  if [ "$(cat /proc/sys/kernel/apparmor_restrict_unprivileged_userns 2>/dev/null)" = 1 ]; then
    stop "This system doesn't let a single file protect you from the pages you open, so Koan wouldn't start. Its package does: curl -fsSL $site/install.sh | sh"
  fi
  say "Koan $version as one file in your own folder. It updates itself."
  mkdir -p "$HOME/Applications" "$HOME/.local/bin"
  fetch "$files/$appimage" "$HOME/Applications/.Koan.part" "$appimage_sum"
  chmod 755 "$HOME/Applications/.Koan.part"; mv -f "$HOME/Applications/.Koan.part" "$HOME/Applications/Koan.AppImage"
  has fusermount3 || has fusermount || say "This system has no FUSE, which such a file is opened with: install fuse3 if Koan doesn't start."
  # Called koan, the same file is Koan's command.
  ln -sf "$HOME/Applications/Koan.AppImage" "$HOME/.local/bin/koan"
  "$HOME/.local/bin/koan" registration add "$HOME/Applications/Koan.AppImage" ||
    stop "Koan is in $HOME/Applications, but it couldn't be added to your applications. Start it from there: it says what's missing."
}

# MARK: Away again

remove() {
  gone=
  if has dpkg-query && dpkg-query -W koan-browser >/dev/null 2>&1; then root apt-get purge -y -q koan-browser </dev/null; gone=1; fi
  if has rpm && rpm -q koan-browser >/dev/null 2>&1; then
    if has dnf; then root dnf remove -y -q koan-browser; else root zypper --quiet --non-interactive remove koan-browser; fi
    gone=1
  fi
  if has pacman && pacman -Qq koan-browser-bin >/dev/null 2>&1; then root pacman -Rns --noconfirm koan-browser-bin; gone=1; fi
  if has pacman && grep -q '^\[koan\]' /etc/pacman.conf; then
    # From its heading to the next one.
    awk '/^\[/ { mine = ($0 == "[koan]") } !mine' /etc/pacman.conf > "$tmp/pacman.conf"
    root cp "$tmp/pacman.conf" /etc/pacman.conf; root rm -f /var/lib/pacman/sync/koan.db /var/lib/pacman/sync/koan.db.sig
    root pacman-key --delete "$fingerprint" >/dev/null 2>&1 || :
    rm -f "$HOME/.config/omarchy/hooks/pre-refresh-pacman.d/koan"; gone=1
  fi
  if [ -e "$HOME/Applications/Koan.AppImage" ]; then
    "$HOME/.local/bin/koan" registration remove 2>/dev/null || :
    rm -f "$HOME/Applications/Koan.AppImage" "$HOME/.local/bin/koan"; gone=1
  fi
  [ -n "$gone" ] || stop "There's no Koan here that this could remove."
  say "Koan is gone. What it kept for you is still in ~/.config/koan and ~/.local/share/koan."
}

# MARK: Which

main() {
  how=
  for word; do
    case $word in
      --appimage) how=appimage ;;
      --remove) how=remove ;;
      *) stop "Unknown: $word. There's --appimage and --remove." ;;
    esac
  done
  [ "$(uname -s)" = Linux ] || stop "This is for Linux. Koan for the Mac and for Windows: $site/"
  exec 3>&1; tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT; trap 'exit 130' INT TERM HUP
  # apt reads the package as a user of its own.
  chmod 755 "$tmp"
  [ "$how" = remove ] && { remove; return; }

  [ "$(uname -m)" = x86_64 ] || stop "Koan is made for 64-bit Intel and AMD processors, and this one is $(uname -m)."
  libc=$(getconf GNU_LIBC_VERSION 2>/dev/null | cut -d' ' -f2) || :
  [ "$(printf '2.35\n%s\n' "${libc:-0}" | sort -V | head -n1)" = 2.35 ] || stop "Koan needs glibc 2.35 or newer (Ubuntu 22.04, Debian 12, Fedora 36). This system has ${libc:-another C library}."
  has curl || has wget || stop "This needs curl or wget."
  has sha256sum || stop "This needs sha256sum."
  if [ -z "$how" ]; then
    # Where the system itself is a finished whole, an app is a file of one's own. And where nothing of Koan's fits (openSUSE's zypper can't have its
    # packages elsewhere than its lists, and GitHub can't have them together).
    if [ -e /run/ostree-booted ] || grep -qs '^ID=steamos' /etc/os-release; then how=appimage
    elif [ -e /etc/NIXOS ]; then stop "NixOS has ways of its own, which this doesn't know. The AppImage may run with appimage-run: $files/$appimage"
    elif has apt-get && has dpkg; then how=apt
    elif has dnf && has rpm; then how=dnf
    elif has pacman; then how=pacman
    else how=appimage; fi
  fi
  with_$how
  if [ "$how" = appimage ]; then say "Koan is installed: it's among your applications, and in $HOME/Applications."
  else say "Koan is installed: it's among your applications, and starts with koan-browser."; fi
}

# At the very end, so nothing runs before all of this has arrived.
main "$@"
