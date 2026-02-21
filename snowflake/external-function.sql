-- =============================================================================
-- Intelligent Data API — Snowflake External Functions
-- =============================================================================
-- Creates an API Integration and External Functions for all 6 validation/
-- enrichment endpoints. Requires ACCOUNTADMIN or CREATE INTEGRATION privilege.
--
-- Prerequisites:
--   1. Get an API key at https://portal.smartvmapi.com
--   2. Replace 'YOUR_API_KEY' below with your actual key
-- =============================================================================

-- Step 1: Create the API Integration
CREATE OR REPLACE API INTEGRATION intelligentdata_api_integration
  API_PROVIDER = aws_api_gateway
  API_AWS_ROLE_ARN = 'arn:aws:iam::role/unused'  -- Not used for generic HTTPS
  API_ALLOWED_PREFIXES = ('https://api.smartvmapi.com/')
  ENABLED = TRUE;

-- Step 2: Create a network rule (Snowflake 2024+)
CREATE OR REPLACE NETWORK RULE intelligentdata_network_rule
  MODE = EGRESS
  TYPE = HOST_PORT
  VALUE_LIST = ('api.smartvmapi.com:443');

-- Step 3: Create a secret for the API key
CREATE OR REPLACE SECRET intelligentdata_api_key
  TYPE = GENERIC_STRING
  SECRET_STRING = 'YOUR_API_KEY';

-- Step 4: Create an external access integration
CREATE OR REPLACE EXTERNAL ACCESS INTEGRATION intelligentdata_access
  ALLOWED_NETWORK_RULES = (intelligentdata_network_rule)
  ALLOWED_AUTHENTICATION_SECRETS = (intelligentdata_api_key)
  ENABLED = TRUE;

-- =============================================================================
-- External Functions (UDFs)
-- =============================================================================

-- Address Validation
CREATE OR REPLACE FUNCTION intelligentdata_validate_address(
  address_line_1 STRING,
  city STRING,
  country STRING,
  address_line_2 STRING DEFAULT NULL,
  state STRING DEFAULT NULL,
  postal_code STRING DEFAULT NULL
)
RETURNS VARIANT
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
EXTERNAL_ACCESS_INTEGRATIONS = (intelligentdata_access)
SECRETS = ('api_key' = intelligentdata_api_key)
HANDLER = 'run'
AS $$
import _snowflake
import json
import urllib.request

