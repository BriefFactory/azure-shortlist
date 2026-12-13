variable "vm_size" { default = "Standard_D2ps_v5" }
variable "public_key" { type = string }
variable "break_dns" { default = false }
resource "azurerm_resource_group" "lab" {
  name     = "${var.prefix}-network"
  location = var.location
}
locals {
  group = azurerm_resource_group.lab.name
  zones = { gateway = 0, web = 1, api = 2, db = 3 }
  tiers = { web = "gateway", api = "web" }
}
resource "azurerm_virtual_network" "lab" {
  name                = "corporate"
  address_space       = ["10.46.0.0/16"]
  location            = var.location
  resource_group_name = local.group
}
resource "azurerm_subnet" "zone" {
  for_each             = local.zones
  name                 = each.key
  address_prefixes     = ["10.46.${each.value}.0/24"]
  virtual_network_name = azurerm_virtual_network.lab.name
  resource_group_name  = local.group
}
resource "azurerm_network_security_group" "tier" {
  for_each            = local.tiers
  name                = "allow-${each.value}-only"
  location            = var.location
  resource_group_name = local.group
  security_rule {
    name                       = "allow-upstream"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "8080"
    source_address_prefix      = azurerm_subnet.zone[each.value].address_prefixes[0]
    destination_address_prefix = "*"
  }
  security_rule {
    name                       = "deny-other-inbound"
    priority                   = 200
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}
resource "azurerm_subnet_network_security_group_association" "tier" {
  for_each                  = local.tiers
  subnet_id                 = azurerm_subnet.zone[each.key].id
  network_security_group_id = azurerm_network_security_group.tier[each.key].id
}
resource "azurerm_public_ip" "edge" {
  for_each            = toset(["gateway", "egress"])
  name                = each.key
  location            = var.location
  resource_group_name = local.group
  allocation_method   = "Static"
  sku                 = "Standard"
}
resource "azurerm_nat_gateway" "out" {
  name                = "outbound"
  resource_group_name = local.group
  location            = var.location
  sku_name            = "Standard"
}
resource "azurerm_nat_gateway_public_ip_association" "out" {
  nat_gateway_id       = azurerm_nat_gateway.out.id
  public_ip_address_id = azurerm_public_ip.edge["egress"].id
}
resource "azurerm_subnet_nat_gateway_association" "out" {
  for_each       = local.tiers
  subnet_id      = azurerm_subnet.zone[each.key].id
  nat_gateway_id = azurerm_nat_gateway.out.id
}
resource "azurerm_network_interface" "tier" {
  for_each            = local.tiers
  name                = each.key
  location            = var.location
  resource_group_name = local.group
  ip_configuration {
    name                          = "private"
    subnet_id                     = azurerm_subnet.zone[each.key].id
    private_ip_address_allocation = "Static"
    private_ip_address            = "10.46.${local.zones[each.key]}.10"
  }
}
resource "azurerm_linux_virtual_machine" "tier" {
  lifecycle { ignore_changes = [custom_data] }
  for_each              = local.tiers
  name                  = each.key
  location              = var.location
  resource_group_name   = local.group
  size                  = var.vm_size
  admin_username        = "labuser"
  network_interface_ids = [azurerm_network_interface.tier[each.key].id]
  depends_on            = [azurerm_subnet_nat_gateway_association.out, azurerm_nat_gateway_public_ip_association.out, azurerm_subnet_network_security_group_association.tier]
  admin_ssh_key {
    username   = "labuser"
    public_key = var.public_key
  }
  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }
  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server-arm64"
    version   = "latest"
  }
  custom_data = base64encode(templatefile("${path.module}/bootstrap.sh", { tier = each.key, sql = "${var.prefix}sql3.database.windows.net" }))
}
data "azurerm_client_config" "me" {}
resource "azurerm_mssql_server" "private" {
  name                          = "${var.prefix}sql3"
  location                      = "westus3"
  resource_group_name           = local.group
  version                       = "12.0"
  public_network_access_enabled = false
  minimum_tls_version           = "1.2"
  azuread_administrator {
    azuread_authentication_only = true
    login_username              = "LabOwner"
    object_id                   = data.azurerm_client_config.me.object_id
    tenant_id                   = data.azurerm_client_config.me.tenant_id
  }
}
resource "azurerm_mssql_database" "lab" {
  name      = "sample"
  server_id = azurerm_mssql_server.private.id
  sku_name  = "Basic"
}
resource "azurerm_private_dns_zone" "sql" {
  name                = "privatelink.database.windows.net"
  resource_group_name = local.group
}
resource "azurerm_private_dns_zone_virtual_network_link" "sql" {
  count                 = var.break_dns ? 0 : 1
  name                  = "corporate"
  resource_group_name   = local.group
  private_dns_zone_name = azurerm_private_dns_zone.sql.name
  virtual_network_id    = azurerm_virtual_network.lab.id
}
resource "azurerm_private_endpoint" "sql" {
  name                = "db"
  resource_group_name = local.group
  location            = var.location
  subnet_id           = azurerm_subnet.zone["db"].id
  private_service_connection {
    name                           = "sql"
    private_connection_resource_id = azurerm_mssql_server.private.id
    subresource_names              = ["sqlServer"]
    is_manual_connection           = false
  }
  private_dns_zone_group {
    name                 = "default"
    private_dns_zone_ids = [azurerm_private_dns_zone.sql.id]
  }
}
