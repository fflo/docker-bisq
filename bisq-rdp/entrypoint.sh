#!/bin/bash
# Container start of the RDP variant: sets the time zone, creates the keys
# and login users of this container and runs xrdp until the container stops.
#
#   BISQ_USER             login name (default: bisq)
#   BISQ_PASSWORD         its password (default: generated and shown in the
#                         log under "Bisq RDP login")
#   BISQ_USE_TOR_SANDBOX  auto, true or false: whether Bisq runs Tor in its
#                         sandbox, see common/bisq-options.sh (default: auto)
#   TZ                    time zone (default: UTC)
#
# A file /root/createusers.txt with one "username:password" per line
# replaces BISQ_USER and BISQ_PASSWORD.
set -eu

STOP_FLAG=/run/bisq-on-docker.stopping

log() {
    echo "bisq-on-docker: $*"
}

# what the log says about each login, see show_logins
logins=()

create_user() {
    local user=$1 password=$2 home data shown
    if id "$user" >/dev/null 2>&1; then
        shown="unchanged since the first start of this container"
    else
        useradd --create-home --shell /bin/bash "$user"
        if [ -z "$password" ]; then
            password="$(head -c 12 /dev/urandom | base64)"
            shown="$password  (generated, shown only this once)"
        else
            shown="as configured"
        fi
        echo "$user:$password" | chpasswd
    fi
    logins+=("$user" "$shown")
    # Bisq keeps its data in ~/.local/share/Bisq: put that into the volume.
    home="$(getent passwd "$user" | cut -d: -f6)"
    data="/bisq/$user"
    [ -d "$data" ] || install -d -o "$user" -g "$user" -m 700 "$data"
    install -d -o "$user" -g "$user" "$home/.local" "$home/.local/share"
    if [ ! -e "$home/.local/share/Bisq" ] && [ ! -L "$home/.local/share/Bisq" ]; then
        ln -s "$data" "$home/.local/share/Bisq"
    fi
    install -d -o "$user" -g "$user" -m 700 "/run/user/$(id -u "$user")"
}

show_logins() {
    local line=---------------------------------------------------------------- i
    log "$line"
    log "Bisq RDP login"
    log "  connect:   remote desktop client to <host>:<published port>"
    log "             (port 3389 of the container)"
    for ((i = 0; i < ${#logins[@]}; i += 2)); do
        log "  user:      ${logins[i]}"
        log "  password:  ${logins[i + 1]}"
    done
    log "$line"
}

stop() {
    trap - TERM INT
    # startwm.sh does not start Bisq again once this file exists.
    touch "$STOP_FLAG"
    if pkill -TERM -x Bisq; then
        log "waiting for Bisq to shut down"
        # No timeout here: "docker stop -t <seconds>" sets the limit.
        while pgrep -x Bisq >/dev/null; do
            sleep 1
        done
    fi
    kill "$xrdp" "$sesman" "$logs" 2>/dev/null || true
    wait "$xrdp" "$sesman" 2>/dev/null || true
}

# time zone
tz="${TZ:-UTC}"
if [ ! -f "/usr/share/zoneinfo/$tz" ]; then
    log "unknown time zone '$tz', using UTC"
    tz=UTC
fi
ln -sf "/usr/share/zoneinfo/$tz" /etc/localtime
echo "$tz" > /etc/timezone

# leftovers of a previous run of this container
rm -rf "$STOP_FLAG" /run/xrdp /tmp/.X11-unix /tmp/.X*-lock
sh /usr/share/xrdp/socksetup
install -d -m 1777 /tmp/.X11-unix

# keys of this container
if [ ! -s /etc/xrdp/rsakeys.ini ]; then
    xrdp-keygen xrdp /etc/xrdp/rsakeys.ini >/dev/null
    chown xrdp:root /etc/xrdp/rsakeys.ini
    chmod 600 /etc/xrdp/rsakeys.ini
fi
if [ ! -s /etc/xrdp/key.pem ]; then
    openssl req -x509 -newkey rsa:3072 -nodes -sha256 -days 3650 \
        -subj "/CN=bisq-on-docker" \
        -keyout /etc/xrdp/key.pem -out /etc/xrdp/cert.pem 2>/dev/null
    chown root:xrdp /etc/xrdp/key.pem
    chmod 640 /etc/xrdp/key.pem
fi

# login users
if [ -f /root/createusers.txt ]; then
    while IFS=: read -r user password _; do
        case "$user" in
            '' | '#'*) continue ;;
        esac
        create_user "$user" "$password"
    done < /root/createusers.txt
else
    create_user "${BISQ_USER:-bisq}" "${BISQ_PASSWORD:-}"
fi

# options for Bisq from the environment
/usr/local/bin/bisq-options

show_logins

# show the xrdp logs in the container log
tail -q -n 0 -F /var/log/xrdp.log /var/log/xrdp-sesman.log 2>/dev/null &
logs=$!

xrdp-sesman --nodaemon &
sesman=$!
setpriv --reuid=xrdp --regid=xrdp --init-groups xrdp --nodaemon &
xrdp=$!

trap 'stop; exit 0' TERM INT
wait -n "$sesman" "$xrdp" || true
log "xrdp has stopped"
stop
exit 1
