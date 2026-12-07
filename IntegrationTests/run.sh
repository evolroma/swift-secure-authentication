
#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMP_DIR="$(mktemp -d)"
SERVER_PID=""

cleanup() {
    if [[ -n "$SERVER_PID" ]]; then
        kill "$SERVER_PID" 2>/dev/null || true
        wait "$SERVER_PID" 2>/dev/null || true
    fi

    rm -rf "$TEMP_DIR"
}

trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

echo "Generating temporary TLS certificate..."

openssl req -x509 -newkey rsa:2048 \
    -sha256 -days 1 -nodes \
    -keyout "$TEMP_DIR/key.pem" \
    -out "$TEMP_DIR/cert.pem" \
    -subj "/CN=localhost" \
    -addext "subjectAltName=DNS:localhost,IP:127.0.0.1" \
    -addext "extendedKeyUsage=serverAuth" \
    -addext "keyUsage=digitalSignature,keyEncipherment" \
    -addext "basicConstraints=critical,CA:FALSE"

openssl x509 \
    -in "$TEMP_DIR/cert.pem" \
    -outform DER \
    -out "$TEMP_DIR/cert.der"

echo "Starting local HTTPS server..."

(
    cd "$TEMP_DIR"
    exec python3 "$SCRIPT_DIR/server.py"
) > "$TEMP_DIR/server.log" 2>&1 &

SERVER_PID=$!

READY=0

for attempt in {1..50}; do
    if ! kill -0 "$SERVER_PID" 2>/dev/null; then
        echo "FAIL: HTTPS server stopped unexpectedly."
        cat "$TEMP_DIR/server.log"
        exit 1
    fi

    if grep -q "HTTPS test server running" "$TEMP_DIR/server.log"; then
        READY=1
        break
    fi

    sleep 0.2
done

if [[ "$READY" -ne 1 ]]; then
    echo "FAIL: HTTPS server did not start."
    cat "$TEMP_DIR/server.log"
    exit 1
fi

echo "Running Swift integration tests..."

if ! swift run \
    --package-path "$SCRIPT_DIR/RedirectIntegration" \
    RedirectIntegration "$TEMP_DIR/cert.der"; then

    cat "$TEMP_DIR/server.log"
    exit 1
fi

echo
echo "Inspecting HTTPS server logs..."

cat "$TEMP_DIR/server.log"

if ! grep -q '"POST /redirect HTTP/' "$TEMP_DIR/server.log"; then
    echo "FAIL: Initial POST request was not observed."
    exit 1
fi

if grep -q '"[A-Z][A-Z]* /destination HTTP/' "$TEMP_DIR/server.log"; then
    echo "FAIL: POST request was forwarded."
    exit 1
fi

echo
echo "PASS: Initial POST request reached the server."
echo "PASS: Redirected POST request was not forwarded."
echo "SUCCESS: All integration tests passed."
