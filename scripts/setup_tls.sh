#!/bin/bash

# SPDX-FileCopyrightText: Copyright (C) 2021-2026 Software Radio Systems Limited
# SPDX-FileCopyrightText: Copyright (C) 2026 OCUDU contributors
# SPDX-License-Identifier: BSD-3-Clause-Open-MPI

set -euo pipefail

CERT_DIR="${1:-/etc/netconf-tls}"
TLS_PORT="${2:-6513}"
# Client cert CN becomes the NETCONF username (cert-to-name). This name gets full access
# through NACM below. A cert with CN=root would map to sysrepo's NACM-recovery user, which
# bypasses NACM, so neither the self-signed cert nor a provisioned one should use it.
CLIENT_CN="${CLIENT_CN:-o1-admin}"
# Second client identity: CN of client-hybrid-odu.crt, the user name the ru
# profile's NACM places in the hybrid-odu group.
HYBRID_ODU_CN="${HYBRID_ODU_CN:-hybrid-odu}"

SERVER_CRT="$CERT_DIR/server.crt"
SERVER_KEY="$CERT_DIR/server.key"
CA_CRT="$CERT_DIR/ca.crt"

# Bootstrap a self-signed CA + server + client cert if the cert dir has no CA.
# Production deployments mount their own ca.crt/server.{crt,key} into $CERT_DIR;
# the presence of ca.crt is the sentinel for "operator-provisioned, do not touch".
if [ ! -e "$CA_CRT" ]; then
    echo "No CA cert in $CERT_DIR — bootstrapping self-signed CA + server + client cert ..."
    mkdir -p "$CERT_DIR"

    # CA (self-signed): 2048-bit RSA key + X.509 cert in one call.
    openssl req -x509 -newkey rsa:2048 -nodes -sha256 -days 30 \
        -keyout "$CERT_DIR/ca.key" -out "$CA_CRT" \
        -subj "/CN=ocudu-netconf-ca" >/dev/null 2>&1

    # Server: generate key + CSR (CN=ocudu-netconf, the docker-compose hostname).
    openssl req -new -newkey rsa:2048 -nodes \
        -keyout "$SERVER_KEY" -out "$CERT_DIR/server.csr" \
        -subj "/CN=ocudu-netconf" >/dev/null 2>&1

    # Server: sign the server CSR with the CA.
    openssl x509 -req -in "$CERT_DIR/server.csr" \
        -CA "$CA_CRT" -CAkey "$CERT_DIR/ca.key" -CAcreateserial \
        -out "$SERVER_CRT" -days 30 -sha256 >/dev/null 2>&1

    # Clients: generate key + CSR (CN drives the cert-to-name mapping) and sign
    # it with the CA. When connecting to the netconf server, the client
    # authenticates as the CN — the cert-to-name uses map-type=common-name to
    # derive the username, so no per-cert mapping entry is needed.
    issue_client_cert() {
        local cn="$1" base="$2"
        openssl req -new -newkey rsa:2048 -nodes \
            -keyout "$CERT_DIR/$base.key" -out "$CERT_DIR/$base.csr" \
            -subj "/CN=$cn" >/dev/null 2>&1
        openssl x509 -req -in "$CERT_DIR/$base.csr" \
            -CA "$CA_CRT" -CAkey "$CERT_DIR/ca.key" -CAcreateserial \
            -out "$CERT_DIR/$base.crt" -days 30 -sha256 >/dev/null 2>&1
    }
    issue_client_cert "$CLIENT_CN" client
    issue_client_cert "$HYBRID_ODU_CN" client-hybrid-odu

    chmod 0644 "$CERT_DIR"/*.crt
    chmod 0600 "$CERT_DIR"/*.key
fi

for f in "$SERVER_CRT" "$SERVER_KEY" "$CA_CRT"; do
    if [ ! -r "$f" ]; then
        echo "Error: required TLS file '$f' missing or unreadable." >&2
        exit 1
    fi
done

# Re-encode as DER + 64-col base64 (libyang rejects multi-object/odd-wrapped PEM,
# leaving the TLS endpoint uninstalled). x509 takes the leaf/first cert.
SERVER_CRT_B64="$(openssl x509 -in "$SERVER_CRT" -outform DER | openssl base64)"
SERVER_KEY_B64="$(openssl pkey -in "$SERVER_KEY" -outform DER | openssl base64)"
SERVER_PUB_B64="$(openssl x509 -in "$SERVER_CRT" -noout -pubkey | openssl pkey -pubin -outform DER | openssl base64)"

# The CA file may be a chain (e.g. intermediate + root); emit one bag entry per cert
CA_CERTS_XML=""
ca_idx=0
ca_pem=""
while IFS= read -r line || [ -n "$line" ]; do
    ca_pem="$ca_pem$line"$'\n'
    case "$line" in
        *"-----END CERTIFICATE-----"*)
            ca_idx=$((ca_idx + 1))
            CA_CERT_B64="$(printf '%s' "$ca_pem" | openssl x509 -outform DER | openssl base64)"
            CA_CERTS_XML="$CA_CERTS_XML
      <certificate>
        <name>netconf-tls-ca-${ca_idx}</name>
        <cert-data>${CA_CERT_B64}</cert-data>
      </certificate>"
            ca_pem=""
            ;;
    esac
done < "$CA_CRT"

TLS_XML="$(mktemp)"
trap 'rm -f "$TLS_XML"' EXIT

cat >"$TLS_XML" <<EOF
<keystore xmlns="urn:ietf:params:xml:ns:yang:ietf-keystore">
  <asymmetric-keys>
    <asymmetric-key>
      <name>netconf-tls-key</name>
      <public-key-format xmlns:ct="urn:ietf:params:xml:ns:yang:ietf-crypto-types">ct:subject-public-key-info-format</public-key-format>
      <public-key>${SERVER_PUB_B64}</public-key>
      <private-key-format xmlns:ct="urn:ietf:params:xml:ns:yang:ietf-crypto-types">ct:rsa-private-key-format</private-key-format>
      <cleartext-private-key>${SERVER_KEY_B64}</cleartext-private-key>
      <certificates>
        <certificate>
          <name>netconf-tls-cert</name>
          <cert-data>${SERVER_CRT_B64}</cert-data>
        </certificate>
      </certificates>
    </asymmetric-key>
  </asymmetric-keys>
</keystore>
<truststore xmlns="urn:ietf:params:xml:ns:yang:ietf-truststore">
  <certificate-bags>
    <certificate-bag>
      <name>netconf-tls-cacerts</name>${CA_CERTS_XML}
    </certificate-bag>
  </certificate-bags>
</truststore>
<netconf-server xmlns="urn:ietf:params:xml:ns:yang:ietf-netconf-server">
  <listen>
    <endpoints>
      <endpoint>
        <name>netconf-tls</name>
        <tls>
          <tcp-server-parameters>
            <local-bind>
              <local-address>0.0.0.0</local-address>
              <local-port>${TLS_PORT}</local-port>
            </local-bind>
          </tcp-server-parameters>
          <tls-server-parameters>
            <server-identity>
              <certificate>
                <central-keystore-reference>
                  <asymmetric-key>netconf-tls-key</asymmetric-key>
                  <certificate>netconf-tls-cert</certificate>
                </central-keystore-reference>
              </certificate>
            </server-identity>
            <client-authentication>
              <ca-certs>
                <central-truststore-reference>netconf-tls-cacerts</central-truststore-reference>
              </ca-certs>
            </client-authentication>
            <hello-params>
              <tls-versions xmlns:tlscmn="urn:ietf:params:xml:ns:yang:ietf-tls-common">
                <min>tlscmn:tls12</min>
              </tls-versions>
              <cipher-suites>
                <cipher-suite>TLS_ECDHE_ECDSA_WITH_AES_256_GCM_SHA384</cipher-suite>
                <cipher-suite>TLS_ECDHE_RSA_WITH_AES_256_GCM_SHA384</cipher-suite>
                <cipher-suite>TLS_ECDHE_ECDSA_WITH_CHACHA20_POLY1305_SHA256</cipher-suite>
                <cipher-suite>TLS_ECDHE_RSA_WITH_CHACHA20_POLY1305_SHA256</cipher-suite>
                <cipher-suite>TLS_ECDHE_ECDSA_WITH_AES_128_GCM_SHA256</cipher-suite>
                <cipher-suite>TLS_ECDHE_RSA_WITH_AES_128_GCM_SHA256</cipher-suite>
                <cipher-suite>TLS_AES_256_GCM_SHA384</cipher-suite>
                <cipher-suite>TLS_CHACHA20_POLY1305_SHA256</cipher-suite>
                <cipher-suite>TLS_AES_128_GCM_SHA256</cipher-suite>
              </cipher-suites>
            </hello-params>
          </tls-server-parameters>
          <netconf-server-parameters>
            <client-identity-mappings>
              <cert-to-name>
                <id>1</id>
                <map-type xmlns:x509c2n="urn:ietf:params:xml:ns:yang:ietf-x509-cert-to-name">x509c2n:common-name</map-type>
                <!-- no <name> needed; the cert's CN is the username -->
              </cert-to-name>
            </client-identity-mappings>
          </netconf-server-parameters>
        </tls>
      </endpoint>
    </endpoints>
  </listen>
</netconf-server>
EOF

echo "Applying TLS endpoint config (port ${TLS_PORT}) to sysrepo running datastore ..."
sysrepocfg --edit "$TLS_XML" --datastore running -f xml

# Warn when the client identity is the recovery user. A cert dir kept from an older image
# (e.g. a docker volume) still holds a self-signed client.crt with CN=root, and nothing
# regenerates it while ca.crt exists.
if [ "$CLIENT_CN" = root ]; then
    echo "WARNING: CLIENT_CN=root is sysrepo's NACM recovery user, which bypasses NACM." >&2
elif [ -e "$CERT_DIR/client.crt" ]; then
    cert_cn="$(openssl x509 -in "$CERT_DIR/client.crt" -noout -subject -nameopt multiline |
        while read -r key _ value; do
            if [ "$key" = commonName ]; then printf '%s' "$value"; fi
        done)"
    if [ "$cert_cn" = root ]; then
        echo "WARNING: $CERT_DIR/client.crt has CN=root, sysrepo's NACM recovery user, which bypasses NACM." \
            "Delete the cert dir (e.g. docker compose down -v) to regenerate it with CN=$CLIENT_CN." >&2
    fi
fi

# Applies to provisioned certs too: issue the client cert with CN=$CLIENT_CN. A CN the
# profile's NACM places in another group (e.g. mplane, read-only in the ru profile) keeps
# that group's access; o1-admin's permit-all would otherwise allow the writes it denies.
# Captured first so a failed export aborts instead of falling through to the grant. A CN
# containing ' breaks the XPath and aborts too.
other_group="$(sysrepocfg --export -d running -f xml \
    -x "/ietf-netconf-acm:nacm/groups/group[name!='o1-admin'][user-name='$CLIENT_CN']")"
if [ -n "$other_group" ]; then
    echo "TLS client '$CLIENT_CN' keeps its NACM group from the profile."
else
    # Idempotent merge; also restores the o1-admin rule-list if a client deleted it.
    /usr/local/bin/nacm_admin.sh grant "$CLIENT_CN"
fi
