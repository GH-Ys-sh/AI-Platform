output "nodes_prepared" {
  value = { for k, v in var.nodes : k => v.ip }
}

