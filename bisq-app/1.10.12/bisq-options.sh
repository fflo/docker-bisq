#!/bin/sh
# Runs as root when the container starts: turns the container's environment
# into the options that start-bisq passes to Bisq. Arguments of this script
# are passed on as further options.
#
#   BISQ_USE_TOR_SANDBOX  false: Bisq runs Tor without its sandbox
#                         true:  Bisq runs Tor in its sandbox
#                         unset: Bisq decides, which means in the sandbox
set -eu

options=/etc/bisq-on-docker/options

mkdir -p "$(dirname "$options")"
: > "$options"
chmod 644 "$options"

for option in "$@"; do
    echo "$option" >> "$options"
done

case "${BISQ_USE_TOR_SANDBOX:-}" in
    '') ;;
    true | True | TRUE | yes | on | 1)
        echo "--useTorSandbox=true" >> "$options"
        ;;
    false | False | FALSE | no | off | 0)
        echo "--useTorSandbox=false" >> "$options"
        echo "bisq-on-docker: BISQ_USE_TOR_SANDBOX=$BISQ_USE_TOR_SANDBOX: Tor runs without Bisq's sandbox"
        ;;
    *)
        echo "bisq-on-docker: ignoring BISQ_USE_TOR_SANDBOX=$BISQ_USE_TOR_SANDBOX, expected true or false" >&2
        ;;
esac
