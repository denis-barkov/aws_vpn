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

variable "vpn_name" {
  description = "Name prefix for VPN resources."
  type        = string
  default     = "wg-us-vpn"
}

variable "instance_type" {
  description = "EC2 instance type for the VPN server."
  type        = string
  default     = "t3.nano"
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
  description = "WireGuard UDP listen port."
  type        = number
  default     = 51820
}

variable "vpn_cidr" {
  description = "WireGuard tunnel network."
  type        = string
  default     = "10.66.66.0/24"
}

variable "server_vpn_ip" {
  description = "WireGuard tunnel address assigned to the server."
  type        = string
  default     = "10.66.66.1/24"
}

variable "client_vpn_ip" {
  description = "WireGuard tunnel address assigned to the generated client."
  type        = string
  default     = "10.66.66.2/32"
}

variable "allowed_vpn_cidr" {
  description = "CIDR allowed to connect to WireGuard. Use your public IP /32 for tighter access."
  type        = string
  default     = "0.0.0.0/0"
}

variable "allowed_ssh_cidr" {
  description = "CIDR allowed to SSH to the instance. Empty string disables inbound SSH."
  type        = string
  default     = ""
}

variable "client_dns" {
  description = "DNS resolver pushed into the generated WireGuard client config."
  type        = string
  default     = "1.1.1.1"
}

variable "ssh_public_key_path" {
  description = "Optional existing SSH public key path. When empty, Terraform generates a keypair in terraform/.ssh."
  type        = string
  default     = ""
}
