#!/usr/bin/env bash
# Run the HCP BYOC precheck or install with this checkout's kubeconfigs.
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
repo_dir="$(cd -- "$script_dir/.." && pwd -P)"
cd "$repo_dir"
# shellcheck source=scripts/use-hcp-v2-clusters.sh
source "$script_dir/use-hcp-v2-clusters.sh"

case "${1:-}" in
    "") exec ./pattern.sh make install-byoc ;;
    --precheck) exec ./pattern.sh make ramen-prereq ;;
    *) echo "Usage: $0 [--precheck]" >&2; exit 2 ;;
esac
