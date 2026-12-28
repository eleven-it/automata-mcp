data "oci_identity_availability_domains" "ads" {
  compartment_id = var.compartment_ocid
}

locals {
  ad_name = data.oci_identity_availability_domains.ads.availability_domains[var.availability_domain - 1].name
}

resource "oci_core_vcn" "automata" {
  compartment_id = var.compartment_ocid
  cidr_blocks    = [var.vcn_cidr]
  display_name   = "${var.display_name}-vcn"
  dns_label      = "automata"
}

resource "oci_core_internet_gateway" "igw" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.automata.id
  display_name   = "${var.display_name}-igw"
  enabled        = true
}

resource "oci_core_default_security_list" "default" {
  manage_default_resource_id = oci_core_vcn.automata.default_security_list_id

  egress_security_rules {
    protocol    = "all"
    destination = "0.0.0.0/0"
    description = "Allow all outbound (Cloudflare tunnel is outbound-only)."
  }

  ingress_security_rules {
    protocol    = "6"
    source      = var.ssh_allowed_cidr
    description = "SSH only — no public HTTP/HTTPS; use Cloudflare Tunnel."
    tcp_options {
      min = 22
      max = 22
    }
  }
}

resource "oci_core_route_table" "public" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.automata.id
  display_name   = "${var.display_name}-rt"

  route_rules {
    destination       = "0.0.0.0/0"
    destination_type  = "CIDR_BLOCK"
    network_entity_id = oci_core_internet_gateway.igw.id
  }
}

resource "oci_core_subnet" "public" {
  compartment_id             = var.compartment_ocid
  vcn_id                     = oci_core_vcn.automata.id
  cidr_block                 = var.subnet_cidr
  display_name               = "${var.display_name}-subnet"
  dns_label                  = "pub"
  prohibit_public_ip_on_vnic = false
  route_table_id             = oci_core_route_table.public.id
  security_list_ids          = [oci_core_vcn.automata.default_security_list_id]
}

resource "oci_core_instance" "automata" {
  availability_domain = local.ad_name
  compartment_id      = var.compartment_ocid
  display_name        = var.display_name
  shape               = "VM.Standard.A1.Flex"

  shape_config {
    ocpus         = var.ocpus
    memory_in_gbs = var.memory_in_gbs
  }

  source_details {
    source_type             = "image"
    source_id               = var.ubuntu_image_ocid
    boot_volume_size_in_gbs = var.boot_volume_size_in_gbs
  }

  create_vnic_details {
    subnet_id        = oci_core_subnet.public.id
    assign_public_ip = true
    hostname_label   = "automata"
  }

  metadata = {
    ssh_authorized_keys = var.ssh_public_key
    user_data = base64encode(templatefile("${path.module}/cloud-init.tpl", {
      swap_size_gb = 2
    }))
  }

  agent_config {
    is_management_disabled = false
    is_monitoring_disabled = true
  }
}

data "oci_core_vnic_attachments" "automata_vnics" {
  compartment_id = var.compartment_ocid
  instance_id      = oci_core_instance.automata.id
}

data "oci_core_vnic" "automata_vnic" {
  vnic_id = data.oci_core_vnic_attachments.automata_vnics.vnic_attachments[0].vnic_id
}

