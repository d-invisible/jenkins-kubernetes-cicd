# Project 3 setup: AWS, Jenkins, Docker Hub and Kubernetes

This guide starts from an AWS account and an administration workstation. All
infrastructure definitions and installation scripts are included in this project.
The five-VM layout matches the supplied screenshot: Jenkins controller and Docker
agent in `ap-southeast-2b`, and the Kubernetes control plane and both workers in
`ap-southeast-2a`. It does not provide a highly available control plane or production
ingress/TLS. See [the EC2 inventory screenshot](screenshots/aws-instances.png).

For the existing five instances, keep their current administration SSH key and
skip the new-key and Terraform provisioning commands below. Set the IP variables
in step 2 to their actual addresses, then continue with the installation steps as
needed. Terraform creates a new environment; it does not adopt those instances.

## 1. Workstation prerequisites and configuration

Use Bash on Linux, macOS or WSL with Git, OpenSSH, AWS CLI v2 and Terraform 1.6+
installed. Configure AWS credentials outside this repository using an AWS profile
or AWS SSO. Your AWS identity needs permission to manage VPCs, routes, security
groups, EC2 instances and key pairs, and to query AMIs and availability zones.
Terraform provisions the account selected by your current AWS credentials.

From the repository root:

```bash
aws sts get-caller-identity
terraform version
mkdir -p "$HOME/.ssh"
ssh-keygen -t ed25519 -f "$HOME/.ssh/project-3-admin" -C project-3-administration
cp projects/project-3/infra/terraform.tfvars.example projects/project-3/infra/terraform.tfvars
```

Edit `infra/terraform.tfvars`: replace the example `admin_cidr` with your public
IPv4 address followed by `/32`. Set `ssh_public_key_path` to the `.pub` file just
created. The default AWS region is `ap-southeast-2`, with CI AZ `ap-southeast-2b`
and cluster AZ `ap-southeast-2a`. Change both AZ inputs if changing the region.
If using a named profile,
export `AWS_PROFILE=YOUR_PROFILE` before Terraform commands. Keep the private key,
Terraform state, tfvars and AWS credentials out of Git; project ignore rules cover
the generated infrastructure files. Preserve the state locally until cleanup.

## 2. Provision the five AWS hosts

```bash
terraform -chdir=projects/project-3/infra init
terraform -chdir=projects/project-3/infra fmt -check
terraform -chdir=projects/project-3/infra validate
terraform -chdir=projects/project-3/infra plan -out=project-3.tfplan
terraform -chdir=projects/project-3/infra apply project-3.tfplan
terraform -chdir=projects/project-3/infra output
```

Review the plan before applying it. Apply creates billable AWS resources:

| Host Name tag | Instance | AZ | Software and role |
| --- | --- | --- | --- |
| `jenkins-controller` | `t3.micro` | `ap-southeast-2b` | Jenkins LTS, Java 21; schedules pipelines and stores credentials |
| `docker-agent` | `t3.micro` | `ap-southeast-2b` | Java 21, Gradle wrapper, Git, Docker; builds and pushes images |
| `kube-master` | `t3.small` | `ap-southeast-2a` | containerd, kubeadm, kubelet, kubectl; single control plane |
| `kube-wn-1` | `t3.small` | `ap-southeast-2a` | containerd, kubelet; application Pods |
| `kube-wn-2` | `t3.small` | `ap-southeast-2a` | containerd, kubelet; application Pods |

All hosts use Canonical Ubuntu 24.04 amd64, encrypted 30-GiB gp3 root volumes and
IMDSv2 when created by this template. These OS/storage/network details are not
visible in the screenshot. Terraform creates a dedicated `10.30.0.0/16` VPC, a
`10.30.1.0/24` public CI subnet in `ap-southeast-2b`, and a `10.30.2.0/24` public
cluster subnet in `ap-southeast-2a`, an internet gateway, a shared internet route, the
administration key pair and three security groups. Public IPs make workstation
SSH setup possible without a bastion; internal Jenkins/cluster traffic uses
private IPs. No NAT gateway, EKS service or load balancer is created.

