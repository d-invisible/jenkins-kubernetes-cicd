#!/usr/bin/env bash
# Initialize the prepared control plane and install release-pinned Flannel.
set -Eeuo pipefail
[[ $EUID -eq 0 ]] || { echo 'Run with sudo.' >&2; exit 1; }
: "${CONTROL_PLANE_IP:?Supply the control plane PRIVATE IPv4 address}"
FLANNEL_VERSION="${FLANNEL_VERSION:-v0.28.11}"
[[ $CONTROL_PLANE_IP =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo 'Invalid IPv4 address.' >&2; exit 1; }
[[ $FLANNEL_VERSION =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo 'Use a release-pinned Flannel version.' >&2; exit 1; }
[[ ! -f /etc/kubernetes/admin.conf ]] || { echo 'Control plane already initialized.' >&2; exit 1; }
k8s_version=$(kubeadm version -o short)
kubeadm config images pull --kubernetes-version "$k8s_version"
kubeadm init --kubernetes-version "$k8s_version" \
  --apiserver-advertise-address "$CONTROL_PLANE_IP" --pod-network-cidr=10.244.0.0/16
export KUBECONFIG=/etc/kubernetes/admin.conf
flannel_manifest=$(mktemp)
trap 'rm -f "$flannel_manifest"' EXIT
curl -fsSL "https://github.com/flannel-io/flannel/releases/download/$FLANNEL_VERSION/kube-flannel.yml" \
  -o "$flannel_manifest"
kubectl apply -f "$flannel_manifest"
echo 'Run the generated join command on BOTH prepared workers:'
kubeadm token create --print-join-command
