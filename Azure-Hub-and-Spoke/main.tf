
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


# # VNet Peering: VNet A to VNet B

# resource "azurerm_virtual_network_peering" "peering_a_to_b" {
#   name                      = "peer-vnet-a-to-vnet-b"
#   resource_group_name       = azurerm_resource_group.main.name
#   virtual_network_name      = azurerm_virtual_network.vnet_a.name
#   remote_virtual_network_id = azurerm_virtual_network.vnet_b.id

#   # Controls if traffic from VNet A can reach VNet B
#   allow_virtual_network_access = true 
# }


# # VNet Peering: VNet B to VNet A
# resource "azurerm_virtual_network_peering" "peering_b_to_a" {
#   name                      = "peer-vnet-b-to-vnet-a"
#   resource_group_name       = azurerm_resource_group.main.name
#   virtual_network_name      = azurerm_virtual_network.vnet_b.name
#   remote_virtual_network_id = azurerm_virtual_network.vnet_a.id

#   # Controls if traffic from VNet B can reach VNet A
#   allow_virtual_network_access = true 
# }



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
  
  # Automatically registers VM hostnames to the DNS zone
  registration_enabled  = true
}


# Link Private DNS Zone to VNet B

resource "azurerm_private_dns_zone_virtual_network_link" "vnet_b_link" {
  name                  = "link-vnet-b"
  resource_group_name   = azurerm_resource_group.main.name
  private_dns_zone_name = azurerm_private_dns_zone.private_dns.name
  virtual_network_id    = azurerm_virtual_network.vnet_b.id
  
  # Automatically registers VM hostnames to the DNS zone
  registration_enabled  = true
}


# # Temporary Public IP for VM-A (Jumpbox Access)

# resource "azurerm_public_ip" "pip_vm_a" {
#   name                = "pip-vm-a-jumpbox"
#   location            = azurerm_resource_group.main.location
#   resource_group_name = azurerm_resource_group.main.name
#   allocation_method   = "Static"
#   sku                 = "Standard"
# }


# Virtual Machine A (in VNet A)

# 1. Standalone Network Interface
resource "azurerm_network_interface" "nic_a" {
  name                = "nic-vm-a"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.subnet_a.id
    private_ip_address_allocation = "Dynamic"
    # public_ip_address_id          = azurerm_public_ip.pip_vm_a.id
  }
}

# 2. Standalone Network Security Group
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
    source_address_prefix      = "*" # Set to "*" for testing, or your local machine's Public IP
    destination_address_prefix = "*"
  }
}

# 3. Association block to link the NSG to the NIC
resource "azurerm_network_interface_security_group_association" "nsg_assoc_vm_a" {
  network_interface_id      = azurerm_network_interface.nic_a.id
  network_security_group_id = azurerm_network_security_group.nsg_vm_a.id
}

# 4. The Virtual Machine
resource "azurerm_linux_virtual_machine" "vm_a" {
  name                            = "vm-a"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  size                            = "Standard_B1s"
  admin_username                  = "azureadmin"
  admin_password                  = "TerraformTest123!" # For lab testing only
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
    # No public IP attached here. This VM remains entirely private.
  }
}

