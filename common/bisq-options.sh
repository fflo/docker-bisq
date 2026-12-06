#!/bin/sh
# Runs as root when the container starts: turns the container's environment
# into the options that start-bisq passes to Bisq. Arguments of this script
# are passed on as further options.
#
#   BISQ_USE_TOR_SANDBOX  auto:  Bisq runs Tor in its sandbox where this host
#                                can provide the sandbox, and without it where
#                                the host cannot (default)
#                         true:  Bisq runs Tor in its sandbox; where the host
#                                cannot provide it, Bisq does not start Tor
#                         false: Bisq runs Tor without its sandbox
set -eu

options=/etc/bisq-on-docker/options
# Bisq's sandbox program and its policy, taken from Bisq's package when the
# image was built.
probe=/usr/local/lib/bisq-on-docker/sandy

log() {
    echo "bisq-on-docker: $*"
}

# Asks Bisq's sandbox program, as Bisq does before it starts Tor, whether this
# host can run a program under the policy of Bisq's Tor sandbox. The answer is
# about the kernel of the host and how the container was started, so it is the
# same for every unprivileged user: the check runs as "nobody".
# Prints one line: "yes <level>", "no <reason>" or "unknown <reason>".
probe_tor_sandbox() {
    if [ ! -x "$probe/linux_x86_64/sandy" ] || [ ! -r "$probe/policy/linux.toml" ]; then
        echo "unknown this image has no copy of Bisq's sandbox program"
        return
    fi
    if ! command -v setpriv > /dev/null; then
        echo "unknown setpriv is missing"
        return
    fi
    work="$(mktemp -d)"
    mkdir "$work/data"
    chown -R 65534:65534 "$work"
    # The values Bisq fills in for a start; for the check any valid ones do.
    sed -e "s#@read@#[\"$work\"]#" \
        -e 's#@read_exec@#[]#' \
        -e "s#@data@#\"$work/data\"#" \
        -e 's#@egress_port@#39001#' \
        -e 's#@control_listen@#"127.0.0.1:39002"#' \
        -e 's#@control_port@#39003#' \
        -e 's#@socks_listen@#"127.0.0.1:39004"#' \
        -e 's#@socks_port@#39005#' \
        -e 's#@forward@#[]#' \
        -e 's#@environment@#{}#' \
        "$probe/policy/linux.toml" > "$work/policy.toml"
    status=0
    setpriv --reuid=65534 --regid=65534 --clear-groups \
        "$probe/linux_x86_64/sandy" check --json --policy "$work/policy.toml" /usr/bin/true \
        > "$work/result.json" 2> /dev/null || status=$?
    case "$status" in
        0)
            level="$(sed -n 's/.*"selected":"\([^"]*\)".*/\1/p' "$work/result.json" | head -n 1)"
            echo "yes ${level:-unnamed}"
            ;;
        1)
            # every level lists what it misses; the last level asks for least
            reason="$(grep -o '"reason":"[^"]*"' "$work/result.json" | tail -n 1 | cut -d '"' -f 4 | cut -c 1-240)"
            echo "no ${reason:-the check gave no reason}"
            ;;
        *)
            echo "unknown the check ended with status $status"
            ;;
    esac
    rm -rf "$work"
}

mkdir -p "$(dirname "$options")"
: > "$options"
chmod 644 "$options"

for option in "$@"; do
    echo "$option" >> "$options"
done

setting="${BISQ_USE_TOR_SANDBOX:-auto}"
case "$setting" in
    auto | Auto | AUTO | true | True | TRUE | yes | on | 1 | false | False | FALSE | no | off | 0) ;;
    *)
        log "ignoring BISQ_USE_TOR_SANDBOX=$setting, expected auto, true or false" >&2
        setting=auto
        ;;
esac

case "$setting" in
    true | True | TRUE | yes | on | 1)
        echo "--useTorSandbox=true" >> "$options"
        log "Tor sandbox: on (BISQ_USE_TOR_SANDBOX=$setting)"
        ;;
    false | False | FALSE | no | off | 0)
        echo "--useTorSandbox=false" >> "$options"
        log "Tor sandbox: off (BISQ_USE_TOR_SANDBOX=$setting). Tor runs with all rights of the Bisq user."
        ;;
    *)
        answer="$(probe_tor_sandbox)"
        case "$answer" in
            yes\ *)
                log "Tor sandbox: on, this host can provide it (level: ${answer#yes })"
                ;;
            no\ *)
                echo "--useTorSandbox=false" >> "$options"
                log "Tor sandbox: OFF, this host cannot provide it: ${answer#no }"
                log "Tor runs with all rights of the Bisq user, as in Bisq before 1.10.11."
                log "BISQ_USE_TOR_SANDBOX=true keeps the sandbox on; Bisq then does not start Tor on this host."
                ;;
            *)
                log "Tor sandbox: on. Whether this host can provide it could not be checked (${answer#unknown })."
                ;;
        esac
        ;;
esac
