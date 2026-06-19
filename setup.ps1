#Requires -Version 5.1
<#
.SYNOPSIS
    Azure LLMOps Workshop -- Full Resource Setup

.DESCRIPTION
    Provisions all Azure resources needed for the workshop in a single run:
      - Azure OpenAI  (GPT-4o, GPT-4.1, Embeddings)
      - Azure AI Search
      - Azure Blob Storage  (pdfs container)

    Writes all endpoints and keys to a local .env file when done.
    Safe to re-run -- already-existing resources are detected and skipped.

.EXAMPLE
    .\setup.ps1

    # If execution policy blocks the script, run with:
    powershell -ExecutionPolicy Bypass -File setup.ps1
#>

Set-StrictMode -Version Latest

# -- Logging ------------------------------------------------------------------
function Write-Log  ([string]$msg) { Write-Host "[INFO]  $msg" -ForegroundColor Cyan }
function Write-OK   ([string]$msg) { Write-Host "[OK]    $msg" -ForegroundColor Green }
function Write-Warn ([string]$msg) { Write-Host "[WARN]  $msg" -ForegroundColor Yellow }
function Write-Err  ([string]$msg) { Write-Host "[ERROR] $msg" -ForegroundColor Red; exit 1 }
function Write-Step ([string]$msg) { Write-Host ""; Write-Host "=== $msg ===" -ForegroundColor Cyan }

# -- Configuration -- edit these if needed ------------------------------------
$RG              = "faculty-llmops-rg"
$LOCATION        = "centralindia"   # resource group, search, storage
$OPENAI_LOCATION = "eastus"         # must support GPT-4.1; do not change to centralindia

$GPT4O_VERSION     = "2024-11-20"
$GPT41_VERSION     = "2025-04-14"
$EMBEDDING_MODEL   = "text-embedding-3-small"
$EMBEDDING_VERSION = "1"
$CAPACITY          = 10             # tokens per minute in thousands (10 = 10K TPM)

$SEARCH_SKU    = "Basic"
$STORAGE_SKU   = "Standard_LRS"
$PDF_CONTAINER = "pdfs"

# -- Unique suffix -------------------------------------------------------------
# Saved to .workshop-suffix so re-runs reuse the same resource names
# instead of creating duplicates.
$SUFFIX_FILE = ".workshop-suffix"
if (Test-Path $SUFFIX_FILE) {
    $SUFFIX = (Get-Content $SUFFIX_FILE -Raw).Trim()
    Write-Warn "Reusing suffix '$SUFFIX' from $SUFFIX_FILE"
} else {
    $SUFFIX = -join ((97..122) | Get-Random -Count 6 | ForEach-Object { [char]$_ })
    Set-Content -Path $SUFFIX_FILE -Value $SUFFIX -NoNewline
    Write-Log "Generated suffix: $SUFFIX  (saved to $SUFFIX_FILE)"
}

$OPENAI_NAME  = "faculty-llmops-openai-$SUFFIX"
$SEARCH_NAME  = "faculty-llmops-search-$SUFFIX"
$STORAGE_NAME = "facultyllmopssa$SUFFIX"   # max 24 chars, lowercase alphanumeric only

# -- Helper: block until a provider reaches Registered ------------------------
function Wait-ForProvider ([string]$Namespace) {
    while ($true) {
        $state = az provider show --namespace $Namespace --query "registrationState" --output tsv 2>$null
        if ($state -eq "Registered") { Write-OK "$Namespace registered"; return }
        Write-Log "$Namespace -- state: $state. Waiting 10s..."
        Start-Sleep -Seconds 10
    }
}

# -- Helper: true if an OpenAI deployment already exists ----------------------
function Test-Deployment ([string]$Service, [string]$Deployment) {
    az cognitiveservices account deployment show `
        --name $Service `
        --resource-group $RG `
        --deployment-name $Deployment `
        --output none 2>$null | Out-Null
    return $LASTEXITCODE -eq 0
}

# -- Helper: run az and abort on failure --------------------------------------
function Invoke-Az ([string[]]$Arguments) {
    az @Arguments
    if ($LASTEXITCODE -ne 0) { Write-Err "Command failed (exit $LASTEXITCODE): az $($Arguments -join ' ')" }
}

# =============================================================================
# 1 -- Azure login
# =============================================================================
Write-Step "1/9  Checking Azure login"

az account show --output none 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) {
    Write-Log "Not logged in -- launching az login..."
    az login --output none
    if ($LASTEXITCODE -ne 0) { Write-Err "Login failed." }
}

$SUBSCRIPTION = az account show --query "name" --output tsv
Write-OK "Authenticated -- subscription: $SUBSCRIPTION"

# =============================================================================
# 2 -- Register resource providers
# =============================================================================
Write-Step "2/9  Registering resource providers"

Write-Log "Registering Microsoft.CognitiveServices..."
az provider register --namespace Microsoft.CognitiveServices --output none 2>$null | Out-Null

Write-Log "Registering Microsoft.Search..."
az provider register --namespace Microsoft.Search --output none 2>$null | Out-Null

