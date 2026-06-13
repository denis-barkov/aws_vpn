SHELL := /bin/bash

-include .env

AWS_PROFILE ?= business
AWS_REGION ?= us-east-1
PROJECT_NAME ?= dan_vpn
ENVIROMENT ?= prod
VPN_NAME ?= openvpn-us-vpn
INSTANCE_TYPE ?= t3.nano
CPU_CREDITS ?= standard
ALLOWED_VPN_CIDR ?= 0.0.0.0/0
ALLOWED_SSH_CIDR ?=
CLIENT_DNS ?= 1.1.1.1
OPENVPN_TUN_MTU ?= 1420
OPENVPN_MSSFIX ?= 1360

VPN_CONFIG = client.ovpn
PID_FILE = .openvpn.pid
LOG_FILE = openvpn.log
OPENVPN := $(shell command -v openvpn 2>/dev/null || { [ -x /opt/homebrew/sbin/openvpn ] && printf /opt/homebrew/sbin/openvpn; } || { [ -x /usr/local/sbin/openvpn ] && printf /usr/local/sbin/openvpn; })

TF_DIR := terraform
APPLY_FLAGS ?=
DESTROY_FLAGS ?=
TFVARS := -var aws_profile=$(AWS_PROFILE) \
	-var aws_region=$(AWS_REGION) \
	-var project_name=$(PROJECT_NAME) \
	-var enviroment=$(ENVIROMENT) \
	-var vpn_name=$(VPN_NAME) \
	-var instance_type=$(INSTANCE_TYPE) \
	-var cpu_credits=$(CPU_CREDITS) \
	-var allowed_vpn_cidr=$(ALLOWED_VPN_CIDR) \
	-var allowed_ssh_cidr=$(ALLOWED_SSH_CIDR) \
	-var client_dns=$(CLIENT_DNS) \
	-var openvpn_tun_mtu=$(OPENVPN_TUN_MTU) \
	-var openvpn_mssfix=$(OPENVPN_MSSFIX)

.PHONY: help init fmt validate plan apply destroy output client-config ssh show-ip my-ip vpn-install vpn-up vpn-down vpn-status vpn-logs vpn-ip vpn-tune

help:
	@printf "AWS OpenVPN commands\n\n"
	@printf "  make init          Install Terraform providers\n"
	@printf "  make plan          Preview infrastructure changes\n"
	@printf "  make apply         Create/update the VPN\n"
	@printf "  make destroy       Remove the VPN\n"
	@printf "  make client-config Download client.ovpn\n"
	@printf "  make show-ip       Show the VPN server public IP\n"
	@printf "  make ssh           SSH to the VPN instance, if SSH access is enabled\n"
	@printf "  make my-ip         Print your current public IP\n"
	@printf "  make vpn-install   Install OpenVPN CLI with Homebrew\n"
	@printf "  make vpn-up        Start OpenVPN from client.ovpn\n"
	@printf "  make vpn-down      Stop OpenVPN\n"
	@printf "  make vpn-status    Show VPN process and public IP\n"
	@printf "  make vpn-logs      Tail OpenVPN logs\n"
	@printf "  make vpn-ip        Print current public IP\n\n"
	@printf "  make vpn-tune      Apply MTU/MSS streaming tuning to server and client config\n\n"
	@printf "Loaded settings: AWS_PROFILE=%s AWS_REGION=%s PROJECT_NAME=%s ENVIROMENT=%s INSTANCE_TYPE=%s\n" "$(AWS_PROFILE)" "$(AWS_REGION)" "$(PROJECT_NAME)" "$(ENVIROMENT)" "$(INSTANCE_TYPE)"

init:
	terraform -chdir=$(TF_DIR) init

fmt:
	terraform -chdir=$(TF_DIR) fmt -recursive

validate:
	terraform -chdir=$(TF_DIR) validate

plan:
	terraform -chdir=$(TF_DIR) plan $(TFVARS)

apply:
	terraform -chdir=$(TF_DIR) apply $(APPLY_FLAGS) $(TFVARS)

destroy:
	terraform -chdir=$(TF_DIR) destroy $(DESTROY_FLAGS) $(TFVARS)

output:
	terraform -chdir=$(TF_DIR) output

client-config:
	@PARAMETER=$$(terraform -chdir=$(TF_DIR) output -raw client_config_ssm_parameter); \
	aws --profile "$(AWS_PROFILE)" --region "$(AWS_REGION)" ssm get-parameter \
		--name "$$PARAMETER" \
		--with-decryption \
		--query Parameter.Value \
		--output text > $(VPN_CONFIG)
	@chmod 600 $(VPN_CONFIG)
	@cat $(VPN_CONFIG)

show-ip:
	@terraform -chdir=$(TF_DIR) output -raw vpn_public_ip

ssh:
	@ssh -i terraform/.ssh/openvpn-us-key ec2-user@$$(terraform -chdir=$(TF_DIR) output -raw vpn_public_ip)

