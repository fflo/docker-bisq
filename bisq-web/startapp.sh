#!/bin/sh
# Started by the base image as the unprivileged application user, and again
# whenever Bisq exits (KEEP_APP_RUNNING=1).

# Bisq's main window fills the screen. $$ is Bisq's process once the exec
# below has happened; the helper ends with it.
/usr/local/bin/bisq-fit-window $$ &

# Bisq writes its log to bisq.log in its data directory; only errors go to
# the container log.
exec /usr/local/bin/start-bisq > /dev/null
