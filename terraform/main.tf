# ── Unique suffix so globally-scoped names don't collide ─────────────────────
resource "random_string" "suffix" {
  length  = 6
  upper   = false
  special = false
}

locals {
  suffix = random_string.suffix.result
}

# ── Existing resource group (created outside Terraform) ───────────────────────
data "azurerm_resource_group" "main" {
  name = var.resource_group_name
}

# ─────────────────────────────────────────────────────────────────────────────
# Azure OpenAI
# ─────────────────────────────────────────────────────────────────────────────
resource "azurerm_cognitive_account" "openai" {
  name                = "${var.prefix}-openai-${local.suffix}"
  location            = var.openai_location
  resource_group_name = data.azurerm_resource_group.main.name
  kind                = "OpenAI"
  sku_name            = "S0"

  public_network_access_enabled = true

  tags = {
    project = var.prefix
  }
}

# ── GPT-4o deployment ─────────────────────────────────────────────────────────
resource "azurerm_cognitive_deployment" "gpt4o" {
  name                 = "gpt-4o"
  cognitive_account_id = azurerm_cognitive_account.openai.id

  model {
    format  = "OpenAI"
    name    = "gpt-4o"
    version = var.gpt4o_version
  }

  sku {
    name     = "Standard"
    capacity = var.gpt4o_capacity
  }
}

# ── GPT-4.1 deployment ────────────────────────────────────────────────────────
resource "azurerm_cognitive_deployment" "gpt41" {
  name                 = "gpt-4.1"
  cognitive_account_id = azurerm_cognitive_account.openai.id

  model {
    format  = "OpenAI"
    name    = "gpt-4.1"
    version = var.gpt41_version
  }

  sku {
    name     = "Standard"
    capacity = var.gpt41_capacity
  }
}

# ── Embeddings deployment ─────────────────────────────────────────────────────
resource "azurerm_cognitive_deployment" "embeddings" {
  name                 = "embeddings"
  cognitive_account_id = azurerm_cognitive_account.openai.id

  model {
    format  = "OpenAI"
    name    = var.embedding_model
    version = var.embedding_version
  }

  sku {
    name     = "Standard"
    capacity = var.embedding_capacity
  }
}

# ─────────────────────────────────────────────────────────────────────────────
# Azure AI Search  (vector database)
# ─────────────────────────────────────────────────────────────────────────────
resource "azurerm_search_service" "main" {
  name                = "${var.prefix}-search-${local.suffix}"
  location            = data.azurerm_resource_group.main.location
  resource_group_name = data.azurerm_resource_group.main.name
  sku                 = var.search_sku
  replica_count       = var.search_replica_count
  partition_count     = var.search_partition_count

  # Semantic search is required for hybrid vector + keyword retrieval.
  # "free" tier included with basic/standard SKUs; upgrade to "standard" for SLA.
  semantic_search_sku = "free"

  local_authentication_enabled = true

  tags = {
    project = var.prefix
  }
}

# ─────────────────────────────────────────────────────────────────────────────
# Azure Blob Storage  (PDF documents)
# ─────────────────────────────────────────────────────────────────────────────
resource "azurerm_storage_account" "main" {
  # Storage account names: 3-24 chars, lowercase alphanumeric only
  name                     = "${var.prefix}sa${local.suffix}"
  location                 = data.azurerm_resource_group.main.location
  resource_group_name      = data.azurerm_resource_group.main.name
  account_tier             = "Standard"
  account_replication_type = var.storage_sku

  min_tls_version = "TLS1_2"

  blob_properties {
    delete_retention_policy {
      days = 7
    }
  }

  tags = {
    project = var.prefix
  }
}

resource "azurerm_storage_container" "pdfs" {
  name                  = var.pdf_container_name
  storage_account_id    = azurerm_storage_account.main.id
  container_access_type = "private"
}
