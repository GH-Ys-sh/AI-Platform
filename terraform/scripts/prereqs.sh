#!/usr/bin/env bash
set -euo pipefail
K8S_MINOR="${K8S_MINOR:-1.32}"

echo "== 1. Disable swap (kubelet refuses to start with swap on: memory accounting"
echo "      for pod eviction/QoS is undefined when the kernel can swap pages) =="
swapoff -a
sed -i '/\sswap\s/ s/^/#/' /etc/fstab

echo "== 2. Kernel modules =="
# overlay      -> containerd's overlayfs snapshotter (layered container filesystems)
# br_netfilter -> lets iptables see bridged traffic; required so kube-proxy/Calico
#                 can enforce Services/NetworkPolicies on pod bridge traffic
cat > /etc/modules-load.d/k8s.conf <<EOF
overlay
br_netfilter
EOF
modprobe overlay
modprobe br_netfilter

echo "== 3. Sysctls =="
# ip_forward       -> nodes route pod traffic between interfaces (mandatory for any CNI)
# bridge-nf-call-* -> pair with br_netfilter above
cat > /etc/sysctl.d/k8s.conf <<EOF
net.bridge.bridge-nf-call-iptables  = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward                 = 1
EOF
sysctl --system

echo "== 4. containerd (CRI runtime) =="
if ! command -v containerd >/dev/null; then
  apt-get update -y
  apt-get install -y containerd
fi
mkdir -p /etc/containerd
containerd config default > /etc/containerd/config.toml
# CRITICAL: kubelet (via kubeadm defaults) uses the systemd cgroup driver on
# systemd distros. containerd defaults to cgroupfs. If they disagree, pods
# randomly OOM/fail under load. Align containerd to systemd:
sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml
systemctl restart containerd
systemctl enable containerd

echo "== 5. kubeadm / kubelet / kubectl (pinned to v${K8S_MINOR}) =="
if ! command -v kubeadm >/dev/null; then
  apt-get install -y apt-transport-https ca-certificates curl gpg
  mkdir -p /etc/apt/keyrings
  curl -fsSL "https://pkgs.k8s.io/core:/stable:/v${K8S_MINOR}/deb/Release.key" \
    | gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
  echo "deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v${K8S_MINOR}/deb/ /" \
    > /etc/apt/sources.list.d/kubernetes.list
  apt-get update -y
  apt-get install -y kubelet kubeadm kubectl
  # hold: an unattended apt upgrade must NEVER bump cluster components —
  # K8s upgrades are a deliberate, ordered procedure (control plane first)
  apt-mark hold kubelet kubeadm kubectl
fi

echo "== 6. Longhorn prerequisites (Phase 5 dependency, installed now so one"
echo "      Terraform apply prepares nodes completely) =="
apt-get install -y open-iscsi nfs-common cryptsetup
systemctl enable --now iscsid

echo "== DONE: $(hostname) prepared =="
