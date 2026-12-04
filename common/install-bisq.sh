#!/bin/sh
# Downloads a Bisq release, checks its signature and installs it.
# Used by the Dockerfiles in bisq-rdp/ and bisq-web/.
#
# Environment:
#   BISQ_VERSION      release to install, e.g. 1.10.12
#   BISQ_PGP_KEY      fingerprint of the key the release has to be signed with
#   BISQ_RELEASE_URL  where the release files are (default: GitHub)
#
# The signing key is downloaded from the release itself; what is trusted is
# the fingerprint in BISQ_PGP_KEY, which the signature has to match.
set -eu

: "${BISQ_VERSION:?}" "${BISQ_PGP_KEY:?}"
url="${BISQ_RELEASE_URL:-https://github.com/bisq-network/bisq/releases/download/v$BISQ_VERSION}"

arch="$(dpkg --print-architecture)"
if [ "$arch" != amd64 ]; then
    echo "ERROR: Bisq has no Linux package for $arch. Build with --platform linux/amd64." >&2
    exit 1
fi

export DEBIAN_FRONTEND=noninteractive
apt-get update

# Tools that are only needed here are removed again at the end.
tools=""
for tool in wget gpg gpgv; do
    command -v "$tool" >/dev/null || tools="$tools $tool"
done
# shellcheck disable=SC2086
apt-get install -y --no-install-recommends ca-certificates $tools

deb="Bisq-64bit-$BISQ_VERSION.deb"
key="$(printf %s "$BISQ_PGP_KEY" | tail -c 8).asc"
tmp="$(mktemp -d)"
export GNUPGHOME="$tmp/gnupg"
mkdir -m 700 "$GNUPGHOME"
cd "$tmp"
for file in "$deb" "$deb.asc" "$key"; do
    wget -qO "$file" "$url/$file"
done
gpg --batch --dearmor < "$key" > key.gpg
gpgv --keyring "$tmp/key.gpg" --status-fd 3 "$deb.asc" "$deb" 3> gpg.status
if ! grep -q "^\[GNUPG:\] VALIDSIG .* $BISQ_PGP_KEY\$" gpg.status; then
    echo "ERROR: $deb is not signed with the key $BISQ_PGP_KEY." >&2
    exit 1
fi

# The package's post-install script needs these directories.
mkdir -p /usr/share/applications /usr/share/desktop-directories

# Bisq's package does not declare everything its bundled Java runtime needs
# to open a window; BISQ_RUNTIME_PACKAGES is that list.
# shellcheck disable=SC2086
apt-get install -y --no-install-recommends "./$deb" ${BISQ_RUNTIME_PACKAGES:-}

# A container has no graphics card. Bisq's user interface (JavaFX) would still
# try OpenGL first, which then runs in software or fails with a long error
# message: let it draw with its own software renderer right away.
cfg=/opt/bisq/lib/app/Bisq.cfg
sed -i '/^\[JavaOptions\]$/a java-options=-Dprism.order=sw' "$cfg"
if ! grep -qx 'java-options=-Dprism.order=sw' "$cfg"; then
    echo "ERROR: could not set the software renderer in $cfg." >&2
    exit 1
fi

cd /
rm -rf "$tmp"
if [ -n "$tools" ]; then
    # shellcheck disable=SC2086
    apt-get purge -y --auto-remove $tools
fi
apt-get clean
rm -rf /var/lib/apt/lists/*
