#!/usr/bin/env bash
# =============================================================================
# Azure LLMOps Workshop — Full Resource Setup
#
# Usage:
#   bash setup.sh
#
# Platforms:
#   - Azure Cloud Shell  (recommended — no local install needed)
#   - macOS / Linux terminal
#   - Windows: Git Bash or WSL
#
# What this script does (in order):
#   1. Verifies Azure login
#   2. Registers required resource providers
#   3. Creates the resource group
#   4. Creates Azure OpenAI + 3 model deployments (sequential — required by Azure)
#   5. Creates Azure AI Search
#   6. Creates Azure Blob Storage + pdf container
#   7. Writes all endpoints and keys to .env
# =============================================================================

set -euo pipefail

# ─── Colours ─────────────────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; CYAN='\033[0;36m'; NC='\033[0m'
log()  { echo -e "${CYAN}[INFO]${NC}  $*"; }
ok()   { echo -e "${GREEN}[OK]${NC}    $*"; }
warn() { echo -e "${YELLOW}[WARN]${NC}  $*"; }
err()  { echo -e "${RED}[ERROR]${NC} $*" >&2; exit 1; }
step() { echo ""; echo -e "${CYAN}━━━ $* ━━━${NC}"; }

# ─── Configuration ────────────────────────────────────────────────────────────
RG="faculty-llmops-rg"
LOCATION="centralindia"        # resource group, search, storage
OPENAI_LOCATION="eastus"       # GPT-4.1 and GPT-4o require a region with broad model support

GPT4O_VERSION="2024-11-20"
GPT41_VERSION="2025-04-14"
EMBEDDING_MODEL="text-embedding-3-small"
EMBEDDING_VERSION="1"
CAPACITY=10                    # tokens per minute in thousands (10 = 10K TPM)

SEARCH_SKU="Basic"
STORAGE_SKU="Standard_LRS"
PDF_CONTAINER="pdfs"

# ─── Unique suffix ────────────────────────────────────────────────────────────
# Stored in .workshop-suffix so re-runs use the same names rather than
# creating duplicate resources.
SUFFIX_FILE=".workshop-suffix"
if [[ -f "$SUFFIX_FILE" ]]; then
    SUFFIX=$(cat "$SUFFIX_FILE")
    warn "Reusing existing suffix '$SUFFIX' from $SUFFIX_FILE"
else
    SUFFIX=$(openssl rand -hex 3)
    echo "$SUFFIX" > "$SUFFIX_FILE"
    log "Generated suffix: $SUFFIX  (saved to $SUFFIX_FILE)"
fi

OPENAI_NAME="faculty-llmops-openai-${SUFFIX}"
SEARCH_NAME="faculty-llmops-search-${SUFFIX}"
STORAGE_NAME="facultyllmopssa${SUFFIX}"   # max 24 chars, lowercase alphanumeric only

# ─── Helper: wait until a provider reaches Registered ─────────────────────────
wait_for_provider() {
    local ns=$1
    local state
    while true; do
        state=$(az provider show --namespace "$ns" --query "registrationState" --output tsv 2>/dev/null || echo "Unknown")
        if [[ "$state" == "Registered" ]]; then
            ok "$ns registered"
            return
        fi
        log "$ns — current state: $state. Retrying in 10s..."
        sleep 10
    done
}

# ─── Helper: check if a cognitiveservices deployment already exists ────────────
deployment_exists() {
    local service=$1 deployment=$2
    az cognitiveservices account deployment show \
        --name "$service" \
        --resource-group "$RG" \
        --deployment-name "$deployment" \
        --output none 2>/dev/null
}

# =============================================================================
# STEP 1 — Azure login
# =============================================================================
step "1/9  Checking Azure login"
if ! az account show --output none 2>/dev/null; then
    log "Not logged in — launching az login..."
    az login --output none
fi
SUBSCRIPTION=$(az account show --query "name" --output tsv)
ok "Authenticated — subscription: $SUBSCRIPTION"

# =============================================================================
# STEP 2 — Register resource providers
# =============================================================================
step "2/9  Registering resource providers"
log "Registering Microsoft.CognitiveServices..."
az provider register --namespace Microsoft.CognitiveServices --output none 2>/dev/null || true
log "Registering Microsoft.Search..."
az provider register --namespace Microsoft.Search --output none 2>/dev/null || true
log "Registering Microsoft.Storage..."
az provider register --namespace Microsoft.Storage --output none 2>/dev/null || true

