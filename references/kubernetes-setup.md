# Kubernetes reference for Project 3

This project follows the local notes at `D:\paperlive\devops\kubernetes`.
Those source files remain unchanged. They describe one Ubuntu control-plane VM,
two worker VMs, containerd, kubeadm, Flannel, and the `devopsadmin` SSH user.

| Original reference path under that folder | Run on | Purpose |
| --- | --- | --- |
| `learning/paperlive/k8s-setup/common-setup.md` | All three nodes | Hostname, swap, modules, networking, containerd, Kubernetes tools |
| `learning/paperlive/k8s-setup/master-setup.md` | Control plane | Initialize the cluster and install Pod networking |
| `learning/paperlive/k8s-setup/worker-setup.md` | Each worker | Join the cluster |
| `learning/paperlive/master-node-user.md` | Control plane | Configure the SSH user and kubectl access |
| `learning/paperlive/k8s-setup/kubernetes-setup-explained.md` | Read before setup | Explain the components and command order |

## 1. Prepare all three nodes

Choose a distinct hostname on each machine. Disable swap for this lab, load
`overlay` and `br_netfilter`, and enable IP forwarding and bridged traffic handling.
Install and configure containerd with CRI enabled and a systemd cgroup driver that
matches kubelet. The containerd configuration section differs between major
versions; use the section documented for the version actually installed.

Install matching kubeadm, kubelet, and kubectl versions from the Kubernetes
package repository for your chosen supported minor release, and hold their
packages to avoid an accidental partial upgrade. Follow the current
[kubeadm installation guide](https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/install-kubeadm/)
and [container runtime guide](https://kubernetes.io/docs/setup/production-environment/container-runtimes/)
for the package and runtime commands.

The source notes mix a `v1.33` package repository with `v1.24` sample output. Do
not use that sample output to select a version. Their `apt-key` containerd command
and old Flannel URL should also be checked against current installation instructions.

## 2. Initialize the control plane

With the prerequisites installed and adequate CPU and memory, run on `kmaster-node`:

```bash
sudo kubeadm config images pull
sudo kubeadm init --pod-network-cidr=10.244.0.0/16
mkdir -p "$HOME/.kube"
sudo cp /etc/kubernetes/admin.conf "$HOME/.kube/config"
sudo chown "$(id -u):$(id -g)" "$HOME/.kube/config"
chmod 600 "$HOME/.kube/config"
```

The Pod CIDR must match the network add-on and must not overlap the VM network.
Use adequate VM resources rather than the reference's CPU/memory preflight bypass.

Install a compatible, reviewed Flannel release using the
[Flannel deployment instructions](https://github.com/flannel-io/flannel#deploying-flannel-manually).
Use a release-pinned manifest for repeatable setup and verify its Pod CIDR and
required node-to-node ports. The default Flannel Pod CIDR is `10.244.0.0/16`.

## 3. Join the workers

Generate a fresh command on the control plane:

```bash
sudo kubeadm token create --print-join-command
```

Run the resulting `sudo kubeadm join ...` command on each prepared worker. Use
your own API address, token, and certificate hash, not the historical values in
the reference. See the [official cluster creation guide](https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/create-cluster-kubeadm/).

Back on the control plane:

```bash
kubectl get nodes -o wide
kubectl get pods -A
```

Wait for all nodes to become `Ready`. A worker displaying `<none>` in the roles
column can still run workloads; a role label is optional.

## 4. Give Jenkins an SSH deployment path

Follow [Project 3 setup, step 3](../SETUP.md#3-configure-the-kubernetes-ssh-user)
to configure `devopsadmin`, its kubeconfig, and a dedicated Jenkins SSH key. This
uses the same user as the reference, preserves existing authorized keys, and sets
permissions separately for the SSH directory and files.

Once Jenkins can SSH to the control plane and that user can run `kubectl`, the
pipeline can deploy. The controller and build agent remain separate from the
three Kubernetes nodes in this project layout.
