#!/bin/bash

# SPDX-FileCopyrightText: Copyright (C) 2021-2026 Software Radio Systems Limited
# SPDX-FileCopyrightText: Copyright (C) 2026 OCUDU contributors
# SPDX-License-Identifier: BSD-3-Clause-Open-MPI

set -euo pipefail

# Usage: nacm_protect.sh [<path>...]
#
# Denies every NETCONF write (create, update, delete) to the given data nodes and to
# everything below them, for every user. The rules live in the rule-list "protected-nodes",
# placed before every other rule-list, so no grant (o1-admin's permit-all included) can
# override them. With paths, it also denies writes to NACM itself, to the NETCONF server
# config (its SSH users and TLS cert-to-name mappings) and <factory-reset>, so the
# protection cannot be lifted first. Without paths the rule-list is removed.
#
# Each path is a schema node path in the JSON form: module names as prefixes, written where
# the module changes, and no predicates, so the rule covers every instance. For example
# /_3gpp-common-managed-element:ManagedElement/_3gpp-nr-nrm-gnbdufunction:GNBDUFunction/_3gpp-nr-nrm-ep:EP_F1C
#
# Local sysrepocfg sessions have no NACM user and are not affected, so the initial config
# and a recovery from inside the container still work.

source /usr/local/bin/sysrepo_common.sh

RULE_LIST=protected-nodes
YANG_DIR="${SYSREPO_REPOSITORY_PATH:-/etc/sysrepo}/yang"
NACM_NS="urn:ietf:params:xml:ns:yang:ietf-netconf-acm"

fail() {
    echo "Error: $*" >&2
    exit 1
}

module_namespace() {
    local file namespace
    file="$(compgen -G "$YANG_DIR/$1@*.yang" | head -n 1 || true)"
    [ -n "$file" ] || file="$YANG_DIR/$1.yang"
    [ -e "$file" ] || fail "module '$1' is not installed."
    namespace="$(sed -n -E "s/^[[:space:]]*namespace[[:space:]]+[\"']([^\"']+)[\"'].*/\1/p" "$file" | head -n 1)"
    [ -n "$namespace" ] || fail "no namespace found in $file."
    printf '%s\n' "$namespace"
}

XML="$(mktemp)"
trap 'rm -f "$XML"' EXIT

# Removed first, so a list kept in the saved config never survives with stale paths, and
# the one created below is created rather than merged, which is when insert="first" applies.
cat >"$XML" <<EOF
<nacm xmlns="$NACM_NS" xmlns:nc="urn:ietf:params:xml:ns:netconf:base:1.0">
  <rule-list nc:operation="remove">
    <name>$RULE_LIST</name>
  </rule-list>
</nacm>
EOF
sysrepocfg --edit "$XML" --datastore running -f xml -m ietf-netconf-acm

[ "$#" -gt 0 ] || exit 0

RULES=""
index=0
for path in "$@"; do
    case "$path" in
        /*) ;;
        *) fail "protected path '$path' does not start with '/'." ;;
    esac
    case "$path" in
        *\[*) fail "protected path '$path' has a predicate; name the schema node, which covers every instance." ;;
    esac
    # XML needs every node qualified, and a declaration for each prefix used.
    qualified=""
    declarations=""
    module=""
    IFS=/ read -ra segments <<<"${path#/}"
    for segment in "${segments[@]}"; do
        [ -n "$segment" ] || fail "protected path '$path' has an empty node name."
        name="$segment"
        case "$segment" in
            *:*)
                module="${segment%%:*}"
                name="${segment#*:}"
                case "$declarations" in
                    *" xmlns:$module="*) ;;
                    *) declarations="$declarations xmlns:$module=\"$(xml_escape "$(module_namespace "$module")")\"" ;;
                esac
                ;;
        esac
        [ -n "$module" ] || fail "protected path '$path' needs a module prefix on its first node."
        qualified="$qualified/$module:$name"
    done
    index=$((index + 1))
    RULES="$RULES
    <rule>
      <name>protect-$index</name>
      <module-name>*</module-name>
      <path$declarations>$(xml_escape "$qualified")</path>
      <access-operations>create update delete</access-operations>
      <action>deny</action>
    </rule>"
done

# Without these, any user the o1-admin permit-all covers could first edit NACM itself (drop
# this rule-list, disable NACM, add an earlier permit-all), add an SSH user or a TLS
# cert-to-name mapping for the NACM recovery user and log in as it, or empty running with a
# factory reset, and then change the protected nodes.
RULES="$RULES
    <rule>
      <name>protect-nacm</name>
      <module-name>*</module-name>
      <path xmlns:nacm=\"$NACM_NS\">/nacm:nacm</path>
      <access-operations>create update delete</access-operations>
      <action>deny</action>
    </rule>
    <rule>
      <name>protect-netconf-server</name>
      <module-name>*</module-name>
      <path xmlns:ncs=\"urn:ietf:params:xml:ns:yang:ietf-netconf-server\">/ncs:netconf-server</path>
      <access-operations>create update delete</access-operations>
      <action>deny</action>
    </rule>
    <rule>
      <name>protect-factory-reset</name>
      <module-name>ietf-factory-default</module-name>
      <rpc-name>factory-reset</rpc-name>
      <access-operations>exec</access-operations>
      <action>deny</action>
    </rule>"

cat >"$XML" <<EOF
<nacm xmlns="$NACM_NS" xmlns:yang="urn:ietf:params:xml:ns:yang:1">
  <rule-list yang:insert="first">
    <name>$RULE_LIST</name>
    <group>*</group>$RULES
  </rule-list>
</nacm>
EOF
echo "Denying NETCONF writes to $# protected path(s) .."
sysrepocfg --edit "$XML" --datastore running -f xml -m ietf-netconf-acm