The sizes match the observed learning setup. If the `t3.micro` build agent runs
out of memory during Gradle/Docker builds, increase its instance size before
retrying; this template does not add swap or bypass kubeadm resource checks.
EC2 Name tags match the screenshot where readable; the controller's full Name
tag is truncated there. OS hostnames remain `kmaster-node`, `worker-node1` and
`worker-node2` because those are the names used by the node installation scripts.

| Security group | Inbound rules |
| --- | --- |
| Controller | TCP 22 and 8080 from `admin_cidr` |
| Agent | TCP 22 from `admin_cidr` and the controller security group |
| Cluster | TCP 22 from `admin_cidr` and the agent security group; TCP 31028 from `admin_cidr`; internal traffic from the same cluster security group |

The cluster's internal rule covers API 6443, etcd 2379-2380, kubelet 10250 and
Flannel VXLAN UDP 8472 between cluster hosts. It does not allow internet clients
onto those ports. Outbound internet access permits packages and registry pulls.
Jenkins inbound agent port 50000 is unnecessary because the controller uses SSH.

In the same workstation Bash session, record the outputs:

```bash
ADMIN_KEY="$HOME/.ssh/project-3-admin"
CONTROLLER_IP=$(terraform -chdir=projects/project-3/infra output -raw controller_public_ip)
AGENT_IP=$(terraform -chdir=projects/project-3/infra output -raw agent_public_ip)
AGENT_PRIVATE_IP=$(terraform -chdir=projects/project-3/infra output -raw agent_private_ip)
MASTER_IP=$(terraform -chdir=projects/project-3/infra output -raw master_public_ip)
MASTER_PRIVATE_IP=$(terraform -chdir=projects/project-3/infra output -raw master_private_ip)
WORKER1_IP=$(terraform -chdir=projects/project-3/infra output -raw worker1_public_ip)
WORKER2_IP=$(terraform -chdir=projects/project-3/infra output -raw worker2_public_ip)
```

For existing instances not managed by this Terraform state, set the same variables
manually instead, using the EC2 details page for public and private IPs:

```bash
ADMIN_KEY="$HOME/.ssh/YOUR_EXISTING_EC2_PRIVATE_KEY"
CONTROLLER_IP='CONTROLLER_PUBLIC_IP'
AGENT_IP='DOCKER_AGENT_PUBLIC_IP'
AGENT_PRIVATE_IP='DOCKER_AGENT_PRIVATE_IP'
MASTER_IP='KUBE_MASTER_PUBLIC_IP'
MASTER_PRIVATE_IP='KUBE_MASTER_PRIVATE_IP'
WORKER1_IP='KUBE_WN_1_PUBLIC_IP'
WORKER2_IP='KUBE_WN_2_PUBLIC_IP'
```

Wait for EC2 status checks and SSH to become available. Verify each host's SSH
fingerprint through a trusted channel before accepting its key. Public IPs may
change if an instance is stopped and started; refresh Terraform outputs and
Jenkins connection settings when that happens.

## 3. Install the Jenkins controller

From the workstation:

```bash
scp -i "$ADMIN_KEY" projects/project-3/scripts/controller-setup.sh ubuntu@"$CONTROLLER_IP":~/
ssh -i "$ADMIN_KEY" ubuntu@"$CONTROLLER_IP" 'sudo bash ~/controller-setup.sh'
```

The script installs Java 21 and Jenkins LTS from Jenkins' signed package
repository, starts the service, and generates two separate SSH key pairs:

| Controller file | Purpose |
| --- | --- |
| `/root/project-3-bootstrap-keys/controller-to-agent` | Jenkins SSH agent credential |
| `/root/project-3-bootstrap-keys/controller-to-kmaster` | Publish Over SSH deployment credential |

Their `.pub` files are printed by the script. Record the complete public key for
each target. Keep the private keys on the controller for Jenkins configuration.

Retrieve the initial Jenkins password:

```bash
ssh -i "$ADMIN_KEY" ubuntu@"$CONTROLLER_IP" \
  'sudo cat /var/lib/jenkins/secrets/initialAdminPassword'
```

