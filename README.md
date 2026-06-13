# Oracle Cloud Free Tier + Terraform + Coolify

Provisiona, **via Terraform**, uma instância ARM gratuita (Always Free) na Oracle Cloud
com o [Coolify](https://coolify.io) — um PaaS self-hosted estilo Heroku/Vercel — já
instalado e pronto pra fazer deploy das suas aplicações.

## O que é criado

- **1 instância ARM A1.Flex** (até 4 OCPUs / 24 GB RAM / 200 GB disco — limite do Free Tier)
- **Rede completa:** VCN, Internet Gateway, Route Table, Subnet pública e Security List
- **Par de chaves SSH** gerado automaticamente
- **Coolify** instalado no primeiro boot (via `cloud-init`), com as portas 80/443/8000 abertas

## Pré-requisitos

- Conta na [Oracle Cloud](https://www.oracle.com/cloud/free/) (Always Free)
- [Terraform](https://developer.hashicorp.com/terraform/install) instalado
- Uma **API Key** da OCI cadastrada (Console → *Identity → Users → seu usuário → API Keys*)

## Uso

```bash
# 1. Preencha suas credenciais
cp terraform.tfvars.example terraform.tfvars
$EDITOR terraform.tfvars

# 2. Inicialize, revise e aplique
terraform init
terraform plan
terraform apply
```

Ao final, o Terraform imprime o IP público, o link do painel e o comando SSH.
O Coolify leva alguns minutos pós-boot para terminar de instalar — depois acesse
`http://<IP>:8000` para o setup inicial.

Para destruir tudo:

```bash
terraform destroy
```

## Estrutura dos arquivos

| Arquivo | O que faz |
|---|---|
| `main.tf` | Recursos: providers, chave SSH, rede (VCN/subnet/gateway), Security List e a instância |
| `variables.tf` | **Declaração** das variáveis (nome, tipo, default) |
| `outputs.tf` | O que é exibido no fim do `apply` (IP, URL do painel, comando SSH) |
| `cloud-init.yaml` | Script de primeiro boot: abre o firewall interno do Ubuntu e instala o Coolify |
| `terraform.tfvars.example` | Modelo das variáveis — copie para `terraform.tfvars` e preencha |
| `.gitignore` | Mantém segredos e estado fora do Git |

## Principais variáveis

| Variável | Descrição | Default |
|---|---|---|
| `tenancy_ocid`, `user_ocid`, `fingerprint`, `private_key_path` | Credenciais da API OCI | — |
| `region` | Região OCI | `us-ashburn-1` |
| `compartment_ocid` | Compartment alvo (pode ser o tenancy raiz) | — |
| `instance_ocpus` / `instance_memory_gb` / `boot_volume_size_gb` | Tamanho da máquina | `4` / `24` / `200` |
| `ad_index` | Availability Domain (troque se der *out of capacity*) | `0` |
| `ssh_ingress_cidr` | CIDR liberado para SSH (22) | `0.0.0.0/0` |
| `panel_ingress_cidr` | CIDR liberado para o painel Coolify (8000) | `0.0.0.0/0` |

## Segurança

- **Nunca** versione `terraform.tfvars`, o estado (`*.tfstate`) ou a chave SSH — o
  `.gitignore` já cuida disso. O estado contém a chave privada em texto puro.
- Para restringir o acesso, troque `ssh_ingress_cidr` / `panel_ingress_cidr` para o
  seu IP (`SEU_IP/32`).
- ⚠️ Restringir a porta **8000** ao seu IP **quebra o webhook de auto-deploy do GitHub**
  (o GitHub precisa alcançar essa porta). Alternativas: liberar também as faixas de IP
  do GitHub, ou expor o Coolify atrás de um domínio com HTTPS na porta 443 e então
  fechar a 8000.

## Notas

- A imagem Ubuntu da Oracle bloqueia tudo via `iptables` menos a porta 22 — por isso o
  `cloud-init` abre 80/443/8000 internamente, além da Security List na OCI.
- Se o `apply` falhar com **"Out of host capacity"**, é escassez de ARM gratuito na
  região; troque o `ad_index` ou tente novamente mais tarde.
