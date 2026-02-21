# Intelligent Data API - HubSpot Integration

Custom workflow action and API client examples for integrating the **apexanalytix Intelligent Data API** with HubSpot. Enrich and validate contact and company records directly within HubSpot workflows.

**Base URL:** `https://api.smartvmapi.com`
**Authentication:** `apikey` request header

---

## Getting an API Key

1. Visit [portal.smartvmapi.com](https://portal.smartvmapi.com) and sign up for an account.
2. Navigate to **API Keys** in the portal dashboard.
3. Click **Create API Key**, give it a descriptive name (e.g. "HubSpot Production"), and copy the generated key.
4. Store the key securely. You will not be able to view it again after creation.

---

## Prerequisites

- **HubSpot Operations Hub Professional** or Enterprise (required for custom coded workflow actions).
- An Intelligent Data API key (see above).

---

## Setup: Custom Coded Workflow Action

### 1. Add the API Key as a Secret

1. In your HubSpot account, navigate to **Settings > Account Management > Integrations > Private Apps** (or your workflow secrets configuration).
2. For custom coded actions, secrets are configured directly within the code action:
   - When editing the custom code action, click **Secrets** in the sidebar.
   - Add a new secret with key `INTELLIGENTDATA_API_KEY` and paste your API key as the value.

### 2. Create the Workflow

1. Navigate to **Automation > Workflows**.
2. Create a new workflow (Company-based or Contact-based, depending on your use case).
3. Set your enrollment trigger (e.g. "Company is created" or "Contact property is updated").

### 3. Add the Custom Code Action

1. Click the **+** icon to add an action.
2. Select **Custom code** (under "Data ops" or "Operations Hub").
3. Choose **Node.js 18+** as the runtime.
4. Paste the contents of `workflow-action.js` into the code editor.
5. Configure **Secrets**: Add `INTELLIGENTDATA_API_KEY` with your API key.

### 4. Configure Input Properties

Map HubSpot record properties to the action's input fields:

| Input Field | Description | Example HubSpot Property |
|-------------|-------------|--------------------------|
| `action_type` | Which validation to run | Use a static value: `"address"`, `"tax"`, `"bank"`, `"registration"`, `"prohibited"`, or `"directors"` |
| `company_name` | Company name | `company.name` |
| `address_line_1` | Street address | `company.address` |
| `address_line_2` | Address line 2 | `company.address2` |
| `city` | City | `company.city` |
| `state` | State/province | `company.state` |
| `postal_code` | Postal code | `company.zip` |
| `country` | ISO country code | `company.country` |
| `tax_id` | Tax ID number | `company.tax_id` (custom property) |
| `entity_name` | Entity name for screening | `company.name` |

### 5. Configure Output Properties

The action returns these fields for use in subsequent workflow steps:

| Output Field | Type | Description |
|--------------|------|-------------|
| `is_valid` | Boolean | Whether the validation/lookup succeeded |
| `result_json` | String | Full API response as a JSON string |
| `error_message` | String | Error details (empty on success) |

### 6. Add Branching Logic

After the custom code step, add an **If/then branch**:
- **If** `is_valid` equals `true`: proceed with enrichment (copy output to properties, send notification, etc.)
- **Otherwise**: send an alert, create a task, or flag the record for manual review.

---

## Available Endpoints

| Action Type | Endpoint | Required Inputs | Optional Inputs |
|-------------|----------|-----------------|-----------------|
| `address` | POST /api/address/validate | address_line_1, city, country | address_line_2, state, postal_code |
| `tax` | POST /api/tax/validate | tax_id, country | tax_id_type |
| `bank` | POST /api/bank/validate | account_number, country | routing_number, iban, bank_code |
| `registration` | POST /api/businessregistration/lookup | company_name, country | registration_number, state |
| `prohibited` | POST /api/prohibited/lookup | entity_name | entity_type, country |
| `directors` | POST /api/disqualifieddirectors/validate | company_name, country | registration_number |

---

## Example Workflows

### Company Address Validation on Create

Automatically validate every new company's address:

1. **Trigger:** Company is created.
2. **Custom Code Action:** `action_type` = `"address"`, map address fields from the company record.
3. **Branch:** If `is_valid` is true, set a custom property `address_validated = true`. Otherwise, create a task for sales ops to review.

### Prohibited Party Screening on Deal Stage Change

Screen companies when a deal moves to "Contract Sent":

1. **Trigger:** Deal property `dealstage` is changed to "Contract Sent".
2. **Custom Code Action:** `action_type` = `"prohibited"`, `entity_name` = associated company name.
3. **Branch:** If `is_valid` is true and no matches found, proceed. Otherwise, send a Slack notification to compliance and pause the deal.

### Vendor Onboarding Validation Pipeline

Run multiple validations when a company is tagged as a vendor:

1. **Trigger:** Company property `vendor_status` is set to "Pending".
2. **Step 1 - Address:** Custom code with `action_type` = `"address"`.
3. **Step 2 - Tax:** Custom code with `action_type` = `"tax"`.
4. **Step 3 - Registration:** Custom code with `action_type` = `"registration"`.
5. **Step 4 - Prohibited:** Custom code with `action_type` = `"prohibited"`.
6. **Final Branch:** If all steps passed, set `vendor_status` = "Approved". Otherwise set to "Review Required".

---

## Alternative: Private App + HubSpot API Client

For server-side integrations outside of workflows (e.g. a custom app, webhook handler, or middleware), you can use HubSpot's official API client alongside direct calls to the Intelligent Data API.

### Install Dependencies

```bash
npm install @hubspot/api-client axios
```

### Example: Enrich a Company Record

```javascript
const hubspot = require('@hubspot/api-client');
const axios = require('axios');

const hubspotClient = new hubspot.Client({
  accessToken: process.env.HUBSPOT_ACCESS_TOKEN,
});

const INTELLIGENTDATA_API_KEY = process.env.INTELLIGENTDATA_API_KEY;
const BASE_URL = 'https://api.smartvmapi.com';

/**
 * Fetch a HubSpot company, validate its address via the Intelligent Data API,
 * and update the company record with validation results.
 */
async function enrichCompany(companyId) {
  // 1. Fetch company from HubSpot
  const company = await hubspotClient.crm.companies.basicApi.getById(companyId, [
    'name', 'address', 'address2', 'city', 'state', 'zip', 'country',
  ]);

  const props = company.properties;

  // 2. Validate address via Intelligent Data API
  const addressResponse = await axios({
    method: 'POST',
    url: `${BASE_URL}/api/address/validate`,
    headers: {
      'apikey': INTELLIGENTDATA_API_KEY,
      'Content-Type': 'application/json',
    },
    data: {
      addressLine1: props.address,
      addressLine2: props.address2 || '',
      city: props.city,
      state: props.state || '',
      postalCode: props.zip || '',
      country: props.country,
    },
  });

  // 3. Screen against prohibited parties
  const prohibitedResponse = await axios({
    method: 'POST',
    url: `${BASE_URL}/api/prohibited/lookup`,
    headers: {
      'apikey': INTELLIGENTDATA_API_KEY,
      'Content-Type': 'application/json',
    },
    data: {
      entityName: props.name,
      country: props.country,
    },
  });

  // 4. Update the HubSpot company with results
  await hubspotClient.crm.companies.basicApi.update(companyId, {
    properties: {
      address_validated: addressResponse.status === 200 ? 'true' : 'false',
      address_validation_result: JSON.stringify(addressResponse.data),
      sanctions_screened: prohibitedResponse.status === 200 ? 'true' : 'false',
      sanctions_result: JSON.stringify(prohibitedResponse.data),
    },
  });

  console.log(`Company ${companyId} enriched successfully.`);
}

// Usage
enrichCompany('12345678').catch(console.error);
```

### Example: Webhook Handler for Contact Validation

```javascript
const express = require('express');
const axios = require('axios');
const app = express();
app.use(express.json());

const INTELLIGENTDATA_API_KEY = process.env.INTELLIGENTDATA_API_KEY;
const BASE_URL = 'https://api.smartvmapi.com';

/**
 * Webhook endpoint that receives HubSpot workflow webhook actions
 * and validates the associated company's tax ID.
 */
app.post('/webhook/validate-tax', async (req, res) => {
  try {
    const { tax_id, country } = req.body;

    if (!tax_id || !country) {
      return res.status(400).json({ error: 'tax_id and country are required.' });
    }

    const response = await axios({
      method: 'POST',
      url: `${BASE_URL}/api/tax/validate`,
      headers: {
        'apikey': INTELLIGENTDATA_API_KEY,
        'Content-Type': 'application/json',
      },
      data: { taxId: tax_id, country },
    });

    res.json({
      is_valid: response.status === 200,
      data: response.data,
    });
  } catch (err) {
    console.error('Tax validation error:', err.message);
    res.status(500).json({ error: err.message });
  }
});

app.listen(3000, () => console.log('Webhook server listening on port 3000'));
```

---

## Error Handling

The custom workflow action returns structured output on every execution:

| Scenario | `is_valid` | `error_message` |
|----------|-----------|-----------------|
| Successful validation | `true` | `""` (empty) |
| API returned an error | `false` | Error details from the API |
| Missing required inputs | `false` | Description of missing fields |
| Secret not configured | `false` | `"INTELLIGENTDATA_API_KEY secret is not configured."` |
| Network/timeout error | `false` | Exception message |

Check the `error_message` output in your workflow branches to handle failures gracefully.

---

## Rate Limits

The API enforces rate limits based on your subscription tier. If you encounter HTTP 429 responses in your workflow logs:

- Reduce workflow enrollment frequency or add delays between steps.
- Consider batching validations in a scheduled workflow rather than triggering on every record change.
- Upgrade your subscription at [portal.smartvmapi.com](https://portal.smartvmapi.com).
