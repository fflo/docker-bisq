#!/bin/sh
# Runs as root when the container starts, before the base image sets up its
# web login: creates Bisq's data directory, the options Bisq is started with
# and the login user.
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

# Login for the web interface. The base image keeps its users in this file;
# other ways to manage them are described in its documentation.
passwords=/config/webauth-htpasswd
if is-bool-val-true "${WEB_AUTHENTICATION:-0}" \
    && [ -z "${WEB_AUTHENTICATION_USERNAME:-}" ]; then
    password="${BISQ_PASSWORD:-}"
    if [ -z "$password" ] && [ ! -s "$passwords" ]; then
        password="$(head -c 12 /dev/urandom | base64)"
        echo "generated password for user '$user': $password"
    fi
    if [ -n "$password" ]; then
        [ -f "$passwords" ] || touch "$passwords"
        chmod 600 "$passwords"
        echo "$password" | htpasswd -i "$passwords" "$user"
    fi
fi
