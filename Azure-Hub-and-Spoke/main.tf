terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {}
}


# Resource Group Definition
resource "azurerm_resource_group" "main" {
  name     = var.resource_group_name
  location = var.location
}


# Virtual Network A and Subnet

resource "azurerm_virtual_network" "vnet_a" {
  name                = "vnet-a"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = var.vnet_a_address_space
}

resource "azurerm_subnet" "subnet_a" {
  name                 = "snet-private-a"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.vnet_a.name
  address_prefixes     = var.subnet_a_prefix
}


# Virtual Network B and Subnet
resource "azurerm_virtual_network" "vnet_b" {
  name                = "vnet-b"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = var.vnet_b_address_space
}

resource "azurerm_subnet" "subnet_b" {
  name                 = "snet-private-b"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.vnet_b.name
  address_prefixes     = var.subnet_b_prefix
}


# Secure Azure Storage Account (Moved to Top-Level)
resource "azurerm_storage_account" "obs_storage" {
  name                     = "obsstorageazure"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"

  # Lock down public access
  public_network_access_enabled = false
}


# Private Endpoint for Storage Account

resource "azurerm_private_dns_zone" "blob_private_dns" {
  name                = "privatelink.blob.core.windows.net"
  resource_group_name = azurerm_resource_group.main.name
}

# Link Blob Private DNS Zone to Hub VNet
resource "azurerm_private_dns_zone_virtual_network_link" "blob_dns_link_b_hub" {
  name                  = "link-blob-dns-vnet-hub"
  resource_group_name   = azurerm_resource_group.main.name
  private_dns_zone_name = azurerm_private_dns_zone.blob_private_dns.name
  virtual_network_id    = azurerm_virtual_network.vnet_hub.id
  registration_enabled  = false
}
resource "azurerm_private_endpoint" "storage_pe" {
  name                = "pe-storage-blob"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  subnet_id           = azurerm_subnet.subnet_b.id

  private_service_connection {
    name                           = "psc-storage-blob"
    private_connection_resource_id = azurerm_storage_account.obs_storage.id
    is_manual_connection           = false
    subresource_names              = ["blob"]
  }

  private_dns_zone_group {
    name                 = "dns-zone-group-blob"
    private_dns_zone_ids = [azurerm_private_dns_zone.blob_private_dns.id]
  }
}


# Link Blob Private DNS Zone to VNet A
resource "azurerm_private_dns_zone_virtual_network_link" "blob_dns_link_a" {
  name                  = "link-blob-dns-vnet-a"
  resource_group_name   = azurerm_resource_group.main.name
  private_dns_zone_name = azurerm_private_dns_zone.blob_private_dns.name
  virtual_network_id    = azurerm_virtual_network.vnet_a.id
  registration_enabled  = false
}

# Link Blob Private DNS Zone to VNet B
resource "azurerm_private_dns_zone_virtual_network_link" "blob_dns_link_b" {
  name                  = "link-blob-dns-vnet-b"
  resource_group_name   = azurerm_resource_group.main.name
  private_dns_zone_name = azurerm_private_dns_zone.blob_private_dns.name
  virtual_network_id    = azurerm_virtual_network.vnet_b.id
  registration_enabled  = false
}

# NAT Gateway Infrastructure for VNet A

resource "azurerm_public_ip" "nat_pip_a" {
  name                = "pip-natgateway-a"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"
}

resource "azurerm_nat_gateway" "nat_a" {
  name                    = "nat-gateway-a"
  location                = azurerm_resource_group.main.location
  resource_group_name     = azurerm_resource_group.main.name
  sku_name                = "Standard"
  idle_timeout_in_minutes = 4
}

resource "azurerm_nat_gateway_public_ip_association" "nat_pip_assoc_a" {
  nat_gateway_id       = azurerm_nat_gateway.nat_a.id
  public_ip_address_id = azurerm_public_ip.nat_pip_a.id
}

resource "azurerm_subnet_nat_gateway_association" "subnet_a_nat_assoc" {
  subnet_id      = azurerm_subnet.subnet_a.id
  nat_gateway_id = azurerm_nat_gateway.nat_a.id
}


# NAT Gateway Infrastructure for VNet B

resource "azurerm_public_ip" "nat_pip_b" {
  name                = "pip-natgateway-b"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"
}

resource "azurerm_nat_gateway" "nat_b" {
  name                    = "nat-gateway-b"
  location                = azurerm_resource_group.main.location
  resource_group_name     = azurerm_resource_group.main.name
  sku_name                = "Standard"
  idle_timeout_in_minutes = 4
}

