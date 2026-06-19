# Azure Resource Group Setup Instructions

Follow these steps to log in to Azure and create a resource group for the LLMOps workshop.

---

## Prerequisites

- [Azure CLI](https://learn.microsoft.com/en-us/cli/azure/install-azure-cli) installed
- An active Azure subscription

---

## Step 1: Log in to Azure

```bash
az login
```

This opens a browser window for authentication. Complete the sign-in flow.

---

## Step 2: List Available Subscriptions

```bash
az account list --output table
```

Identify the subscription you want to use from the output.

---

## Step 3: Set the Active Subscription

```bash
az account set --subscription "YOUR_SUBSCRIPTION_ID"
```

Replace `YOUR_SUBSCRIPTION_ID` with the actual subscription ID from the previous step.

---

## Step 4: Create the Resource Group

```bash
az group create --name faculty-llmops-rg --location centralindia
```

| Parameter | Value |
|-----------|-------|
| `--name`  | `faculty-llmops-rg` |
| `--location` | `centralindia` |

---

## Step 5: Verify the Resource Group

```bash
az group show --name faculty-llmops-rg --output table
```

You should see the resource group details confirming it was created successfully.