Open `http://CONTROLLER_PUBLIC_IP:8080` from your allowed workstation, unlock
Jenkins, install suggested plugins and create the administrator account. In
**Manage Jenkins > Plugins**, ensure these are installed: Pipeline, Git, GitHub,
JUnit, Credentials Binding, SSH Build Agents, and Publish Over SSH. In
**Manage Jenkins > Nodes > Built-In Node > Configure**, set the controller's
executors to `0` so builds run on the dedicated agent.

## 4. Prepare and register the build agent

Copy `controller-to-agent.pub`'s complete value into the variable below. This
variable is a public key, not a private key or a Docker token.

```bash
scp -i "$ADMIN_KEY" projects/project-3/scripts/agent-setup.sh ubuntu@"$AGENT_IP":~/
ssh -i "$ADMIN_KEY" ubuntu@"$AGENT_IP"
sudo AGENT_SSH_PUBLIC_KEY='ssh-ed25519 AAAA... project-3-jenkins-to-agent' bash ~/agent-setup.sh
exit
```

The script installs Java 21, Git and Docker, creates `jenkins-agent`, appends the
public key to its authorized keys, and prepares its workspace and Gradle cache.
Docker group membership gives this account root-equivalent host access; use this
agent for trusted jobs. Verify using a fresh session:

```bash
ssh -i "$ADMIN_KEY" ubuntu@"$AGENT_IP" \
  'sudo -iu jenkins-agent java -version && sudo -iu jenkins-agent git --version && sudo -iu jenkins-agent docker info'
```

Display the agent private key on the controller for entering into Jenkins:

```bash
ssh -i "$ADMIN_KEY" ubuntu@"$CONTROLLER_IP" \
  'sudo cat /root/project-3-bootstrap-keys/controller-to-agent'
```

In **Manage Jenkins > Credentials**, create an **SSH Username with private key**
credential with ID `project-3-agent-ssh`, username `jenkins-agent`, and that private
key. Add a **Permanent Agent** in **Manage Jenkins > Nodes**:

| Field | Value |
| --- | --- |
| Name | `project-3-agent` |
| Remote root directory | `/home/jenkins-agent/agent` |
| Executors | `1` |
| Labels | `jenkins-agent-node-label` |
| Usage | Only build jobs with matching label expressions |
| Launch method | Launch agents via SSH |
| Host | Agent **private** IP from Terraform |
| Credentials | `project-3-agent-ssh` |
| JavaPath, if required | `/usr/lib/jvm/java-21-openjdk-amd64/bin/java` |

Use host key verification. Compare the fingerprint printed by the setup script
with the host key seen from the controller and configure the matching known key
in Jenkins. Save and wait for the agent to become **Online**.

## 5. Install containerd and Kubernetes on the three cluster hosts

The scripts target fresh Ubuntu 24.04 nodes, Kubernetes `v1.37`, and the
release-pinned Flannel `v0.28.11`. Use containerd **2.3.x or 2.4.x** from Docker's
signed apt repository, following the runtime's Kubernetes 1.37 support matrix;
do not use Ubuntu's older containerd 1.x package for this baseline. Check support
before future runs. Version controls are `K8S_MINOR`, `K8S_PACKAGE_VERSION`,
`CONTAINERD_PACKAGE_VERSION` and `FLANNEL_VERSION`. Install exactly the same
Kubernetes and containerd package versions on all three hosts.

Copy the common node script from your workstation:

```bash
for NODE_IP in "$MASTER_IP" "$WORKER1_IP" "$WORKER2_IP"; do
  scp -i "$ADMIN_KEY" projects/project-3/scripts/cluster-node-setup.sh ubuntu@"$NODE_IP":~/
done
```

First prepare the control plane and list available package versions:

```bash
ssh -i "$ADMIN_KEY" ubuntu@"$MASTER_IP" \
  'sudo NODE_NAME=kmaster-node K8S_MINOR=v1.37 bash ~/cluster-node-setup.sh --prepare'
```

This preparation pass configures Linux networking and both signed apt repositories.
It intentionally does not install the runtime or Kubernetes packages yet. From
its `apt-cache madison` outputs, choose exact Kubernetes and containerd 2.3.x or
2.4.x versions from the middle column and set them locally:

