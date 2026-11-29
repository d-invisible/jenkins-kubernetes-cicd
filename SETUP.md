# Project 3 setup

[Back to overview](README.md)

## 1. Prepare the machines

Reuse the Jenkins controller and Docker-capable build agent from
[Project 2](../project-2/SETUP.md). Its existing AWS and installation scripts can
be reused for those two hosts; they do not provision Kubernetes nodes.

Prepare a Kubernetes control-plane VM (`kmaster-node`) and two workers
(`worker-node1`, `worker-node2`) using the supplied reference. Follow
[the cluster preparation guide](references/kubernetes-setup.md) to map the reference
files to the correct machines and verify the cluster. Infrastructure commands in
the reference are manual steps; creating this project does not execute them.

The Jenkins agent needs Git, Java 21 or newer, Docker, and access to GitHub, Gradle
repositories, and Docker Hub. Cluster nodes use containerd; they do not need Docker
Engine to run these application containers. Workers must be able to pull the image
from Docker Hub.

Confirm from the control-plane host:

```bash
kubectl get nodes -o wide
kubectl get pods -A
```

All three nodes should be `Ready`, and the Pod network and DNS must be healthy.
Use a public Docker Hub `my-app` repository for this example. A private repository
also needs a Kubernetes image pull secret referenced by the Pod template; Jenkins'
Docker login does not authenticate the workers.

## 2. Check network access

| Connection | Required access |
| --- | --- |
| Administrator to Jenkins controller | TCP 8080 and administrative SSH |
| Controller to build agent | TCP 22 for the SSH agent launcher |
| Build agent to control plane | TCP 22 for Publish Over SSH |
| Cluster nodes to API server | TCP 6443 |
| Control plane to node kubelets | TCP 10250 |
| Cluster nodes to each other | Ports required by the chosen CNI; default Flannel VXLAN uses UDP 8472 |
| Browser or test host to workers | TCP 31028 for this application's NodePort |

