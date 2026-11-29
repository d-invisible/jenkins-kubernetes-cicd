# Project 3: Spring Boot CI/CD to Kubernetes

Jenkins builds and tests the Spring Boot Gradle application on a dedicated agent,
pushes its Docker image to Docker Hub, and deploys the checked-out Git commit's
image tag to Kubernetes through Publish Over SSH. The cluster has one control-plane
node and two workers, following the Kubernetes reference notes.

```mermaid
flowchart LR
    Git[GitHub: Spring Boot app] --> Controller[Jenkins controller]
    Controller --> Agent[Jenkins agent: Java 21, Gradle, Docker]
    Agent -->|Push SHA and latest tags| Hub[Docker Hub: my-app]
    Agent -->|SSH: manifest with SHA image| Master[Kubernetes control plane]
    Master --> Worker1[Worker 1: containerd and Pods]
    Master --> Worker2[Worker 2: containerd and Pods]
    Hub -->|Pull deployed SHA image| Worker1
    Hub -->|Pull deployed SHA image| Worker2
    User[Browser or curl] -->|NodePort 31028| Service[Service: dini-64-np-service]
    Service --> Worker1
    Service --> Worker2
```

The controller schedules the build; the agent builds the image. Kubernetes workers
run the application. Three replicas are requested; their placement across workers
is decided by the scheduler and is not guaranteed to be even.

## Pipeline at a glance

| Stage | Result |
| --- | --- |
| SCM checkout | Checks out `d-invisible/java-springboot-gradle-app` from `main`; records its full Git SHA |
| Build | Runs `./gradlew clean build`, publishes test results, and archives `project-1.jar` |
| Docker image | Builds the image tagged with the application commit SHA |
| Docker push to DockerHub | Pushes `DOCKER_USER/my-app:SHA` and a convenience `latest` tag |
| Prepare deployment | Renders and archives the manifest using the SHA image reference |
| Deploy to Kubernetes | Transfers the manifest, applies it, and waits for rollout completion |

Kubernetes deploys the SHA tag. Pushing `latest` alone does not change the running
Deployment. Rebuilding the same commit uses the same tag; use a new source commit
for a new application release and avoid overwriting published SHA tags.

## Files

| Path | Purpose |
| --- | --- |
| [SETUP.md](SETUP.md) | Jenkins settings, SSH access, cluster checks, deployment, and troubleshooting |
| [code/Jenkinsfile](code/Jenkinsfile) | Project 3 Kubernetes pipeline |
| [code/jenkins/](code/jenkins/) | Preserved VM and Kubernetes pipeline variants |
| [code/kubedeploy.yml](code/kubedeploy.yml) | Deployment and NodePort Service template |
| [code/Dockerfile](code/Dockerfile) | Java 21 runtime image for the Gradle JAR |
| [references/kubernetes-setup.md](references/kubernetes-setup.md) | Cluster preparation and mapping to the supplied local reference |
| [screenshots/README.md](screenshots/README.md) | Place for the Jenkins screenshot to be added later |

## Application and evidence

The app exposes `/`, `/api/hello?name=Asha`, and `/actuator/health`. The local app
snapshot comes from commit `5c7433c`; Jenkins checks out the app repository's current
`main` at build time. The existing JAR name remains `project-1.jar`.

The Jenkins screenshot is pending. Add it as `screenshots/jenkins-stages.png` after
the live pipeline completes. This project does not claim a completed live deployment.

Start with [SETUP.md](SETUP.md).