```bash
K8S_PACKAGE_VERSION='EXACT_VERSION_FROM_APT_OUTPUT'
CONTAINERD_PACKAGE_VERSION='EXACT_2.3_OR_2.4_VERSION_FROM_APT_OUTPUT'
ssh -i "$ADMIN_KEY" ubuntu@"$MASTER_IP" \
  "sudo NODE_NAME=kmaster-node K8S_MINOR=v1.37 K8S_PACKAGE_VERSION='$K8S_PACKAGE_VERSION' CONTAINERD_PACKAGE_VERSION='$CONTAINERD_PACKAGE_VERSION' bash ~/cluster-node-setup.sh"
ssh -i "$ADMIN_KEY" ubuntu@"$WORKER1_IP" \
  "sudo NODE_NAME=worker-node1 K8S_MINOR=v1.37 K8S_PACKAGE_VERSION='$K8S_PACKAGE_VERSION' CONTAINERD_PACKAGE_VERSION='$CONTAINERD_PACKAGE_VERSION' bash ~/cluster-node-setup.sh"
ssh -i "$ADMIN_KEY" ubuntu@"$WORKER2_IP" \
  "sudo NODE_NAME=worker-node2 K8S_MINOR=v1.37 K8S_PACKAGE_VERSION='$K8S_PACKAGE_VERSION' CONTAINERD_PACKAGE_VERSION='$CONTAINERD_PACKAGE_VERSION' bash ~/cluster-node-setup.sh"
```

Each host gets its own hostname, swap is disabled, kernel modules and forwarding
are configured, containerd uses systemd cgroups, and kubelet/kubeadm/kubectl are
installed at the exact selected version and held. kubelet may restart or report
unhealthy before `kubeadm init` or `join`; that is expected at this stage. These
scripts are fresh-node installers, not cluster upgrade scripts.

## 6. Initialize the control plane and join both workers

From the workstation:

```bash
scp -i "$ADMIN_KEY" projects/project-3/scripts/control-plane-setup.sh ubuntu@"$MASTER_IP":~/
ssh -i "$ADMIN_KEY" ubuntu@"$MASTER_IP" \
  "sudo CONTROL_PLANE_IP='$MASTER_PRIVATE_IP' FLANNEL_VERSION=v0.28.11 bash ~/control-plane-setup.sh"
```

The script initializes the API server on the private IP, uses Pod CIDR
`10.244.0.0/16`, installs pinned Flannel, and prints a fresh join command. This Pod
CIDR is separate from the VPC CIDR. Copy the generated join command and execute
it with `sudo` on **each worker**, for example:

```bash
ssh -i "$ADMIN_KEY" ubuntu@"$WORKER1_IP"
sudo kubeadm join YOUR_MASTER_PRIVATE_IP:6443 --token YOUR_FRESH_TOKEN \
  --discovery-token-ca-cert-hash sha256:YOUR_CLUSTER_HASH
exit
ssh -i "$ADMIN_KEY" ubuntu@"$WORKER2_IP"
sudo kubeadm join YOUR_MASTER_PRIVATE_IP:6443 --token YOUR_FRESH_TOKEN \
  --discovery-token-ca-cert-hash sha256:YOUR_CLUSTER_HASH
exit
```

Replace the example command with the exact output from your own control plane.
If needed, generate a new one:

```bash
ssh -i "$ADMIN_KEY" ubuntu@"$MASTER_IP" 'sudo kubeadm token create --print-join-command'
```

Check the cluster on the control plane:

```bash
ssh -i "$ADMIN_KEY" ubuntu@"$MASTER_IP" \
  'sudo kubectl --kubeconfig=/etc/kubernetes/admin.conf get nodes -o wide'
ssh -i "$ADMIN_KEY" ubuntu@"$MASTER_IP" \
  'sudo kubectl --kubeconfig=/etc/kubernetes/admin.conf get pods -A'
```

Wait for three `Ready` nodes, healthy Flannel Pods and healthy CoreDNS. A worker
with role `<none>` is still a valid member; role labels are optional. The control
plane remains tainted for regular workloads, so application Pods run on workers.

