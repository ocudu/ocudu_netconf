#!/bin/bash

# SPDX-FileCopyrightText: Copyright (C) 2021-2026 Software Radio Systems Limited
# SPDX-FileCopyrightText: Copyright (C) 2026 OCUDU contributors
# SPDX-License-Identifier: BSD-3-Clause-Open-MPI

set -euo pipefail

source /usr/local/bin/sysrepo_common.sh

YANG_3GPP_DIR=/opt/dev/MnS/yang-models
YANG_EXTERNAL_YAMS_DIR=/opt/dev/MnS/yang-models/external-yams
CUSTOM_YANG_DIR=/opt/dev

echo "Installing CU-CP YANG modules ..."

ensure_module "$YANG_EXTERNAL_YAMS_DIR/ietf-inet-types.yang"
ensure_module "$YANG_EXTERNAL_YAMS_DIR/ietf-yang-types.yang"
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
ensure_module "$YANG_3GPP_DIR/_3gpp-nr-nrm-gnbcucpfunction.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-nr-nrm-nrcellcu.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-nr-nrm-nrcelldu.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-nr-nrm-nrsectorcarrier.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-nr-nrm-gnbcuupfunction.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-nr-nrm-ep.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-nr-nrm-rrmpolicy.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-nr-nrm-nrcellrelation.yang"
# Neighbour cells of other gNBs: ExternalGNBCUCPFunction/ExternalNRCellCU and the NRFrequency they refer to,
# contained by the GNBCUCPFunction (the *UnderNRNetwork features)
ensure_module "$YANG_3GPP_DIR/_3gpp-nr-nrm-nrnetwork.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-nr-nrm-nrfrequency.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-nr-nrm-externalnrcellcu.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-nr-nrm-externalgnbcucpfunction.yang"
ensure_module "$YANG_3GPP_DIR/_3gpp-nr-nrm-cesmanagementfunction.yang"

ensure_feature "_3gpp-common-managed-function" "MeasurementsUnderManagedFunction"
ensure_feature "_3gpp-common-managed-element" "FmUnderManagedElement"
ensure_feature "_3gpp-nr-nrm-ep" "EPClassesUnderGNBCUCPFunction"
ensure_feature "_3gpp-nr-nrm-nrcellcu" "CESManagementFunction"
ensure_feature "_3gpp-nr-nrm-nrfrequency" "NRFrequencyUnderNRNetwork"
ensure_feature "_3gpp-nr-nrm-externalgnbcucpfunction" "ExternalGNBCUCPFunctionUnderNRNetwork"

ensure_module "$CUSTOM_YANG_DIR/expert-execution-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/buffer-pool-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/log-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/metrics-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/pcap-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/remote-control-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/trace-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/qos-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/e2-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/gnbcucpfunction-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/gnbcucpfunction-mobility-extensions.yang"
ensure_module "$CUSTOM_YANG_DIR/gnb-id-consistency.yang"