resource "azurerm_linux_virtual_machine" "vm_b" {
  name                            = "vm-b"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  size                            = "Standard_B1s"
  admin_username                  = "azureadmin"
  admin_password                  = "TerraformTest123!" # For lab testing only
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
  name                = "nic-nva"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  
  # CRITICAL ARCHITECTURE SETTING
  # This tells Azure to allow this NIC to accept and forward packets 
  # that are not strictly addressed to its own IP.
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

  # Rule 1: Allow SSH access to the NVA for management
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

  # Rule 2: Allow OpenVPN traffic to the NVA
  security_rule {
    name                       = "Allow-OpenVPN"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Udp"
    source_port_range          = "*"
    destination_port_range     = "1194"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

# Bind the NSG to the NVA's Network Interface
resource "azurerm_network_interface_security_group_association" "nsg_assoc_nva" {
  network_interface_id      = azurerm_network_interface.nic_nva.id
  network_security_group_id = azurerm_network_security_group.nsg_nva.id
}

# The NVA Virtual Machine 
resource "azurerm_linux_virtual_machine" "vm_nva" {
  name                            = "vm-nva"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  size                            = "Standard_B1s" 
  admin_username                  = "azureadmin"
  
  # Use your actual complex password here
  admin_password                  = "TerraformTest123!" # For lab testing only
  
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
}



# PHASE 2: HUB AND SPOKE VNET PEERING
# ==========================================

# 1. Hub to VNet-A
resource "azurerm_virtual_network_peering" "hub_to_a" {
  name                      = "hub-to-vnet-a"
  resource_group_name       = azurerm_resource_group.main.name
  virtual_network_name      = azurerm_virtual_network.vnet_hub.name
  remote_virtual_network_id = azurerm_virtual_network.vnet_a.id
  
  # CRITICAL: Allows the Hub to send traffic that didn't originate in the Hub
  allow_forwarded_traffic   = true
}

# 2. VNet-A to Hub
resource "azurerm_virtual_network_peering" "a_to_hub" {
  name                      = "vnet-a-to-hub"
  resource_group_name       = azurerm_resource_group.main.name
  virtual_network_name      = azurerm_virtual_network.vnet_a.name
  remote_virtual_network_id = azurerm_virtual_network.vnet_hub.id
  allow_forwarded_traffic   = true
}

# 3. Hub to VNet-B
resource "azurerm_virtual_network_peering" "hub_to_b" {
  name                      = "hub-to-vnet-b"
  resource_group_name       = azurerm_resource_group.main.name
  virtual_network_name      = azurerm_virtual_network.vnet_hub.name
  remote_virtual_network_id = azurerm_virtual_network.vnet_b.id
  allow_forwarded_traffic   = true
}

# 4. VNet-B to Hub
resource "azurerm_virtual_network_peering" "b_to_hub" {
  name                      = "vnet-b-to-hub"
  resource_group_name       = azurerm_resource_group.main.name
  virtual_network_name      = azurerm_virtual_network.vnet_b.name
  remote_virtual_network_id = azurerm_virtual_network.vnet_hub.id
  allow_forwarded_traffic   = true
}


#  USER DEFINED ROUTES (UDRs)


# Route Table for VNet-A (Forces VNet-B traffic to the NVA)
resource "azurerm_route_table" "rt_vnet_a" {
  name                = "rt-vnet-a"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  route {
    name                   = "route-to-vnet-b-via-nva"
    address_prefix         = "10.2.0.0/16" # Destination: VNet-B CIDR
    next_hop_type          = "VirtualAppliance"
    
    # Terraform dynamically fetches the private IP of your NVA
    next_hop_in_ip_address = azurerm_network_interface.nic_nva.private_ip_address
  }
}

# Associate Route Table with VNet-A Subnet
resource "azurerm_subnet_route_table_association" "rta_a" {
  subnet_id      = azurerm_subnet.subnet_a.id # Ensure this matches your VNet-A subnet name
  route_table_id = azurerm_route_table.rt_vnet_a.id
}

# Route Table for VNet-B (Forces VNet-A traffic to the NVA)
resource "azurerm_route_table" "rt_vnet_b" {
  name                = "rt-vnet-b"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  route {
    name                   = "route-to-vnet-a-via-nva"
    address_prefix         = "10.1.0.0/16" # Destination: VNet-A CIDR
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = azurerm_network_interface.nic_nva.private_ip_address
  }
}

# Associate Route Table with VNet-B Subnet
resource "azurerm_subnet_route_table_association" "rta_b" {
  subnet_id      = azurerm_subnet.subnet_b.id # Ensure this matches your VNet-B subnet name
  route_table_id = azurerm_route_table.rt_vnet_b.id
}