wait_for_provider Microsoft.CognitiveServices
wait_for_provider Microsoft.Search
wait_for_provider Microsoft.Storage

# =============================================================================
# STEP 3 — Resource group
# =============================================================================
step "3/9  Creating resource group"
az group create \
    --name "$RG" \
    --location "$LOCATION" \
    --output none
ok "Resource group '$RG' ready ($LOCATION)"

# =============================================================================
# STEP 4 — Azure OpenAI service
# =============================================================================
step "4/9  Creating Azure OpenAI service"
if az cognitiveservices account show --name "$OPENAI_NAME" --resource-group "$RG" --output none 2>/dev/null; then
    warn "OpenAI service '$OPENAI_NAME' already exists — skipping creation"
else
    log "Creating '$OPENAI_NAME' in $OPENAI_LOCATION (this takes ~1-2 min)..."
    az cognitiveservices account create \
        --name "$OPENAI_NAME" \
        --resource-group "$RG" \
        --kind OpenAI \
        --sku S0 \
        --location "$OPENAI_LOCATION" \
        --yes \
        --output none
    ok "OpenAI service created"
fi

# =============================================================================
# STEP 5 — GPT-4o deployment
# Azure OpenAI allows only ONE deployment operation at a time.
# Each deployment command waits for completion before the next starts.
# =============================================================================
step "5/9  Deploying GPT-4o  [1 of 3]"
if deployment_exists "$OPENAI_NAME" "gpt-4o"; then
    warn "Deployment 'gpt-4o' already exists — skipping"
else
    log "Deploying gpt-4o ($GPT4O_VERSION) — capacity: ${CAPACITY}K TPM..."
    az cognitiveservices account deployment create \
        --name "$OPENAI_NAME" \
        --resource-group "$RG" \
        --deployment-name "gpt-4o" \
        --model-name "gpt-4o" \
        --model-version "$GPT4O_VERSION" \
        --model-format OpenAI \
        --sku-name Standard \
        --sku-capacity "$CAPACITY" \
        --output none
    ok "gpt-4o deployed"
fi

# =============================================================================
# STEP 6 — GPT-4.1 deployment
# =============================================================================
step "6/9  Deploying GPT-4.1  [2 of 3]"
if deployment_exists "$OPENAI_NAME" "gpt-4.1"; then
    warn "Deployment 'gpt-4.1' already exists — skipping"
else
    log "Deploying gpt-4.1 ($GPT41_VERSION) — capacity: ${CAPACITY}K TPM..."
    az cognitiveservices account deployment create \
        --name "$OPENAI_NAME" \
        --resource-group "$RG" \
        --deployment-name "gpt-4.1" \
        --model-name "gpt-4.1" \
        --model-version "$GPT41_VERSION" \
        --model-format OpenAI \
        --sku-name Standard \
        --sku-capacity "$CAPACITY" \
        --output none
    ok "gpt-4.1 deployed"
fi

# =============================================================================
# STEP 7 — Embeddings deployment
# =============================================================================
step "7/9  Deploying Embeddings  [3 of 3]"
if deployment_exists "$OPENAI_NAME" "embeddings"; then
    warn "Deployment 'embeddings' already exists — skipping"
else
    log "Deploying $EMBEDDING_MODEL ($EMBEDDING_VERSION) — capacity: ${CAPACITY}K TPM..."
    az cognitiveservices account deployment create \
        --name "$OPENAI_NAME" \
        --resource-group "$RG" \
        --deployment-name "embeddings" \
        --model-name "$EMBEDDING_MODEL" \
        --model-version "$EMBEDDING_VERSION" \
        --model-format OpenAI \
        --sku-name Standard \
        --sku-capacity "$CAPACITY" \
        --output none
    ok "embeddings deployed"
fi

# =============================================================================
# STEP 8 — Azure AI Search
# =============================================================================
step "8/9  Creating Azure AI Search"
if az search service show --name "$SEARCH_NAME" --resource-group "$RG" --output none 2>/dev/null; then
    warn "Search service '$SEARCH_NAME' already exists — skipping creation"
else
    log "Creating '$SEARCH_NAME' ($SEARCH_SKU SKU) in $LOCATION..."
    az search service create \
        --name "$SEARCH_NAME" \
        --resource-group "$RG" \
        --sku "$SEARCH_SKU" \
        --location "$LOCATION" \
        --output none
    ok "Azure AI Search created"