def run(address_line_1, city, country, address_line_2=None, state=None, postal_code=None):
    api_key = _snowflake.get_generic_secret_string('api_key')
    body = {"addressLine1": address_line_1, "city": city, "country": country}
    if address_line_2: body["addressLine2"] = address_line_2
    if state: body["state"] = state
    if postal_code: body["postalCode"] = postal_code
    req = urllib.request.Request(
        "https://api.smartvmapi.com/api/address/validate",
        data=json.dumps(body).encode(),
        headers={"apikey": api_key, "Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req) as resp:
        return json.loads(resp.read())
$$;

-- Tax ID Validation
CREATE OR REPLACE FUNCTION intelligentdata_validate_tax_id(
  tax_id STRING,
  country STRING,
  tax_id_type STRING DEFAULT NULL
)
RETURNS VARIANT
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
EXTERNAL_ACCESS_INTEGRATIONS = (intelligentdata_access)
SECRETS = ('api_key' = intelligentdata_api_key)
HANDLER = 'run'
AS $$
import _snowflake
import json
import urllib.request

def run(tax_id, country, tax_id_type=None):
    api_key = _snowflake.get_generic_secret_string('api_key')
    body = {"taxId": tax_id, "country": country}
    if tax_id_type: body["taxIdType"] = tax_id_type
    req = urllib.request.Request(
        "https://api.smartvmapi.com/api/tax/validate",
        data=json.dumps(body).encode(),
        headers={"apikey": api_key, "Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req) as resp:
        return json.loads(resp.read())
$$;

-- Bank Account Validation
CREATE OR REPLACE FUNCTION intelligentdata_validate_bank_account(
  account_number STRING,
  country STRING,
  routing_number STRING DEFAULT NULL,
  iban STRING DEFAULT NULL,
  bank_code STRING DEFAULT NULL
)
RETURNS VARIANT
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
EXTERNAL_ACCESS_INTEGRATIONS = (intelligentdata_access)
SECRETS = ('api_key' = intelligentdata_api_key)
HANDLER = 'run'
AS $$
import _snowflake
import json
import urllib.request

def run(account_number, country, routing_number=None, iban=None, bank_code=None):
    api_key = _snowflake.get_generic_secret_string('api_key')
    body = {"accountNumber": account_number, "country": country}
    if routing_number: body["routingNumber"] = routing_number
    if iban: body["iban"] = iban
    if bank_code: body["bankCode"] = bank_code
    req = urllib.request.Request(
        "https://api.smartvmapi.com/api/bank/validate",
        data=json.dumps(body).encode(),
        headers={"apikey": api_key, "Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req) as resp:
        return json.loads(resp.read())
$$;

-- Business Registration Lookup
CREATE OR REPLACE FUNCTION intelligentdata_lookup_business(
  company_name STRING,
  country STRING,
  registration_number STRING DEFAULT NULL,
  state STRING DEFAULT NULL
)
RETURNS VARIANT
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
EXTERNAL_ACCESS_INTEGRATIONS = (intelligentdata_access)
SECRETS = ('api_key' = intelligentdata_api_key)
HANDLER = 'run'
AS $$
import _snowflake
import json
import urllib.request

def run(company_name, country, registration_number=None, state=None):
    api_key = _snowflake.get_generic_secret_string('api_key')
    body = {"companyName": company_name, "country": country}
    if registration_number: body["registrationNumber"] = registration_number
    if state: body["state"] = state
    req = urllib.request.Request(
        "https://api.smartvmapi.com/api/businessregistration/lookup",
        data=json.dumps(body).encode(),
        headers={"apikey": api_key, "Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req) as resp:
        return json.loads(resp.read())
$$;

-- Sanctions Screening
CREATE OR REPLACE FUNCTION intelligentdata_check_sanctions(
  entity_name STRING,
  entity_type STRING DEFAULT NULL,
  country STRING DEFAULT NULL
)
RETURNS VARIANT
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
EXTERNAL_ACCESS_INTEGRATIONS = (intelligentdata_access)
SECRETS = ('api_key' = intelligentdata_api_key)
HANDLER = 'run'
AS $$
import _snowflake
import json
import urllib.request

def run(entity_name, entity_type=None, country=None):
    api_key = _snowflake.get_generic_secret_string('api_key')
    body = {"entityName": entity_name}
    if entity_type: body["entityType"] = entity_type
    if country: body["country"] = country
    req = urllib.request.Request(
        "https://api.smartvmapi.com/api/prohibited/lookup",
        data=json.dumps(body).encode(),
        headers={"apikey": api_key, "Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req) as resp:
        return json.loads(resp.read())
$$;

-- Disqualified Directors Check
CREATE OR REPLACE FUNCTION intelligentdata_check_directors(
  company_name STRING,
  country STRING,
  registration_number STRING DEFAULT NULL
)
RETURNS VARIANT
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
EXTERNAL_ACCESS_INTEGRATIONS = (intelligentdata_access)
SECRETS = ('api_key' = intelligentdata_api_key)
HANDLER = 'run'
AS $$
import _snowflake
import json
import urllib.request

def run(company_name, country, registration_number=None):
    api_key = _snowflake.get_generic_secret_string('api_key')
    body = {"companyName": company_name, "country": country}
    if registration_number: body["registrationNumber"] = registration_number
    req = urllib.request.Request(
        "https://api.smartvmapi.com/api/disqualifieddirectors/validate",
        data=json.dumps(body).encode(),
        headers={"apikey": api_key, "Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req) as resp:
        return json.loads(resp.read())
$$;

-- =============================================================================
-- Usage Examples
-- =============================================================================

-- Validate a single address
-- SELECT intelligentdata_validate_address('1600 Amphitheatre Parkway', 'Mountain View', 'US', NULL, 'CA', '94043');

-- Validate addresses from a table
-- SELECT
--   vendor_name,
--   intelligentdata_validate_address(address, city, country_code, NULL, state, zip) AS validation
-- FROM vendors
-- LIMIT 100;

-- Screen all vendors for sanctions
-- SELECT
--   vendor_name,
--   intelligentdata_check_sanctions(vendor_name, 'organization', country_code) AS screening
-- FROM vendors;
