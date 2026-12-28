#!/usr/bin/env bash
# Create Oracle A1.Flex + VCN with SSH-only ingress (same intent as terraform/).
# Requires: oci CLI, jq, openssl. No Oracle credentials are embedded.
set -euo pipefail

REGION="${REGION:-}"
COMPARTMENT_ID="${COMPARTMENT_ID:-}"
IMAGE_ID="${IMAGE_ID:-}"
SSH_KEY_FILE="${SSH_KEY_FILE:-$HOME/.ssh/id_ed25519.pub}"
SSH_CIDR="${SSH_CIDR:-0.0.0.0/0}"
OCPUS="${OCPUS:-2}"
MEMORY_GB="${MEMORY_GB:-12}"
BOOT_GB="${BOOT_GB:-100}"
DISPLAY_NAME="${DISPLAY_NAME:-automata-mcp}"
AD_INDEX="${AD_INDEX:-1}"

usage() {
  sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'
  echo "Env: REGION COMPARTMENT_ID IMAGE_ID SSH_KEY_FILE SSH_CIDR OCPUS MEMORY_GB BOOT_GB DISPLAY_NAME AD_INDEX"
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

for v in REGION COMPARTMENT_ID IMAGE_ID; do
  if [[ -z "${!v}" ]]; then
    echo "Missing $v" >&2
    usage >&2
    exit 1
  fi
done

if [[ ! -f "$SSH_KEY_FILE" ]]; then
  echo "SSH public key not found: $SSH_KEY_FILE" >&2
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLOUD_INIT="$(mktemp)"
trap 'rm -f "$CLOUD_INIT"' EXIT
sed "s/\\\${swap_size_gb}/2/g" "$SCRIPT_DIR/terraform/cloud-init.tpl" > "$CLOUD_INIT"
mapfile -t ADS < <(oci iam availability-domain list --compartment-id "$COMPARTMENT_ID" --query 'data[].name' --raw-output 2>/dev/null || true)
AD_NAME="${ADS[$((AD_INDEX - 1))]:-${ADS[0]}}"
if [[ -z "$AD_NAME" ]]; then
  echo "Could not resolve availability domain" >&2
  exit 1
fi

VCN_ID="$(oci network vcn create \
  --compartment-id "$COMPARTMENT_ID" \
  --cidr-block 10.42.0.0/16 \
  --display-name "${DISPLAY_NAME}-vcn" \
  --dns-label automata \
  --query 'data.id' --raw-output)"

IGW_ID="$(oci network internet-gateway create \
  --compartment-id "$COMPARTMENT_ID" \
  --vcn-id "$VCN_ID" \
  --is-enabled true \
  --display-name "${DISPLAY_NAME}-igw" \
  --query 'data.id' --raw-output)"

RT_ID="$(oci network route-table create \
  --compartment-id "$COMPARTMENT_ID" \
  --vcn-id "$VCN_ID" \
  --display-name "${DISPLAY_NAME}-rt" \
  --route-rules "[{\"cidrBlock\":\"0.0.0.0/0\",\"networkEntityId\":\"$IGW_ID\"}]" \
  --query 'data.id' --raw-output)"

SL_ID="$(oci network security-list get --security-list-id \
  "$(oci network vcn get --vcn-id "$VCN_ID" --query 'data.\"default-security-list-id\"' --raw-output)" \
  --query 'data.id' --raw-output)"

oci network security-list update --security-list-id "$SL_ID" --force \
  --egress-security-rules '[{"destination":"0.0.0.0/0","protocol":"all","isStateless":false}]' \
  --ingress-security-rules "[{\"source\":\"$SSH_CIDR\",\"protocol\":\"6\",\"isStateless\":false,\"tcpOptions\":{\"destinationPortRange\":{\"min\":22,\"max\":22}}}]" \
  >/dev/null

SUBNET_ID="$(oci network subnet create \
  --compartment-id "$COMPARTMENT_ID" \
  --vcn-id "$VCN_ID" \
  --cidr-block 10.42.1.0/24 \
  --display-name "${DISPLAY_NAME}-subnet" \
  --dns-label pub \
  --route-table-id "$RT_ID" \
  --security-list-ids "[\"$SL_ID\"]" \
  --prohibit-public-ip-on-vnic false \
  --query 'data.id' --raw-output)"

INSTANCE_ID=""
set +e
INSTANCE_JSON="$(oci compute instance launch \
  --availability-domain "$AD_NAME" \
  --compartment-id "$COMPARTMENT_ID" \
  --shape "VM.Standard.A1.Flex" \
  --shape-config "{\"ocpus\":$OCPUS,\"memoryInGBs\":$MEMORY_GB}" \
  --display-name "$DISPLAY_NAME" \
  --subnet-id "$SUBNET_ID" \
  --image-id "$IMAGE_ID" \
  --boot-volume-size-in-gbs "$BOOT_GB" \
  --ssh-authorized-keys-file "$SSH_KEY_FILE" \
  --user-data-file "$CLOUD_INIT" \
  2>&1)"
STATUS=$?
set -e

if [[ $STATUS -ne 0 ]]; then
  echo "$INSTANCE_JSON" >&2
  if grep -qi 'Out of host capacity' <<<"$INSTANCE_JSON"; then
    echo "Hint: retry another AD (AD_INDEX=2), another time, or use Terraform/README capacity notes." >&2
  fi
  exit "$STATUS"
fi

INSTANCE_ID="$(jq -r '.data.id' <<<"$INSTANCE_JSON")"
echo "Instance: $INSTANCE_ID"
echo "Wait for RUNNING, then: oci compute instance list-vnics --instance-id $INSTANCE_ID"
echo "Then run deploy/install.sh on the VM."