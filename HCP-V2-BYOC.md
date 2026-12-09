# ROSA HCP v2 BYOC test

This branch targets `eduffy-hcp-v2-hub`, `eduffy-hcp-v2-primary`, and
`eduffy-hcp-v2-secondary` in `us-west-2`. All three run OpenShift 4.22.24.

From this checkout, source `scripts/use-hcp-v2-clusters.sh` to select the hub
kubeconfig for local commands and the pattern installer. The script also exports
`HCP_V2_PRIMARY_KUBECONFIG` and `HCP_V2_SECONDARY_KUBECONFIG` for inspection.

The local, gitignored `values-secret.yaml` must point its
`ocp-primary_cluster_kubeconfig` and `ocp-secondary_cluster_kubeconfig` paths to
the primary and secondary kubeconfig files in the sibling
`rosa-hcp-v2-kubeconfigs` directory. This checkout has those paths set locally.
The `ocp-primary` and `ocp-secondary` names are the pattern's ACM names for
the imported spokes; they do not need to match the ROSA cluster names.

Kubeconfigs and generated admin credentials must not be committed. Run
`oc --kubeconfig "$KUBECONFIG" get nodes` after sourcing the script to verify
hub access before using `make install-byoc`.
