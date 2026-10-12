variable "resource_group_name" {
  description = "The name of the resource group holding the multi-vnet project"
  type        = string
  default     = "rg-multivnet-core"
}

variable "location" {
  description = "The Azure region where resources will be deployed"
  type        = string
  default     = "spaincentral" 
}

variable "vnet_a_address_space" {
  description = "Address space for Virtual Network A"
  type        = list(string)
  default     = ["10.1.0.0/16"]
}

variable "vnet_b_address_space" {
  description = "Address space for Virtual Network B"
  type        = list(string)
  default     = ["10.2.0.0/16"]
}

variable "vnet_hub_address_space" {
  description = "Address space for the Hub Virtual Network"
  type        = list(string)
  default     = ["10.0.0.0/16"]
}

variable "subnet_a_prefix" {
  description = "Address prefix for Private Subnet A"
  type        = list(string)
  default     = ["10.1.1.0/24"]
}

variable "subnet_b_prefix" {
  description = "Address prefix for Private Subnet B"
  type        = list(string)
  default     = ["10.2.1.0/24"]
}


variable "subnet_hub_prefix" {
  description = "Address prefix for the Hub Subnet"
  type        = list(string)
  default     = ["10.0.1.0/24"]
}