Write-Log "Registering Microsoft.Storage..."
az provider register --namespace Microsoft.Storage --output none 2>$null | Out-Null

Wait-ForProvider "Microsoft.CognitiveServices"
Wait-ForProvider "Microsoft.Search"
Wait-ForProvider "Microsoft.Storage"

# =============================================================================
# 3 -- Resource group
# =============================================================================
Write-Step "3/9  Creating resource group"

Invoke-Az @("group", "create", "--name", $RG, "--location", $LOCATION, "--output", "none")
Write-OK "Resource group '$RG' ready ($LOCATION)"

# =============================================================================
# 4 -- Azure OpenAI service
# =============================================================================
Write-Step "4/9  Creating Azure OpenAI service"

az cognitiveservices account show --name $OPENAI_NAME --resource-group $RG --output none 2>$null | Out-Null
if ($LASTEXITCODE -eq 0) {
    Write-Warn "'$OPENAI_NAME' already exists -- skipping"
} else {
    Write-Log "Creating '$OPENAI_NAME' in $OPENAI_LOCATION (takes ~1-2 min)..."
    Invoke-Az @(
        "cognitiveservices", "account", "create",
        "--name", $OPENAI_NAME,
        "--resource-group", $RG,
        "--kind", "OpenAI",
        "--sku", "S0",
        "--location", $OPENAI_LOCATION,
        "--yes",
        "--output", "none"
    )
    Write-OK "Azure OpenAI service created"
}

# =============================================================================
# 5 -- GPT-4o deployment
#
# NOTE: Azure OpenAI allows only ONE deployment operation at a time.
# Each deployment waits for completion before the next one starts.
# =============================================================================
Write-Step "5/9  Deploying GPT-4o  [1 of 3]"

if (Test-Deployment $OPENAI_NAME "gpt-4o") {
    Write-Warn "Deployment 'gpt-4o' already exists -- skipping"
} else {
    Write-Log "Deploying gpt-4o ($GPT4O_VERSION) -- ${CAPACITY}K TPM..."
    Invoke-Az @(
        "cognitiveservices", "account", "deployment", "create",
        "--name", $OPENAI_NAME,
        "--resource-group", $RG,
        "--deployment-name", "gpt-4o",
        "--model-name", "gpt-4o",
        "--model-version", $GPT4O_VERSION,
        "--model-format", "OpenAI",
        "--sku-name", "Standard",
        "--sku-capacity", "$CAPACITY",
        "--output", "none"
    )
    Write-OK "gpt-4o deployed"
}

# =============================================================================
# 6 -- GPT-4.1 deployment
# =============================================================================
Write-Step "6/9  Deploying GPT-4.1  [2 of 3]"

if (Test-Deployment $OPENAI_NAME "gpt-4.1") {
    Write-Warn "Deployment 'gpt-4.1' already exists -- skipping"
} else {
    Write-Log "Deploying gpt-4.1 ($GPT41_VERSION) -- ${CAPACITY}K TPM..."
    Invoke-Az @(
        "cognitiveservices", "account", "deployment", "create",
        "--name", $OPENAI_NAME,
        "--resource-group", $RG,
        "--deployment-name", "gpt-4.1",
        "--model-name", "gpt-4.1",
        "--model-version", $GPT41_VERSION,
        "--model-format", "OpenAI",
        "--sku-name", "Standard",
        "--sku-capacity", "$CAPACITY",
        "--output", "none"
    )
    Write-OK "gpt-4.1 deployed"
}

# =============================================================================
# 7 -- Embeddings deployment
# =============================================================================
Write-Step "7/9  Deploying Embeddings  [3 of 3]"

if (Test-Deployment $OPENAI_NAME "embeddings") {
    Write-Warn "Deployment 'embeddings' already exists -- skipping"
} else {
    Write-Log "Deploying $EMBEDDING_MODEL ($EMBEDDING_VERSION) -- ${CAPACITY}K TPM..."
    Invoke-Az @(
        "cognitiveservices", "account", "deployment", "create",
        "--name", $OPENAI_NAME,
        "--resource-group", $RG,
        "--deployment-name", "embeddings",
        "--model-name", $EMBEDDING_MODEL,
        "--model-version", $EMBEDDING_VERSION,
        "--model-format", "OpenAI",
        "--sku-name", "Standard",
        "--sku-capacity", "$CAPACITY",
        "--output", "none"
    )
    Write-OK "Embeddings deployed"
}

# =============================================================================
# 8 -- Azure AI Search
# =============================================================================
Write-Step "8/9  Creating Azure AI Search"

az search service show --name $SEARCH_NAME --resource-group $RG --output none 2>$null | Out-Null
if ($LASTEXITCODE -eq 0) {
    Write-Warn "'$SEARCH_NAME' already exists -- skipping"
} else {
    Write-Log "Creating '$SEARCH_NAME' ($SEARCH_SKU) in $LOCATION..."
    Invoke-Az @(
        "search", "service", "create",
        "--name", $SEARCH_NAME,
        "--resource-group", $RG,
        "--sku", $SEARCH_SKU,
        "--location", $LOCATION,
        "--output", "none"
    )
    Write-OK "Azure AI Search created"
}

