# Intelligent Data API -- Workato Custom Connector

Workato Custom Connector SDK for the **Intelligent Data API** by apexanalytix.

**Base URL:** `https://api.smartvmapi.com`
**Authentication:** API key passed via the `apikey` HTTP header

## Getting an API Key

1. Sign up at [portal.smartvmapi.com](https://portal.smartvmapi.com).
2. Navigate to **API Keys** in the dashboard.
3. Click **Generate Key** and copy the key value.
4. Store the key securely -- you will need it during connector setup.

## Available Actions

| Action | Endpoint | Required Fields |
|---|---|---|
| Validate Address | `POST /api/address/validate` | addressLine1, city, country |
| Validate Tax ID | `POST /api/tax/validate` | taxId, country |
| Validate Bank Account | `POST /api/bank/validate` | accountNumber, country |
| Business Registration Lookup | `POST /api/businessregistration/lookup` | companyName, country |
| Prohibited Party Screening | `POST /api/prohibited/lookup` | entityName |
| Disqualified Directors Validation | `POST /api/disqualifieddirectors/validate` | companyName, country |

## Setup

### Prerequisites

- A Workato workspace (Team or above plan for custom connectors)
- A valid Intelligent Data API key

### 1. Create the Custom Connector

1. Log in to your Workato workspace.
2. Navigate to **Tools > Connector SDK**.
3. Click **Create a new connector**.
4. Name it **Intelligent Data API** and provide a description.
5. Copy the entire contents of `connector.rb` into the **Source code** editor.
6. Click **Save**.

### 2. Configure the Connection

1. In the connector SDK page, click the **Settings** tab.
2. Click **Link your account** or navigate to **App Connections > Create a new connection**.
3. Search for **Intelligent Data API** (your custom connector).
4. Enter your API key in the **API Key** field.
5. Click **Connect**. The connector will run a test address validation to verify connectivity.
6. You should see a green "Connected" status.

### 3. Use in Recipes

Once the connector is set up, you can use it in any Workato recipe:

1. Create a new recipe or open an existing one.
2. Add an action step and search for **Intelligent Data API**.
3. Select the desired action (e.g., **Validate Address**).
4. Map input fields from your trigger or previous steps.
5. Use the output fields (e.g., `isValid`, `confidence`) in subsequent steps.

## Recipe Examples

### Example 1: Validate New Vendor Addresses

**Trigger:** New row in Salesforce `Account` object
**Actions:**
1. **Intelligent Data API > Validate Address** -- Map Salesforce address fields.
2. **IF** condition on `isValid`:
   - **True:** Update Salesforce Account with standardized address.
   - **False:** Send Slack notification to procurement team.

### Example 2: Screen Vendors Against Prohibited Lists

**Trigger:** Scheduled trigger (daily at 6:00 AM)
**Actions:**
1. **Database > Select rows** -- Fetch active vendors from the vendor master.
2. **Repeat for each** vendor:
   a. **Intelligent Data API > Prohibited Party Screening** -- Screen vendor name.
   b. **IF** `isProhibited` is true:
      - Create a record in a compliance review queue.
      - Send email alert to the compliance officer.

### Example 3: New Vendor Onboarding Validation

**Trigger:** New request in ServiceNow
**Actions:**
1. **Intelligent Data API > Validate Address** -- Validate vendor address.
2. **Intelligent Data API > Validate Tax ID** -- Validate vendor tax ID.
3. **Intelligent Data API > Validate Bank Account** -- Validate bank details.
4. **Intelligent Data API > Prohibited Party Screening** -- Screen vendor.
5. **Intelligent Data API > Business Registration Lookup** -- Verify registration.
6. **Intelligent Data API > Disqualified Directors Validation** -- Check directors.
7. Aggregate all results and update the ServiceNow request with validation outcomes.

## Connector Architecture

The connector follows the Workato Custom Connector SDK structure:

```
connector.rb
  |
  +-- connection          # API key field and base_uri
  |     +-- authorization # Custom auth: apikey header
  |
  +-- test                # Connection test via address validation
  |
  +-- object_definitions  # Input/output field schemas for all 6 operations
  |
  +-- actions             # 6 actions, one per API endpoint
        +-- validate_address
        +-- validate_tax_id
        +-- validate_bank_account
        +-- lookup_business_registration
        +-- screen_prohibited_party
        +-- validate_disqualified_directors
```

Each action includes:
- **input_fields:** Required and optional fields for the API request.
- **execute:** HTTP POST call with conditional payload construction.
- **output_fields:** Structured response fields for downstream recipe steps.
- **sample_output:** Example data for recipe design mode.

## Error Handling

The connector uses `after_error_response` to catch HTTP 4xx and 5xx errors. In your recipes:

- Use **Error handling** (Monitor) blocks around Intelligent Data API steps.
- Check `error` variables in the Workato job history for debugging.
- Common errors:
  - **400:** Missing required fields. Check your field mappings.
  - **401:** Invalid API key. Reconnect with a valid key.
  - **429:** Rate limit exceeded. Add a delay step before retrying.
  - **500:** Server error. Use Workato's built-in retry mechanism.

## Testing the Connector

1. In the Connector SDK page, click the **Test** tab.
2. Select an action (e.g., **Validate Address**).
3. Fill in the input fields with test data:
   - addressLine1: `1600 Pennsylvania Avenue NW`
   - city: `Washington`
   - country: `US`
4. Click **Test** to execute the action.
5. Review the output in the **Output** section.

## Support

- **Documentation:** [portal.smartvmapi.com/docs](https://portal.smartvmapi.com/docs)
- **API Status:** [status.smartvmapi.com](https://status.smartvmapi.com)
