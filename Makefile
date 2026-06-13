SHELL := /bin/bash

-include .env

AWS_PROFILE ?= business
AWS_REGION ?= us-east-1
VPN_NAME ?= wg-us-vpn
INSTANCE_TYPE ?= t3.nano
CPU_CREDITS ?= standard
ALLOWED_VPN_CIDR ?= 0.0.0.0/0
ALLOWED_SSH_CIDR ?=
CLIENT_DNS ?= 1.1.1.1

TF_DIR := terraform
TFVARS := -var aws_profile=$(AWS_PROFILE) \
	-var aws_region=$(AWS_REGION) \
	-var vpn_name=$(VPN_NAME) \
	-var instance_type=$(INSTANCE_TYPE) \
	-var cpu_credits=$(CPU_CREDITS) \
	-var allowed_vpn_cidr=$(ALLOWED_VPN_CIDR) \
	-var allowed_ssh_cidr=$(ALLOWED_SSH_CIDR) \
	-var client_dns=$(CLIENT_DNS)

.PHONY: help init fmt validate plan apply destroy output client-config ssh show-ip my-ip

help:
	@printf "AWS WireGuard VPN commands\n\n"
	@printf "  make init          Install Terraform providers\n"
	@printf "  make plan          Preview infrastructure changes\n"
	@printf "  make apply         Create/update the VPN\n"
	@printf "  make destroy       Remove the VPN\n"
	@printf "  make client-config Print build/wg-us-client.conf\n"
	@printf "  make show-ip       Show the VPN server public IP\n"
	@printf "  make ssh           SSH to the VPN instance, if SSH access is enabled\n"
	@printf "  make my-ip         Print your current public IP\n\n"
	@printf "Loaded settings: AWS_PROFILE=%s AWS_REGION=%s INSTANCE_TYPE=%s\n" "$(AWS_PROFILE)" "$(AWS_REGION)" "$(INSTANCE_TYPE)"

init:
	terraform -chdir=$(TF_DIR) init

fmt:
	terraform -chdir=$(TF_DIR) fmt -recursive

validate:
	terraform -chdir=$(TF_DIR) validate

plan:
	terraform -chdir=$(TF_DIR) plan $(TFVARS)

apply:
	terraform -chdir=$(TF_DIR) apply $(TFVARS)

destroy:
	terraform -chdir=$(TF_DIR) destroy $(TFVARS)

output:
	terraform -chdir=$(TF_DIR) output

client-config:
	@mkdir -p build
	@PARAMETER=$$(terraform -chdir=$(TF_DIR) output -raw client_config_ssm_parameter); \
	aws --profile "$(AWS_PROFILE)" --region "$(AWS_REGION)" ssm get-parameter \
		--name "$$PARAMETER" \
		--with-decryption \
		--query Parameter.Value \
		--output text > build/wg-us-client.conf
	@chmod 600 build/wg-us-client.conf
	@cat build/wg-us-client.conf

show-ip:
	@terraform -chdir=$(TF_DIR) output -raw vpn_public_ip

ssh:
	@ssh -i terraform/.ssh/wg-us-key ec2-user@$$(terraform -chdir=$(TF_DIR) output -raw vpn_public_ip)

my-ip:
	@curl -s https://checkip.amazonaws.com
