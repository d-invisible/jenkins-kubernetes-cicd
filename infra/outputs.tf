output "hosts" {
  value = { for name, host in aws_instance.host : name => {
    public_ip  = host.public_ip
    private_ip = host.private_ip
    id         = host.id
    name       = host.tags["Name"]
    type       = host.instance_type
    zone       = host.availability_zone
  } }
}

output "controller_public_ip" { value = aws_instance.host["jenkins-controller"].public_ip }
output "agent_public_ip" { value = aws_instance.host["jenkins-agent"].public_ip }
output "agent_private_ip" { value = aws_instance.host["jenkins-agent"].private_ip }
output "master_public_ip" { value = aws_instance.host["kmaster-node"].public_ip }
output "master_private_ip" { value = aws_instance.host["kmaster-node"].private_ip }
output "worker1_public_ip" { value = aws_instance.host["worker-node1"].public_ip }
output "worker2_public_ip" { value = aws_instance.host["worker-node2"].public_ip }
output "jenkins_url" { value = "http://${aws_instance.host["jenkins-controller"].public_ip}:8080" }
output "application_url" { value = "http://${aws_instance.host["worker-node1"].public_ip}:31028" }