## 7. Configure the Kubernetes deployment SSH user

Copy `controller-to-kmaster.pub`'s complete public key from the Jenkins controller.
Then run:

```bash
scp -i "$ADMIN_KEY" projects/project-3/scripts/deploy-user-setup.sh ubuntu@"$MASTER_IP":~/
ssh -i "$ADMIN_KEY" ubuntu@"$MASTER_IP"
sudo DEPLOY_SSH_PUBLIC_KEY='ssh-ed25519 AAAA... project-3-jenkins-to-kmaster' bash ~/deploy-user-setup.sh
exit
```

This creates `devopsadmin`, installs the public key without replacing existing
keys, and configures that user's kubectl access. For this dedicated learning
cluster it copies the kubeadm administrator kubeconfig. It does not grant OS
passwordless sudo. For a shared cluster, use namespace-scoped RBAC and deployment
credentials instead of this administrator kubeconfig.

## 8. Configure Docker Hub and Publish Over SSH

Create a **public** Docker Hub repository named `my-app` under your Docker Hub
username, and an access token with push permission. In Jenkins credentials, add:

| Field | Value |
| --- | --- |
| Kind | Username with password |
| ID | `dockerhub-creds` |
| Username | Docker Hub username |
| Password | Docker Hub access token |

Workers pull the public image independently. If you use a private repository,
create and reference an `imagePullSecret` in the application Pod template;
Jenkins' Docker login does not authenticate cluster workers.

Display the deployment private key on the controller:

```bash
ssh -i "$ADMIN_KEY" ubuntu@"$CONTROLLER_IP" \
  'sudo cat /root/project-3-bootstrap-keys/controller-to-kmaster'
```

In **Manage Jenkins > System > Publish over SSH**, set that private key and add:

| Field | Value |
| --- | --- |
| Name | `kmaster-node-server` |
| Hostname | Control-plane **private** IP from Terraform |
| Username | `devopsadmin` |
| Remote directory | `/home/devopsadmin` |

Save and use **Test Configuration**. Transfers and deployment commands run from
the build agent by default, so the agent must reach the private control-plane IP
on TCP 22. Verify the host key against the fingerprint printed by the user setup.
The uploaded manifest and SSH command use the same home directory.

## 9. Create and run the Jenkins pipeline

Create a **Pipeline** job with **Pipeline script from SCM**:

| Field | Value |
| --- | --- |
| SCM | Git |
| Repository URL | `https://github.com/d-invisible/jenkins.git` |
| Branch | `*/main` |
| Script Path | `projects/project-3/code/Jenkinsfile` |

The job definition comes from this repository. Its explicit checkout builds
`https://github.com/d-invisible/java-springboot-gradle-app` on `main`, including
that app repository's Dockerfile and `kubedeploy.yml` template. The local `code/`
folder is a complete app snapshot; modifying that snapshot alone does not change
the external app repository built by the job. Publish application releases to the
app repository, or deliberately change the checkout URL to your own app repository.

Select **Build Now**. Six stages should run: SCM checkout, Build, Docker image,
Docker push to DockerHub, Prepare deployment, Deploy to Kubernetes. The controller
stores configuration and credentials; Java, Gradle and Docker run on the agent.

The provided security groups allow Jenkins UI access from your administrator IP
only. Manual builds work with these rules. The Jenkinsfile also supports the
GitHub push trigger, but a webhook will not reach this restricted endpoint without
an additional deliberately configured ingress path. Automatic webhook ingress is
outside this five-host baseline.

## 10. Check the release and application

Jenkins builds and tests the application, archives `project-1.jar`, and publishes
one image under the full application Git SHA plus `latest`. It renders and
archives `kubedeploy.rendered.yml` with the SHA reference. Kubernetes applies that
rendered file, requests three replicas, and exposes them through NodePort 31028.
Do not apply the unrendered `IMAGE_REFERENCE` template.

SSH to the control plane as the administrator and switch kubectl to `devopsadmin`:

