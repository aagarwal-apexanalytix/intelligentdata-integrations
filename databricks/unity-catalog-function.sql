-- =============================================================================
-- Intelligent Data API -- Databricks Unity Catalog Functions
-- Provider: apexanalytix | https://api.smartvmapi.com
--
-- Prerequisites:
--   1. Create a Databricks secret scope named "intelligentdata"
--   2. Store your API key: dbutils.secrets.put("intelligentdata", "api_key", "<your-key>")
--   3. Ensure the cluster has network access to https://api.smartvmapi.com
--   4. Replace `catalog.schema` with your target catalog and schema names
--
-- These functions use Python UDFs with the `requests` library (pre-installed
-- in Databricks Runtime 13.0+).
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 1. Address Validation
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION catalog.schema.intelligentdata_validate_address(
    address_line1 STRING,
    city STRING,
    country STRING,
    address_line2 STRING DEFAULT NULL,
    state STRING DEFAULT NULL,
    postal_code STRING DEFAULT NULL
)
RETURNS STRING
LANGUAGE PYTHON
DETERMINISTIC
COMMENT 'Validates a postal address via the Intelligent Data API by apexanalytix.'
AS $$
import requests, json

api_key = spark.conf.get("spark.databricks.secrets.intelligentdata.api_key", None)
if api_key is None:
    try:
        api_key = dbutils.secrets.get(scope="intelligentdata", key="api_key")
    except Exception as e:
        return json.dumps({"error": f"Failed to retrieve API key: {str(e)}"})

payload = {
    "addressLine1": address_line1,
    "city": city,
    "country": country
}
if address_line2 is not None:
    payload["addressLine2"] = address_line2
if state is not None:
    payload["state"] = state
if postal_code is not None:
    payload["postalCode"] = postal_code

try:
    resp = requests.post(
        "https://api.smartvmapi.com/api/address/validate",
        headers={"apikey": api_key, "Content-Type": "application/json"},
        json=payload,
        timeout=30
    )
    resp.raise_for_status()
    return resp.text
except requests.exceptions.RequestException as e:
    return json.dumps({"error": str(e)})
$$;

-- ---------------------------------------------------------------------------
-- 2. Tax ID Validation
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION catalog.schema.intelligentdata_validate_tax(
    tax_id STRING,
    country STRING,
    tax_id_type STRING DEFAULT NULL
)
RETURNS STRING
LANGUAGE PYTHON
DETERMINISTIC
COMMENT 'Validates a tax identifier via the Intelligent Data API by apexanalytix.'
AS $$
import requests, json

api_key = spark.conf.get("spark.databricks.secrets.intelligentdata.api_key", None)
if api_key is None:
    try:
        api_key = dbutils.secrets.get(scope="intelligentdata", key="api_key")
    except Exception as e:
        return json.dumps({"error": f"Failed to retrieve API key: {str(e)}"})

payload = {
    "taxId": tax_id,
    "country": country
}
if tax_id_type is not None:
    payload["taxIdType"] = tax_id_type

try:
    resp = requests.post(
        "https://api.smartvmapi.com/api/tax/validate",
        headers={"apikey": api_key, "Content-Type": "application/json"},
        json=payload,
        timeout=30
    )
    resp.raise_for_status()
    return resp.text
except requests.exceptions.RequestException as e:
    return json.dumps({"error": str(e)})
$$;

-- ---------------------------------------------------------------------------
-- 3. Bank Account Validation
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION catalog.schema.intelligentdata_validate_bank(
    account_number STRING,
    country STRING,
    routing_number STRING DEFAULT NULL,
    iban STRING DEFAULT NULL,
    bank_code STRING DEFAULT NULL
)
RETURNS STRING
LANGUAGE PYTHON
DETERMINISTIC
COMMENT 'Validates bank account details via the Intelligent Data API by apexanalytix.'
AS $$
import requests, json

api_key = spark.conf.get("spark.databricks.secrets.intelligentdata.api_key", None)
if api_key is None:
    try:
        api_key = dbutils.secrets.get(scope="intelligentdata", key="api_key")
    except Exception as e:
        return json.dumps({"error": f"Failed to retrieve API key: {str(e)}"})

payload = {
    "accountNumber": account_number,
    "country": country
}
if routing_number is not None:
    payload["routingNumber"] = routing_number
if iban is not None:
    payload["iban"] = iban
if bank_code is not None:
    payload["bankCode"] = bank_code

try:
    resp = requests.post(
        "https://api.smartvmapi.com/api/bank/validate",
        headers={"apikey": api_key, "Content-Type": "application/json"},
        json=payload,
        timeout=30
    )
    resp.raise_for_status()
    return resp.text
except requests.exceptions.RequestException as e:
    return json.dumps({"error": str(e)})
$$;

-- ---------------------------------------------------------------------------
-- 4. Business Registration Lookup
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION catalog.schema.intelligentdata_lookup_business(
    company_name STRING,
    country STRING,
    registration_number STRING DEFAULT NULL,
    state STRING DEFAULT NULL
)
RETURNS STRING
LANGUAGE PYTHON
DETERMINISTIC
COMMENT 'Looks up business registration data via the Intelligent Data API by apexanalytix.'
AS $$
import requests, json

