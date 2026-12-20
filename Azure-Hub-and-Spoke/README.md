
# Azure Hub-and-Spoke Secure Network Architecture

[![Terraform](https://img.shields.io/badge/Terraform-7B42BC?style=for-the-badge&logo=terraform&logoColor=white)](https://www.terraform.io/)
[![Azure](https://img.shields.io/badge/Azure-Cloud-0078D4?style=for-the-badge&logo=microsoftazure&logoColor=white)](https://azure.microsoft.com/)
[![NetBird](https://img.shields.io/badge/NetBird-Zero_Trust_Access-5A67D8?style=for-the-badge&logo=wireguard&logoColor=white)](https://netbird.io/)

A Terraform-based Azure lab environment that demonstrates a secure hub-and-spoke networking design using a centralized Network Virtual Appliance (NVA), private spoke VNets, VNet peering, and User Defined Routes (UDRs).

## Overview

This project provisions a multi-VNet Azure network where:

- the Hub VNet hosts a publicly reachable NVA
- spoke VNets are isolated and do not expose public IPs to application workloads
- all inter-spoke traffic is forced through the NVA
- clients connect to the network through NetBird before reaching private workloads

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

- Client device connects to the NetBird network
- NVA forwards traffic to Azure private networks
- UDRs force traffic between spoke VNets to route through the NVA
- Spoke virtual machines stay private and are accessed through the NetBird network

### Key components

- Azure Resource Group
- Hub Virtual Network and subnet
- Spoke Virtual Network A and B
- VNet peering between hub and spokes
- Route tables with UDRs
- NVA VM with `ip_forwarding_enabled = true`
- NetBird routing peer running on the NVA
- Private Linux VMs inside each spoke VNet

## Why this setup matters

This architecture helps reduce public attack surface by ensuring that:

- workloads in spoke VNets do not require public IPs
- traffic is centralized through a single inspection and routing point
- NetBird-based access provides secured remote connectivity
- route tables enforce the network policy rather than relying on default paths

## Prerequisites

Before deploying, make sure you have:

- Terraform installed
- Azure CLI installed and authenticated with `az login`
- An Azure subscription with permission to create resources
- NetBird client installed locally and authenticated to the same NetBird account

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

### 5. Create a NetBird setup key

In the NetBird management console, create a reusable setup key for the NVA peer. Assign a clearly identified group if you intend to apply access policies or routes through it.

Pass the setup key to Terraform:

```bash
terraform apply -var='netbird_setup_key=<SETUP_KEY>'
```

Terraform installs NetBird and registers `vm-netbird-router` automatically. The key is marked as sensitive, but it will still be present in Terraform state and VM custom-data metadata.

### 6. Configure NetBird routes

In the NetBird management console:

1. Confirm that `vm-netbird-router` appears as a connected routing peer.
2. Add a routing peer route for `10.1.0.0/16`.
3. Add a routing peer route for `10.2.0.0/16`.
4. Add each route to the appropriate NetBird peer or user group.
5. Enable masquerading for the route only if NetBird needs source NAT for the Azure networks.

The Azure route tables route spoke-to-spoke traffic through the NVA. NetBird route configuration controls whether remote NetBird peers can reach those networks.

### 7. Verify forwarding

Connect by SSH to the NVA and confirm that:

```bash
sudo netbird status
sudo sysctl net.ipv4.ip_forward
```

The NetBird status should show the peer as connected, and IP forwarding must return `net.ipv4.ip_forward = 1`.

### 8. Connect a NetBird client

Install and authenticate the NetBird client on your local machine using the same NetBird account or tenant.

Once the client is connected, test access to a spoke VM using its private IP address.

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
- NetBird setup keys and routing-peer configuration must be managed and rotated securely.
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

This repository demonstrates how to provision and validate a secure Azure networking topology using Terraform and NetBird, with private spoke networks, forced routing, and centralized access control.


```