Allow internal control-plane and node traffic according to the
[Kubernetes ports reference](https://kubernetes.io/docs/reference/networking/ports-and-protocols/)
and your CNI's documentation. Restrict SSH and NodePort ingress to the hosts or
source CIDRs that need them; the old reference's allow-all demo rule is unnecessary.

## 3. Configure the Kubernetes SSH user

The reference uses `devopsadmin`. Create that user on the control-plane node if it
does not exist. The following steps are for this learning cluster and grant the
user Kubernetes administrator access, matching the reference.

Run as an existing sudo-capable user on the control plane:

```bash
id devopsadmin || sudo useradd --create-home --shell /bin/bash devopsadmin
sudo install -d -m 0700 -o devopsadmin -g devopsadmin /home/devopsadmin/.kube
sudo install -m 0600 -o devopsadmin -g devopsadmin \
  /etc/kubernetes/admin.conf /home/devopsadmin/.kube/config
sudo install -d -m 0700 -o devopsadmin -g devopsadmin /home/devopsadmin/.ssh
```

On a trusted administration machine, generate a dedicated key pair:

```bash
ssh-keygen -t ed25519 -f "$HOME/project-3-kmaster" -C project-3-jenkins
```

Append its **public** key (`project-3-kmaster.pub`) to
`/home/devopsadmin/.ssh/authorized_keys` on the control plane. Preserve any existing
entries, set ownership to `devopsadmin:devopsadmin`, and use mode `0600`. Keep the
matching private key for the Jenkins credential; do not commit it. The remote
deployment commands use `kubectl` directly, so this workflow does not require
passwordless OS sudo for `devopsadmin`.

Verify from the Jenkins network before configuring the job:

```bash
ssh -i "$HOME/project-3-kmaster" devopsadmin@CONTROL_PLANE_IP \
  'kubectl get nodes && kubectl auth can-i patch deployments.apps -n default'
```

The authorization check should return `yes`. For a shared or production cluster,
replace the copied administrator kubeconfig with credentials and RBAC limited to
the deployment namespace.

## 4. Configure Jenkins

Install the **Pipeline**, **Git**, **GitHub**, **JUnit**, **Credentials Binding**,
**SSH Build Agents**, and **Publish Over SSH** plugins as needed.

Keep the build agent online with label `jenkins-agent-node-label`. Ensure its
Jenkins user can run `java -version` and `docker info`. A newly added Docker group
membership may require reconnecting the agent.

Create the Docker Hub credential:

| Field | Value |
| --- | --- |
| Kind | Username with password |
| ID | `dockerhub-creds` |
| Username | Docker Hub username |
| Password | Docker Hub access token with push permission |

In **Manage Jenkins > System > Publish over SSH**, configure the key and server:

| Setting | Value |
| --- | --- |
| Name | `kmaster-node-server` |
| Hostname | Reachable control-plane IP or DNS name |
| Username | `devopsadmin` |
| Remote directory | `/home/devopsadmin` |
| Private key | Dedicated `project-3-kmaster` private key |

Use **Test Configuration**. Verify the host's SSH fingerprint against the actual
control-plane machine. File transfer and remote command execution must both work.
The pipeline uploads `kubedeploy.rendered.yml` into this user's home directory and
uses it from the SSH session's home working directory.

## 5. Create the pipeline job

Create a **Pipeline** job with **Pipeline script from SCM**:

| Setting | Value |
| --- | --- |
| SCM | Git |
| Repository URL | `https://github.com/d-invisible/jenkins.git` |
| Branch | `*/main` |
| Script Path | `projects/project-3/code/Jenkinsfile` |

The pipeline explicitly checks out `https://github.com/d-invisible/java-springboot-gradle-app`
from `main` onto the agent. That application repository supplies the app, Dockerfile,
and `kubedeploy.yml` template. Changes only to Project 3's local app copy do not
change the code built by Jenkins; update the application repository for app releases.

Alternatively, when loading the pipeline from the application repository directly,
use Script Path `jenkins/Jenkinsfile.kubernetes`. Keep the original root Jenkinsfile
for existing VM jobs.

Select **Build Now** for the first run. Automatic GitHub-triggered builds also
require GitHub webhooks and Jenkins reachability to be configured.

## 6. Understand the deployed version

Jenkins automatically records `git rev-parse HEAD` after app checkout. It builds
one image and pushes `DOCKER_USER/my-app:FULL_COMMIT_SHA` and `:latest`. The
`IMAGE_REFERENCE` placeholder in `kubedeploy.yml` is replaced with the SHA reference
in a generated, archived `kubedeploy.rendered.yml`. Do not apply the template itself.

The Deployment `dini-64-deploy` requests three replicas of container
`dini-64-container`. The Service `dini-64-np-service` exposes application port 8080
through NodePort 31028 in the `default` namespace.

The remote command applies the generated manifest and waits up to 180 seconds for
the rollout. SSH has a 240-second command timeout. A failed apply or rollout fails
the build; there is no automatic rollback. A rerun of the same commit uses the same
image reference and does not itself trigger another rollout.

## 7. Verify and add the screenshot

Run on the control-plane host as `devopsadmin`:

```bash
kubectl rollout status deployment/dini-64-deploy --timeout=180s
kubectl get deployment dini-64-deploy
kubectl get pods -l app=dini-64-app -o wide
kubectl get service dini-64-np-service
kubectl get deployment dini-64-deploy \
  -o jsonpath='{.spec.template.spec.containers[0].image}'
echo
```

Check that the deployed SHA matches the Jenkins build's archived manifest. From a
host allowed to reach a worker's NodePort:

```bash
curl http://WORKER_IP:31028/actuator/health
curl 'http://WORKER_IP:31028/api/hello?name=Asha'
```

After the live run succeeds, add `screenshots/jenkins-stages.png` and embed it in
the overview as described in [screenshots/README.md](screenshots/README.md).

## 8. Troubleshoot or roll back

| Symptom | Check |
| --- | --- |
| Job remains queued | Agent online state and exact label |
| Docker permission denied | Agent user's Docker access and current group membership |
| Docker push denied | `dockerhub-creds`, token permission, and repository ownership |
| SSH transfer or file-not-found error | Server name, key, username, and home remote directory |
| kubectl connection or permission error | SSH user's kubeconfig, API reachability, and RBAC |
| ImagePullBackOff | Exact SHA exists, worker registry access, and private repository pull secret |
| Rollout timeout | Pod events, application logs, node capacity, and CNI health |
| NodePort unreachable | Worker address, TCP 31028 ingress, Service selector, and ready endpoints |

Useful commands:

```bash
kubectl describe deployment dini-64-deploy
kubectl describe pods -l app=dini-64-app
kubectl logs -l app=dini-64-app --tail=100 --all-containers=true
kubectl get events --sort-by=.metadata.creationTimestamp
```

To revert to an available previous Deployment revision:

```bash
kubectl rollout history deployment/dini-64-deploy
kubectl rollout undo deployment/dini-64-deploy
kubectl rollout status deployment/dini-64-deploy --timeout=180s
```

Keep previous SHA-tagged images in Docker Hub so workers can pull a rollback image.
