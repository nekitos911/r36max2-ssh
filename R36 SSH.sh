#!/bin/sh
set -eu
umask 077
cd "$(dirname "$0")/r36ssh"
exec >session.log 2>&1
echo "R36 SSH - temporary session"
test "$(uname -m)" = aarch64 || { echo "ARM64 required"; exit 1; }
ipaddr=$(ip -4 route get 1.1.1.1 | awk '{for(i=1;i<NF;i++) if($i=="src") print $(i+1)}')
case "$ipaddr" in
    192.168.*|10.*|172.1[6-9].*|172.2[0-9].*|172.3[01].*) ;;
    *) echo "Connect to private Wi-Fi first"; exit 1 ;;
esac
run=$(mktemp -d /run/r36ssh.XXXXXX)
cleanup() {
    if [ -n "${server:-}" ]; then kill "$server" 2>/dev/null || true; fi
    if [ -n "${timer:-}" ]; then kill "$timer" 2>/dev/null || true; fi
    rm -f "$run/authorized_keys" "$run/dropbearmulti" "$run/host" "$run/pid"
    rmdir "$run" || true
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
cp dropbearmulti authorized_keys "$run/"
chmod 700 "$run/dropbearmulti"
chmod 600 "$run/authorized_keys"
"$run/dropbearmulti" dropbearkey -t ed25519 -f "$run/host"
echo "Listening on $ipaddr:2222 for up to 15 minutes"
"$run/dropbearmulti" dropbear -F -E -s -j -k -D "$run" -P "$run/pid" -r "$run/host" -p "$ipaddr:2222" &
server=$!
(sleep 900; kill "$server" 2>/dev/null || true) &
timer=$!
wait "$server"
