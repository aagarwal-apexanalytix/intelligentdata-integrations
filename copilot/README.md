# Intelligent Data — Microsoft Copilot Plugin

Declarative agent and API plugin for Microsoft 365 Copilot and Copilot Studio.

## Setup via Copilot Studio

1. Open [Copilot Studio](https://copilotstudio.microsoft.com)
2. Create a new **Declarative Agent**
3. Upload `declarativeAgent.json`, `ai-plugin.json`, and `openapi.json`
4. Configure authentication:
   - In the plugin vault, add your API key with reference ID `intelligentdata_apikey`
   - The key is sent as the `apikey` header on each request
5. Publish to your organization

## Setup via Teams Toolkit

1. Open your Teams Toolkit project
2. Copy the three JSON files into your project's `appPackage/` directory
3. Reference `declarativeAgent.json` in your Teams app manifest
4. Configure the API key in your environment settings

## Files

| File | Purpose |
|------|---------|
| `declarativeAgent.json` | Declarative agent manifest (v1.2) — agent name, instructions, action references |
| `ai-plugin.json` | API plugin manifest — runtime config, auth, function list |
| `openapi.json` | OpenAPI 3.0.1 spec with 6 operations (Copilot requires 3.0, not 3.1) |

## Available Actions

- **AddressValidation** — Validate and standardize postal addresses
- **TaxIdValidation** — Validate tax IDs (100+ countries)
- **BankAccountValidation** — Verify bank account details
- **BusinessRegistrationLookup** — Look up company registration data
- **SanctionsScreening** — Screen against OFAC, EU, UN sanctions lists
- **DisqualifiedDirectorsCheck** — Check for disqualified directors

## Getting an API Key

1. Sign up at [portal.smartvmapi.com](https://portal.smartvmapi.com/auth/register)
2. Navigate to Dashboard > API Keys
3. Copy your API key (starts with `svm`)
