# ~/ai-platform/infra/terraform/variables.tf
variable "nodes" {
  description = "Nodes to configure as Kubernetes members"
  type = map(object({
    ip   = string
    role = string
  }))
  default = {
    control-plane = { ip = "172.21.6.205", role = "control-plane" }
    worker-node   = { ip = "172.21.6.206", role = "worker-node" }
  }
}

variable "ssh_user" {
  type    = string
  default = "root"
}

variable "ssh_private_key" {
  type    = string
  default = "~/.ssh/id_ed25519"
}

variable "k8s_minor" {
  type    = string
  default = "1.32"
}

