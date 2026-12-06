#!/bin/sh
# Runs as root when the container starts, before the base image sets up its
# web login: creates Bisq's data directory, the options Bisq is started with
# and the login user, and sets the frame rate of Bisq's user interface.
set -eu

user="${BISQ_USER:-bisq}"

# Bisq's data directory in the volume: the same place as in the RDP images,
# so that one volume works with all of them.
data="/bisq/$user"
if [ ! -d "$data" ]; then
    mkdir -p "$data"
    chmod 700 "$data"
    chown "$USER_ID:$GROUP_ID" "$data"
fi

# options for Bisq, with BISQ_USE_TOR_SANDBOX from the environment
/usr/local/bin/bisq-options "--appDataDir=$data"

# Frame rate of Bisq's user interface. Every frame is encoded and sent to the
# browser, so fewer frames mean less work for the container. Bisq's own rate
# is 60 frames per second.
default_rate=20
rate="${BISQ_FRAME_RATE:-$default_rate}"
case "$rate" in
    *[!0-9]*) rate=0 ;;
esac
if [ "$rate" -lt 1 ] || [ "$rate" -gt 60 ]; then
    echo "ignoring BISQ_FRAME_RATE=${BISQ_FRAME_RATE:-}, expected a number from 1 to 60" >&2
    rate="$default_rate"
fi
cfg=/opt/bisq/lib/app/Bisq.cfg
sed -i '/^java-options=-Djavafx\.animation\.pulse=/d' "$cfg"
sed -i "/^\[JavaOptions\]\$/a java-options=-Djavafx.animation.pulse=$rate" "$cfg"

# Login for the web interface. The base image keeps its users in this file;
# other ways to manage them are described in its documentation.
passwords=/config/webauth-htpasswd
if ! is-bool-val-true "${WEB_AUTHENTICATION:-0}"; then
    shown_user="none"
    shown="none: WEB_AUTHENTICATION is off, whoever reaches the port can use Bisq"
elif [ -n "${WEB_AUTHENTICATION_USERNAME:-}" ]; then
    shown_user="$WEB_AUTHENTICATION_USERNAME"
    shown="as set with WEB_AUTHENTICATION_PASSWORD"
else
    shown_user="$user"
    password="${BISQ_PASSWORD:-}"
    if [ -n "$password" ]; then
        shown="as set with BISQ_PASSWORD"
    elif [ -s "$passwords" ]; then
        shown="unchanged since the first start of this container"
    else
        password="$(head -c 12 /dev/urandom | base64)"
        shown="$password  (generated, shown only this once)"
    fi
    if [ -n "$password" ]; then
        [ -f "$passwords" ] || touch "$passwords"
        chmod 600 "$passwords"
        if ! result="$(echo "$password" | htpasswd -i "$passwords" "$user" 2>&1)"; then
            echo "$result" >&2
            exit 1
        fi
    fi
fi

if is-bool-val-true "${SECURE_CONNECTION:-0}"; then
    scheme=https
else
    scheme=http
fi
line=----------------------------------------------------------------
echo "$line"
echo "Bisq web login"
echo "  open:      $scheme://<host>:<published port>"
echo "             (port ${WEB_LISTENING_PORT:-5800} of the container)"
echo "  user:      $shown_user"
echo "  password:  $shown"
echo "$line"