```bash
ssh -i "$ADMIN_KEY" ubuntu@"$MASTER_IP"
sudo -iu devopsadmin
kubectl rollout status deployment/dini-64-deploy --timeout=180s
kubectl get pods -l app=dini-64-app -o wide
kubectl get service dini-64-np-service
kubectl get deployment dini-64-deploy -o jsonpath='{.spec.template.spec.containers[0].image}'
echo
exit
exit
```

The image SHA must match the Jenkins build's archived manifest. From the allowed
workstation:

```bash
curl "http://$WORKER1_IP:31028/actuator/health"
curl "http://$WORKER1_IP:31028/api/hello?name=Asha"
curl "http://$WORKER2_IP:31028/actuator/health"
```

Pods are not guaranteed to be evenly distributed across workers. There are no
application readiness probes in this baseline manifest; rollout completion checks
Kubernetes availability, and the HTTP health check verifies the application.
A changed SHA triggers a rollout. Reapplying the same SHA does not itself trigger
another rollout. Keep published SHA tags immutable.

## 11. Troubleshooting, rollback and screenshot

| Symptom | Checks |
| --- | --- |
| AWS plan fails | AWS account/profile, EC2 quota, region and IAM permissions |
| Workstation cannot SSH | Current public IP matches `admin_cidr`; key and host status |
| Build remains queued | Exact agent label, online state and executor availability |
| Docker denied | Agent Docker group and fresh login session |
| Cluster node NotReady | `journalctl -u kubelet`, containerd, Flannel and internal SG traffic |
| SSH deploy fails | Key, `devopsadmin`, private host IP, remote directory and agent network path |
| ImagePullBackOff | SHA tag exists, public repository access, or configured imagePullSecret |
| Rollout times out | Pod events, app logs, node memory and Pod networking |
| NodePort unreachable | Worker public IP, port 31028 ingress, ready Pods and Service selector |

On the control plane as `devopsadmin`:

```bash
kubectl describe deployment dini-64-deploy
kubectl describe pods -l app=dini-64-app
kubectl logs -l app=dini-64-app --tail=100 --all-containers=true
kubectl get events --sort-by=.metadata.creationTimestamp
kubectl rollout history deployment/dini-64-deploy
```

The pipeline fails on apply errors or a rollout exceeding 180 seconds; its SSH
command timeout is 240 seconds. It does not roll back automatically. To revert to
an available previous Deployment revision:

```bash
kubectl rollout undo deployment/dini-64-deploy
kubectl rollout status deployment/dini-64-deploy --timeout=180s
```

Keep old SHA-tagged images available for rollback. The supplied Jenkins screenshot
is included at `screenshots/jenkins-stages.png` and embedded in the overview. It
shows `docker-gradle-kube-2` build `#1` with all six stages green. Replace it with
a newer run screenshot when refreshing the project evidence.

## 12. Remove the AWS resources

After collecting the screenshot and finishing the exercise, run from the same
workstation with the same state, AWS identity and tfvars:

```bash
terraform -chdir=projects/project-3/infra plan -destroy
terraform -chdir=projects/project-3/infra destroy
```

Review Terraform's proposed deletions and confirm only when ready. This removes
the five instances, their root volumes, the two subnets, dedicated network and AWS key-pair
registration. Docker Hub images and local SSH key files remain and can be managed
separately. Keep Terraform state until the destroy completes. AWS charges continue
while resources remain allocated.

## Sources and editable architecture

The implementation uses the official [Jenkins Linux installation guide](https://www.jenkins.io/doc/book/installing/linux/),
[Kubernetes kubeadm installation guide](https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/install-kubeadm/),
[kubeadm cluster guide](https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/create-cluster-kubeadm/),
[container runtime guide](https://kubernetes.io/docs/setup/production-environment/container-runtimes/),
and [Flannel instructions](https://github.com/flannel-io/flannel#deploying-flannel-manually).
Runtime selection follows the [containerd compatibility matrix](https://github.com/containerd/containerd/blob/main/RELEASES.md#kubernetes-support).
The earlier local Kubernetes notes supplied the intended three-node layout;
all commands needed for this project are now here and in its included scripts.

Edit `architecture.drawio` in draw.io. The overview uses the exported vector SVG;
all nodes, labels, boundaries and connectors remain editable in the source.
