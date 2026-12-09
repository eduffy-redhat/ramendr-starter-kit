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

## CA propagation proof of concept

Run `./scripts/rosa-hcp-ca-poc.sh --bundle-only` to collect and inspect the
bundle, or `./scripts/rosa-hcp-ca-poc.sh` to apply it through the host's ROSA
CLI before `./pattern.sh make install-byoc`. The script extracts the private
Kubernetes API root and ingress operator CA from each of the three clusters,
deduplicates complete PEM certificates, and stores the six-CA bundle at
`../rosa-hcp-v2-kubeconfigs/eduffy-hcp-v2-ca-bundle.pem` with mode `0600`.

The script uses `rosa edit cluster --additional-trust-bundle-file`, then checks
each `Proxy/cluster.spec.trustedCA` reference and verifies that its ConfigMap
contains every certificate fingerprint. It refuses to replace an existing,
different bundle. On December 9, all three clusters passed this verification
and remained Ready with three workers each.

The public application ingress certificates are signed by Let's Encrypt, so
these private CAs test trust propagation; they do not establish that an S3
endpoint needs additional trust. Recheck the actual S3 endpoints after ODF is
installed. This script deliberately depends on the host's `rosa` CLI for the
proof of concept and is not part of the dependency-free pattern installer.
