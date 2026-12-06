# Build from the repository root:
#   docker build --platform linux/amd64 \
#       --build-context wallpaper=bisq-app/wallpaper bisq-app/1.10.12
FROM fflo/bisq-on-docker:base

WORKDIR /opt

ARG BISQ_VERSION=1.10.12
# Fingerprint of the key the release is signed with (Alejandro García).
# Other Bisq release signing keys:
#   Henrik Jannsen       B8A5D214ADFAA387A14C8BCF02AA2BAE387C8307
#   Christoph Atteneder  CB36D7D2EBB2E35D9B75500BCD5DC1C529CDFD3B
ARG BISQ_PGP_KEY=B493319106CC3D1F252E19CBF806F422E222AA02
ARG BISQ_RELEASE_URL=https://github.com/bisq-network/bisq/releases/download/v$BISQ_VERSION

# workaround bugfix: xdg-desktop-menu: no writable system menu directory found
RUN mkdir -p /usr/share/desktop-directories/

# update default wallpaper
# The picture and its credit are in bisq-app/wallpaper, which is passed to the
# build as the additional build context "wallpaper".
# The directory is created first: COPY --chmod would give it the file's mode,
# and the desktop user could then not open the picture.
RUN mkdir -p /usr/share/backgrounds/unsplash
COPY --from=wallpaper --chmod=644 dmytro-demidko-eBWzFKahEaU-unsplash.jpg /usr/share/backgrounds/unsplash/background.jpg
RUN if [ -f /usr/share/glib-2.0/schemas/20_mate-ubuntu.gschema.override ]; then \
           sed -i.bak s#"/usr/share/backgrounds/ubuntu-mate-common/Green-Wall-Logo.png"#"/usr/share/backgrounds/unsplash/background.jpg"#g /usr/share/glib-2.0/schemas/20_mate-ubuntu.gschema.override /usr/share/glib-2.0/schemas/30_ubuntu-mate.gschema.override \
               && rm /usr/share/glib-2.0/schemas/20_mate-ubuntu.gschema.override.bak /usr/share/glib-2.0/schemas/30_ubuntu-mate.gschema.override.bak \
               && glib-compile-schemas /usr/share/glib-2.0/schemas/ ; \
       fi

# install bisq
#
# Bisq only publishes an x86_64 Linux package, so this image can only be built
# for linux/amd64. Any failure (download, signature, dependencies) fails the
# build.
#
# The signing key comes from the release itself; what is trusted is the
# fingerprint pinned in BISQ_PGP_KEY, which the signature has to match.
# apt-get installs the package together with its dependencies.
RUN set -eu; \
    arch="$(dpkg --print-architecture)"; \
    if [ "$arch" != amd64 ]; then \
        echo "ERROR: Bisq $BISQ_VERSION has no Linux package for $arch. Build with --platform linux/amd64." >&2; \
        exit 1; \
    fi; \
    deb="Bisq-64bit-$BISQ_VERSION.deb"; \
    key="$(printf %s "$BISQ_PGP_KEY" | tail -c 8).asc"; \
    tmp="$(mktemp -d)"; \
    export GNUPGHOME="$tmp/gnupg"; \
    mkdir -m 700 "$GNUPGHOME"; \
    cd "$tmp"; \
    for file in "$deb" "$deb.asc" "$key"; do \
        wget -qO "$file" "$BISQ_RELEASE_URL/$file"; \
    done; \
    gpg --batch --import "$key"; \
    gpg --batch --status-fd 3 --verify "$deb.asc" "$deb" 3> gpg.status; \
    grep -q "^\[GNUPG:\] VALIDSIG .* $BISQ_PGP_KEY\$" gpg.status; \
    apt-get update; \
    apt-get install -y --no-install-recommends "./$deb" unzip; \
    cd /; \
    rm -rf "$tmp" /var/lib/apt/lists/*

# A copy of Bisq's sandbox program and of its policy for Tor, from the package
# just installed. /root/startup.sh asks it when the container starts whether
# the host can provide the sandbox. Without the copy that question stays open
# and the sandbox stays on.
RUN set -eu; \
    probe=/usr/local/lib/bisq-on-docker; \
    mkdir -p "$probe"; \
    for jar in /opt/bisq/lib/app/tor-*.jar; do \
        if unzip -l "$jar" sandy/linux_x86_64/sandy > /dev/null 2>&1; then \
            unzip -o -q "$jar" sandy/linux_x86_64/sandy sandy/policy/linux.toml sandy/SHA256SUMS -d "$probe"; \
        fi; \
    done; \
    if (cd "$probe/sandy" 2> /dev/null && sha256sum --check --quiet SHA256SUMS); then \
        chmod 755 "$probe/sandy/linux_x86_64/sandy"; \
    else \
        echo "NOTICE: no sandbox program found in Bisq $BISQ_VERSION, BISQ_USE_TOR_SANDBOX=auto cannot check the host."; \
        rm -rf "$probe/sandy"; \
    fi

# Bisq is started through start-bisq, also from the menu. It adds the options
# that /root/startup.sh derives from the environment (BISQ_USE_TOR_SANDBOX);
# the base image runs that script when the container starts.
COPY --chmod=755 start-bisq.sh /usr/local/bin/start-bisq
COPY --chmod=755 bisq-options.sh /root/startup.sh
RUN for file in /opt/bisq/lib/bisq-Bisq.desktop /usr/share/applications/bisq-Bisq.desktop; do \
        if [ -f "$file" ]; then \
            sed -i 's#^Exec=.*#Exec=/usr/local/bin/start-bisq#' "$file"; \
        fi; \
    done

# enable Bisq autostart
COPY bisq.desktop /etc/xdg/autostart/bisq.desktop
