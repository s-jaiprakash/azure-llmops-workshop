# Azure LLMOps Workshop

This repo contains everything needed to provision Azure resources for the workshop using a single PowerShell script.

---

## What Gets Created

| Resource | Purpose |
|---|---|
| Azure OpenAI — GPT-4o, GPT-4.1, Embeddings | Language and embedding models |
| Azure AI Search | Vector database for RAG |
| Azure Blob Storage (`pdfs` container) | Document storage |

---

## How to Run the Setup Script

### Step 1 — Install Azure CLI (if not already installed)

Open PowerShell as Administrator and run:

```powershell
winget install Microsoft.AzureCLI
```

Close and reopen PowerShell, then verify:

```powershell
az --version
```

---

### Step 2 — Clone This Repository

```powershell
git clone https://github.com/s-jaiprakash/azure-llmops-workshop.git
cd azure-llmops-workshop
```

---

### Step 3 — Run the Script

```powershell
powershell -ExecutionPolicy Bypass -File setup.ps1
```

---

### Step 4 — Log In When Prompted

The script checks if you are already logged in to Azure. If not, it opens a browser window automatically. Sign in with your Azure account and return to the terminal — the script continues on its own.

---

### Step 5 — Wait (approx. 10–15 minutes)

The script runs all steps automatically. You will see live progress:

```
━━━ 1/9  Checking Azure login ━━━
[OK]    Authenticated — subscription: Azure subscription 1

━━━ 2/9  Registering resource providers ━━━
[OK]    Microsoft.CognitiveServices registered
[OK]    Microsoft.Search registered
[OK]    Microsoft.Storage registered

━━━ 3/9  Creating resource group ━━━
[OK]    Resource group 'faculty-llmops-rg' ready (centralindia)

━━━ 4/9  Creating Azure OpenAI service ━━━
[INFO]  Creating 'faculty-llmops-openai-xkqrt' in eastus (takes ~1-2 min)...
[OK]    Azure OpenAI service created

━━━ 5/9  Deploying GPT-4o  [1 of 3] ━━━
[OK]    gpt-4o deployed

━━━ 6/9  Deploying GPT-4.1  [2 of 3] ━━━
[OK]    gpt-4.1 deployed

━━━ 7/9  Deploying Embeddings  [3 of 3] ━━━
[OK]    Embeddings deployed

━━━ 8/9  Creating Azure AI Search ━━━
[OK]    Azure AI Search created

━━━ 9/9  Creating Blob Storage ━━━
[OK]    Storage account created
[OK]    Container 'pdfs' ready

============================================================
  ALL RESOURCES READY
============================================================
  Credentials  : .env  (keep this file private)
============================================================
```

---

### Step 6 — Get Your Credentials

When the script finishes, a `.env` file is created in the same folder. Open it:

```powershell
notepad .env
```

It contains all endpoints and keys ready to use in the workshop notebooks.

---

## Re-running the Script

The script is safe to re-run. It detects already-existing resources and skips them:

```powershell
powershell -ExecutionPolicy Bypass -File setup.ps1
```

---

## Troubleshooting

| Problem | Fix |
|---|---|
| `az` is not recognized | Azure CLI is not installed — go back to Step 1 |
| `git` is not recognized | Install Git from [git-scm.com](https://git-scm.com) |
| Browser does not open for login | Run `az login` manually first, then re-run the script |
| Script stops with `[ERROR]` | Read the message — it says exactly which step failed and why |

---

## Repository Structure

```
azure-llmops-workshop/
├── README.md                    ← You are here
├── setup.ps1                    ← Run this to provision all resources
├── azure_workshop_setup.md      ← Detailed step-by-step manual instructions
├── create_rg_instructions.md    ← Resource group only (quick reference)
└── terraform/                   ← Terraform alternative (optional)
    ├── main.tf
    ├── variables.tf
    ├── outputs.tf
    ├── providers.tf
    └── terraform.tfvars.example
```
