
# Azure Hub-and-Spoke Secure Network Architecture

[![Terraform](https://img.shields.io/badge/Terraform-7B42BC?style=for-the-badge&logo=terraform&logoColor=white)](https://www.terraform.io/)
[![Azure](https://img.shields.io/badge/Azure-Cloud-0078D4?style=for-the-badge&logo=microsoftazure&logoColor=white)](https://azure.microsoft.com/)
[![OpenVPN](https://img.shields.io/badge/OpenVPN-Encrypted%20Access-FFB000?style=for-the-badge&logo=openvpn&logoColor=white)](https://openvpn.net/)

A Terraform-based Azure lab environment that demonstrates a secure hub-and-spoke networking design using a centralized Network Virtual Appliance (NVA), private spoke VNets, VNet peering, and User Defined Routes (UDRs).

## Overview

This project provisions a multi-VNet Azure network where:

- the Hub VNet hosts a publicly reachable NVA
- spoke VNets are isolated and do not expose public IPs to application workloads
- all inter-spoke traffic is forced through the NVA
- clients connect to the network through an OpenVPN tunnel before reaching private workloads

This design is a common pattern for secure enterprise connectivity where public exposure is minimized and east-west traffic is tightly controlled.

## Architecture

The environment includes:

- Hub VNet: `10.0.0.0/16`
- Spoke VNet A: `10.1.0.0/16`
- Spoke VNet B: `10.2.0.0/16`
- Hub subnet: `10.0.1.0/24`
- Spoke A subnet: `10.1.1.0/24`
- Spoke B subnet: `10.2.1.0/24`

### Traffic flow

- Client device connects into the NVA over OpenVPN
- NVA forwards traffic to Azure private networks
- UDRs force traffic between spoke VNets to route through the NVA
- Spoke virtual machines stay private and are accessed through the VPN tunnel

### Key components

- Azure Resource Group
- Hub Virtual Network and subnet
- Spoke Virtual Network A and B
- VNet peering between hub and spokes
- Route tables with UDRs
- NVA VM with `ip_forwarding_enabled = true`
- OpenVPN server running on the NVA
- Private Linux VMs inside each spoke VNet

## Why this setup matters

This architecture helps reduce public attack surface by ensuring that:

- workloads in spoke VNets do not require public IPs
- traffic is centralized through a single inspection and routing point
- VPN-based access provides secured remote connectivity
- route tables enforce the network policy rather than relying on default paths

## Prerequisites

Before deploying, make sure you have:

- Terraform installed
- Azure CLI installed and authenticated with `az login`
- An Azure subscription with permission to create resources
- OpenVPN Connect Client installed locally for testing

## Deployment Steps

### 1. Clone the repository

```bash
git clone https://github.com/Brainy016/Azure-Hub-and-Spoke.git
cd Azure-Hub-and-Spoke
```

### 2. Initialize Terraform

```bash
terraform init
```

### 3. Apply the infrastructure

```bash
terraform apply
```

This creates the resource group, virtual networks, subnets, peering, route tables, NAT resources, and the NVA and spoke virtual machines.

After deployment, note the public IP of the NVA from the Terraform output:

```bash
terraform output
```

You should see the `nva_public_ip` value.

### 4. Connect to the NVA over SSH

```bash
ssh azureadmin@<NVA_PUBLIC_IP>
```

### 5. Install OpenVPN on the NVA

Run the following commands on the NVA:

```bash
curl -O https://raw.githubusercontent.com/angristan/openvpn-install/master/openvpn-install.sh
chmod +x openvpn-install.sh
sudo ./openvpn-install.sh install
```

When prompted:

- accept the default UDP port `1194`
- choose a client name for the generated configuration profile

### 6. Push the Azure routes to VPN clients

Add the spoke network routes to the OpenVPN server configuration:

```bash
echo 'push "route 10.1.0.0 255.255.0.0"' | sudo tee -a /etc/openvpn/server/server.conf
echo 'push "route 10.2.0.0 255.255.0.0"' | sudo tee -a /etc/openvpn/server/server.conf
sudo systemctl restart openvpn-server@server.service
```

### 7. Allow forwarding through the NVA firewall

This step is essential. Without it, forwarded traffic from the VPN subnet to Azure networks will be blocked.

Run the following commands on the NVA:

```bash
# Allow traffic from the VPN tunnel to Azure networks
sudo iptables -I FORWARD -i tun0 -j ACCEPT

# Allow return traffic back into the VPN tunnel
sudo iptables -I FORWARD -o tun0 -j ACCEPT

# Masquerade VPN traffic so Azure accepts the forwarded replies
sudo iptables -t nat -I POSTROUTING -s 10.8.0.0/24 -j MASQUERADE
```

> Note: The VPN subnet in this design is commonly `10.8.0.0/24`, which is what the OpenVPN server uses by default.

### 8. Retrieve the VPN client configuration

On the NVA, print the generated client profile:

```bash
cat ~/client.ovpn
```

Copy the full contents and save them locally as `azure-hub.ovpn`.

### 9. Connect to the VPN

Import `azure-hub.ovpn` into the OpenVPN client and connect.

Once the tunnel is active, test access to a spoke VM using its private IP address.

## Testing Connectivity

From your local machine, after connecting to the VPN, test connectivity to a spoke VM:

```bash
ssh azureadmin@10.1.1.4
```

If the tunnel is working correctly, you should be able to reach the private resource without exposing a public IP.

## Expected Result

After completing the setup:

- you can securely reach the Azure-based private network over VPN
- spoke VMs remain private and inaccessible on the public internet
- traffic between spoke networks is routed via the NVA
- the architecture reflects a realistic enterprise hub-and-spoke gateway pattern

## Notes and Considerations

- This is a lab-style environment and uses test credentials for simplicity.
- In a production design, credentials, firewall rules, and access policies should be hardened.
- OpenVPN server configuration and `iptables` rules may need to be persisted across reboots using a proper Linux service or startup script.
- The NVA should be treated as a critical security boundary and monitored carefully.

## Security Warning

This project is designed for learning and demonstration. Before using it in a real environment, you should review and harden:

- VM credential management
- NSG and firewall rules
- VPN authentication and certificate management
- NVA hardening and logging
- route table policies and segmentation

## License

This project is intended for educational and lab use.

## Repository Purpose

This repository demonstrates how to provision and validate a secure Azure networking topology using Terraform and OpenVPN, with private spoke networks, forced routing, and centralized access control.


```