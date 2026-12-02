#!/bin/bash

# SPDX-FileCopyrightText: Copyright (C) 2021-2026 Software Radio Systems Limited
# SPDX-FileCopyrightText: Copyright (C) 2026 OCUDU contributors
# SPDX-License-Identifier: BSD-3-Clause-Open-MPI

set -euo pipefail

source /usr/local/bin/sysrepo_common.sh

YANG_MISC_DIR=/opt/dev/yang-models-misc
YANG_3GPP_DIR=/opt/dev/MnS/yang-models
YANG_IETF_DIR=/opt/dev/modeling/data-model/yang/published/ietf
CUSTOM_YANG_DIR=/opt/dev

echo "Installing DU YANG modules ..."

# RU YANG Modules also have to be installed to allow the NETCONF server to reflect RU configuration
/usr/local/bin/setup_ru.sh

ensure_module "$YANG_3GPP_DIR/_3gpp-common-yang-extensions.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-common-yang-types.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-common-top.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-common-files.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-common-measurements.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-common-ep-rp.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-5g-common-yang-types.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-common-trace.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-stm-nrm-stmfunction.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-common-managed-function.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-common-subscription-control.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-common-fm.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-5gc-nrm-configurable5qiset.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-5gc-nrm-ecmconnectioninfo.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-nr-nrm-ecmappingrule.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-nr-nrm-mwab.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-common-subnetwork.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-common-managed-element.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-nr-nrm-gnbdufunction.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-nr-nrm-bwp.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-nr-nrm-nrcelldu.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-nr-nrm-gnbcucpfunction.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-nr-nrm-nrcellcu.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-nr-nrm-nrsectorcarrier.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-nr-nrm-gnbcuupfunction.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-nr-nrm-ep.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-nr-nrm-rrmpolicy.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-nr-nrm-ntnfunction.yang"

ensure_feature "_3gpp-common-managed-function" "MeasurementsUnderManagedFunction"
ensure_feature "_3gpp-common-managed-element" "FmUnderManagedElement"
ensure_feature "_3gpp-nr-nrm-ep" "EPClassesUnderGNBDUFunction"
ensure_feature "_3gpp-nr-nrm-ntnfunction" "NTNFunctionUnderManagedElement"

ensure_module "$CUSTOM_YANG_DIR/nrcelldu-base-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/nrcelldu-pdsch-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/nrcelldu-pusch-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/nrcelldu-pucch-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/nrcelldu-pdcch-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/nrcelldu-csi-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/nrcelldu-srs-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/nrcelldu-prach-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/nrcelldu-ssb-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/nrcelldu-ofh-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/nrcelldu-tdd-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/nrcelldu-mac-cell-group-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/nrcelldu-sib-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/nrcelldu-paging-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/nrcelldu-drx-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/nrcelldu-ntn-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/nrcelldu-scheduler-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/nrcelldu-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/ntnfunction-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/buffer-pool-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/log-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/gnbdufunction-testmode-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/expert-phy-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/expert-execution-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/hal-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/metrics-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/pcap-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/remote-control-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/trace-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/rudummy-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/rusdr-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/qos-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/e2-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/gnbdufunction-extensions.yang"
