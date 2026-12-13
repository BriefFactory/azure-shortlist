resource "azurerm_application_gateway" "edge" {
  name                = "front"
  location            = var.location
  resource_group_name = local.group
  sku {
    name     = "Standard_v2"
    tier     = "Standard_v2"
    capacity = 1
  }
  gateway_ip_configuration {
    name      = "gateway"
    subnet_id = azurerm_subnet.zone["gateway"].id
  }
  frontend_port {
    name = "http"
    port = 80
  }
  frontend_ip_configuration {
    name                 = "public"
    public_ip_address_id = azurerm_public_ip.edge["gateway"].id
  }
  backend_address_pool {
    name         = "web"
    ip_addresses = [azurerm_network_interface.tier["web"].private_ip_address]
  }
  probe {
    name                = "health"
    protocol            = "Http"
    host                = "localhost"
    path                = "/health"
    interval            = 10
    timeout             = 5
    unhealthy_threshold = 3
  }
  backend_http_settings {
    name                  = "http"
    cookie_based_affinity = "Disabled"
    port                  = 8080
    protocol              = "Http"
    request_timeout       = 15
    probe_name            = "health"
  }
  http_listener {
    name                           = "demo"
    frontend_ip_configuration_name = "public"
    frontend_port_name             = "http"
    protocol                       = "Http"
  }
  request_routing_rule {
    name                       = "web"
    priority                   = 10
    rule_type                  = "Basic"
    http_listener_name         = "demo"
    backend_address_pool_name  = "web"
    backend_http_settings_name = "http"
  }
}
