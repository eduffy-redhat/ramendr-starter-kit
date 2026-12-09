#!/usr/bin/env bash
# Source this before running the BYOC precheck or pattern install on the new hub.

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    echo "Source this file: source scripts/use-hcp-v2-clusters.sh" >&2
    exit 1
fi

_hcp_v2_repo_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
_hcp_v2_kubeconfig_dir="$(cd -- "${_hcp_v2_repo_dir}/.." && pwd)/rosa-hcp-v2-kubeconfigs"

export KUBECONFIG="${_hcp_v2_kubeconfig_dir}/eduffy-hcp-v2-hub.kubeconfig"
export HCP_V2_PRIMARY_KUBECONFIG="${_hcp_v2_kubeconfig_dir}/eduffy-hcp-v2-primary.kubeconfig"
export HCP_V2_SECONDARY_KUBECONFIG="${_hcp_v2_kubeconfig_dir}/eduffy-hcp-v2-secondary.kubeconfig"
export VALUES_SECRET="${_hcp_v2_repo_dir}/values-secret.yaml"

for _hcp_v2_file in "$KUBECONFIG" "$HCP_V2_PRIMARY_KUBECONFIG" "$HCP_V2_SECONDARY_KUBECONFIG" "$VALUES_SECRET"; do
    if [[ ! -r "$_hcp_v2_file" ]]; then
        echo "Missing or unreadable HCP BYOC input: $_hcp_v2_file" >&2
        return 1
    fi
done

unset _hcp_v2_repo_dir _hcp_v2_kubeconfig_dir _hcp_v2_file
