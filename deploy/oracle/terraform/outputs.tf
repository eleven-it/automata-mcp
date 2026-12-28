output "ssh_command" {
  description = "Resolve the public IP, then SSH (see instance_ocid)."
  value       = "oci compute instance list-vnics --instance-id ${oci_core_instance.automata.id} --query 'data[0].\"public-ip\"' --raw-output"
}

output "instance_ocid" {
  value = oci_core_instance.automata.id
}

output "next_steps" {
  value = <<-EOT
    ssh ubuntu@<public-ip-from-output-instance_public_ip>
    # Wait ~2 minutes for cloud-init (Docker). Then:
    curl -fsSL https://raw.githubusercontent.com/eleven-it/automata-mcp/main/deploy/install.sh | bash
    # Or clone the fork and run deploy/install.sh from the repo.
  EOT
}