#!/usr/bin/env bash
# Read-only: list explicitly installed packages that no package list mentions,
# with hints about whether they are used.
# Usage: check-untracked-packages.sh [list directory], by default its own
set -euo pipefail
export LC_ALL=C.UTF-8

lists="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
history="${HISTFILE:-$HOME/.zsh_history}"
# install_packages.sh installs these itself
own='yay|yay-debug|flatpak'

entries() { sed 's/[[:space:]]*$//' "$@" | grep . | sort -u; }
native=$(entries "$lists"/[0-9][0-9]-*)
aur=$(entries "$lists/yay_packages")
flat=$(entries "$lists/flatpak_packages")

untracked() { comm -23 <(sort -u) <(printf '%s\n' "$1") | grep -vxE "$own" || true; }

# Commands may follow a pipe, sudo etc.; only the number of matching lines is printed
history_hits() {
    [ -r "$history" ] || { echo '?'; return; }
    local name
    name=$(printf '%s' "$1" | sed 's/[][\.*^$+?(){}|]/\\&/g')
    grep -acE "(^|[;|&(] *|sudo +)$name( |\$)" "$history" || true
}

report() {
    local source=$1 pkg info bin hits last t n units
    while read -r pkg; do
        [ -n "$pkg" ] || continue
        info=$(pacman -Qi "$pkg")
        field() { sed -n "s/^$1 *: //p" <<<"$info"; }
        hits=0 last=0
        while read -r bin; do
            [ -f "$bin" ] || continue
            t=$(stat -Lc %X "$bin"); if ((t > last)); then last=$t; fi
            n=$(history_hits "${bin##*/}"); if [ "$n" != '?' ]; then hits=$((hits + n)); fi
        done < <(pacman -Qlq "$pkg" | grep -E '^(/usr(/local)?/bin|/opt/[^/]+/bin|/usr/lib/jvm/[^/]+/bin)/[^/]+$' | head -40)
        units=$(pacman -Qlq "$pkg" | sed -nE 's#^/usr/lib/systemd/(system|user)/([^/]+\.(service|socket|timer))$#\1 \2#p' |
            while read -r scope unit; do
                if [ "$scope" = user ]; then systemctl --user is-enabled -q "$unit" 2>/dev/null && echo "$unit"
                else systemctl is-enabled -q "$unit" 2>/dev/null && echo "$unit"; fi || true
            done | paste -sd, -)
        printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$source" "$pkg" "$(field 'Installed Size')" \
            "$(date -d "$(field 'Install Date')" +%F)" \
            "$( ((last)) && date -d "@$last" +%F || echo -)" "$hits" "${units:--}" \
            "$(field 'Required By' | sed 's/  */,/g')" "$(field 'Description')"
    done
}

echo '# Untracked'
{
    printf 'source\tpackage\tsize\tupdated\tlast-read\thistory\tenabled-units\trequired-by\tdescription\n'
    pacman -Qqen | untracked "$native" | report pacman
    pacman -Qqem | untracked "$aur" | report yay
    if command -v flatpak >/dev/null; then
        flatpak list --app --columns=application | untracked "$flat" |
            sed '/^$/d; s/.*/flatpak\t&\t-\t-\t-\t-\t-\t-\t-/'
    fi
} | column -t -s $'\t'

echo; echo '# Tracked but not installed'
comm -13 <(pacman -Qq | sort -u) <(printf '%s\n%s\n' "$native" "$aur" | sort -u)
if command -v flatpak >/dev/null; then
    comm -13 <(flatpak list --app --columns=application | sort -u) <(printf '%s\n' "$flat")
fi

echo; echo '# In the wrong list (AUR package in a pacman list, or the reverse)'
comm -12 <(pacman -Qqm | sort -u) <(printf '%s\n' "$native")
comm -12 <(pacman -Qqn | sort -u) <(printf '%s\n' "$aur")
