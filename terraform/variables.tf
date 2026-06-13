variable "aws_profile" {
  description = "AWS CLI profile used by Terraform."
  type        = string
  default     = "business"
}

variable "aws_region" {
  description = "US AWS region where the VPN exit node is created."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project tag value applied to all taggable AWS resources."
  type        = string
  default     = "dan_vpn"
}

variable "enviroment" {
  description = "ENVIROMENT tag value applied to all taggable AWS resources."
  type        = string
  default     = "prod"
}

variable "vpn_name" {
  description = "Name prefix for VPN resources."
  type        = string
  default     = "openvpn-us-vpn"
}

variable "instance_type" {
  description = "EC2 instance type for the VPN server."
  type        = string
  default     = "t3.micro"
}

variable "cpu_credits" {
  description = "CPU credit mode for burstable instances. Use standard for predictable low cost."
  type        = string
  default     = "standard"

  validation {
    condition     = contains(["standard", "unlimited"], var.cpu_credits)
    error_message = "cpu_credits must be standard or unlimited."
  }
}

variable "vpn_port" {
  description = "OpenVPN UDP listen port."
  type        = number
  default     = 1194
}

variable "vpn_cidr" {
  description = "OpenVPN tunnel network."
  type        = string
  default     = "10.8.0.0"
}

variable "vpn_netmask" {
  description = "OpenVPN tunnel network mask."
  type        = string
  default     = "255.255.255.0"
}

variable "allowed_vpn_cidr" {
  description = "CIDR allowed to connect to OpenVPN. Use your public IP /32 for tighter access."
  type        = string
  default     = "0.0.0.0/0"
}

variable "allowed_ssh_cidr" {
  description = "CIDR allowed to SSH to the instance. Empty string disables inbound SSH."
  type        = string
  default     = ""
}

variable "client_dns" {
  description = "DNS resolver pushed into the generated OpenVPN client config."
  type        = string
  default     = "1.1.1.1"
}

variable "openvpn_tun_mtu" {
  description = "OpenVPN tunnel MTU. Lower values can reduce streaming stalls caused by fragmentation."
  type        = number
  default     = 1420
}

variable "openvpn_mssfix" {
  description = "OpenVPN TCP MSS clamp value. Helps TCP streams avoid fragmentation over the tunnel."
  type        = number
  default     = 1360
}

variable "ssh_public_key_path" {
  description = "Optional existing SSH public key path. When empty, Terraform generates a keypair in terraform/.ssh."
  type        = string
  default     = ""
}
