# Project 1 Spring Boot App

A small Spring Boot REST service built with Java 21 and Gradle.

Endpoints:

- `GET /`
- `GET /api/hello?name=Asha`
- `GET /actuator/health`

Build and test:

```bash
./gradlew clean test bootJar --build-cache
```

Run:

```bash
java -jar build/libs/project-1.jar
```

## Jenkins pipelines

Project 3 uses the Kubernetes pipeline as its root `Jenkinsfile`. The application
repository and Practice 4 still preserve their original root VM pipeline.
Both variants are also available in this snapshot's `jenkins/` folder:

| Pipeline | Jenkins Script Path | Deployment |
| --- | --- | --- |
| Original | `jenkins/Jenkinsfile.vm` | JAR to the target VM, with approval |
| Kubernetes | `jenkins/Jenkinsfile.kubernetes` | Docker image to Kubernetes |

Set the Jenkins job's **Pipeline script from SCM > Script Path** to the desired
file. For a job checking out the parent `jenkins` repository, use
`projects/project-3/code/Jenkinsfile` for this project's Kubernetes pipeline, or
prepend `projects/project-3/code/` to the variant paths above. The Kubernetes
pipeline checks out the application repository for its build and image tag.

### Docker and Kubernetes deployment

`jenkins/Jenkinsfile.kubernetes` builds and tests the app on `jenkins-agent-node-label`, then
publishes the same Docker image under two tags: the full checked-out Git commit
SHA and `latest`. Kubernetes deploys the SHA tag; nobody needs to enter it manually.
Treat published SHA tags as immutable: do not overwrite them with different images.

Jenkins needs the Docker Hub username/token credential `dockerhub-creds` and the
Publish Over SSH server `kmaster-node-server`. The agent needs Java 21 or newer
and Docker access. The SSH user needs `kubectl` access to the target cluster;
configure the SSH server's remote directory as that user's home directory so the
uploaded manifest is available to the remote command.

`kubedeploy.yml` is a template with an `IMAGE_REFERENCE` placeholder. Jenkins
generates and archives `kubedeploy.rendered.yml` using the pushed SHA image,
transfers it to the Kubernetes server, and applies it. Do not apply the template
directly. Changing the deployed image tag triggers a rollout; rerunning the same
commit keeps the same tag. Jenkins waits up to 180 seconds for the rollout and
fails the build if deployment fails or times out. It does not roll back automatically.

To inspect the deployed version on the Kubernetes server:

```bash
kubectl get deployment dini-64-deploy -o jsonpath='{.spec.template.spec.containers[0].image}'
```