fi

# =============================================================================
# STEP 9 — Blob Storage + PDF container
# =============================================================================
step "9/9  Creating Blob Storage"
if az storage account show --name "$STORAGE_NAME" --resource-group "$RG" --output none 2>/dev/null; then
    warn "Storage account '$STORAGE_NAME' already exists — skipping creation"
else
    log "Creating storage account '$STORAGE_NAME'..."
    az storage account create \
        --name "$STORAGE_NAME" \
        --resource-group "$RG" \
        --location "$LOCATION" \
        --sku "$STORAGE_SKU" \
        --kind StorageV2 \
        --min-tls-version TLS1_2 \
        --output none
    ok "Storage account created"
fi

log "Ensuring '$PDF_CONTAINER' container exists..."
az storage container create \
    --name "$PDF_CONTAINER" \
    --account-name "$STORAGE_NAME" \
    --auth-mode login \
    --output none 2>/dev/null || true
ok "Container '$PDF_CONTAINER' ready"

# =============================================================================
# Collect endpoints and keys
# =============================================================================
step "Collecting endpoints and keys"

OPENAI_ENDPOINT=$(az cognitiveservices account show \
    --name "$OPENAI_NAME" \
    --resource-group "$RG" \
    --query "properties.endpoint" \
    --output tsv)

OPENAI_KEY=$(az cognitiveservices account keys list \
    --name "$OPENAI_NAME" \
    --resource-group "$RG" \
    --query "key1" \
    --output tsv)

SEARCH_ENDPOINT="https://${SEARCH_NAME}.search.windows.net"

SEARCH_KEY=$(az search admin-key show \
    --service-name "$SEARCH_NAME" \
    --resource-group "$RG" \
    --query "primaryKey" \
    --output tsv)

STORAGE_CONN=$(az storage account show-connection-string \
    --name "$STORAGE_NAME" \
    --resource-group "$RG" \
    --query "connectionString" \
    --output tsv)

# =============================================================================
# Write .env
# =============================================================================
ENV_FILE=".env"
cat > "$ENV_FILE" <<EOF
# Azure LLMOps Workshop — generated $(date -u +"%Y-%m-%d %H:%M UTC")
# !! DO NOT commit this file to git !!

# Azure OpenAI
AZURE_OPENAI_ENDPOINT=${OPENAI_ENDPOINT}
AZURE_OPENAI_API_KEY=${OPENAI_KEY}
AZURE_OPENAI_API_VERSION=2024-02-01
AZURE_OPENAI_GPT4O_DEPLOYMENT=gpt-4o
AZURE_OPENAI_GPT41_DEPLOYMENT=gpt-4.1
AZURE_OPENAI_EMBEDDING_DEPLOYMENT=embeddings

# Azure AI Search
AZURE_SEARCH_ENDPOINT=${SEARCH_ENDPOINT}
AZURE_SEARCH_ADMIN_KEY=${SEARCH_KEY}
AZURE_SEARCH_INDEX_NAME=workshop-index

# Azure Blob Storage
AZURE_STORAGE_CONNECTION_STRING=${STORAGE_CONN}
AZURE_STORAGE_CONTAINER=${PDF_CONTAINER}
EOF

ok ".env written"

# =============================================================================
# Summary
# =============================================================================
echo ""
echo -e "${GREEN}============================================================${NC}"
echo -e "${GREEN}  ALL RESOURCES READY${NC}"
echo -e "${GREEN}============================================================${NC}"
echo ""
echo "  Resource Group     : $RG  ($LOCATION)"
echo ""
echo "  Azure OpenAI       : $OPENAI_NAME  ($OPENAI_LOCATION)"
echo "  Endpoint           : $OPENAI_ENDPOINT"
echo "  Deployments        : gpt-4o  |  gpt-4.1  |  embeddings"
echo ""
echo "  Azure AI Search    : $SEARCH_NAME"
echo "  Endpoint           : $SEARCH_ENDPOINT"
echo ""
echo "  Blob Storage       : $STORAGE_NAME"
echo "  Container          : $PDF_CONTAINER"
echo ""
echo "  Credentials saved  : $ENV_FILE"
echo ""
echo -e "${YELLOW}  Keep .env private — never push it to git.${NC}"
echo -e "${GREEN}============================================================${NC}"
