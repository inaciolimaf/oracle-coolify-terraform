# variables.tf
# -----------------------------------------------------------------------------
# Aqui DECLARAMOS as variáveis (nome, tipo, descrição). Os VALORES vão no
# terraform.tfvars. Separar declaração de valor mantém o código reutilizável.
# -----------------------------------------------------------------------------

# --- Credenciais de autenticação na OCI (vêm da Seção 2 do README) ---
variable "tenancy_ocid" {
  description = "OCID do tenancy (sua conta raiz)"
  type        = string
}

variable "user_ocid" {
  description = "OCID do seu usuário"
  type        = string
}

variable "fingerprint" {
  description = "Fingerprint da API Key cadastrada"
  type        = string
}

variable "private_key_path" {
  description = "Caminho local para a chave privada da API (.pem)"
  type        = string
}

variable "region" {
  description = "Região OCI"
  type        = string
  default     = "us-ashburn-1" # US East (Ashburn)
}

variable "compartment_ocid" {
  description = "OCID do compartment onde os recursos serão criados"
  type        = string
}

# --- Parâmetros da instância ---
variable "instance_display_name" {
  description = "Nome amigável da máquina"
  type        = string
  default     = "coolify-server"
}

variable "instance_ocpus" {
  description = "Número de OCPUs (núcleos). Free tier ARM permite ate 4."
  type        = number
  default     = 4
}

variable "instance_memory_gb" {
  description = "Memória em GB. Free tier ARM permite ate 24."
  type        = number
  default     = 24
}

variable "boot_volume_size_gb" {
  description = "Tamanho do disco de boot em GB (free tier ate 200 no total)"
  type        = number
  default     = 200
}

variable "ad_index" {
  description = "Índice do Availability Domain a usar (0, 1 ou 2). Troque se der 'out of capacity'."
  type        = number
  default     = 0
}

variable "ubuntu_version" {
  description = "Versão do Ubuntu LTS (suportada pelo Coolify)"
  type        = string
  default     = "24.04"
}

# Bloco CIDR liberado para SSH. Por segurança, restrinja ao SEU IP (ex.: "203.0.113.5/32").
# "0.0.0.0/0" = qualquer IP (cômodo, porém menos seguro).
variable "ssh_ingress_cidr" {
  description = "CIDR autorizado a acessar a porta 22 (SSH)"
  type        = string
  default     = "0.0.0.0/0"
}

# Bloco CIDR liberado para o painel do Coolify (porta 8000).
# Restrinja ao SEU IP/32 para que o painel admin não fique exposto na internet.
variable "panel_ingress_cidr" {
  description = "CIDR autorizado a acessar o painel do Coolify (porta 8000)"
  type        = string
  default     = "0.0.0.0/0"
}
