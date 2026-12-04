#!/bin/sh
# Session that xrdp starts after a login: a window manager and Bisq, no
# desktop. The session keeps running when the RDP client disconnects.
#
# Bisq is started again whenever it exits, so that it keeps running for as
# long as the container does. Stopping the container ends the loop.

export LANG="${LANG:-C.UTF-8}"
XDG_RUNTIME_DIR="/run/user/$(id -u)"
export XDG_RUNTIME_DIR
# no accessibility bus in this session
export NO_AT_BRIDGE=1
# No OpenGL either: there is no graphics card, and GTK would otherwise load a
# software OpenGL driver when Bisq opens the display.
export GDK_GL=disable

openbox &

# Keep Bisq's main window maximized. Bisq does not allow its window to be
# resized while one of its dialogs is open, so only ask when it is the only
# window.
while sleep 2; do
    if [ "$(wmctrl -l | wc -l)" = 1 ]; then
        wmctrl -F -r Bisq -b add,maximized_vert,maximized_horz
    fi
done 2>/dev/null &

# Bisq writes its log to bisq.log in its data directory; only errors go to
# the container log.
while [ ! -e /run/bisq-on-docker.stopping ]; do
    /usr/local/bin/start-bisq > /dev/null
    sleep 3
done
