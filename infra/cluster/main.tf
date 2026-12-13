variable "vm_size" { default = "Standard_D2s_v4" }
resource "azurerm_resource_group" "lab" {
  name     = "${var.prefix}-k8s"
  location = var.location
}
data "azurerm_container_registry" "acr" {
  name                = "${var.prefix}acr"
  resource_group_name = "${var.prefix}-delivery"
}
resource "azurerm_kubernetes_cluster" "lab" {
  name                = "shortlist"
  location            = var.location
  resource_group_name = azurerm_resource_group.lab.name
  dns_prefix          = var.prefix
  sku_tier            = "Free"
  default_node_pool {
    name            = "system"
    node_count      = 1
    vm_size         = var.vm_size
    os_disk_size_gb = 64
  }
  identity { type = "SystemAssigned" }
  network_profile {
    network_plugin      = "azure"
    network_plugin_mode = "overlay"
    load_balancer_sku   = "standard"
  }
}
resource "azurerm_role_assignment" "pull" {
  scope                            = data.azurerm_container_registry.acr.id
  role_definition_name             = "AcrPull"
  principal_id                     = azurerm_kubernetes_cluster.lab.kubelet_identity[0].object_id
  skip_service_principal_aad_check = true
}
