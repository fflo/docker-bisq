# Bisq on Docker, slim RDP variant: xrdp, a window manager and Bisq on
# Ubuntu 24.04, without a desktop environment and without audio.
#
# Build from the repository root (Bisq only exists for amd64):
#   docker build --platform linux/amd64 -f bisq-rdp/Dockerfile -t bisq-rdp .
#
# Run it like the previous image (BISQ_USER, BISQ_PASSWORD,
# BISQ_USE_TOR_SANDBOX, TZ, port 3389, data in /bisq):
#   docker run -d --name bisq-rdp --stop-timeout 60 -p 3389:3389 \
#       -v bisq-on-docker-data:/bisq bisq-rdp
FROM ubuntu:24.04

ARG BISQ_VERSION=1.10.12
# Fingerprint of the key the release is signed with (Alejandro García).
ARG BISQ_PGP_KEY=B493319106CC3D1F252E19CBF806F422E222AA02
# Empty: download from the Bisq releases on GitHub.
ARG BISQ_RELEASE_URL=

# RDP server and window manager
RUN export DEBIAN_FRONTEND=noninteractive \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
        openbox \
        openssl \
        tini \
        tzdata \
        wmctrl \
        xauth \
        xorgxrdp \
        xrdp \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* \
    # Keys created during installation would be the same in every container;
    # entrypoint.sh creates new ones when a container starts.
    && rm -f /etc/xrdp/rsakeys.ini /etc/xrdp/cert.pem /etc/xrdp/key.pem \
        /etc/ssl/private/ssl-cert-snakeoil.key /etc/ssl/certs/ssl-cert-snakeoil.pem \
    # The first user created gets UID 1000, as in the previous image.
    && if id ubuntu >/dev/null 2>&1; then userdel -r ubuntu; fi

# Bisq; libgtk is needed by its bundled Java runtime to open a window.
RUN --mount=type=bind,source=common/install-bisq.sh,target=/tmp/install-bisq.sh \
    BISQ_RUNTIME_PACKAGES="libgtk-3-0t64" sh /tmp/install-bisq.sh

# xrdp: offer only the Xorg session.
# openbox: show Bisq's main window without a title bar (startwm.sh maximizes
# it), and no menu on the background.
RUN awk '/^\[/ { skip = ($0 == "[Xvnc]" || $0 == "[vnc-any]" || $0 == "[neutrinordp-any]") } !skip' \
        /etc/xrdp/xrdp.ini > /etc/xrdp/xrdp.ini.new \
    && mv /etc/xrdp/xrdp.ini.new /etc/xrdp/xrdp.ini \
    && grep -q '^\[Xorg\]' /etc/xrdp/xrdp.ini \
    && sed -i 's#^</applications>#<application class="bisq.desktop.app.BisqApp" title="Bisq"><decor>no</decor></application>\n&#' \
        /etc/xdg/openbox/rc.xml \
    && grep -q 'bisq.desktop.app.BisqApp' /etc/xdg/openbox/rc.xml \
    && printf '%s\n' '<?xml version="1.0" encoding="UTF-8"?>' \
        '<openbox_menu xmlns="http://openbox.org/3.4/menu"><menu id="root-menu" label="Bisq"/></openbox_menu>' \
        > /etc/xdg/openbox/menu.xml

COPY --chmod=755 common/bisq-options.sh /usr/local/bin/bisq-options
COPY --chmod=755 common/start-bisq.sh /usr/local/bin/start-bisq
COPY --chmod=755 common/fit-window.sh /usr/local/bin/bisq-fit-window
COPY --chmod=755 bisq-rdp/startwm.sh /etc/xrdp/startwm.sh
COPY --chmod=755 bisq-rdp/entrypoint.sh /usr/local/bin/entrypoint.sh

EXPOSE 3389
VOLUME /bisq
ENTRYPOINT ["tini", "--", "/usr/local/bin/entrypoint.sh"]
