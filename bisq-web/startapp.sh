#!/bin/sh
# Started by the base image as the unprivileged application user, and again
# whenever Bisq exits (KEEP_APP_RUNNING=1).

# Same place as in the RDP images, so that one volume works with all of them.
data="/bisq/${BISQ_USER:-bisq}"

# Keep Bisq's main window maximized. Bisq does not allow its window to be
# resized while one of its dialogs is open, so only ask when it is the only
# window. $$ is Bisq's process once the exec below has happened; the loop
# ends with it.
while sleep 2 && kill -0 $$; do
    if [ "$(wmctrl -l | wc -l)" = 1 ]; then
        wmctrl -F -r Bisq -b add,maximized_vert,maximized_horz
    fi
done > /dev/null 2>&1 &

# Bisq writes its log to bisq.log in its data directory; only errors go to
# the container log.
exec /opt/bisq/bin/Bisq --appDataDir="$data" > /dev/null
