#!/usr/bin/env bash
# Collect the three HCP clusters' private CAs and distribute them with ROSA.
# Run on the host before ./pattern.sh make install-byoc.
set -euo pipefail
umask 077

for command in oc rosa jq openssl awk sort comm mktemp base64 install cut wc; do
    command -v "$command" >/dev/null || { echo "Missing host command: $command" >&2; exit 1; }
done

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
kubeconfig_dir="$(cd -- "$script_dir/../.." && pwd)/rosa-hcp-v2-kubeconfigs"
bundle="$kubeconfig_dir/eduffy-hcp-v2-ca-bundle.pem"
profile="${AWS_PROFILE:-saml}"
roles=(hub primary secondary)
bundle_only=false
case "${1:-}" in
    "") ;;
    --bundle-only) bundle_only=true ;;
    *) echo "Usage: $0 [--bundle-only]" >&2; exit 2 ;;
esac
work_dir="$(mktemp -d)"
trap 'rm -rf -- "$work_dir"' EXIT

split_pem() {
    local input="$1" prefix="$2"
    rm -f -- "$prefix"-*.pem
    awk -v prefix="$prefix" '
        /^-----BEGIN CERTIFICATE-----$/ {
            if (inside) exit 1
            inside=1
            file=sprintf("%s-%03d.pem", prefix, ++count)
        }
        inside { print > file }
        /^-----END CERTIFICATE-----$/ {
            if (!inside) exit 1
            close(file)
            inside=0
            next
        }
        !inside && NF && $0 !~ /^-----END CERTIFICATE-----$/ &&
            $0 !~ /^-----BEGIN CERTIFICATE-----$/ { exit 1 }
        END { if (inside || count == 0) exit 1 }
    ' "$input"
}

fingerprints() {
    local input="$1" output="$2" prefix="$3" cert
    split_pem "$input" "$prefix"
    : > "$output"
    for cert in "$prefix"-*.pem; do
        openssl x509 -in "$cert" -noout -fingerprint -sha256 | cut -d= -f2 >> "$output"
    done
    sort -u "$output" -o "$output"
}

verify_configmap() {
    local role="$1" config="$2" reference="$3"
    [[ -n "$reference" ]] || return 1
    oc --kubeconfig="$config" get configmap "$reference" -n openshift-config \
        -o json | jq -er '.data["ca-bundle.crt"]' > "$work_dir/$role-managed.pem" 2>/dev/null || return 1
    fingerprints "$work_dir/$role-managed.pem" "$work_dir/$role-found.txt" \
        "$work_dir/$role-found" 2>/dev/null || return 1
    comm -23 "$work_dir/expected.txt" "$work_dir/$role-found.txt" > "$work_dir/$role-missing.txt"
    [[ ! -s "$work_dir/$role-missing.txt" ]]
}

declare -A seen=()
: > "$work_dir/bundle.pem"
for role in "${roles[@]}"; do
    config="$kubeconfig_dir/eduffy-hcp-v2-$role.kubeconfig"
    [[ -r "$config" ]] || { echo "Missing kubeconfig: $config" >&2; exit 1; }
    [[ "$(oc --kubeconfig="$config" whoami)" == cluster-admin ]] || {
        echo "Kubeconfig for $role is not cluster-admin" >&2; exit 1;
    }

    # These are public CA certificates. Never extract the router-ca private key.
    oc --kubeconfig="$config" get configmap kube-root-ca.crt \
        -n openshift-config-managed -o json | jq -er '.data["ca.crt"]' \
        > "$work_dir/$role-api.pem"
    oc --kubeconfig="$config" get secret router-ca \
        -n openshift-ingress-operator -o json | jq -er '.data["tls.crt"]' \
        | base64 --decode > "$work_dir/$role-ingress.pem"

    for kind in api ingress; do
        split_pem "$work_dir/$role-$kind.pem" "$work_dir/$role-$kind"
        selected=0
        for cert in "$work_dir/$role-$kind"-*.pem; do
            # kube-root-ca.crt also contains the public ingress leaf and chain.
            # Select only the OpenShift private root from that ConfigMap.
            if [[ "$kind" == api ]] &&
                ! openssl x509 -in "$cert" -noout -subject | grep -q 'CN=root-ca'; then
                continue
            fi
            openssl x509 -in "$cert" -noout -checkend 0 >/dev/null
            openssl x509 -in "$cert" -noout -ext basicConstraints | grep -q 'CA:TRUE' || {
                echo "Not a CA certificate: $role/$kind" >&2; exit 1;
            }
            selected=$((selected + 1))
            fingerprint="$(openssl x509 -in "$cert" -noout -fingerprint -sha256 | cut -d= -f2)"
            if [[ ! -v seen["$fingerprint"] ]]; then
                openssl x509 -in "$cert" -outform PEM >> "$work_dir/bundle.pem"
                seen["$fingerprint"]=1
            fi
            printf '%s %s %s\n' "$role" "$kind" "$fingerprint"
        done
        [[ "$selected" -eq 1 ]] || {
            echo "Expected exactly one private $kind CA on $role; found $selected" >&2
            exit 1
        }
    done
done

fingerprints "$work_dir/bundle.pem" "$work_dir/expected.txt" "$work_dir/expected"
install -m 0600 "$work_dir/bundle.pem" "$bundle"
printf 'Bundle: %s (%s unique CA certificates)\n' "$bundle" "$(wc -l < "$work_dir/expected.txt")"
[[ "$bundle_only" == true ]] && exit 0

# Refuse a partial update when a cluster already has a different trust bundle.
for role in "${roles[@]}"; do
    config="$kubeconfig_dir/eduffy-hcp-v2-$role.kubeconfig"
    existing="$(oc --kubeconfig="$config" get proxy cluster -o jsonpath='{.spec.trustedCA.name}')"
    if [[ -n "$existing" ]] && ! verify_configmap "$role" "$config" "$existing"; then
        echo "eduffy-hcp-v2-$role already has a different trust bundle ($existing); refusing to replace it" >&2
        exit 1
    fi
done

for role in "${roles[@]}"; do
    cluster="eduffy-hcp-v2-$role"
    config="$kubeconfig_dir/$cluster.kubeconfig"
    existing="$(oc --kubeconfig="$config" get proxy cluster -o jsonpath='{.spec.trustedCA.name}')"
    if [[ -n "$existing" ]]; then
        printf '%s: already verified Proxy/cluster.spec.trustedCA=%s\n' "$cluster" "$existing"
        continue
    fi

    rosa edit cluster -c "$cluster" --additional-trust-bundle-file "$bundle" \
        --profile "$profile" -y

    verified=false
    for _ in {1..30}; do
        reference="$(oc --kubeconfig="$config" get proxy cluster -o jsonpath='{.spec.trustedCA.name}')"
        if verify_configmap "$role" "$config" "$reference"; then
            verified=true
            break
        fi
        sleep 5
    done
    [[ "$verified" == true ]] || { echo "CA propagation verification failed on $cluster" >&2; exit 1; }
    printf '%s: Proxy/cluster.spec.trustedCA=%s; ConfigMap contains all %s CAs\n' \
        "$cluster" "$reference" "$(wc -l < "$work_dir/expected.txt")"
done
