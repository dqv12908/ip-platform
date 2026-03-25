#!/usr/bin/env bash
# Export ABIs from Foundry build output to the shared package
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONTRACTS_DIR="$SCRIPT_DIR/.."
SHARED_ABIS_DIR="$CONTRACTS_DIR/../shared/src/abis"

mkdir -p "$SHARED_ABIS_DIR"

for contract in CampaignFactory Campaign IPToken; do
  node -e "
    const fs = require('fs');
    const artifact = JSON.parse(fs.readFileSync('$CONTRACTS_DIR/out/${contract}.sol/${contract}.json', 'utf8'));
    fs.writeFileSync('$SHARED_ABIS_DIR/${contract}.json', JSON.stringify(artifact.abi, null, 2));
  "
  echo "Exported ${contract}.json"
done

echo "ABIs exported to $SHARED_ABIS_DIR"
