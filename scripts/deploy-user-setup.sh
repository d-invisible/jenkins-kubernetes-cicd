#!/usr/bin/env bash
# Configure the control plane SSH user after kubeadm init.
set -Eeuo pipefail
[[ $EUID -eq 0 ]] || { echo 'Run with sudo.' >&2; exit 1; }
: "${DEPLOY_SSH_PUBLIC_KEY:?Supply the controller-to-kmaster PUBLIC key}"
[[ $DEPLOY_SSH_PUBLIC_KEY == ssh-ed25519\ * ]] || { echo 'Expected an Ed25519 public key.' >&2; exit 1; }
[[ -f /etc/kubernetes/admin.conf ]] || { echo 'Initialize the control plane first.' >&2; exit 1; }
id devopsadmin >/dev/null 2>&1 || useradd --create-home --shell /bin/bash devopsadmin
install -d -m 0700 -o devopsadmin -g devopsadmin /home/devopsadmin/.ssh /home/devopsadmin/.kube
touch /home/devopsadmin/.ssh/authorized_keys
chown devopsadmin:devopsadmin /home/devopsadmin/.ssh/authorized_keys
chmod 0600 /home/devopsadmin/.ssh/authorized_keys
grep -qxF "$DEPLOY_SSH_PUBLIC_KEY" /home/devopsadmin/.ssh/authorized_keys || \
  printf '%s\n' "$DEPLOY_SSH_PUBLIC_KEY" >> /home/devopsadmin/.ssh/authorized_keys
install -m 0600 -o devopsadmin -g devopsadmin /etc/kubernetes/admin.conf /home/devopsadmin/.kube/config
sudo -iu devopsadmin kubectl get nodes
ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
echo 'SSH user: devopsadmin; remote directory: /home/devopsadmin'
echo 'This learning setup grants Kubernetes admin access; OS passwordless sudo is not configured.'
