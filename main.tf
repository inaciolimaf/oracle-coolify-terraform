# main.tf
# =============================================================================
# Provedores: declaramos QUAIS plugins o Terraform vai baixar.
#  - oci: para criar recursos na Oracle Cloud
#  - tls/local: para gerar e salvar o par de chaves SSH automaticamente
# =============================================================================
terraform {
  required_version = ">= 1.3.0"
  required_providers {
    oci = {
      source  = "oracle/oci"
      version = ">= 5.0.0"
    }
    tls = {
      source  = "hashicorp/tls"
      version = ">= 4.0.0"
    }
    local = {
      source  = "hashicorp/local"
      version = ">= 2.4.0"
    }
  }
}

# Configura a autenticação do provider OCI usando as variáveis (forma A da Seção 2.4)
provider "oci" {
  tenancy_ocid     = var.tenancy_ocid
  user_ocid        = var.user_ocid
  fingerprint      = var.fingerprint
  private_key_path = var.private_key_path
  region           = var.region
}

# =============================================================================
# DADOS DINÂMICOS (data sources): consultam a OCI em tempo de execução
# =============================================================================

# Lista os Availability Domains disponíveis na região
data "oci_identity_availability_domains" "ads" {
  compartment_id = var.tenancy_ocid
}

# Busca a imagem Ubuntu ARM mais recente compatível com a shape A1.Flex
data "oci_core_images" "ubuntu_arm" {
  compartment_id           = var.compartment_ocid
  operating_system         = "Canonical Ubuntu"
  operating_system_version = var.ubuntu_version
  shape                    = "VM.Standard.A1.Flex" # filtra só imagens ARM compatíveis
  sort_by                  = "TIMECREATED"
  sort_order               = "DESC" # [0] = a mais recente
}

# =============================================================================
# CHAVE SSH: gerada automaticamente pelo Terraform
# =============================================================================

# Gera um par de chaves RSA 4096 bits para acesso SSH à máquina
resource "tls_private_key" "ssh" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

# Salva a chave PRIVADA em disco (é o que você usa no 'ssh -i')
resource "local_file" "ssh_private_key" {
  content         = tls_private_key.ssh.private_key_openssh
  filename        = "${path.module}/coolify_ssh_key"
  file_permission = "0600" # SSH recusa chaves com permissão "aberta"
}

# Salva a chave PÚBLICA (apenas para referência)
resource "local_file" "ssh_public_key" {
  content  = tls_private_key.ssh.public_key_openssh
  filename = "${path.module}/coolify_ssh_key.pub"
}

# =============================================================================
# REDE: VCN, Internet Gateway, Route Table, Subnet pública, Security List
# =============================================================================

# A VCN é a sua rede virtual privada na nuvem (como uma "rede local" isolada)
resource "oci_core_vcn" "vcn" {
  compartment_id = var.compartment_ocid
  cidr_blocks    = ["10.0.0.0/16"] # faixa de IPs internos da rede
  display_name   = "coolify-vcn"
  dns_label      = "coolifyvcn"
}

# O Internet Gateway é a "porta de saída/entrada" da VCN para a internet
resource "oci_core_internet_gateway" "igw" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.vcn.id
  display_name   = "coolify-igw"
  enabled        = true
}

# A Route Table define como o tráfego sai da subnet.
# Aqui: TODO tráfego (0.0.0.0/0) vai para o Internet Gateway = subnet pública.
resource "oci_core_route_table" "rt" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.vcn.id
  display_name   = "coolify-rt"

  route_rules {
    destination       = "0.0.0.0/0" # qualquer destino
    destination_type  = "CIDR_BLOCK"
    network_entity_id = oci_core_internet_gateway.igw.id
  }
}

# A Security List é o "firewall na nuvem" da subnet (regras de entrada/saída).
# OBS: este é o firewall do LADO da OCI. O Ubuntu da Oracle também tem
#      iptables interno que precisa ser aberto (feito no cloud-init.yaml).
resource "oci_core_security_list" "sl" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.vcn.id
  display_name   = "coolify-sl"

  # SAÍDA: permite todo o tráfego de saída (necessário para baixar Docker/Coolify)
  egress_security_rules {
    destination = "0.0.0.0/0"
    protocol    = "all"
  }

  # ENTRADA - SSH (porta 22), restrita ao CIDR configurado
  ingress_security_rules {
    protocol = "6" # 6 = TCP
    source   = var.ssh_ingress_cidr
    tcp_options {
      min = 22
      max = 22
    }
  }

  # ENTRADA - HTTP (porta 80) para as aplicações e validação de SSL (Let's Encrypt)
  ingress_security_rules {
    protocol = "6"
    source   = "0.0.0.0/0"
    tcp_options {
      min = 80
      max = 80
    }
  }

  # ENTRADA - HTTPS (porta 443) para as aplicações com SSL
  ingress_security_rules {
    protocol = "6"
    source   = "0.0.0.0/0"
    tcp_options {
      min = 443
      max = 443
    }
  }

  # ENTRADA - Painel do Coolify (porta 8000) — restrito ao IP do administrador
  ingress_security_rules {
    protocol = "6"
    source   = var.panel_ingress_cidr
    tcp_options {
      min = 8000
      max = 8000
    }
  }
}

# A Subnet é a sub-rede onde a máquina vive. Aqui é REGIONAL e pública.
resource "oci_core_subnet" "subnet" {
  compartment_id    = var.compartment_ocid
  vcn_id            = oci_core_vcn.vcn.id
  cidr_block        = "10.0.1.0/24"
  display_name      = "coolify-subnet"
  dns_label         = "coolifysub"
  route_table_id    = oci_core_route_table.rt.id
  security_list_ids = [oci_core_security_list.sl.id]
  # false = a subnet ATRIBUI IPs públicos (precisamos disso para acessar de fora)
  prohibit_public_ip_on_vnic = false
}

# =============================================================================
# A INSTÂNCIA (a máquina virtual ARM A1.Flex)
# =============================================================================
resource "oci_core_instance" "coolify" {
  compartment_id = var.compartment_ocid
  # Escolhe o AD pelo índice (troque var.ad_index se der "out of capacity")
  availability_domain = data.oci_identity_availability_domains.ads.availability_domains[var.ad_index].name
  display_name        = var.instance_display_name
  shape               = "VM.Standard.A1.Flex" # shape ARM Ampere (free tier)

  # Configuração flexível de CPU/RAM (a "Flex" permite escolher)
  shape_config {
    ocpus         = var.instance_ocpus     # 4 OCPUs
    memory_in_gbs = var.instance_memory_gb # 24 GB
  }

  # Onde a placa de rede virtual fica conectada + IP público
  create_vnic_details {
    subnet_id        = oci_core_subnet.subnet.id
    assign_public_ip = true # garante IP público
    hostname_label   = "coolify"
  }

  # Imagem do SO + tamanho do disco de boot
  source_details {
    source_type             = "image"
    source_id               = data.oci_core_images.ubuntu_arm.images[0].id
    boot_volume_size_in_gbs = var.boot_volume_size_gb # 200 GB
  }

  # Metadados: chave SSH pública + script cloud-init (instala o Coolify)
  metadata = {
    ssh_authorized_keys = tls_private_key.ssh.public_key_openssh
    # cloud-init precisa ser passado em base64
    user_data = base64encode(file("${path.module}/cloud-init.yaml"))
  }

  # Evita recriar a máquina à toa se a imagem mais recente mudar
  lifecycle {
    ignore_changes = [source_details[0].source_id]
  }
}
