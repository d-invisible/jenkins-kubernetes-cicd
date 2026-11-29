# Project 3 screenshots

`aws-instances.png` is the supplied EC2 inventory screenshot, preserved without
modification. It shows two `t3.micro` Jenkins hosts in `ap-southeast-2b` and three
`t3.small` Kubernetes hosts in `ap-southeast-2a`, all running with status checks
passing. It does not establish a successful Jenkins pipeline or Kubernetes rollout.

## Jenkins screenshot

`jenkins-stages.png` is the supplied screenshot of `docker-gradle-kube-2` build
`#1`. All six stages are green. The selected Prepare deployment stage records
the rendered manifest and SHA-tagged image `dini64/my-app:5c7433c…`.

Save an updated successful Project 3 pipeline screenshot as `jenkins-stages.png` in this
folder. Include the build number and all six stages if possible. Remove any
visible secrets before committing it.

The Project 3 overview embeds the screenshot with:

```markdown
![Project 3 Jenkins stages](screenshots/jenkins-stages.png)
```

## Application screenshot

`application-response.png` is the supplied browser screenshot of `/api/hello`
through NodePort `31028`. Its JSON message ends in `Rolling update SUCCESSFUL`.
The overview displays it immediately after the Jenkins stages screenshot, beneath
the architecture diagram.
