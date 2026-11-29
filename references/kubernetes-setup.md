# Kubernetes versions and sources

All required setup steps are in [SETUP.md](../SETUP.md) and the project's own
[scripts](../scripts/). No other project or local repository is required to
provision and configure the environment.

## Version controls

- Ubuntu 24.04 amd64: selected from Canonical AMIs by Terraform.
- Java 21 and Jenkins LTS: installed by `controller-setup.sh`.
- Kubernetes minor: `K8S_MINOR=v1.37` by default. Select one exact
  `K8S_PACKAGE_VERSION` from that minor's repository and use it on all nodes.
- Flannel: `FLANNEL_VERSION=v0.28.11`, a pinned release rather than a moving master URL.
- containerd: exact `CONTAINERD_PACKAGE_VERSION` from Docker's signed apt repository;
  choose 2.3.x or 2.4.x for Kubernetes 1.37. Configured for systemd cgroups and CRI.

The Terraform provider dependency is pinned by `infra/.terraform.lock.hcl`.
AMI selection and apt repositories can produce newer packages on future setups;
record the actual AMI, package versions and exported Terraform outputs for a run.
For long-term repeatability, pin an approved AMI and the remaining apt packages.

Check current Kubernetes support and Flannel compatibility before changing the
minor release. The cluster-node script is a fresh-install helper and refuses to
run against an already joined/initialized node; it is not an upgrade procedure.

## Provenance

The original layout reference was `D:\paperlive\devops\kubernetes`, including the
common, master, worker and master-user notes under `learning/paperlive/`. Those
notes remain unchanged. They informed the one-control-plane/two-worker layout and
`devopsadmin` username. Project 3 supplies its own commands, networking, fresh join
tokens and SSH setup rather than depending on those notes or their old examples.

The supplied EC2 screenshot refines that layout: two Jenkins `t3.micro` hosts in
`ap-southeast-2b`, and three Kubernetes `t3.small` hosts in `ap-southeast-2a`.
The Terraform template and diagram match this placement. The screenshot does not
show the existing VPC/subnets or OS/runtime versions; those remain explicit setup
choices rather than verified properties of the pictured hosts.

## Official references

- [Kubernetes supported releases](https://kubernetes.io/releases/)
- [Install kubeadm](https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/install-kubeadm/)
- [Create a cluster with kubeadm](https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/create-cluster-kubeadm/)
- [Container runtime and cgroup configuration](https://kubernetes.io/docs/setup/production-environment/container-runtimes/)
- [containerd Kubernetes compatibility matrix](https://github.com/containerd/containerd/blob/main/RELEASES.md#kubernetes-support)
- [Kubernetes ports and protocols](https://kubernetes.io/docs/reference/networking/ports-and-protocols/)
- [Flannel installation](https://github.com/flannel-io/flannel#deploying-flannel-manually)
- [Jenkins Linux installation](https://www.jenkins.io/doc/book/installing/linux/)
- [Terraform AWS provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
