#!/usr/bin/env bash
# Fresh Ubuntu 24.04 Jenkins controller. Run: sudo bash controller-setup.sh
set -Eeuo pipefail
[[ $EUID -eq 0 ]] || { echo 'Run with sudo.' >&2; exit 1; }
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y fontconfig openjdk-21-jre-headless ca-certificates curl git openssh-client
install -d -m 0755 /etc/apt/keyrings
curl -fsSL https://pkg.jenkins.io/debian-stable/jenkins.io-2026.key \
  -o /etc/apt/keyrings/jenkins-keyring.asc
echo 'deb [signed-by=/etc/apt/keyrings/jenkins-keyring.asc] https://pkg.jenkins.io/debian-stable binary/' \
  > /etc/apt/sources.list.d/jenkins.list
apt-get update
apt-get install -y jenkins
systemctl enable --now jenkins

key_dir=/root/project-3-bootstrap-keys
install -d -m 0700 "$key_dir"
for target in agent kmaster; do
  if [[ ! -f "$key_dir/controller-to-$target" ]]; then
    ssh-keygen -q -t ed25519 -N '' -C "project-3-jenkins-to-$target" -f "$key_dir/controller-to-$target"
  fi
  echo "Public key for $target:"
  cat "$key_dir/controller-to-$target.pub"
done
echo 'Initial password: sudo cat /var/lib/jenkins/secrets/initialAdminPassword'
echo "Private keys for Jenkins configuration are in $key_dir; do not commit them."