resource "azurerm_nat_gateway_public_ip_association" "nat_pip_assoc_b" {
  nat_gateway_id       = azurerm_nat_gateway.nat_b.id
  public_ip_address_id = azurerm_public_ip.nat_pip_b.id
}

resource "azurerm_subnet_nat_gateway_association" "subnet_b_nat_assoc" {
  subnet_id      = azurerm_subnet.subnet_b.id
  nat_gateway_id = azurerm_nat_gateway.nat_b.id
}



# Azure Private DNS Zone

resource "azurerm_private_dns_zone" "private_dns" {
  name                = "project.internal"
  resource_group_name = azurerm_resource_group.main.name
}


# Link Private DNS Zone to VNet A

resource "azurerm_private_dns_zone_virtual_network_link" "vnet_a_link" {
  name                  = "link-vnet-a"
  resource_group_name   = azurerm_resource_group.main.name
  private_dns_zone_name = azurerm_private_dns_zone.private_dns.name
  virtual_network_id    = azurerm_virtual_network.vnet_a.id
  registration_enabled  = true
}


# Link Private DNS Zone to VNet B

resource "azurerm_private_dns_zone_virtual_network_link" "vnet_b_link" {
  name                  = "link-vnet-b"
  resource_group_name   = azurerm_resource_group.main.name
  private_dns_zone_name = azurerm_private_dns_zone.private_dns.name
  virtual_network_id    = azurerm_virtual_network.vnet_b.id
  registration_enabled  = true
}


# Virtual Machine A (in VNet A)

resource "azurerm_network_interface" "nic_a" {
  name                = "nic-vm-a"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.subnet_a.id
    private_ip_address_allocation = "Dynamic"
  }
}

resource "azurerm_network_security_group" "nsg_vm_a" {
  name                = "nsg-vm-a"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  security_rule {
    name                       = "Allow-SSH"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

resource "azurerm_network_interface_security_group_association" "nsg_assoc_vm_a" {
  network_interface_id      = azurerm_network_interface.nic_a.id
  network_security_group_id = azurerm_network_security_group.nsg_vm_a.id
}

resource "azurerm_linux_virtual_machine" "vm_a" {
  name                            = "vm-a"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  size                            = "Standard_B1s"
  admin_username                  = "azureadmin"
  admin_password                  = "TerraformTest123!"
  disable_password_authentication = false
  network_interface_ids           = [azurerm_network_interface.nic_a.id]

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts"
    version   = "latest"
  }
  depends_on = [
    azurerm_private_dns_zone_virtual_network_link.vnet_a_link
  ]
}


# Virtual Machine B (in VNet B - Strictly Private)

resource "azurerm_network_interface" "nic_b" {
  name                = "nic-vm-b"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.subnet_b.id
    private_ip_address_allocation = "Dynamic"
  }
}

resource "azurerm_linux_virtual_machine" "vm_b" {
  name                            = "vm-b"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  size                            = "Standard_B1s"
  admin_username                  = "azureadmin"
  admin_password                  = "TerraformTest123!"
  disable_password_authentication = false
  network_interface_ids           = [azurerm_network_interface.nic_b.id]

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts"
    version   = "latest"
  }

  depends_on = [
    azurerm_private_dns_zone_virtual_network_link.vnet_a_link
  ]
}


# Output the Jumpbox IP for easy access

output "nva_public_ip" {
  description = "The public IP address to SSH into the NVA"
  value       = azurerm_public_ip.pip_nva.ip_address
}



#  The Hub Virtual Network 
resource "azurerm_virtual_network" "vnet_hub" {
  name                = "vnet-hub"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = var.vnet_hub_address_space
}

resource "azurerm_subnet" "subnet_hub" {
  name                 = "snet-hub"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.vnet_hub.name
  address_prefixes     = var.subnet_hub_prefix
}

#  Public IP for the NVA 
resource "azurerm_public_ip" "pip_nva" {
  name                = "pip-nva"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"
}

#  Network Interface with IP Forwarding 
resource "azurerm_network_interface" "nic_nva" {
  name                  = "nic-nva"
  location              = azurerm_resource_group.main.location
  resource_group_name   = azurerm_resource_group.main.name
  ip_forwarding_enabled = true

  ip_configuration {
    name                          = "nva-ip-config"
    subnet_id                     = azurerm_subnet.subnet_hub.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.pip_nva.id
  }
}


