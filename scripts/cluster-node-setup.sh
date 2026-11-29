#!/usr/bin/env bash
# Fresh Ubuntu 24.04 only; run on control plane AND both workers BEFORE kubeadm init/join.
set -Eeuo pipefail
[[ $EUID -eq 0 ]] || { echo 'Run with sudo.' >&2; exit 1; }
: "${NODE_NAME:?Set kmaster-node, worker-node1 or worker-node2}"
K8S_MINOR="${K8S_MINOR:-v1.37}"
setup_mode="${1:-install}"
[[ $setup_mode == install || $setup_mode == --prepare ]] || { echo 'Use install or --prepare.' >&2; exit 1; }
if [[ $setup_mode == install ]]; then
  : "${K8S_PACKAGE_VERSION:?Select one exact package version using --prepare first}"
  : "${CONTAINERD_PACKAGE_VERSION:?Select a containerd.io 2.3.x or 2.4.x package using --prepare}"
fi
[[ $NODE_NAME =~ ^(kmaster-node|worker-node[12])$ ]] || { echo 'Invalid node name.' >&2; exit 1; }
[[ $K8S_MINOR =~ ^v1\.[0-9]+$ ]] || { echo 'K8S_MINOR must look like v1.37.' >&2; exit 1; }
[[ ! -f /etc/kubernetes/kubelet.conf && ! -f /etc/kubernetes/admin.conf ]] || {
  echo 'Node is already part of a cluster; this is a fresh-node setup, not an upgrade.' >&2; exit 1;
}
export DEBIAN_FRONTEND=noninteractive
hostnamectl set-hostname "$NODE_NAME"
swapoff -a
sed -i.bak '/^[^#].*[[:space:]]swap[[:space:]]/s/^/#/' /etc/fstab
modprobe overlay
modprobe br_netfilter
printf 'overlay\nbr_netfilter\n' > /etc/modules-load.d/project-3.conf
cat > /etc/sysctl.d/99-project-3-kubernetes.conf <<'SYSCTL'
net.bridge.bridge-nf-call-iptables = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward = 1
SYSCTL
sysctl --system
apt-get update
apt-get install -y ca-certificates curl gpg apt-transport-https iptables conntrack socat ethtool
install -d -m 0755 /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
chmod a+r /etc/apt/keyrings/docker.asc
echo 'deb [arch=amd64 signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu noble stable' \
  > /etc/apt/sources.list.d/docker.list
curl -fsSL "https://pkgs.k8s.io/core:/stable:/$K8S_MINOR/deb/Release.key" \
  | gpg --dearmor --yes -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
echo "deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/$K8S_MINOR/deb/ /" \
  > /etc/apt/sources.list.d/kubernetes.list
apt-get update
if [[ $setup_mode == --prepare ]]; then
  echo 'Available package versions (choose ONE exact version for all three nodes):'
  apt-cache madison kubeadm
  apt-cache madison containerd.io
  echo 'Rerun with exact K8S_PACKAGE_VERSION and CONTAINERD_PACKAGE_VERSION (containerd 2.3.x or 2.4.x).'
  exit 0
fi
apt-get install -y "containerd.io=$CONTAINERD_PACKAGE_VERSION"
runtime_version=$(containerd --version | awk '{print $3}')
runtime_version="${runtime_version#v}"
[[ $runtime_version == 2.3.* || $runtime_version == 2.4.* ]] || {
  echo "Kubernetes 1.37 baseline requires containerd 2.3.x or 2.4.x; got $runtime_version." >&2; exit 1;
}
install -d -m 0755 /etc/containerd
containerd config default > /etc/containerd/config.toml
sed -i 's/SystemdCgroup = false/SystemdCgroup = true/g' /etc/containerd/config.toml
grep -q 'SystemdCgroup = true' /etc/containerd/config.toml || {
  echo 'Systemd cgroup setting not found; inspect the installed containerd version.' >&2; exit 1;
}
systemctl enable --now containerd
systemctl restart containerd
apt-mark hold containerd.io
apt-get install -y "kubelet=$K8S_PACKAGE_VERSION" "kubeadm=$K8S_PACKAGE_VERSION" "kubectl=$K8S_PACKAGE_VERSION" kubernetes-cni
apt-mark hold kubelet kubeadm kubectl
systemctl enable kubelet
echo 'Runtime and Kubernetes tools installed. kubelet becomes healthy after init/join.'
kubeadm version -o short
