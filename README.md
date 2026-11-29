# Project 3: Jenkins CI/CD to Kubernetes on AWS

A self-contained Spring Boot delivery project: provision five Ubuntu EC2 hosts,
install Jenkins and its build agent, create a kubeadm cluster with two workers,
then build, publish and roll out a Git-SHA-tagged Docker image.

![Project 3 architecture](architecture.svg)

[Edit the architecture in draw.io](architecture.drawio). The diagram uses official
AWS and Kubernetes icons. Jenkins runs in `ap-southeast-2b`; Kubernetes runs in
`ap-southeast-2a`, matching the supplied EC2 screenshot. The SVG stays sharp when zoomed.

## Successful Jenkins run

![Project 3 Jenkins stages](screenshots/jenkins-stages.png)

Job `docker-gradle-kube-2`, build `#1`, shows all six stages green, including
Deploy to Kubernetes. Prepare deployment records the SHA-tagged image
`dini64/my-app:5c7433c…`.

## Application response

![Spring Boot application response through Kubernetes NodePort](screenshots/application-response.png)

The supplied browser screenshot shows `/api/hello` through NodePort `31028`
returning the greeting ending in `Rolling update SUCCESSFUL`.

## What this project creates

| Layer | Included implementation |
| --- | --- |
| AWS | Dedicated VPC, two public subnets in separate AZs, internet gateway, routes, three security groups, SSH key-pair registration and five EC2 hosts |
| Jenkins controller | Java 21, Jenkins LTS, agent and deployment SSH keys, UI/plugin setup |
| Jenkins agent | Java 21, Git, Docker, isolated build workspace and Jenkins SSH agent configuration |
| Kubernetes | containerd, exact-version Kubernetes packages, one control plane, Flannel, two workers and deployment SSH user |
| CI/CD | Gradle build/test, JAR archive, Docker Hub SHA and latest tags, rendered manifest and rollout status |
| Operations | HTTP checks, troubleshooting, rollback and Terraform cleanup |

Everything needed to set up the environment is contained here. Start with
[SETUP.md](SETUP.md), which provides the full sequence from workstation preparation
to resource removal. Terraform is supplied as configuration only; no AWS resources
are created by adding these files to the repository.

## Observed EC2 setup

![Project 3 EC2 instances](screenshots/aws-instances.png)

| Role / visible name | Instance type | Availability Zone |
| --- | --- | --- |
| Jenkins controller (name truncated in screenshot) | `t3.micro` | `ap-southeast-2b` |
| `docker-agent` | `t3.micro` | `ap-southeast-2b` |
| `kube-master` | `t3.small` | `ap-southeast-2a` |
| `kube-wn-1` | `t3.small` | `ap-southeast-2a` |
| `kube-wn-2` | `t3.small` | `ap-southeast-2a` |

The screenshot shows all five running with EC2 status checks passing. Terraform
reproduces these sizes and AZs for a new environment; it does not import the
existing instances. Ubuntu version, VPC/subnet CIDRs, disk configuration and
security groups are template choices, not facts established by the screenshot.

## Pipeline

| Stage | Result |
| --- | --- |
| SCM checkout | Fetch application source from GitHub and capture its full commit SHA |
| Build | Gradle build/test and JAR archive |
| Docker image | Build the Java 21 runtime image |
| Docker push to DockerHub | Publish the same image as `my-app:SHA` and `my-app:latest` |
| Prepare deployment | Replace the manifest placeholder with the exact SHA image |
| Deploy to Kubernetes | SSH transfer, kubectl apply and bounded rollout check |

In the standalone repository, Jenkins reads its definition from `code/Jenkinsfile`
(or `projects/project-3/code/Jenkinsfile` when using the parent Jenkins repository), then
builds `d-invisible/java-springboot-gradle-app` on `main`. The complete app snapshot
under `code/` is also included for inspection and local builds. Kubernetes deploys
the SHA tag; no manual tag entry is needed. The original VM pipeline remains
available under `code/jenkins/Jenkinsfile.vm` alongside the Kubernetes variant.

## Files

| Path | Purpose |
| --- | --- |
| [SETUP.md](SETUP.md) | Complete setup and operation guide |
| [infra/](infra/) | Terraform definitions and example input values |
| [scripts/](scripts/) | Controller, agent, cluster node, control plane and deployment user installers |
| [code/Jenkinsfile](code/Jenkinsfile) | Kubernetes delivery pipeline |
| [code/kubedeploy.yml](code/kubedeploy.yml) | Three-replica Deployment and NodePort 31028 Service template |
| [architecture.drawio](architecture.drawio) | Editable architecture source |
| [architecture.svg](architecture.svg) | Scalable vector architecture used by this overview |
| [architecture.png](architecture.png) | Raster fallback export |
| [screenshots/aws-instances.png](screenshots/aws-instances.png) | Supplied EC2 instance inventory |
| [screenshots/jenkins-stages.png](screenshots/jenkins-stages.png) | Successful Jenkins stages screenshot |
| [screenshots/application-response.png](screenshots/application-response.png) | Browser response from the deployed application |
| [architecture.md](architecture.md) | Diagram editing, icon sources and review notes |
| [references/kubernetes-setup.md](references/kubernetes-setup.md) | Version policy, original reference provenance and official sources |
| [screenshots/README.md](screenshots/README.md) | Screenshot descriptions and refresh instructions |

## Application and validation

Endpoints: `/`, `/api/hello?name=Asha`, `/actuator/health`. The packaged JAR is
`project-1.jar`; that is the application artifact name. The initial snapshot is
application commit `5c7433c`; live Jenkins runs fetch the current application main.

Local app tests and JAR packaging were verified. Terraform validation and mocked
plan checks cover the documented instance sizes and AZs; creating these files
did not provision or change AWS resources.

The Jenkins and application screenshots above document the supplied run. The
cluster and HTTP endpoint were not independently queried here.

This baseline separates Jenkins and Kubernetes across two AZs, with the single
control plane and both workers together in `ap-southeast-2a`. It uses public host IPs
with restricted inbound access, and an administrator kubeconfig for a dedicated
learning cluster. It is not a production HA or public web-ingress design.

## Repository and subtree sync

Standalone repository: [java-springboot-gradle-jenkins-proj-3](https://github.com/d-invisible/java-springboot-gradle-jenkins-proj-3).
The same project lives at `projects/project-3` in the parent
[jenkins repository](https://github.com/d-invisible/jenkins).

From the parent repository root, pull standalone updates with:

```bash
git subtree pull --prefix=projects/project-3 java-springboot-gradle-jenkins-proj-3 main
```

After committing project changes in the parent, publish the subtree with:

```bash
git subtree push --prefix=projects/project-3 java-springboot-gradle-jenkins-proj-3 main
git push origin main
```

The named subtree remote is configured in the parent checkout used to create the
repository. In a fresh parent clone, add it once before these commands:

```bash
git remote add java-springboot-gradle-jenkins-proj-3 https://github.com/d-invisible/java-springboot-gradle-jenkins-proj-3.git
```
