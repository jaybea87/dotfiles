#!/bin/bash
set -eu

# Source shared library
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/lib.sh"

CERT_FILE="${ZSCALER_CERT:-$HOME/ZscalerRootCA.crt}"
CERT_ALIAS="zscalerCA"
STOREPASS="changeit"

import_cert() {
    local java_home="$1"
    local keytool="$java_home/bin/keytool"
    local name
    name=$(basename "$(dirname "$(dirname "$java_home")")" | sed 's/\.jdk$//')

    if [[ ! -x "$keytool" ]]; then
        log_warning "No keytool found for $name, skipping..."
        return 0
    fi

    if "$keytool" -list -cacerts -storepass "$STOREPASS" -alias "$CERT_ALIAS" &>/dev/null; then
        log_info "Zscaler cert already trusted by $name"
        return 0
    fi

    log "Importing Zscaler cert into $name"
    if sudo "$keytool" -importcert -trustcacerts -cacerts -storepass "$STOREPASS" \
        -noprompt -alias "$CERT_ALIAS" -file "$CERT_FILE"; then
        log "Zscaler cert imported into $name"
    else
        log_error "Failed to import Zscaler cert into $name"
        return 1
    fi
}

main() {
    if ! is_macos; then
        log_info "Skipping Zscaler cert setup - macOS not detected"
        exit 0
    fi

    if [[ ! -f "$CERT_FILE" ]]; then
        log_warning "Zscaler cert not found at $CERT_FILE, skipping..."
        exit 0
    fi

    local java_home
    local failed=0
    for java_home in /Library/Java/JavaVirtualMachines/*.jdk/Contents/Home; do
        [[ -d "$java_home" ]] || continue
        import_cert "$java_home" || failed=1
    done

    if [[ $failed -ne 0 ]]; then
        log_error "Zscaler cert import failed for one or more JDKs"
        exit 1
    fi

    log "Zscaler cert setup completed"
}

main "$@"
