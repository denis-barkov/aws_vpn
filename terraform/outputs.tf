output "vpn_public_ip" {
  description = "Public IPv4 address of the VPN exit node."
  value       = aws_eip.vpn.public_ip
}

output "vpn_instance_id" {
  description = "EC2 instance ID of the VPN server."
  value       = aws_instance.vpn.id
}

output "openvpn_endpoint" {
  description = "OpenVPN endpoint for the generated client config."
  value       = "${aws_eip.vpn.public_ip}:${var.vpn_port}"
}

output "client_config_ssm_parameter" {
  description = "SSM SecureString parameter containing the OpenVPN client config."
  value       = local.ssm_client_config_name
}

output "client_config_command" {
  description = "Command to download the OpenVPN client config."
  value       = "make client-config"
}

output "ssh_private_key_path" {
  description = "Generated SSH private key path, unless ssh_public_key_path was supplied."
  value       = var.ssh_public_key_path == "" ? "${path.module}/.ssh/openvpn-us-key" : "external key from ssh_public_key_path"
}
