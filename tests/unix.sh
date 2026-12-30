#!/bin/sh
#
# End-to-end test of install_zapret.sh on a real Linux (systemd) or macOS machine.
# It installs and removes zapret and edits /etc/hosts, so run it only on a throwaway machine.
#
# Usage: sh tests/unix.sh 1|2

FLAVOR="${1:-1}"
TESTS="$(cd "$(dirname "$0")" && pwd)"
INSTALLER="$TESTS/../install_zapret.sh"
OS="$(uname -s)"
FAILED=0

if [ "$FLAVOR" = 2 ]; then
    PROJECT=zapret2; DAEMON=nfqws2
else
    PROJECT=zapret; DAEMON=nfqws
fi
[ "$OS" = Darwin ] && DAEMON=tpws
DIR="/opt/$PROJECT"

# check "name" command...
check() {
    _name="$1"; shift
    if "$@" >/dev/null 2>&1; then
        echo "PASS $_name"
    else
        echo "FAIL $_name"; FAILED=$((FAILED + 1))
    fi
}
not() { ! "$@"; }
answer() { expect "$TESTS/unix.exp" "$FLAVOR" "$@"; }

firewall_active() {
    if [ "$OS" = Darwin ]; then
        sudo pfctl -a zapret-v4 -s nat 2>/dev/null | grep -q 'port = 81'
    else
        sudo nft list table inet "$PROJECT" | grep -q 81
    fi
}
autostart_enabled() {
    if [ "$OS" = Darwin ]; then
        [ -e "/Library/LaunchDaemons/$PROJECT.plist" ]
    else
        systemctl is-enabled --quiet "$PROJECT"
    fi
}

echo "--- tampered checksums"
SHIM="$(mktemp -d)"
cat >"$SHIM/curl" <<EOF
#!/bin/sh
"$(command -v curl)" "\$@" || exit
case "\$*" in *sha256sum.txt*) sed 's/^..../0000/' sha256sum.txt >s && mv s sha256sum.txt ;; esac
EOF
chmod +x "$SHIM/curl"
OUT="$(sudo env PATH="$SHIM:$PATH" sh "$INSTALLER" --flavor "$FLAVOR" --no-blockcheck </dev/null 2>&1)"
CODE=$?
echo "$OUT" | tail -n 1
check "tampered download is rejected" [ "$CODE" -ne 0 ]
check "the reason is the checksum" sh -c 'echo "$1" | grep -q "failed verification"' _ "$OUT"
check "nothing is installed" [ ! -e "$DIR" ]
rm -rf "$SHIM"

echo "--- fresh install"
answer sh "$INSTALLER" --no-blockcheck
check "fresh install succeeds" [ $? -eq 0 ]
check "files are in $DIR" [ -f "$DIR/config" ]
check "autostart is enabled" autostart_enabled

echo "--- update without the GitHub API, keeping the configuration"
# The strategy only touches port 81, so the machine keeps its connection.
if [ "$FLAVOR" = 2 ]; then
    OPTIONS='NFQWS2_ENABLE=1
NFQWS2_PORTS_TCP=81
NFQWS2_PORTS_UDP=
NFQWS2_OPT="--filter-tcp=81 --payload=tls_client_hello --lua-desync=fake:blob=fake_default_tls:ip_ttl=1"'
elif [ "$OS" = Darwin ]; then
    OPTIONS='TPWS_ENABLE=1
TPWS_PORTS=81
TPWS_OPT="--filter-tcp=81 --split-pos=1"'
else
    OPTIONS='NFQWS_ENABLE=1
NFQWS_PORTS_TCP=81
NFQWS_PORTS_UDP=
NFQWS_OPT="--filter-tcp=81 --dpi-desync=fake --dpi-desync-ttl=1"'
fi
echo "$OPTIONS" | sudo tee -a "$DIR/config" >/dev/null
echo "user.example" | sudo tee "$DIR/ipset/zapret-hosts-user.txt" >/dev/null
sudo cp /etc/hosts /etc/hosts.zapret-test
echo "127.0.0.1 api.github.com" | sudo tee -a /etc/hosts >/dev/null
answer sh "$INSTALLER" --no-blockcheck
check "update succeeds" [ $? -eq 0 ]
sudo mv /etc/hosts.zapret-test /etc/hosts
check "configuration is kept" grep -q -- '--filter-tcp=81' "$DIR/config"
check "user list is kept" grep -q user.example "$DIR/ipset/zapret-hosts-user.txt"
sleep 3
check "$DAEMON is running" pgrep -x "$DAEMON"
check "firewall rules are active" firewall_active
if [ "$FAILED" -gt 0 ]; then
    if [ "$OS" = Darwin ]; then sudo pfctl -s Anchors -v; sudo pfctl -a zapret-v4 -s nat
    else systemctl status --no-pager "$PROJECT"; sudo nft list ruleset | head -n 60; fi
fi

echo "--- uninstall"
answer sudo "$DIR/uninstall_easy.sh"
check "uninstall succeeds" [ $? -eq 0 ]
check "autostart is removed" not autostart_enabled
check "$DAEMON is stopped" not pgrep -x "$DAEMON"
check "firewall rules are removed" not firewall_active
sudo rm -rf "$DIR"
if [ "$OS" = Darwin ]; then TMP="${TMPDIR:-/tmp}"; else TMP=/tmp; fi
check "no temporary files are left" sh -c '! sudo ls "$1" /tmp | grep -q zapret-installer' _ "$TMP"

echo
echo "Failed checks: $FAILED"
[ "$FAILED" -eq 0 ]
