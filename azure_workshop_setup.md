# Azure LLMOps Workshop — Resource Setup Guide

This guide walks you through provisioning all Azure resources needed for the workshop using the Azure CLI. Follow every step in order to avoid errors.

---

## What You Will Create

| Resource | Name Pattern | Region |
|---|---|---|
| Resource Group | `faculty-llmops-rg` | Central India |
| Azure OpenAI | `faculty-llmops-openai-<suffix>` | East US |
| → GPT-4o deployment | `gpt-4o` | — |
| → GPT-4.1 deployment | `gpt-4.1` | — |
| → Embeddings deployment | `embeddings` | — |
| Azure AI Search | `faculty-llmops-search-<suffix>` | Central India |
| Storage Account | `facultyllmopssa<suffix>` | Central India |
| → Blob Container | `pdfs` | — |

> **Why East US for OpenAI?** GPT-4.1 and GPT-4o are not yet available in Central India. East US has the broadest model availability.

---

## Prerequisites

- [ ] [Azure CLI](https://learn.microsoft.com/en-us/cli/azure/install-azure-cli) installed (`az --version` should return `2.50+`)
- [ ] An active Azure subscription
- [ ] Contributor or Owner role on the subscription

**Alternative:** Use [Azure Cloud Shell](https://shell.azure.com) — it has the Azure CLI pre-installed and requires no local setup.

---

## Step 1 — Log In to Azure

```bash
az login
```

A browser window will open. Complete the sign-in and return to the terminal.

Verify you are on the correct subscription:

```bash
az account show --output table
```

If you need to switch subscriptions:

```bash
# List all subscriptions
az account list --output table

# Set the one you want
az account set --subscription "YOUR_SUBSCRIPTION_ID_OR_NAME"
```

---

## Step 2 — Register Required Resource Providers

> **Do not skip this step.** New subscriptions often have providers unregistered, which causes cryptic errors later.

```bash
az provider register --namespace Microsoft.CognitiveServices
az provider register --namespace Microsoft.Search
az provider register --namespace Microsoft.Storage
```

Wait for all three to finish registering:

```bash
az provider show --namespace Microsoft.CognitiveServices --query "registrationState" --output tsv
az provider show --namespace Microsoft.Search              --query "registrationState" --output tsv
az provider show --namespace Microsoft.Storage             --query "registrationState" --output tsv
```

All three must show `Registered` before you continue. Re-run the checks every 30 seconds until they do.

---

## Step 3 — Create the Resource Group

```bash
az group create \
  --name faculty-llmops-rg \
  --location centralindia \
  --output table
```

Verify:

```bash
az group show --name faculty-llmops-rg --output table
```

---

## Step 4 — Set a Unique Suffix

Storage accounts and AI services require **globally unique names**. Generate a short suffix once and reuse it for every resource in this guide.

**Bash / Azure Cloud Shell:**

```bash
SUFFIX=$(cat /dev/urandom | tr -dc 'a-z' | head -c 5)
echo "Your suffix: $SUFFIX"
```

**PowerShell (Windows):**

```powershell
$SUFFIX = -join ((97..122) | Get-Random -Count 5 | ForEach-Object {[char]$_})
Write-Output "Your suffix: $SUFFIX"
```

> Write this value down. You will use it for all resource names below.
> Example: if your suffix is `xkqrt`, your OpenAI service will be named `faculty-llmops-openai-xkqrt`.

---

## Step 5 — Create Azure OpenAI Service

Replace `<suffix>` with your value from Step 4.

```bash
az cognitiveservices account create \
  --name "faculty-llmops-openai-<suffix>" \
  --resource-group faculty-llmops-rg \
  --kind OpenAI \
  --sku S0 \
  --location eastus \
  --yes \
  --output table
```

This takes about 1–2 minutes. Wait for `ProvisioningState = Succeeded` before continuing.

Verify:

```bash
az cognitiveservices account show \
  --name "faculty-llmops-openai-<suffix>" \
  --resource-group faculty-llmops-rg \
  --query "properties.provisioningState" \
  --output tsv
```

---

## Step 6 — Deploy OpenAI Models

> **Critical:** Azure OpenAI only allows **one deployment operation at a time** on a service.
> Run these commands **one after another** — do not run them in parallel.
> Wait for each command to return before running the next.

### 6a. GPT-4o

```bash
az cognitiveservices account deployment create \
  --name "faculty-llmops-openai-<suffix>" \
  --resource-group faculty-llmops-rg \
  --deployment-name "gpt-4o" \
  --model-name "gpt-4o" \
  --model-version "2024-11-20" \
  --model-format OpenAI \
  --sku-name Standard \
  --sku-capacity 10 \
  --output table
```

Wait for the command to complete and return `gpt-4o` in the output before continuing.

### 6b. GPT-4.1

```bash
az cognitiveservices account deployment create \
  --name "faculty-llmops-openai-<suffix>" \
  --resource-group faculty-llmops-rg \
  --deployment-name "gpt-4.1" \
  --model-name "gpt-4.1" \
  --model-version "2025-04-14" \
  --model-format OpenAI \
  --sku-name Standard \
  --sku-capacity 10 \
  --output table
```

### 6c. Embeddings

```bash
az cognitiveservices account deployment create \
  --name "faculty-llmops-openai-<suffix>" \
  --resource-group faculty-llmops-rg \
  --deployment-name "embeddings" \
  --model-name "text-embedding-3-small" \
  --model-version "1" \
  --model-format OpenAI \
  --sku-name Standard \
  --sku-capacity 10 \
  --output table
```

Verify all three deployments are present:

```bash
az cognitiveservices account deployment list \
  --name "faculty-llmops-openai-<suffix>" \
  --resource-group faculty-llmops-rg \
  --query "[].{Name:name, Model:properties.model.name, State:properties.provisioningState}" \
  --output table
```

Expected output:

```
Name        Model                   State
----------  ----------------------  ---------
gpt-4o      gpt-4o                  Succeeded
gpt-4.1     gpt-4.1                 Succeeded
embeddings  text-embedding-3-small  Succeeded
```

---

## Step 7 — Create Azure AI Search

```bash
az search service create \
  --name "faculty-llmops-search-<suffix>" \
  --resource-group faculty-llmops-rg \
  --sku Basic \
  --location centralindia \
  --output table
```

This takes 1–3 minutes.

Verify:

```bash
az search service show \
  --name "faculty-llmops-search-<suffix>" \
  --resource-group faculty-llmops-rg \
  --query "{Name:name, SKU:sku.name, Status:provisioningState}" \
  --output table
```

---

## Step 8 — Create Blob Storage

> Storage account names must be **3–24 characters**, **lowercase letters and numbers only**, and **globally unique**.
> The pattern `facultyllmopssa<suffix>` satisfies all constraints.

### 8a. Create the storage account

```bash
az storage account create \
  --name "facultyllmopssa<suffix>" \
  --resource-group faculty-llmops-rg \
  --location centralindia \
  --sku Standard_LRS \
  --kind StorageV2 \
  --min-tls-version TLS1_2 \
  --output table
```

### 8b. Create the PDF container

```bash
az storage container create \
  --name pdfs \
  --account-name "facultyllmopssa<suffix>" \
  --auth-mode login \
  --output table
```

Expected output: `Created = True`

---

## Step 9 — Verify All Resources

Run this to see everything in the resource group at once:

```bash
az resource list \
  --resource-group faculty-llmops-rg \
  --query "[].{Name:name, Type:type, Location:location}" \
  --output table
```

You should see 3 resources: one Cognitive Services account, one Search service, and one Storage account.

---

## Step 10 — Retrieve Endpoints and Keys

Save these values — you will need them for workshop notebooks and `.env` files.

### Azure OpenAI

```bash
# Endpoint
az cognitiveservices account show \
  --name "faculty-llmops-openai-<suffix>" \
  --resource-group faculty-llmops-rg \
  --query "properties.endpoint" \
  --output tsv

# API Key
az cognitiveservices account keys list \
  --name "faculty-llmops-openai-<suffix>" \
  --resource-group faculty-llmops-rg \
  --query "key1" \
  --output tsv
```

### Azure AI Search

```bash
# Endpoint (constructed from service name)
echo "https://faculty-llmops-search-<suffix>.search.windows.net"

# Admin Key
az search admin-key show \
  --service-name "faculty-llmops-search-<suffix>" \
  --resource-group faculty-llmops-rg \
  --query "primaryKey" \
  --output tsv
```

### Blob Storage

```bash
# Connection string
az storage account show-connection-string \
  --name "facultyllmopssa<suffix>" \
  --resource-group faculty-llmops-rg \
  --query "connectionString" \
  --output tsv
```

---

## Troubleshooting

### `MissingSubscriptionRegistration` error

Your subscription has not registered the required resource provider. Go back to **Step 2** and re-run the provider registrations. Wait until all show `Registered` before continuing.

### `RequestConflict` during model deployment

You ran two deployment commands at the same time. Azure OpenAI only allows one deployment at a time. Wait for the current deployment to finish before starting the next one. If a deployment is stuck, check its status:

```bash
az cognitiveservices account deployment list \
  --name "faculty-llmops-openai-<suffix>" \
  --resource-group faculty-llmops-rg \
  --output table
```

### `StorageAccountAlreadyTaken` error

The storage account name is already used by someone else globally. Change your suffix (go back to Step 4) and use the new suffix for all subsequent resource names.

### `QuotaExceeded` on model deployment

Your subscription does not have enough quota for the requested capacity. Lower `--sku-capacity` to `1` and retry:

```bash
az cognitiveservices account deployment create \
  ... \
  --sku-capacity 1 \
  ...
```

You can request a quota increase from the [Azure portal](https://portal.azure.com) under **Quotas**.

### Model not available in region

If you see `ModelNotAvailable` or similar, the model version may not be supported in `eastus` yet. Try `eastus2` or `swedencentral` by changing `--location` in Step 5.

---

## Quick Reference

| What | Command |
|---|---|
| Check login | `az account show --output table` |
| List all resources | `az resource list --resource-group faculty-llmops-rg --output table` |
| List deployments | `az cognitiveservices account deployment list --name faculty-llmops-openai-<suffix> --resource-group faculty-llmops-rg --output table` |
| Get OpenAI key | `az cognitiveservices account keys list --name faculty-llmops-openai-<suffix> --resource-group faculty-llmops-rg --query key1 --output tsv` |
| Get Search key | `az search admin-key show --service-name faculty-llmops-search-<suffix> --resource-group faculty-llmops-rg --query primaryKey --output tsv` |
| Delete everything | `az group delete --name faculty-llmops-rg --yes --no-wait` |
