# Intelligent Data API - ServiceNow Integration

Server-side Script Include for integrating the **apexanalytix Intelligent Data API** with ServiceNow. Provides vendor validation, tax ID verification, bank account validation, business registration lookups, prohibited party screening, and disqualified directors checks.

**Base URL:** `https://api.smartvmapi.com`
**Authentication:** `apikey` request header

---

## Getting an API Key

1. Visit [portal.smartvmapi.com](https://portal.smartvmapi.com) and sign up for an account.
2. Navigate to **API Keys** in the portal dashboard.
3. Click **Create API Key**, give it a descriptive name (e.g. "ServiceNow Production"), and copy the generated key.
4. Store the key securely. You will not be able to view it again after creation.

---

## Setup

### 1. Create the System Property

Store your API key as a ServiceNow system property so it is not hard-coded in scripts.

1. Navigate to **System Properties > All Properties**.
2. Click **New** and create a property:
   - **Name:** `x_intelligentdata.api_key`
   - **Type:** `string`
   - **Value:** Your Intelligent Data API key.
   - **Description:** API key for the apexanalytix Intelligent Data API.
3. Click **Submit**.

### 2. Register the Script Include

1. Navigate to **System Definition > Script Includes**.
2. Click **New** and configure:
   - **Name:** `IntelligentDataAPI`
   - **API Name:** `global.IntelligentDataAPI` (or your scoped app namespace)
   - **Client callable:** Check this box if you need GlideAjax access from client scripts.
   - **Accessible from:** All application scopes (or restrict as needed).
   - **Script:** Paste the contents of `IntelligentDataAPI.js`.
3. Click **Submit**.

### 3. (Optional) Create a REST Message

If you prefer to use ServiceNow's REST Message configuration for endpoint management:

1. Navigate to **System Web Services > Outbound > REST Message**.
2. Click **New**:
   - **Name:** `IntelligentDataAPI`
   - **Endpoint:** `https://api.smartvmapi.com`
3. Under **HTTP Request Headers**, add:
   - `apikey` = `${api_key}` (parameterized) or your literal key.
   - `Content-Type` = `application/json`
4. Create HTTP Methods for each endpoint (e.g. `validate_address`, `validate_tax`, etc.) with the appropriate relative paths.

---

## Available Endpoints

| Method | Endpoint | Required Fields | Optional Fields |
|--------|----------|----------------|-----------------|
| `validateAddress` | POST /api/address/validate | addressLine1, city, country | addressLine2, state, postalCode |
| `validateTax` | POST /api/tax/validate | taxId, country | taxIdType |
| `validateBank` | POST /api/bank/validate | accountNumber, country | routingNumber, iban, bankCode |
| `lookupBusinessRegistration` | POST /api/businessregistration/lookup | companyName, country | registrationNumber, state |
| `lookupProhibited` | POST /api/prohibited/lookup | entityName | entityType, country |
| `validateDisqualifiedDirectors` | POST /api/disqualifieddirectors/validate | companyName, country | registrationNumber |

---

## Usage: Business Rule on Vendor Table

Create a Business Rule to automatically validate vendors when records are inserted or updated.

**Configuration:**
- **Name:** Validate Vendor via Intelligent Data API
- **Table:** `core_company` (or your custom vendor table)
- **When:** before insert, before update
- **Filter condition:** `vendor == true`

**Script:**

```javascript
(function executeRule(current, previous) {

    var api = new IntelligentDataAPI();

    // Address Validation
    var addressResult = api.validateAddress({
        addressLine1: current.street.toString(),
        city:         current.city.toString(),
        state:        current.state.toString(),
        postalCode:   current.zip.toString(),
        country:      current.country.toString()
    });

    if (!addressResult.error) {
        current.u_address_validated = true;
        current.u_address_validation_details = JSON.stringify(addressResult);
    } else {
        gs.addInfoMessage('Address validation failed: ' + addressResult.message);
    }

    // Tax ID Validation
    if (current.u_tax_id) {
        var taxResult = api.validateTax({
            taxId:   current.u_tax_id.toString(),
            country: current.country.toString()
        });

        if (!taxResult.error) {
            current.u_tax_validated = true;
        }
    }

    // Prohibited Party Screening (OFAC, etc.)
    var prohibitedResult = api.lookupProhibited({
        entityName: current.name.toString(),
        country:    current.country.toString()
    });

    if (!prohibitedResult.error) {
        current.u_sanctions_screened = true;
        current.u_sanctions_result = JSON.stringify(prohibitedResult);
    }

})(current, previous);
```

---

## Usage: Flow Designer Action

Use the Script Include inside a Flow Designer **Script Step** for no-code/low-code automation.

### Bank Validation Action

1. In Flow Designer, create a new **Action**.
2. Add **Inputs:** `account_number` (string), `routing_number` (string), `country` (string).
3. Add a **Script Step** with the following:

```javascript
(function execute(inputs, outputs) {

    var api = new IntelligentDataAPI();

    var result = api.validateBank({
        accountNumber: inputs.account_number,
        routingNumber: inputs.routing_number,
        country:       inputs.country
    });

    outputs.is_valid   = !result.error;
    outputs.raw_result = JSON.stringify(result);

})(inputs, outputs);
```

4. Add **Outputs:** `is_valid` (boolean), `raw_result` (string).
5. Use this Action in any Flow to validate bank details before approving vendor payments.

### Business Registration Lookup Action

1. Add **Inputs:** `company_name` (string), `country` (string), `registration_number` (string, optional).
2. Script Step:

```javascript
(function execute(inputs, outputs) {

    var api = new IntelligentDataAPI();

    var params = {
        companyName: inputs.company_name,
        country:     inputs.country
    };
    if (inputs.registration_number) {
        params.registrationNumber = inputs.registration_number;
    }

    var result = api.lookupBusinessRegistration(params);

    outputs.found   = !result.error;
    outputs.details = JSON.stringify(result);

})(inputs, outputs);
```

---

## Usage: Client Script (GlideAjax)

Call the API from a client-side form script. Requires the Script Include to have **Client callable** enabled.

```javascript
// On an address form field change, validate the address in real time
var ga = new GlideAjax('IntelligentDataAPI');
ga.addParam('sysparm_name', 'ajaxValidateAddress');
ga.addParam('sysparm_params', JSON.stringify({
    addressLine1: g_form.getValue('street'),
    city:         g_form.getValue('city'),
    state:        g_form.getValue('state'),
    postalCode:   g_form.getValue('zip'),
    country:      g_form.getValue('country')
}));
ga.getXMLAnswer(function(answer) {
    var result = JSON.parse(answer);
    if (!result.error) {
        g_form.showFieldMsg('street', 'Address validated successfully.', 'info');
    } else {
        g_form.showFieldMsg('street', 'Address validation failed.', 'error');
    }
});
```

---

## Error Handling

All methods return an object. On failure the object will contain:

```json
{
    "error": true,
    "statusCode": 400,
    "message": "Detailed error message from the API"
}
```

Errors are also logged server-side via `gs.error()` for troubleshooting in **System Logs > All**.

---

## Rate Limits

The API enforces rate limits based on your subscription tier. If you receive HTTP 429 responses, consider:

- Reducing the frequency of Business Rule triggers (e.g. only on insert, not update).
- Batching validations via scheduled jobs instead of real-time calls.
- Upgrading your subscription at [portal.smartvmapi.com](https://portal.smartvmapi.com).
