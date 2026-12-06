#!/bin/sh
# Keeps Bisq's main window at the size of the screen.
#
# The window is not maximized: while one of its popups is open, Bisq (JavaFX
# on GTK) fixes the size of its main window, and the window manager then takes
# a maximized window back to its former, smaller size. A window that simply
# has the size of the screen keeps it.
#
# For the same reason the window can only be resized while it is the only one.
# During the first 30 seconds this script looks often, so that the window is
# fitted before Bisq opens its first popup; afterwards every two seconds, for
# changes of the screen size.
#
# usage: bisq-fit-window [pid]
#   pid: the script ends when this process has ended
pause=0.2
rounds=0
fitted=no
while sleep "$pause"; do
    if [ -n "${1:-}" ] && ! kill -0 "$1" 2> /dev/null; then
        exit 0
    fi
    rounds=$((rounds + 1))
    if [ "$rounds" -ge 150 ]; then
        pause=2
    fi
    [ "$(wmctrl -l | wc -l)" = 1 ] || continue
    screen="$(wmctrl -d | sed -n 's/.* DG: \([0-9]*\)x\([0-9]*\) .*/\1 \2/p' | head -n 1)"
    window="$(wmctrl -lG | awk '$NF == "Bisq" { print $5, $6 }')"
    if [ -z "$screen" ] || [ -z "$window" ]; then
        continue
    fi
    if [ "$fitted" = yes ] && [ "$screen" = "$window" ]; then
        continue
    fi
    # A maximized window has the size of the screen as well, so the state is
    # removed without looking at the size the first time.
    wmctrl -F -r Bisq -b remove,maximized_vert,maximized_horz
    wmctrl -F -r Bisq -e "0,0,0,${screen% *},${screen#* }"
    fitted=yes
    pause=2
done > /dev/null 2>&1
