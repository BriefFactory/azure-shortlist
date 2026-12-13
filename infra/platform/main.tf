resource "azurerm_resource_group" "lab" {
  name     = "${var.prefix}-delivery"
  location = var.location
}
locals {
  group = azurerm_resource_group.lab.name
}
resource "azurerm_container_registry" "images" {
  name                = "${var.prefix}acr"
  resource_group_name = local.group
  location            = var.location
  sku                 = "Basic"
  admin_enabled       = false
}
resource "azurerm_user_assigned_identity" "app" {
  name                = "shortlist"
  resource_group_name = local.group
  location            = var.location
}
resource "azurerm_role_assignment" "pull" {
  scope                            = azurerm_container_registry.images.id
  role_definition_name             = "AcrPull"
  principal_id                     = azurerm_user_assigned_identity.app.principal_id
  skip_service_principal_aad_check = true
}
resource "azurerm_log_analytics_workspace" "logs" {
  name                = "${var.prefix}-logs"
  resource_group_name = local.group
  location            = var.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
}
resource "azurerm_container_app_environment" "lab" {
  name                       = "shortlist-env"
  resource_group_name        = local.group
  location                   = var.location
  log_analytics_workspace_id = azurerm_log_analytics_workspace.logs.id
  workload_profile {
    name                  = "Consumption"
    workload_profile_type = "Consumption"
  }
}
resource "azurerm_key_vault" "lab" {
  name                       = "${var.prefix}-vault"
  resource_group_name        = local.group
  location                   = var.location
  tenant_id                  = azurerm_user_assigned_identity.app.tenant_id
  sku_name                   = "standard"
  rbac_authorization_enabled = true
  soft_delete_retention_days = 7
}
resource "azurerm_role_assignment" "read" {
  scope                            = azurerm_key_vault.lab.id
  role_definition_name             = "Key Vault Secrets User"
  principal_id                     = azurerm_user_assigned_identity.app.principal_id
  skip_service_principal_aad_check = true
}
variable "tag" { default = "v1" }
resource "azurerm_container_app" "app" {
  name                         = "shortlist"
  resource_group_name          = local.group
  container_app_environment_id = azurerm_container_app_environment.lab.id
  revision_mode                = "Multiple"
  depends_on                   = [azurerm_role_assignment.pull]
  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.app.id]
  }
  registry {
    server   = azurerm_container_registry.images.login_server
    identity = azurerm_user_assigned_identity.app.id
  }
  template {
    min_replicas = 0
    max_replicas = 2
    container {
      name   = "shortlist"
      image  = "${azurerm_container_registry.images.login_server}/shortlist:${var.tag}"
      cpu    = 0.25
      memory = "0.5Gi"
      env {
        name  = "RELEASE"
        value = var.tag
      }
      readiness_probe {
        transport = "HTTP"
        port      = 8080
        path      = "/ready"
      }
    }
  }
  ingress {
    external_enabled = true
    target_port      = 8080
    traffic_weight {
      latest_revision = true
      percentage      = 100
    }
  }
}
