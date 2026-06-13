# outputs.tf
# -----------------------------------------------------------------------------
# Define o que o Terraform IMPRIME ao final do "apply". Aqui mostramos o IP
# público, o link do painel e o comando SSH pronto para copiar e colar.
# -----------------------------------------------------------------------------

output "instance_public_ip" {
  description = "IP público da instância"
  value       = oci_core_instance.coolify.public_ip
}

output "coolify_dashboard_url" {
  description = "URL do painel do Coolify (aguarde alguns minutos apos o boot)"
  value       = "http://${oci_core_instance.coolify.public_ip}:8000"
}

output "ssh_command" {
  description = "Comando para acessar a maquina via SSH"
  value       = "ssh -i ${path.module}/coolify_ssh_key ubuntu@${oci_core_instance.coolify.public_ip}"
}

output "availability_domain_used" {
  description = "Qual AD foi usado (util ao depurar out-of-capacity)"
  value       = oci_core_instance.coolify.availability_domain
}
