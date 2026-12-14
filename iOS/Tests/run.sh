set -eu
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
swiftc Domain.swift Tests/main.swift -o "$tmp/check"
"$tmp/check"