api_key = spark.conf.get("spark.databricks.secrets.intelligentdata.api_key", None)
if api_key is None:
    try:
        api_key = dbutils.secrets.get(scope="intelligentdata", key="api_key")
    except Exception as e:
        return json.dumps({"error": f"Failed to retrieve API key: {str(e)}"})

payload = {
    "companyName": company_name,
    "country": country
}
if registration_number is not None:
    payload["registrationNumber"] = registration_number
if state is not None:
    payload["state"] = state

try:
    resp = requests.post(
        "https://api.smartvmapi.com/api/businessregistration/lookup",
        headers={"apikey": api_key, "Content-Type": "application/json"},
        json=payload,
        timeout=30
    )
    resp.raise_for_status()
    return resp.text
except requests.exceptions.RequestException as e:
    return json.dumps({"error": str(e)})
$$;

-- ---------------------------------------------------------------------------
-- 5. Prohibited / Sanctions Screening
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION catalog.schema.intelligentdata_lookup_prohibited(
    entity_name STRING,
    entity_type STRING DEFAULT NULL,
    country STRING DEFAULT NULL
)
RETURNS STRING
LANGUAGE PYTHON
DETERMINISTIC
COMMENT 'Screens an entity against sanctions/prohibited lists via the Intelligent Data API by apexanalytix.'
AS $$
import requests, json

api_key = spark.conf.get("spark.databricks.secrets.intelligentdata.api_key", None)
if api_key is None:
    try:
        api_key = dbutils.secrets.get(scope="intelligentdata", key="api_key")
    except Exception as e:
        return json.dumps({"error": f"Failed to retrieve API key: {str(e)}"})

payload = {
    "entityName": entity_name
}
if entity_type is not None:
    payload["entityType"] = entity_type
if country is not None:
    payload["country"] = country

try:
    resp = requests.post(
        "https://api.smartvmapi.com/api/prohibited/lookup",
        headers={"apikey": api_key, "Content-Type": "application/json"},
        json=payload,
        timeout=30
    )
    resp.raise_for_status()
    return resp.text
except requests.exceptions.RequestException as e:
    return json.dumps({"error": str(e)})
$$;

-- ---------------------------------------------------------------------------
-- 6. Disqualified Directors Validation
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION catalog.schema.intelligentdata_validate_directors(
    company_name STRING,
    country STRING,
    registration_number STRING DEFAULT NULL
)
RETURNS STRING
LANGUAGE PYTHON
DETERMINISTIC
COMMENT 'Checks for disqualified directors via the Intelligent Data API by apexanalytix.'
AS $$
import requests, json

api_key = spark.conf.get("spark.databricks.secrets.intelligentdata.api_key", None)
if api_key is None:
    try:
        api_key = dbutils.secrets.get(scope="intelligentdata", key="api_key")
    except Exception as e:
        return json.dumps({"error": f"Failed to retrieve API key: {str(e)}"})

payload = {
    "companyName": company_name,
    "country": country
}
if registration_number is not None:
    payload["registrationNumber"] = registration_number

try:
    resp = requests.post(
        "https://api.smartvmapi.com/api/disqualifieddirectors/validate",
        headers={"apikey": api_key, "Content-Type": "application/json"},
        json=payload,
        timeout=30
    )
    resp.raise_for_status()
    return resp.text
except requests.exceptions.RequestException as e:
    return json.dumps({"error": str(e)})
$$;


-- =============================================================================
-- Usage Examples
-- =============================================================================

-- Validate addresses from a vendor master Delta table
SELECT
    v.vendor_id,
    v.vendor_name,
    catalog.schema.intelligentdata_validate_address(
        v.address_line1,
        v.city,
        v.country,
        v.address_line2,
        v.state,
        v.postal_code
    ) AS address_validation
FROM catalog.schema.vendor_master v
WHERE v.country IS NOT NULL
LIMIT 100;

-- Validate tax IDs for US suppliers
SELECT
    s.supplier_id,
    s.tax_id,
    catalog.schema.intelligentdata_validate_tax(s.tax_id, 'US') AS tax_validation
FROM catalog.schema.suppliers s
WHERE s.country = 'US' AND s.tax_id IS NOT NULL
LIMIT 50;

-- Validate bank accounts with routing numbers
SELECT
    p.payee_id,
    p.payee_name,
    catalog.schema.intelligentdata_validate_bank(
        p.account_number,
        p.country,
        p.routing_number,
        p.iban,
        NULL
    ) AS bank_validation
FROM catalog.schema.payee_accounts p
LIMIT 50;

-- Look up business registrations
SELECT
    v.vendor_id,
    v.company_name,
    catalog.schema.intelligentdata_lookup_business(
        v.company_name,
        v.country,
        v.registration_number,
        v.state
    ) AS registration_data
FROM catalog.schema.vendor_master v
WHERE v.company_name IS NOT NULL
LIMIT 50;

-- Screen vendors against sanctions / prohibited party lists
SELECT
    v.vendor_id,
    v.vendor_name,
    catalog.schema.intelligentdata_lookup_prohibited(
        v.vendor_name,
        'organization',
        v.country
    ) AS sanctions_result
FROM catalog.schema.vendor_master v
LIMIT 100;

-- Check for disqualified directors
SELECT
    v.vendor_id,
    v.company_name,
    catalog.schema.intelligentdata_validate_directors(
        v.company_name,
        v.country,
        v.registration_number
    ) AS directors_check
FROM catalog.schema.vendor_master v
WHERE v.country = 'GB'
LIMIT 50;
