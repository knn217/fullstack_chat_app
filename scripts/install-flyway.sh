#!/usr/bin/env bash
set -Eeuo pipefail

VERSION="13.6.0"
# sha256 of the linux-x64 tarball for $VERSION (update together with VERSION)
FLYWAY_SHA256="d00272acdebdba621ea6ffa9846ee242ddf51470437a7cf8bd4802531f85dd10"
: "${FLYWAY_SHA256:?pin FLYWAY_SHA256 in this script}"
INSTALL_DIR="/opt/flyway/$VERSION"
BIN_LINK="/usr/local/bin/flyway"

# Skip if already installed
if command -v flyway >/dev/null 2>&1; then
    echo "Flyway is already installed: $(flyway -v)"
    exit 0
fi

# Download and extract if necessary
if [[ ! -x "$INSTALL_DIR/flyway" ]]; then
    echo "Installing Flyway $VERSION..."

    TMP_DIR="$(mktemp -d)"
    trap 'rm -rf "$TMP_DIR"' EXIT

    TARBALL="$TMP_DIR/flyway.tar.gz"
    wget -q -O "$TARBALL" \
        "https://download.red-gate.com/maven/release/com/redgate/flyway/flyway-commandline/$VERSION/flyway-commandline-$VERSION-linux-x64.tar.gz"
    echo "$FLYWAY_SHA256  $TARBALL" | sha256sum -c -
    tar -xz -f "$TARBALL" -C "$TMP_DIR"

    sudo mkdir -p "$(dirname "$INSTALL_DIR")"
    sudo mv "$TMP_DIR/flyway-$VERSION" "$INSTALL_DIR"
fi

# Register executable globally
sudo ln -sf "$INSTALL_DIR/flyway" "$BIN_LINK"

echo "Flyway installed: $(flyway -v)"