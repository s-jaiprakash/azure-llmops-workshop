variable "resource_group_name" {
  description = "Name of the existing Azure resource group"
  type        = string
  default     = "faculty-llmops-rg"
}

# NOTE: Azure OpenAI model availability varies by region.
# GPT-4o and GPT-4.1 are best supported in eastus / eastus2 / swedencentral.
# Change openai_location if your subscription has quota in a different region.
variable "location" {
  description = "Azure region for AI Search and Blob Storage"
  type        = string
  default     = "centralindia"
}

variable "openai_location" {
  description = "Azure region for Azure OpenAI (must support GPT-4o and GPT-4.1)"
  type        = string
  default     = "eastus"
}

variable "prefix" {
  description = "Short prefix used in all resource names (lowercase, no spaces)"
  type        = string
  default     = "llmops"
}

# ── Azure OpenAI model configuration ─────────────────────────────────────────

variable "gpt4o_version" {
  description = "Model version for GPT-4o deployment"
  type        = string
  default     = "2024-11-20"
}

variable "gpt41_version" {
  description = "Model version for GPT-4.1 deployment"
  type        = string
  default     = "2025-04-14"
}

variable "embedding_model" {
  description = "Embedding model name"
  type        = string
  default     = "text-embedding-3-small"
}

variable "embedding_version" {
  description = "Embedding model version"
  type        = string
  default     = "1"
}

# ── Capacity (tokens per minute, in thousands) ────────────────────────────────

variable "gpt4o_capacity" {
  description = "TPM capacity (K) for GPT-4o deployment"
  type        = number
  default     = 10
}

variable "gpt41_capacity" {
  description = "TPM capacity (K) for GPT-4.1 deployment"
  type        = number
  default     = 10
}

variable "embedding_capacity" {
  description = "TPM capacity (K) for embeddings deployment"
  type        = number
  default     = 10
}

# ── Azure AI Search ───────────────────────────────────────────────────────────

variable "search_sku" {
  description = "SKU for Azure AI Search (free | basic | standard | standard2 | standard3)"
  type        = string
  default     = "basic"
}

variable "search_replica_count" {
  description = "Number of replicas for Azure AI Search"
  type        = number
  default     = 1
}

variable "search_partition_count" {
  description = "Number of partitions for Azure AI Search"
  type        = number
  default     = 1
}

# ── Blob Storage ──────────────────────────────────────────────────────────────

variable "storage_sku" {
  description = "Storage account replication type (LRS | GRS | ZRS)"
  type        = string
  default     = "LRS"
}

variable "pdf_container_name" {
  description = "Name of the Blob container where PDFs will be stored"
  type        = string
  default     = "pdfs"
}
