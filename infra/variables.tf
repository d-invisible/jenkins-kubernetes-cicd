variable "region" {
  description = "AWS region for all five hosts."
  type        = string
  default     = "ap-southeast-2"
}

variable "admin_cidr" {
  description = "Your public IPv4 address as a /32; used for SSH, Jenkins UI and NodePort."
  type        = string
  validation {
    condition     = can(cidrnetmask(var.admin_cidr)) && can(regex("/32$", var.admin_cidr))
    error_message = "Set admin_cidr to your public IPv4 /32, not a public allow-all range."
  }
}

variable "ssh_public_key_path" {
  description = "Local path to your administration SSH PUBLIC key; never the private key."
  type        = string
}

variable "vpc_cidr" {
  description = "Dedicated VPC CIDR; must not overlap the Kubernetes Pod network."
  type        = string
  default     = "10.30.0.0/16"
}

variable "ci_subnet_cidr" {
  type    = string
  default = "10.30.1.0/24"
}

variable "cluster_subnet_cidr" {
  type    = string
  default = "10.30.2.0/24"
}

variable "ci_availability_zone" {
  description = "Jenkins controller and Docker agent AZ, matching the supplied EC2 screenshot."
  type        = string
  default     = "ap-southeast-2b"
}

variable "cluster_availability_zone" {
  description = "Kubernetes control plane and both workers AZ, matching the supplied EC2 screenshot."
  type        = string
  default     = "ap-southeast-2a"
}
