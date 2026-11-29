# Project 3: Jenkins CI/CD to Kubernetes on AWS

A self-contained Spring Boot delivery project: provision five Ubuntu EC2 hosts,
install Jenkins and its build agent, create a kubeadm cluster with two workers,
then build, publish and roll out a Git-SHA-tagged Docker image.

![Project 3 architecture](architecture.png)

[Edit the architecture in draw.io](architecture.drawio). The diagram uses official
AWS and Kubernetes icons and shows this project's actual single-AZ learning setup.

## What this project creates

| Layer | Included implementation |
| --- | --- |
| AWS | Dedicated VPC, public subnet, internet gateway, routes, three security groups, SSH key-pair registration and five EC2 hosts |
| Jenkins controller | Java 21, Jenkins LTS, agent and deployment SSH keys, UI/plugin setup |
| Jenkins agent | Java 21, Git, Docker, isolated build workspace and Jenkins SSH agent configuration |
| Kubernetes | containerd, exact-version Kubernetes packages, one control plane, Flannel, two workers and deployment SSH user |
| CI/CD | Gradle build/test, JAR archive, Docker Hub SHA and latest tags, rendered manifest and rollout status |
| Operations | HTTP checks, troubleshooting, rollback and Terraform cleanup |

Everything needed to set up the environment is contained here. Start with
[SETUP.md](SETUP.md), which provides the full sequence from workstation preparation
to resource removal. Terraform is supplied as configuration only; no AWS resources
are created by adding these files to the repository.

## Pipeline

| Stage | Result |
| --- | --- |
| SCM checkout | Fetch application source from GitHub and capture its full commit SHA |
| Build | Gradle build/test and JAR archive |
| Docker image | Build the Java 21 runtime image |
| Docker push to DockerHub | Publish the same image as `my-app:SHA` and `my-app:latest` |
| Prepare deployment | Replace the manifest placeholder with the exact SHA image |
| Deploy to Kubernetes | SSH transfer, kubectl apply and bounded rollout check |

Jenkins reads its definition from `projects/project-3/code/Jenkinsfile`, then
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
| [architecture.png](architecture.png) | Exported architecture preview |
| [architecture.md](architecture.md) | Diagram editing, icon sources and review notes |
| [references/kubernetes-setup.md](references/kubernetes-setup.md) | Version policy, original reference provenance and official sources |
| [screenshots/README.md](screenshots/README.md) | Instructions for adding the future Jenkins screenshot |

## Application and validation

Endpoints: `/`, `/api/hello?name=Asha`, `/actuator/health`. The packaged JAR is
`project-1.jar`; that is the application artifact name. The initial snapshot is
application commit `5c7433c`; live Jenkins runs fetch the current application main.

Local app tests and JAR packaging were verified. AWS provisioning and a live
Jenkins/Kubernetes run have not been executed as part of creating these files.
Add your Jenkins screenshot as `screenshots/jenkins-stages.png` after the live run.

This baseline uses one availability zone, a single control plane, public host IPs
with restricted inbound access, and an administrator kubeconfig for a dedicated
learning cluster. It is not a production HA or public web-ingress design.
