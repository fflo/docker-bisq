#!/bin/sh
# Installs Bisq into the jlesage base image.
#
# That image keeps its user database (/etc/passwd, /etc/group, ...) and
# /var/log and /var/tmp outside the image: they are links to files that only
# exist in a running container. The installation scripts of Ubuntu packages
# need them, so stand-ins are put in place for the duration of this step.
set -eu

mkdir -p "$(readlink -m /var/log)" "$(readlink -m /var/tmp)"

standins=""
for name in passwd group shadow gshadow; do
    [ -L "/etc/$name" ] || continue
    file="$(readlink -m "/etc/$name")"
    [ -e "$file" ] && continue
    case "$name" in
        passwd | group)
            if [ -f "/usr/share/base-passwd/$name.master" ]; then
                cp "/usr/share/base-passwd/$name.master" "$file"
            elif [ "$name" = passwd ]; then
                echo "root:x:0:0:root:/root:/bin/sh" > "$file"
            else
                printf '%s\n' "root:x:0:" "staff:x:50:" > "$file"
            fi
            ;;
        *)
            : > "$file"
            chmod 640 "$file"
            ;;
    esac
    standins="$standins $file"
done

BISQ_RUNTIME_PACKAGES="libgtk-3-0t64 wmctrl dbus-x11" sh "$(dirname "$0")/install-bisq.sh"

# shellcheck disable=SC2086
rm -f $standins
