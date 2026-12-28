# Oracle Cloud Always Free (Ampere A1)

Creates a single **VM.Standard.A1.Flex** with a public subnet, **no inbound ports except SSH**, and cloud-init that installs Docker, `ufw`, `fail2ban`, swap, and unattended-upgrades.

HTTP/HTTPS are **not** opened: [Cloudflare Tunnel](../../docs/SELFHOST-ES.md) terminates TLS and connects outbound from the VM.

## Prerequisites

- Oracle Cloud account (home region chosen — A1 capacity is per region).
- OCI CLI configured (`~/.oci/config`) **or** Terraform with API key.
- Ubuntu **aarch64** image OCID in your region:

  ```bash
  oci compute image list \
    --compartment-id "$(oci iam compartment list --query 'data[?name==`root`].id | [0]' --raw-output)" \
    --operating-system "Canonical Ubuntu" \
    --operating-system-version "24.04" \
    --shape "VM.Standard.A1.Flex" \
    --query 'data[?contains("launch-options"."boot-volume-type", `PAR`) == `true`].[display-name,id]' \
    --output table
  ```

## Terraform

```bash
cd deploy/oracle/terraform
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars (never commit it)

terraform init
terraform validate
terraform plan
terraform apply
```

### “Out of host capacity” (A1)

Oracle often returns **Out of capacity** for A1 in busy regions. Retry:

- Different **availability domain** (`availability_domain = 2` or `3` in tfvars).
- Another **time of day** or region (only if you accept moving home region at signup).
- OCI Console → Create instance → same shape, repeat every few hours.

There is no queue; persistence is the workaround.

## Alternative: OCI CLI script

```bash
./deploy/oracle/oci-create-instance.sh --help
```

Same networking rules and cloud-init as Terraform (see script header).

## After the VM is up

```bash
ssh ubuntu@<public-ip>
git clone https://github.com/eleven-it/automata-mcp.git
cd automata-mcp
./deploy/install.sh
```