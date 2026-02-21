# Intelligent Data — Snowflake Integration

External Functions for calling the Intelligent Data API directly from Snowflake SQL queries.

## Setup

1. Open a Snowflake worksheet with `ACCOUNTADMIN` role
2. Edit `external-function.sql` — replace `YOUR_API_KEY` with your actual key
3. Run the SQL script to create the integration, secrets, and functions

## Usage

```sql
-- Validate an address
SELECT intelligentdata_validate_address(
  '1600 Amphitheatre Parkway', 'Mountain View', 'US', NULL, 'CA', '94043'
);

-- Validate tax IDs from a table
SELECT
  vendor_name,
  intelligentdata_validate_tax_id(tax_id, country_code) AS tax_validation
FROM vendors;

-- Screen all vendors for sanctions
SELECT
  vendor_name,
  intelligentdata_check_sanctions(vendor_name, 'organization', country_code):hasMatches::BOOLEAN AS sanctioned
FROM vendors;

-- Batch validate addresses
SELECT
  v.vendor_id,
  v.vendor_name,
  r.value:isValid::BOOLEAN AS is_valid,
  r.value:confidenceScore::FLOAT AS confidence
FROM vendors v,
LATERAL FLATTEN(input => intelligentdata_validate_address(v.address, v.city, v.country)) r;
```

## Available Functions

| Function | Description |
|----------|-------------|
| `intelligentdata_validate_address(...)` | Validate and standardize postal addresses |
| `intelligentdata_validate_tax_id(...)` | Validate tax identification numbers |
| `intelligentdata_validate_bank_account(...)` | Verify bank account details |
| `intelligentdata_lookup_business(...)` | Look up business registration data |
| `intelligentdata_check_sanctions(...)` | Screen against global sanctions lists |
| `intelligentdata_check_directors(...)` | Check for disqualified directors |

## Files

| File | Purpose |
|------|---------|
| `external-function.sql` | Complete SQL setup script with all 6 functions |

## Getting an API Key

1. Sign up at [portal.smartvmapi.com](https://portal.smartvmapi.com/auth/register)
2. Navigate to Dashboard > API Keys
3. Copy your API key (starts with `svm`)
