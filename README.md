# AWS US WireGuard VPN

Small Terraform project for a low-cost WireGuard VPN exit node in a US AWS region.
It is intended for 1-2 people doing normal browsing and light streaming.

## Cost Shape

Defaults are intentionally minimal:

- Region: `us-east-1`
- Instance: `t3.nano`
- Root disk: 8 GB `gp3`
- No NAT Gateway, no load balancer, no managed VPN service
- One public IPv4 address
- CPU credits set to `standard`

Important AWS pricing notes:

- AWS charges for in-use and idle public IPv4 addresses.
- AWS currently includes 100 GB/month of data transfer out to the internet across services and regions, then charges metered rates.
- Video streaming can burn through that allowance quickly.

Pricing references:

- EC2 pricing and data transfer: https://aws.amazon.com/ec2/pricing/on-demand/
- VPC public IPv4 pricing: https://aws.amazon.com/vpc/pricing/

If your AWS account is eligible for EC2 Free Tier, a `t3.micro` may be covered, but the public IPv4 and high outbound bandwidth can still cost money. For lowest predictable paid usage, keep `t3.nano`.

## Requirements

- Terraform `>= 1.5`
- AWS CLI configured with profile `business`
- AWS account permissions to create EC2, IAM, SSM Parameter Store, VPC security groups, and Elastic IP resources
- WireGuard client app on your laptop/phone

## Usage

Copy the example environment file and fill in your local values:

```bash
cp .env.example .env
```

This repo already includes a local ignored `.env` with low-cost defaults for this machine.

```bash
make init
make plan
make apply
```

Wait 1-2 minutes after apply for the instance boot script to finish, then download the WireGuard client config:

```bash
make client-config
```

That writes and prints:

```text
build/wg-us-client.conf
```

Import that file into your WireGuard client and connect. Your traffic should exit through the AWS public IP in the configured US region.

Destroy everything when you are done:

```bash
make destroy
```

## Lock Down Access

By default, WireGuard UDP ingress is open to `0.0.0.0/0` so roaming clients can connect. For tighter access, set your current public IP:

```bash
make my-ip
```

Then apply with a CIDR:

```bash
ALLOWED_VPN_CIDR="$(make my-ip | tr -d '\n')/32" make apply
```

SSH is disabled by default. To enable it for troubleshooting, set `allowed_ssh_cidr` to your public IP `/32`.

## Configuration

Useful `.env` variables:

- `AWS_PROFILE`: AWS CLI profile, default `business`
- `AWS_REGION`: AWS region, default `us-east-1`
- `INSTANCE_TYPE`: default `t3.nano`; use `t3.micro` if Free Tier applies and you prefer more headroom
- `ALLOWED_VPN_CIDR`: source CIDR allowed to connect to WireGuard
- `ALLOWED_SSH_CIDR`: source CIDR allowed to SSH; empty disables SSH
- `CLIENT_DNS`: DNS resolver in the generated client config

Use `.env` for local settings. Commit `.env.example`, but do not commit `.env`.

## Git

Generated Terraform state, downloaded client configs, and generated SSH keys are ignored by git.
