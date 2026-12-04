#!/bin/sh
# Starts Bisq with the options that bisq-options.sh wrote when the container
# started, one per line, after any options given here.

options=/etc/bisq-on-docker/options

if [ -r "$options" ]; then
    while IFS= read -r option; do
        [ -n "$option" ] && set -- "$@" "$option"
    done < "$options"
fi

exec /opt/bisq/bin/Bisq "$@"
