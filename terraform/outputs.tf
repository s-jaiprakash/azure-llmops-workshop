# ── Azure OpenAI ──────────────────────────────────────────────────────────────
output "openai_endpoint" {
  description = "Azure OpenAI service endpoint"
  value       = azurerm_cognitive_account.openai.endpoint
}

output "openai_key" {
  description = "Azure OpenAI primary access key"
  value       = azurerm_cognitive_account.openai.primary_access_key
  sensitive   = true
}

output "openai_gpt4o_deployment" {
  description = "Deployment name for GPT-4o"
  value       = azurerm_cognitive_deployment.gpt4o.name
}

output "openai_gpt41_deployment" {
  description = "Deployment name for GPT-4.1"
  value       = azurerm_cognitive_deployment.gpt41.name
}

output "openai_embeddings_deployment" {
  description = "Deployment name for Embeddings"
  value       = azurerm_cognitive_deployment.embeddings.name
}

# ── Azure AI Search ───────────────────────────────────────────────────────────
output "search_endpoint" {
  description = "Azure AI Search service endpoint"
  value       = "https://${azurerm_search_service.main.name}.search.windows.net"
}

output "search_admin_key" {
  description = "Azure AI Search primary admin key"
  value       = azurerm_search_service.main.primary_key
  sensitive   = true
}

output "search_name" {
  description = "Azure AI Search service name"
  value       = azurerm_search_service.main.name
}

# ── Azure Blob Storage ────────────────────────────────────────────────────────
output "storage_account_name" {
  description = "Storage account name"
  value       = azurerm_storage_account.main.name
}

output "storage_pdf_container" {
  description = "Blob container name for PDFs"
  value       = azurerm_storage_container.pdfs.name
}

output "storage_connection_string" {
  description = "Storage account primary connection string"
  value       = azurerm_storage_account.main.primary_connection_string
  sensitive   = true
}
