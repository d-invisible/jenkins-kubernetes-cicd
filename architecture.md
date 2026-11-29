# Architecture diagram

Open [architecture.drawio](architecture.drawio) in draw.io Desktop or import it
into [app.diagrams.net](https://app.diagrams.net/). Every icon, text label, boundary
and connector is an editable element. [architecture.png](architecture.png) is the
high-resolution preview exported by draw.io Desktop 32.7.4.

The diagram describes the Terraform and shell scripts in this project: five
Ubuntu EC2 instances in one public subnet, a dedicated VPC, restricted ingress,
separate Jenkins controller/agent, and a kubeadm control plane with two workers.
It does not represent Amazon EKS or a highly available production deployment.
Three replicas are requested; the depicted workers do not imply even placement.

## Symbols and flow

- Official AWS EC2 and Internet Gateway shapes come from draw.io's AWS library
  (`mxgraph.aws4.ec2`, `mxgraph.aws4.internet_gateway`).
- Official Kubernetes Control Plane, Node and Service symbols come from draw.io's
  Kubernetes library (`mxgraph.kubernetes.icon2`).
- Blue connectors describe source/build and SSH deployment flows. Dashed gray
  connectors describe cluster control. Orange represents Docker Hub publishing
  and worker image pulls. Green represents application access and Service routing.
- GitHub and Docker Hub are external services. The gateway annotation describes
  outbound access from the public subnet; it is not an application load balancer.

## Authoring and review

The diagram was authored with the MIT-licensed
[public draw.io skill](https://github.com/bahayonghang/drawio-skills/tree/main/skills/drawio)
using its offline YAML workflow and native icon catalog, then exported and
visually inspected with official draw.io Desktop. Local YAML/preview/review files
are in the ignored `.drawio-tmp/architecture/` work directory. They are authoring
files; the portable editing deliverable is `architecture.drawio`.

The automated XML check passed. The skill's route estimator flags potential
crossings for a native orthogonal connector; Desktop's actual exported route was
visually checked to clear the labels. The Service and cluster-control lines cross
with a visible bridge rather than overlapping an icon or caption.

When editing, keep the topology aligned with `infra/` and `code/Jenkinsfile`, then
use **File > Export as > PNG** to refresh `architecture.png`. The future Jenkins
run screenshot belongs separately in `screenshots/jenkins-stages.png`.

Official references: [AWS diagrams in draw.io](https://www.drawio.com/docs/diagram-types/aws-diagrams/)
and [Kubernetes icons](https://github.com/kubernetes/community/tree/master/icons).
