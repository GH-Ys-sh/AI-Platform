# ~/ai-platform/infra/terraform/k8s-prerequisites.tf
resource "null_resource" "k8s_prereqs" {
  for_each = var.nodes

  # Re-run provisioners if the script content or K8s version changes
  triggers = {
    script_sha = filesha256("${path.module}/scripts/prereqs.sh")
    k8s_minor  = var.k8s_minor
  }

  connection {
    type        = "ssh"
    host        = each.value.ip
    user        = var.ssh_user
    private_key = file(pathexpand(var.ssh_private_key))
  }

  provisioner "file" {
    source      = "${path.module}/scripts/prereqs.sh"
    destination = "/tmp/prereqs.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "chmod +x /tmp/prereqs.sh",
      "sudo K8S_MINOR=${var.k8s_minor} /tmp/prereqs.sh",
    ]
  }
}

