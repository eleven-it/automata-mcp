variable "region" {
  description = "OCI home region (Always Free A1 only in home region, e.g. sa-saopaulo-1, us-ashburn-1)."
  type        = string
}

variable "compartment_ocid" {
  description = "OCID of the compartment for networking and compute."
  type        = string
}

variable "display_name" {
  description = "Instance display name."
  type        = string
  default     = "automata-mcp"
}

variable "availability_domain" {
  description = "AD index (1, 2, or 3). Use `oci iam availability-domains list` if unsure."
  type        = number
  default     = 1
}

variable "ocpus" {
  description = "A1.Flex OCPUs (Always Free up to 4 OCPU total per tenancy — stay within your allocation)."
  type        = number
  default     = 2
}

variable "memory_in_gbs" {
  description = "A1.Flex memory in GB (Always Free up to 24 GB total across A1 instances)."
  type        = number
  default     = 12
}

variable "boot_volume_size_in_gbs" {
  description = "Boot volume size (GB). 50–200 typical for Docker images and volumes."
  type        = number
  default     = 100
}

variable "ssh_public_key" {
  description = "OpenSSH public key for the opc/ubuntu user (contents of id_ed25519.pub)."
  type        = string
}

variable "ssh_allowed_cidr" {
  description = "CIDR allowed to reach SSH (22). Restrict to your IP, e.g. 203.0.113.10/32."
  type        = string
  default     = "0.0.0.0/0"
}

variable "ubuntu_image_ocid" {
  description = "OCID of Ubuntu 22.04 or 24.04 aarch64 image in this region (see README)."
  type        = string
}

variable "vcn_cidr" {
  type    = string
  default = "10.42.0.0/16"
}

variable "subnet_cidr" {
  type    = string
  default = "10.42.1.0/24"
}