#!/usr/bin/env bash
# Fresh Ubuntu 24.04 Jenkins agent; requires the controller-to-agent PUBLIC key.
set -Eeuo pipefail
[[ $EUID -eq 0 ]] || { echo 'Run with sudo.' >&2; exit 1; }
: "${AGENT_SSH_PUBLIC_KEY:?Supply the controller-to-agent public key}"
[[ $AGENT_SSH_PUBLIC_KEY == ssh-ed25519\ * ]] || { echo 'Expected an Ed25519 public key.' >&2; exit 1; }
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y openjdk-21-jdk git curl unzip ca-certificates openssh-server docker.io
systemctl enable --now ssh docker
id jenkins-agent >/dev/null 2>&1 || useradd --create-home --shell /bin/bash jenkins-agent
usermod -aG docker jenkins-agent
install -d -m 0700 -o jenkins-agent -g jenkins-agent /home/jenkins-agent/.ssh
touch /home/jenkins-agent/.ssh/authorized_keys
chown jenkins-agent:jenkins-agent /home/jenkins-agent/.ssh/authorized_keys
chmod 0600 /home/jenkins-agent/.ssh/authorized_keys
grep -qxF "$AGENT_SSH_PUBLIC_KEY" /home/jenkins-agent/.ssh/authorized_keys || \
  printf '%s\n' "$AGENT_SSH_PUBLIC_KEY" >> /home/jenkins-agent/.ssh/authorized_keys
install -d -m 0755 -o jenkins-agent -g jenkins-agent /home/jenkins-agent/agent /home/jenkins-agent/.gradle
echo 'Jenkins label: jenkins-agent-node-label; SSH user: jenkins-agent'
echo "Java: $(readlink -f "$(command -v java)")"
ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