# NVA SECURITY GROUP (NSG)

resource "azurerm_network_security_group" "nsg_nva" {
  name                = "nsg-nva"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  security_rule {
    name                       = "Allow-SSH"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "Allow-NetBird-WireGuard"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Udp"
    source_port_range          = "*"
    destination_port_range     = "51820"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

resource "azurerm_network_interface_security_group_association" "nsg_assoc_nva" {
  network_interface_id      = azurerm_network_interface.nic_nva.id
  network_security_group_id = azurerm_network_security_group.nsg_nva.id
}

# The NVA Virtual Machine 
resource "azurerm_linux_virtual_machine" "vm_nva" {
  name                            = "vm-netbird-router"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  size                            = "Standard_B1s"
  admin_username                  = "azureadmin"
  admin_password                  = "TerraformTest123!"
  disable_password_authentication = false

  network_interface_ids = [
    azurerm_network_interface.nic_nva.id,
  ]

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts"
    version   = "latest"
  }

  custom_data = base64encode(<<-EOF
    #!/bin/bash
    set -e

    echo 'net.ipv4.ip_forward=1' | tee -a /etc/sysctl.conf
    sysctl -p

    curl -s https://pkgs.netbird.io/install.sh | sh

    if [ -n "${var.netbird_setup_key}" ]; then
      netbird up --setup-key "${var.netbird_setup_key}" --hostname "vm-netbird-router"
    fi
  EOF
  )
}


# PHASE 2: HUB AND SPOKE VNET PEERING
# ==========================================

resource "azurerm_virtual_network_peering" "hub_to_a" {
  name                      = "hub-to-vnet-a"
  resource_group_name       = azurerm_resource_group.main.name
  virtual_network_name      = azurerm_virtual_network.vnet_hub.name
  remote_virtual_network_id = azurerm_virtual_network.vnet_a.id
  allow_forwarded_traffic   = true
}

resource "azurerm_virtual_network_peering" "a_to_hub" {
  name                      = "vnet-a-to-hub"
  resource_group_name       = azurerm_resource_group.main.name
  virtual_network_name      = azurerm_virtual_network.vnet_a.name
  remote_virtual_network_id = azurerm_virtual_network.vnet_hub.id
  allow_forwarded_traffic   = true
}

resource "azurerm_virtual_network_peering" "hub_to_b" {
  name                      = "hub-to-vnet-b"
  resource_group_name       = azurerm_resource_group.main.name
  virtual_network_name      = azurerm_virtual_network.vnet_hub.name
  remote_virtual_network_id = azurerm_virtual_network.vnet_b.id
  allow_forwarded_traffic   = true
}

resource "azurerm_virtual_network_peering" "b_to_hub" {
  name                      = "vnet-b-to-hub"
  resource_group_name       = azurerm_resource_group.main.name
  virtual_network_name      = azurerm_virtual_network.vnet_b.name
  remote_virtual_network_id = azurerm_virtual_network.vnet_hub.id
  allow_forwarded_traffic   = true
}


#  USER DEFINED ROUTES (UDRs)

resource "azurerm_route_table" "rt_vnet_a" {
  name                = "rt-vnet-a"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  route {
    name                   = "route-to-vnet-b-via-nva"
    address_prefix         = "10.2.0.0/16"
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = azurerm_network_interface.nic_nva.private_ip_address
  }

  route {
    name                   = "route-to-netbird-via-nva"
    address_prefix         = "100.64.0.0/10"
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = azurerm_network_interface.nic_nva.private_ip_address
  }
}

resource "azurerm_route_table" "rt_vnet_b" {
  name                = "rt-vnet-b"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  route {
    name                   = "route-to-vnet-a-via-nva"
    address_prefix         = "10.1.0.0/16"
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = azurerm_network_interface.nic_nva.private_ip_address
  }

  route {
    name                   = "route-to-netbird-via-nva"
    address_prefix         = "100.64.0.0/10"
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = azurerm_network_interface.nic_nva.private_ip_address
  }
}

resource "azurerm_subnet_route_table_association" "rt_vnet_a_assoc" {
  subnet_id      = azurerm_subnet.subnet_a.id
  route_table_id = azurerm_route_table.rt_vnet_a.id
}

resource "azurerm_subnet_route_table_association" "rt_vnet_b_assoc" {
  subnet_id      = azurerm_subnet.subnet_b.id
  route_table_id = azurerm_route_table.rt_vnet_b.id
}