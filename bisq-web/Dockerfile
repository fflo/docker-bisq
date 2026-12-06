# Bisq on Docker, web variant: Bisq alone in a browser tab, on
# jlesage/baseimage-gui (Xvnc, openbox, noVNC, nginx) with Ubuntu 24.04.
#
# Build from the repository root (Bisq only exists for amd64):
#   docker build --platform linux/amd64 -f bisq-web/Dockerfile -t bisq-web .
#
# Run, then open https://localhost:5800 and log in:
#   docker run -d --name bisq-web --stop-timeout 70 -p 5800:5800 \
#       -v bisq-on-docker-data:/bisq bisq-web
#
#   BISQ_USER             login name (default: bisq)
#   BISQ_PASSWORD         its password (default: generated and shown in the
#                         log under "Bisq web login")
#   BISQ_USE_TOR_SANDBOX  auto, true or false: whether Bisq runs Tor in its
#                         sandbox, see common/bisq-options.sh (default: auto)
#   BISQ_FRAME_RATE       frames per second of Bisq's user interface, 1 to 60
#                         (default: 20; Bisq's own rate is 60)
#   TZ                    time zone (default: UTC)
# and the variables of the base image, see
# https://github.com/jlesage/docker-baseimage-gui#environment-variables
FROM jlesage/baseimage-gui:ubuntu-24.04-v4

ARG BISQ_VERSION=1.10.12
# Fingerprint of the key the release is signed with (Alejandro García).
ARG BISQ_PGP_KEY=B493319106CC3D1F252E19CBF806F422E222AA02
# Empty: download from the Bisq releases on GitHub.
ARG BISQ_RELEASE_URL=

# Bisq, see bisq-web/install.sh
RUN --mount=type=bind,source=common/install-bisq.sh,target=/tmp/bisq/install-bisq.sh \
    --mount=type=bind,source=bisq-web/install.sh,target=/tmp/bisq/install.sh \
    sh /tmp/bisq/install.sh

COPY --chmod=755 common/bisq-options.sh /usr/local/bin/bisq-options
COPY --chmod=755 common/start-bisq.sh /usr/local/bin/start-bisq
COPY --chmod=755 common/fit-window.sh /usr/local/bin/bisq-fit-window
COPY --chmod=755 bisq-web/startapp.sh /startapp.sh
COPY --chmod=755 bisq-web/cont-init.sh /etc/cont-init.d/05-bisq.sh
# Only Bisq's main window is shown maximized and without a title bar, not
# its dialogs.
COPY --chmod=644 bisq-web/main-window-selection.xml /etc/openbox/main-window-selection.xml

# Give Bisq up to 60 seconds to shut down when the container stops.
RUN set-cont-env APP_NAME "Bisq" \
    && set-cont-env APP_VERSION "$BISQ_VERSION" \
    && set-cont-env SERVICES_GRACETIME 60000

# Defaults: Bisq is started again when it exits; the browser has to use HTTPS
# and log in; the VNC port is not reachable from outside the container.
ENV KEEP_APP_RUNNING=1 \
    SECURE_CONNECTION=1 \
    WEB_AUTHENTICATION=1 \
    VNC_LOCALHOST_ONLY=1

VOLUME /bisq
