# Azure Resource Group Setup

> For the full workshop setup (OpenAI, AI Search, Blob Storage), see **[azure_workshop_setup.md](./azure_workshop_setup.md)**.

---

## Quick Steps — Resource Group Only

### Step 1: Log in to Azure

```bash
az login
```

### Step 2: List Available Subscriptions

```bash
az account list --output table
```

### Step 3: Set the Active Subscription

```bash
az account set --subscription "YOUR_SUBSCRIPTION_ID"
```

### Step 4: Create the Resource Group

```bash
az group create \
  --name faculty-llmops-rg \
  --location centralindia \
  --output table
```

### Step 5: Verify

```bash
az group show --name faculty-llmops-rg --output table
```
