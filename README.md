# AWS US OpenVPN

Terraform project for a low-cost OpenVPN server in a US AWS region, plus a macOS CLI-only OpenVPN helper controlled by Make commands.

This does not use Tunnelblick or OpenVPN Connect. It uses the OpenVPN command-line binary installed with Homebrew.

## Cost Shape

Defaults are intentionally minimal:

- Region: `us-east-1`
- Instance: `t3.micro`
- Root disk: 8 GB `gp3`
- No NAT Gateway, no load balancer, no managed VPN service
- One public IPv4 address
- CPU credits set to `standard`

AWS charges for in-use and idle public IPv4 addresses. AWS currently includes 100 GB/month of data transfer out to the internet across services and regions, then charges metered rates. Video streaming can burn through that allowance quickly. If live streams freeze, keep `INSTANCE_TYPE=t3.micro` or larger and use the default OpenVPN MTU/MSS values in `.env`.

Pricing references:

- EC2 pricing and data transfer: https://aws.amazon.com/ec2/pricing/on-demand/
- VPC public IPv4 pricing: https://aws.amazon.com/vpc/pricing/

## Requirements

- Terraform `>= 1.5`
- AWS CLI configured with profile `business`
- AWS account permissions to create EC2, IAM, SSM Parameter Store, VPC security groups, and Elastic IP resources
- macOS with Homebrew for the CLI client helper

## Configure

Copy the example environment file and fill in your local values:

```bash
cp .env.example .env
```

This repo already includes a local ignored `.env` with low-cost defaults for this machine.

Useful `.env` variables:

- `AWS_PROFILE`: AWS CLI profile, default `business`
- `AWS_REGION`: AWS region, default `us-east-1`
- `PROJECT_NAME`: project tag applied to taggable AWS resources, default `dan_vpn`
- `ENVIROMENT`: environment tag applied to taggable AWS resources, default `prod`
- `VPN_NAME`: resource name prefix, default `openvpn-us-vpn`
- `INSTANCE_TYPE`: default `t3.micro`; use `t3.nano` only for very light browsing
- `CPU_CREDITS`: default `standard`
- `ALLOWED_VPN_CIDR`: source CIDR allowed to connect to OpenVPN
- `ALLOWED_SSH_CIDR`: source CIDR allowed to SSH; empty disables SSH
- `CLIENT_DNS`: DNS resolver pushed to the VPN client
- `OPENVPN_TUN_MTU`: tunnel MTU, default `1420`
- `OPENVPN_MSSFIX`: TCP MSS clamp, default `1360`

Use `.env` for local settings. Commit `.env.example`, but do not commit `.env`.

## AWS Server

Create the OpenVPN server:

```bash
make init
make plan
make apply
```

Wait 1-2 minutes after apply for the instance boot script to finish, then download the generated OpenVPN client config:

```bash
make client-config
```

That writes and prints:

```text
client.ovpn
```

Destroy everything when you are done:

```bash
make destroy
```

## macOS CLI OpenVPN Helper

1. Install Homebrew if missing:

Install Homebrew from the official Homebrew website:

```text
https://brew.sh/
```

2. Install OpenVPN CLI:

```bash
make vpn-install
```

3. Put AWS-generated OpenVPN config into this folder:

```text
client.ovpn
```

4. If you need to download it from AWS:

```bash
scp -i YOUR_KEY.pem ubuntu@VPN_PUBLIC_IP:/home/ubuntu/client.ovpn ./client.ovpn
```

For this Terraform project, prefer:

```bash
make client-config
```

5. Start VPN:

```bash
make vpn-up
```

6. Check VPN:

```bash
make vpn-status
```

7. Show current public IP:

```bash
make vpn-ip
```

8. Stop VPN:

```bash
make vpn-down
```

9. Debug logs:

```bash
make vpn-logs
```

10. macOS will ask for password because OpenVPN needs admin privileges to create VPN network routes.

11. This is CLI-only OpenVPN. It does not use Tunnelblick or OpenVPN Connect, but it still requires the OpenVPN command-line binary.

## Git

Generated Terraform state, downloaded `client.ovpn`, logs, PID files, `.pem` keys, and generated SSH keys are ignored by git.
