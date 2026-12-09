#!/usr/bin/env bash
# Source this before running the BYOC precheck or pattern install on the new hub.

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    echo "Source this file: source scripts/use-hcp-v2-clusters.sh" >&2
    exit 1
fi

_hcp_v2_kubeconfig_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)/rosa-hcp-v2-kubeconfigs"

export KUBECONFIG="${_hcp_v2_kubeconfig_dir}/eduffy-hcp-v2-hub.kubeconfig"
export HCP_V2_PRIMARY_KUBECONFIG="${_hcp_v2_kubeconfig_dir}/eduffy-hcp-v2-primary.kubeconfig"
export HCP_V2_SECONDARY_KUBECONFIG="${_hcp_v2_kubeconfig_dir}/eduffy-hcp-v2-secondary.kubeconfig"

unset _hcp_v2_kubeconfig_dir