my-ip:
	@curl -s https://checkip.amazonaws.com

vpn-install:
	@if ! command -v brew >/dev/null 2>&1; then \
		echo "Homebrew is required. Install it from the official Homebrew website: https://brew.sh/"; \
		exit 1; \
	fi
	@if ! command -v openvpn >/dev/null 2>&1 && [ ! -x /opt/homebrew/sbin/openvpn ] && [ ! -x /usr/local/sbin/openvpn ]; then \
		brew install openvpn; \
	fi
	@OPENVPN_BIN=$$(command -v openvpn 2>/dev/null || { [ -x /opt/homebrew/sbin/openvpn ] && printf /opt/homebrew/sbin/openvpn; } || { [ -x /usr/local/sbin/openvpn ] && printf /usr/local/sbin/openvpn; }); \
	"$$OPENVPN_BIN" --version | head -n 1

vpn-up:
	@if [ ! -f $(VPN_CONFIG) ]; then \
		echo "Missing $(VPN_CONFIG). Run: make client-config"; \
		exit 1; \
	fi
	@if [ -z "$(OPENVPN)" ]; then \
		echo "OpenVPN is missing. Run: make vpn-install"; \
		exit 1; \
	fi
	@if [ -f $(PID_FILE) ] && sudo kill -0 "$$(cat $(PID_FILE))" >/dev/null 2>&1; then \
		echo "VPN is already running with PID $$(cat $(PID_FILE))"; \
		exit 0; \
	fi
	sudo "$(OPENVPN)" --config $(VPN_CONFIG) --daemon --writepid $(PID_FILE) --log-append $(LOG_FILE)
	@sleep 3
	@curl -s ifconfig.me; echo

vpn-down:
	@if [ -f $(PID_FILE) ]; then \
		sudo kill "$$(cat $(PID_FILE))" >/dev/null 2>&1 || true; \
		rm -f $(PID_FILE); \
	fi
	@sudo pkill -f "openvpn.*$(VPN_CONFIG)" >/dev/null 2>&1 || true
	@echo "VPN stopped."

vpn-status:
	@if [ -f $(PID_FILE) ] && sudo kill -0 "$$(cat $(PID_FILE))" >/dev/null 2>&1; then \
		echo "VPN is running with PID $$(cat $(PID_FILE))"; \
	else \
		echo "VPN is not running."; \
	fi
	@curl -s ifconfig.me; echo

vpn-ip:
	@curl -s ifconfig.me; echo

vpn-logs:
	@sudo tail -f $(LOG_FILE)

vpn-tune:
	@if [ ! -f $(VPN_CONFIG) ]; then \
		echo "Missing $(VPN_CONFIG). Run: make client-config"; \
		exit 1; \
	fi
	@INSTANCE_ID=$$(terraform -chdir=$(TF_DIR) output -raw vpn_instance_id); \
	COMMAND_ID=$$(aws --profile "$(AWS_PROFILE)" --region "$(AWS_REGION)" ssm send-command \
		--instance-ids "$$INSTANCE_ID" \
		--document-name AWS-RunShellScript \
		--parameters commands='["set -e", "CONF=/etc/openvpn/server/server.conf", "grep -q \"^tun-mtu \" $$CONF && sed -i \"s/^tun-mtu .*/tun-mtu $(OPENVPN_TUN_MTU)/\" $$CONF || sed -i \"/^keepalive /a tun-mtu $(OPENVPN_TUN_MTU)\" $$CONF", "grep -q \"^mssfix \" $$CONF && sed -i \"s/^mssfix .*/mssfix $(OPENVPN_MSSFIX)/\" $$CONF || sed -i \"/^tun-mtu /a mssfix $(OPENVPN_MSSFIX)\" $$CONF", "grep -q \"^fast-io\" $$CONF || sed -i \"/^mssfix /a fast-io\" $$CONF", "systemctl restart openvpn-server@server"]' \
		--query Command.CommandId \
		--output text); \
	echo "SSM command: $$COMMAND_ID"; \
	aws --profile "$(AWS_PROFILE)" --region "$(AWS_REGION)" ssm wait command-executed \
		--command-id "$$COMMAND_ID" \
		--instance-id "$$INSTANCE_ID"
	@perl -0pi -e 's/^tun-mtu .*/tun-mtu $(OPENVPN_TUN_MTU)/m or s/^(remote-cert-tls server\n)/$${1}tun-mtu $(OPENVPN_TUN_MTU)\n/m' $(VPN_CONFIG)
	@perl -0pi -e 's/^mssfix .*/mssfix $(OPENVPN_MSSFIX)/m or s/^(tun-mtu .*\n)/$${1}mssfix $(OPENVPN_MSSFIX)\n/m' $(VPN_CONFIG)
	@echo "Applied OpenVPN tuning: tun-mtu $(OPENVPN_TUN_MTU), mssfix $(OPENVPN_MSSFIX)"
