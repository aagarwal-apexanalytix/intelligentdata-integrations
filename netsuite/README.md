# Intelligent Data API - NetSuite RESTlet

Validate vendor master data from Oracle NetSuite using the [apexanalytix Intelligent Data API](https://api.smartvmapi.com). This SuiteScript 2.1 RESTlet acts as a server-side proxy, making it callable from client scripts, scheduled scripts, workflow actions, or external systems.

## Getting an API Key

1. Sign up at [portal.smartvmapi.com](https://portal.smartvmapi.com)
2. Navigate to **API Keys** in the portal dashboard
3. Generate a new key and copy it immediately (it is shown only once)
4. Keep your key confidential. Do not commit it to source control.

## Prerequisites

- NetSuite account with SuiteScript 2.1 enabled
- Role with permissions: **SuiteScript**, **Web Services**, **Custom Records** (if storing results)
- The `N/https` module must be allowed for external HTTP calls (verify in **Setup > Company > Enable Features > SuiteCloud**)

## Setup

### 1. Create Script Parameter for API Key

Before uploading the script, define a script parameter to hold your API key securely:

- ID: `custscript_id_api_key`
- Type: Free-Form Text
- Description: Intelligent Data API Key

This parameter will be configured during deployment (step 3).

### 2. Upload the Script File

1. Go to **Customization > Scripting > Scripts > New**
2. Click **+** next to the Script File field
3. Upload `IntelligentDataRestlet.js` to the SuiteScripts file cabinet (e.g., `SuiteScripts/IntelligentData/`)
4. Select the uploaded file and click **Create Script Record**
5. Fill in:
   - **Name**: Intelligent Data RESTlet
   - **ID**: `customscript_id_restlet`
   - **Script Type**: RESTlet (auto-detected from the `@NScriptType` annotation)

### 3. Deploy the RESTlet

1. Open the script record and go to the **Deployments** tab
2. Click **New Deployment**
3. Configure:
   - **Title**: Intelligent Data RESTlet
   - **ID**: `customdeploy_id_restlet`
   - **Status**: Released
   - **Execute As Role**: A role with Web Services permission
   - **Audience**: Set to the roles or users that should have access
4. Under **Parameters**, set `custscript_id_api_key` to your Intelligent Data API key
5. Save the deployment and note the **External URL** (you will need this for callers)

The external URL follows this pattern:
```
https://<ACCOUNT_ID>.restlets.api.netsuite.com/app/site/hosting/restlet.nl?script=<SCRIPT_ID>&deploy=<DEPLOY_ID>
```

## Usage

### Request Format

All requests are HTTP POST with a JSON body containing:

```json
{
    "operation": "<operation_name>",
    "params": { ... }
}
```

### Operations

#### validateAddress

```json
{
    "operation": "validateAddress",
    "params": {
        "addressLine1": "100 N Main St",
        "city": "Greensboro",
        "country": "US",
        "state": "NC",
        "postalCode": "27401"
    }
}
```

Required: `addressLine1`, `city`, `country`. Optional: `addressLine2`, `state`, `postalCode`.

#### validateTaxId

```json
{
    "operation": "validateTaxId",
    "params": {
        "taxId": "12-3456789",
        "country": "US",
        "taxIdType": "EIN"
    }
}
```

Required: `taxId`, `country`. Optional: `taxIdType`.

#### validateBankAccount

```json
{
    "operation": "validateBankAccount",
    "params": {
        "accountNumber": "1234567890",
        "country": "US",
        "routingNumber": "021000021"
    }
}
```

Required: `accountNumber`, `country`. Optional: `routingNumber`, `iban`, `bankCode`.

#### lookupBusiness

```json
{
    "operation": "lookupBusiness",
    "params": {
        "companyName": "Acme Corp",
        "country": "US",
        "state": "DE"
    }
}
```

Required: `companyName`, `country`. Optional: `registrationNumber`, `state`.

#### checkSanctions

```json
{
    "operation": "checkSanctions",
    "params": {
        "entityName": "Acme Corp",
        "entityType": "organization",
        "country": "US"
    }
}
```

Required: `entityName`. Optional: `entityType`, `country`.

#### checkDirectors

```json
{
    "operation": "checkDirectors",
    "params": {
        "companyName": "Acme Corp",
        "country": "GB",
        "registrationNumber": "12345678"
    }
}
```

Required: `companyName`, `country`. Optional: `registrationNumber`.

### Response Format

Successful responses:

```json
{
    "success": true,
    "result": { ... }
}
```

Error responses:

```json
{
    "success": false,
    "error": "Error message describing what went wrong."
}
```

### Calling from a SuiteScript Client Script

```javascript
/**
 * @NApiVersion 2.1
 * @NScriptType ClientScript
 */
define(['N/https', 'N/url'], function (https, url) {

    function validateVendorAddress(addressLine1, city, country) {
        var restletUrl = url.resolveScript({
            scriptId: 'customscript_id_restlet',
            deploymentId: 'customdeploy_id_restlet',
            returnExternalUrl: false
        });

        var response = https.post({
            url: restletUrl,
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({
                operation: 'validateAddress',
                params: {
                    addressLine1: addressLine1,
                    city: city,
                    country: country
                }
            })
        });

        return JSON.parse(response.body);
    }

    function pageInit(context) {
        // Example: validate on page load
        var record = context.currentRecord;
        var result = validateVendorAddress(
            record.getValue('addr1'),
            record.getValue('city'),
            record.getValue('country')
        );
        console.log('Address validation:', result);
    }

    return { pageInit: pageInit };
});
```

### Calling from a Workflow Action Script

```javascript
/**
 * @NApiVersion 2.1
 * @NScriptType WorkflowActionScript
 */
define(['N/https', 'N/url', 'N/record'], function (https, url, record) {

    function onAction(context) {
        var vendor = context.newRecord;

        var restletUrl = url.resolveScript({
            scriptId: 'customscript_id_restlet',
            deploymentId: 'customdeploy_id_restlet',
            returnExternalUrl: false
        });

        var response = https.post({
            url: restletUrl,
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({
                operation: 'checkSanctions',
                params: {
                    entityName: vendor.getValue('companyname'),
                    entityType: 'organization',
                    country: vendor.getValue('country')
                }
            })
        });

        var result = JSON.parse(response.body);

        // Write result back to a custom field
        record.submitFields({
            type: vendor.type,
            id: vendor.id,
            values: {
                custentity_sanctions_result: JSON.stringify(result)
            }
        });

        return result.success ? 'PASS' : 'FAIL';
    }

    return { onAction: onAction };
});
```

### Calling from an External System

Use NetSuite's Token-Based Authentication (TBA) to call the RESTlet from outside NetSuite:

```bash
curl -X POST \
  "https://<ACCOUNT_ID>.restlets.api.netsuite.com/app/site/hosting/restlet.nl?script=<SCRIPT_ID>&deploy=<DEPLOY_ID>" \
  -H "Content-Type: application/json" \
  -H "Authorization: OAuth realm=\"<ACCOUNT_ID>\", oauth_consumer_key=\"...\", oauth_token=\"...\", oauth_signature_method=\"HMAC-SHA256\", oauth_timestamp=\"...\", oauth_nonce=\"...\", oauth_version=\"1.0\", oauth_signature=\"...\"" \
  -d '{
    "operation": "validateAddress",
    "params": {
        "addressLine1": "100 N Main St",
        "city": "Greensboro",
        "country": "US"
    }
}'
```

## Governance and Limits

- Each `N/https.post` call consumes **10 governance units**
- RESTlets have a governance limit of **5,000 units** per execution (for the RESTlet script type)
- Each call to this RESTlet makes exactly one external HTTP request, so governance usage is predictable
- For bulk validations, consider a Map/Reduce script that processes records in batches

## Troubleshooting

- **SSS_MISSING_REQD_ARGUMENT**: Verify the `custscript_id_api_key` script parameter is set on the deployment.
- **HTTPS_REQUEST_BLOCKED**: Ensure SuiteCloud > Manage Authentication > Token-Based Authentication is enabled and the domain `api.smartvmapi.com` is not blocked.
- **401 Unauthorized from the API**: The API key is invalid or expired. Generate a new key at [portal.smartvmapi.com](https://portal.smartvmapi.com).
- **Script errors in logs**: Check **Customization > Scripting > Script Execution Logs** for detailed error messages and stack traces.

## Reference

- [Intelligent Data API Documentation](https://portal.smartvmapi.com)
- [SuiteScript 2.x RESTlet](https://docs.oracle.com/en/cloud/saas/netsuite/ns-online-help/section_4618456517.html)
- [SuiteScript N/https Module](https://docs.oracle.com/en/cloud/saas/netsuite/ns-online-help/section_4418229131.html)
