# Intelligent Data — ChatGPT Custom GPT

Create a custom GPT with Actions to validate supplier data directly in ChatGPT.

## Setup

1. Go to [ChatGPT](https://chat.openai.com) and click **Explore GPTs** > **Create a GPT**
2. In the **Configure** tab:
   - **Name**: Intelligent Data Validator
   - **Description**: Validate addresses, tax IDs, bank accounts, and screen for sanctions using the Intelligent Data API
   - **Instructions**: Copy the contents of `gpt-instructions.md`
3. Under **Actions**, click **Create new action**:
   - Click **Import from URL** or paste the contents of `openapi.json`
   - Under **Authentication**, select **API Key**, set header name to `apikey`, and enter your API key
4. **Save** and publish (private or public)

## Files

| File | Purpose |
|------|---------|
| `openapi.json` | OpenAPI 3.1 spec with 6 operations for GPT Actions import |
| `gpt-instructions.md` | System prompt for the custom GPT |

## Getting an API Key

1. Sign up at [portal.smartvmapi.com](https://portal.smartvmapi.com/auth/register)
2. Navigate to Dashboard > API Keys
3. Copy your API key (starts with `svm`)

## Available Actions

- **AddressValidation** — Validate and standardize postal addresses
- **TaxIdValidation** — Validate tax IDs (100+ countries)
- **BankAccountValidation** — Verify bank account details
- **BusinessRegistrationLookup** — Look up company registration data
- **SanctionsScreening** — Screen against OFAC, EU, UN sanctions lists
- **DisqualifiedDirectorsCheck** — Check for disqualified directors