# =============================================================================
# 9 -- Blob Storage + PDF container
# =============================================================================
Write-Step "9/9  Creating Blob Storage"

az storage account show --name $STORAGE_NAME --resource-group $RG --output none 2>$null | Out-Null
if ($LASTEXITCODE -eq 0) {
    Write-Warn "Storage account '$STORAGE_NAME' already exists -- skipping"
} else {
    Write-Log "Creating storage account '$STORAGE_NAME'..."
    Invoke-Az @(
        "storage", "account", "create",
        "--name", $STORAGE_NAME,
        "--resource-group", $RG,
        "--location", $LOCATION,
        "--sku", $STORAGE_SKU,
        "--kind", "StorageV2",
        "--min-tls-version", "TLS1_2",
        "--output", "none"
    )
    Write-OK "Storage account created"
}

Write-Log "Ensuring container '$PDF_CONTAINER' exists..."
az storage container create `
    --name $PDF_CONTAINER `
    --account-name $STORAGE_NAME `
    --auth-mode login `
    --output none 2>$null | Out-Null
Write-OK "Container '$PDF_CONTAINER' ready"

# =============================================================================
# Collect endpoints and keys
# =============================================================================
Write-Step "Collecting endpoints and keys"

$OPENAI_ENDPOINT = az cognitiveservices account show `
    --name $OPENAI_NAME `
    --resource-group $RG `
    --query "properties.endpoint" `
    --output tsv

$OPENAI_KEY = az cognitiveservices account keys list `
    --name $OPENAI_NAME `
    --resource-group $RG `
    --query "key1" `
    --output tsv

$SEARCH_ENDPOINT = "https://$SEARCH_NAME.search.windows.net"

$SEARCH_KEY = az search admin-key show `
    --service-name $SEARCH_NAME `
    --resource-group $RG `
    --query "primaryKey" `
    --output tsv

$STORAGE_CONN = az storage account show-connection-string `
    --name $STORAGE_NAME `
    --resource-group $RG `
    --query "connectionString" `
    --output tsv

Write-OK "Endpoints and keys collected"

# =============================================================================
# Write .env  (UTF-8 without BOM so dotenv parsers can read it correctly)
# =============================================================================
$timestamp  = (Get-Date).ToUniversalTime().ToString("yyyy-MM-dd HH:mm UTC")
$envContent = "# Azure LLMOps Workshop -- generated $timestamp`n"
$envContent += "# DO NOT commit this file to git`n"
$envContent += "`n"
$envContent += "# Azure OpenAI`n"
$envContent += "AZURE_OPENAI_ENDPOINT=$OPENAI_ENDPOINT`n"
$envContent += "AZURE_OPENAI_API_KEY=$OPENAI_KEY`n"
$envContent += "AZURE_OPENAI_API_VERSION=2024-02-01`n"
$envContent += "AZURE_OPENAI_GPT4O_DEPLOYMENT=gpt-4o`n"
$envContent += "AZURE_OPENAI_GPT41_DEPLOYMENT=gpt-4.1`n"
$envContent += "AZURE_OPENAI_EMBEDDING_DEPLOYMENT=embeddings`n"
$envContent += "`n"
$envContent += "# Azure AI Search`n"
$envContent += "AZURE_SEARCH_ENDPOINT=$SEARCH_ENDPOINT`n"
$envContent += "AZURE_SEARCH_ADMIN_KEY=$SEARCH_KEY`n"
$envContent += "AZURE_SEARCH_INDEX_NAME=workshop-index`n"
$envContent += "`n"
$envContent += "# Azure Blob Storage`n"
$envContent += "AZURE_STORAGE_CONNECTION_STRING=$STORAGE_CONN`n"
$envContent += "AZURE_STORAGE_CONTAINER=$PDF_CONTAINER`n"

[System.IO.File]::WriteAllText(
    (Join-Path (Get-Location) ".env"),
    $envContent,
    [System.Text.UTF8Encoding]::new($false)
)
Write-OK ".env written"

# =============================================================================
# Summary
# =============================================================================
Write-Host ""
Write-Host "============================================================" -ForegroundColor Green
Write-Host "  ALL RESOURCES READY" -ForegroundColor Green
Write-Host "============================================================" -ForegroundColor Green
Write-Host ""
Write-Host "  Resource Group   : $RG  ($LOCATION)"
Write-Host ""
Write-Host "  Azure OpenAI     : $OPENAI_NAME  ($OPENAI_LOCATION)"
Write-Host "  Endpoint         : $OPENAI_ENDPOINT"
Write-Host "  Deployments      : gpt-4o  |  gpt-4.1  |  embeddings"
Write-Host ""
Write-Host "  Azure AI Search  : $SEARCH_NAME"
Write-Host "  Endpoint         : $SEARCH_ENDPOINT"
Write-Host ""
Write-Host "  Blob Storage     : $STORAGE_NAME"
Write-Host "  Container        : $PDF_CONTAINER"
Write-Host ""
Write-Host "  Credentials      : .env  (keep this file private)" -ForegroundColor Yellow
Write-Host "============================================================" -ForegroundColor Green
