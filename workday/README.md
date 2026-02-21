# Intelligent Data API - Workday Integration

Validate supplier master data from Workday using the [apexanalytix Intelligent Data API](https://api.smartvmapi.com). This integration uses Workday's Enterprise Interface Builder (EIB) and integration framework to call the API during supplier onboarding and update business processes.

## Getting an API Key

1. Sign up at [portal.smartvmapi.com](https://portal.smartvmapi.com)
2. Navigate to **API Keys** in the portal dashboard
3. Generate a new key and copy it immediately (it is shown only once)
4. Keep your key confidential. Do not commit it to source control.

## Prerequisites

- Workday tenant with **Integration** or **Integration Build** functional area access
- Security group: **Integration Build** and **Integration Process** domain permissions
- Workday Studio (for advanced customization) or EIB access (for UI-based setup)
- Custom objects/fields on the Supplier business object to store validation results

## Architecture Overview

```
Workday Business Process (Supplier Create/Edit)
    |
    v
Integration System: INT_INTELLIGENTDATA_SUPPLIER_VALIDATION
    |
    v
REST Transport --> https://api.smartvmapi.com
    |                   (apikey header)
    v
Document Transformation
    |
    v
Workday Supplier Custom Fields (results written back)
```

## Setup

### 1. Create Custom Fields on the Supplier Object

Before configuring the integration, create custom fields to store validation results. Navigate to **Supplier** > **Custom Fields** and add:

| Field Name | Field ID | Type |
|---|---|---|
| Address Validated | `Address_Validated` | Boolean |
| Address Standardized | `Address_Standardized` | Text (500) |
| Address Confidence Score | `Address_Confidence_Score` | Numeric |
| Tax ID Validated | `Tax_ID_Validated` | Boolean |
| Bank Account Validated | `Bank_Account_Validated` | Boolean |
| Bank Name | `Bank_Name` | Text (200) |
| Registration Found | `Registration_Found` | Boolean |
| Registration Status | `Registration_Status` | Text (100) |
| Sanctions Matched | `Sanctions_Matched` | Boolean |
| Disqualified Directors Found | `Disqualified_Directors_Found` | Boolean |
| ID Address Response | `ID_Address_Response` | Text (5000) |
| ID Tax Response | `ID_Tax_Response` | Text (5000) |
| ID Bank Response | `ID_Bank_Response` | Text (5000) |
| ID Registration Response | `ID_Registration_Response` | Text (5000) |
| ID Sanctions Response | `ID_Sanctions_Response` | Text (5000) |
| ID Directors Response | `ID_Directors_Response` | Text (5000) |

### 2. Create the Integration System

1. Search for **Create Integration System** in the Workday search bar
2. Fill in:
   - **Integration System Name**: `Intelligent Data API - Supplier Validation`
   - **Integration System ID**: `INT_INTELLIGENTDATA_SUPPLIER_VALIDATION`
3. Click **OK**

### 3. Configure Integration Attributes

1. Open the integration system and navigate to **Configure Integration Attributes**
2. Add the following attributes:

| Attribute | Value | Sensitive |
|---|---|---|
| `api_base_url` | `https://api.smartvmapi.com` | No |
| `api_key` | Your API key from the portal | Yes (encrypted) |
| `timeout_seconds` | `30` | No |

### 4. Configure REST Transport

1. In the integration system, go to **Transport** settings
2. Configure:
   - **Protocol**: HTTPS
   - **Host**: `api.smartvmapi.com`
   - **Port**: 443
3. Under **Custom Headers**, add:
   - `apikey`: reference the `api_key` integration attribute
   - `Content-Type`: `application/json`
   - `Accept`: `application/json`

### 5. Define Service Operations

Using `integration-system.xml` as a reference, create service operations for each API endpoint. For each operation:

1. Go to **Service Operations** in the integration system
2. Click **Add**
3. Set the endpoint path, HTTP method (POST), and request/response templates
4. Map response fields to the custom Supplier fields created in Step 1

The six operations are:

| Operation | Endpoint | Purpose |
|---|---|---|
| ValidateAddress | `/api/address/validate` | Standardize and verify physical addresses |
| ValidateTaxId | `/api/tax/validate` | Validate tax identification numbers (EIN, VAT, etc.) |
| ValidateBankAccount | `/api/bank/validate` | Verify bank account details and ownership |
| LookupBusinessRegistration | `/api/businessregistration/lookup` | Look up company registration status |
| CheckProhibitedParties | `/api/prohibited/lookup` | Screen against global sanctions lists |
| CheckDisqualifiedDirectors | `/api/disqualifieddirectors/validate` | Check for disqualified company directors |

### 6. Configure Business Process

Add the integration as a step in your supplier-related business processes:

1. Search for **Edit Business Process Definition** in the Workday search bar
2. Select the relevant process (e.g., **Supplier: Create**, **Supplier: Edit**)
3. Add an **Integration** step:
   - **Integration System**: Intelligent Data API - Supplier Validation
   - **Condition Rule** (optional): only run when specific fields change
4. Set the step order (typically after data entry, before approval)

Example condition rule for running only on address changes:
```
Supplier.Address_Data has changed
OR Supplier.Tax_ID has changed
OR Supplier.Bank_Account has changed
```

## Workday Studio Project

For advanced customization beyond EIB, create a Workday Studio project. The XML template (`integration-system.xml`) can serve as the foundation.

### Studio Project Structure

```
IntelligentDataValidation/
  |-- assembly.xml                      # Project manifest
  |-- integration-system.xml            # Integration system configuration
  |-- mediation/
  |   |-- ValidateSupplier.msl          # Main mediation flow
  |   |-- HandleError.msl              # Error handling sub-flow
  |-- transformations/
  |   |-- SupplierToRequest.xsl        # Workday -> API request mapping
  |   |-- ResponseToSupplier.xsl       # API response -> Workday mapping
  |-- schemas/
      |-- IntelligentDataRequest.xsd   # API request schema
      |-- IntelligentDataResponse.xsd  # API response schema
```

### Example Mediation Flow (ValidateSupplier.msl)

The mediation flow orchestrates the validation steps:

1. **Start**: Triggered by business process
2. **Get Supplier Data**: Retrieve supplier details via Workday Web Services
3. **Transform**: Map Workday supplier data to API request format
4. **Call API**: Execute REST calls to each enabled endpoint
5. **Transform Response**: Map API results back to Workday format
6. **Update Supplier**: Write validation results to custom fields
7. **Evaluate**: If sanctions match found, route to compliance review

### Example XSL Transformation (SupplierToRequest.xsl)

```xml
<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet version="2.0"
    xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
    xmlns:wd="urn:com.workday/bsvc">

  <xsl:output method="text" encoding="UTF-8" />

  <xsl:template match="wd:Supplier">
    <xsl:text>{</xsl:text>
    <xsl:text>"addressLine1": "</xsl:text>
    <xsl:value-of select="wd:Address_Data/wd:Address_Line_1" />
    <xsl:text>",</xsl:text>
    <xsl:text>"city": "</xsl:text>
    <xsl:value-of select="wd:Address_Data/wd:Municipality" />
    <xsl:text>",</xsl:text>
    <xsl:text>"country": "</xsl:text>
    <xsl:value-of select="wd:Address_Data/wd:Country_ISO_Code" />
    <xsl:text>",</xsl:text>
    <xsl:text>"state": "</xsl:text>
    <xsl:value-of select="wd:Address_Data/wd:Region" />
    <xsl:text>",</xsl:text>
    <xsl:text>"postalCode": "</xsl:text>
    <xsl:value-of select="wd:Address_Data/wd:Postal_Code" />
    <xsl:text>"</xsl:text>
    <xsl:text>}</xsl:text>
  </xsl:template>

</xsl:stylesheet>
```

## Error Handling

The integration includes built-in error handling:

- **Retry Policy**: Retries up to 2 times with a 5-second interval on HTTP 429, 500, 502, 503, and 504 responses
- **Continue on Error**: Address, tax, bank, registration, and directors checks continue on failure. Sanctions screening (`CheckProhibitedParties`) stops on error by default since it is a compliance-critical check.
- **Email Notifications**: Failures send an email to the configured integration admin
- **Logging**: All requests and responses are logged (with sensitive fields masked)

View integration logs at: **Monitor** > **Integration** > **View Integration Events**

## Security Considerations

- The API key is stored as an **encrypted integration attribute** in Workday and is never exposed in logs or error messages.
- All communication uses TLS 1.2+ (HTTPS on port 443).
- Configure **Integration Security Policy** to restrict which security groups can run or modify this integration.
- The `MaskSensitiveFields` logging option ensures API keys and bank account numbers are not written to integration logs in cleartext.

## Troubleshooting

- **Integration fails to launch**: Verify the integration system is in **Active** status and the associated business process step is enabled.
- **HTTP 401 from the API**: The API key is invalid or expired. Update the `api_key` integration attribute with a new key from [portal.smartvmapi.com](https://portal.smartvmapi.com).
- **Timeout errors**: Increase the `timeout_seconds` attribute. Default is 30 seconds.
- **Field mapping errors**: Ensure the custom fields on the Supplier object match the field IDs in the document transformation (e.g., `Supplier.Custom.Address_Validated`).
- **Missing data in requests**: Check that the Workday supplier record has the required fields populated. The API requires certain fields per operation (see the endpoint table above).

## Reference

- [Intelligent Data API Documentation](https://portal.smartvmapi.com)
- [Workday Integration System Fundamentals](https://doc.workday.com/admin-guide/en-us/integration/integration-system-fundamentals/)
- [Workday Studio User Guide](https://doc.workday.com/admin-guide/en-us/integration/workday-studio/)
- [Workday EIB Guide](https://doc.workday.com/admin-guide/en-us/integration/enterprise-interface-builder/)
