-- =============================================================================
-- Intelligent Data API -- Google BigQuery Remote Functions
-- Provider: apexanalytix | https://api.smartvmapi.com
--
-- Architecture:
--   BigQuery --> Cloud Resource Connection --> Cloud Function --> Intelligent Data API
--
-- Prerequisites:
--   1. A Google Cloud project with BigQuery and Cloud Functions enabled
--   2. A BigQuery Cloud Resource connection (see setup steps below)
--   3. A deployed Cloud Function that proxies requests to the Intelligent Data API
--   4. Your Intelligent Data API key stored in Secret Manager
--
-- Setup Steps:
--   a) Create a secret: gcloud secrets create intelligentdata-api-key \
--        --data-file=- <<< "YOUR_API_KEY_HERE"
--   b) Deploy the Cloud Function (see Cloud Function code in comments below)
--   c) Create a BigQuery connection:
--        bq mk --connection --connection_type=CLOUD_RESOURCE \
--          --location=US intelligentdata_connection
--   d) Grant the connection's service account roles/cloudfunctions.invoker
--      on the Cloud Function
--   e) Run the CREATE FUNCTION statements below
--
-- Replace the following placeholders:
--   YOUR_PROJECT       --> your GCP project ID
--   YOUR_DATASET       --> your BigQuery dataset name
--   YOUR_LOCATION      --> BigQuery location (e.g., US)
--   YOUR_CF_URL        --> the deployed Cloud Function's HTTPS trigger URL
-- =============================================================================


-- =============================================================================
-- Cloud Function Source Code (Python 3.12, deploy as HTTP trigger)
-- =============================================================================
--
-- Save the following as main.py in your Cloud Function source:
--
-- """
-- Cloud Function proxy for the Intelligent Data API by apexanalytix.
-- Receives BigQuery Remote Function calls and forwards them to the API.
-- """
--
-- import json
-- import os
-- import requests
-- import functions_framework
-- from google.cloud import secretmanager
--
--
-- # Cache the API key across invocations (Cloud Functions reuse instances)
-- _api_key = None
--
--
-- def get_api_key():
--     global _api_key
--     if _api_key is not None:
--         return _api_key
--     client = secretmanager.SecretManagerServiceClient()
--     project_id = os.environ.get("GCP_PROJECT", os.environ.get("GOOGLE_CLOUD_PROJECT"))
--     secret_name = f"projects/{project_id}/secrets/intelligentdata-api-key/versions/latest"
--     response = client.access_secret_version(name=secret_name)
--     _api_key = response.payload.data.decode("UTF-8").strip()
--     return _api_key
--
--
-- BASE_URL = "https://api.smartvmapi.com"
--
--
-- # Mapping from userDefinedContext "endpoint" to the API path and
-- # the ordered parameter names that BigQuery will pass in each row's call.
-- ENDPOINT_CONFIG = {
--     "validate_address": {
--         "path": "/api/address/validate",
--         "params": ["addressLine1", "city", "country", "addressLine2", "state", "postalCode"],
--     },
--     "validate_tax": {
--         "path": "/api/tax/validate",
--         "params": ["taxId", "country", "taxIdType"],
--     },
--     "validate_bank": {
--         "path": "/api/bank/validate",
--         "params": ["accountNumber", "country", "routingNumber", "iban", "bankCode"],
--     },
--     "lookup_business": {
--         "path": "/api/businessregistration/lookup",
--         "params": ["companyName", "country", "registrationNumber", "state"],
--     },
--     "lookup_prohibited": {
--         "path": "/api/prohibited/lookup",
--         "params": ["entityName", "entityType", "country"],
--     },
--     "validate_directors": {
--         "path": "/api/disqualifieddirectors/validate",
--         "params": ["companyName", "country", "registrationNumber"],
--     },
-- }
--
--
-- @functions_framework.http
-- def handle_request(request):
--     """Entry point for BigQuery Remote Function calls."""
--     try:
--         body = request.get_json(silent=True)
--         if not body:
--             return json.dumps({"errorMessage": "Empty request body"}), 400
--
--         user_context = body.get("userDefinedContext", {})
--         endpoint_key = user_context.get("endpoint")
--
--         if endpoint_key not in ENDPOINT_CONFIG:
--             return json.dumps({
--                 "errorMessage": f"Unknown endpoint: {endpoint_key}"
--             }), 400
--
--         config = ENDPOINT_CONFIG[endpoint_key]
--         api_key = get_api_key()
--         headers = {"apikey": api_key, "Content-Type": "application/json"}
--
--         calls = body.get("calls", [])
--         replies = []
--
--         for call in calls:
--             payload = {}
--             for i, param_name in enumerate(config["params"]):
--                 if i < len(call) and call[i] is not None:
--                     payload[param_name] = call[i]
--
--             try:
--                 resp = requests.post(
--                     f"{BASE_URL}{config['path']}",
--                     headers=headers,
--                     json=payload,
--                     timeout=30,
--                 )
--                 resp.raise_for_status()
--                 replies.append(json.dumps(resp.json()))
--             except requests.exceptions.RequestException as e:
--                 replies.append(json.dumps({"error": str(e)}))
--
--         return json.dumps({"replies": replies}), 200
--
--     except Exception as e:
--         return json.dumps({"errorMessage": str(e)}), 500
--
--
-- requirements.txt:
--   functions-framework==3.*
--   requests>=2.31,<3
--   google-cloud-secret-manager>=2.18,<3
--
-- Deploy command:
--   gcloud functions deploy intelligentdata-proxy \
--     --gen2 \
--     --runtime=python312 \
--     --region=us-central1 \
--     --source=. \
--     --entry-point=handle_request \
--     --trigger-http \
--     --no-allow-unauthenticated \
--     --memory=256Mi \
--     --timeout=120s \
--     --set-env-vars="GCP_PROJECT=YOUR_PROJECT"
--
-- =============================================================================


-- ---------------------------------------------------------------------------
-- Create the BigQuery Cloud Resource connection (run once via bq CLI):
--
--   bq mk --connection \
--     --connection_type=CLOUD_RESOURCE \
--     --location=US \
--     intelligentdata_connection
--
-- Then grant the connection's service account the Cloud Functions Invoker role:
--
--   # Get the service account
--   bq show --connection --format=json US.intelligentdata_connection \
--     | jq -r '.cloudResource.serviceAccountId'
--
--   # Grant invoker role
--   gcloud functions add-invoker-policy-binding intelligentdata-proxy \
--     --region=us-central1 \
--     --member="serviceAccount:SERVICE_ACCOUNT_FROM_ABOVE"
-- ---------------------------------------------------------------------------


-- ---------------------------------------------------------------------------
-- 1. Address Validation
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION `YOUR_PROJECT.YOUR_DATASET.intelligentdata_validate_address`(
    address_line1 STRING,
    city STRING,
    country STRING,
    address_line2 STRING,
    state STRING,
    postal_code STRING
)
RETURNS JSON
REMOTE WITH CONNECTION `YOUR_PROJECT.YOUR_LOCATION.intelligentdata_connection`
OPTIONS (
    endpoint = 'YOUR_CF_URL',
    user_defined_context = [("endpoint", "validate_address")]
);

-- ---------------------------------------------------------------------------
-- 2. Tax ID Validation
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION `YOUR_PROJECT.YOUR_DATASET.intelligentdata_validate_tax`(
    tax_id STRING,
    country STRING,
    tax_id_type STRING
)
RETURNS JSON
REMOTE WITH CONNECTION `YOUR_PROJECT.YOUR_LOCATION.intelligentdata_connection`
OPTIONS (
    endpoint = 'YOUR_CF_URL',
    user_defined_context = [("endpoint", "validate_tax")]
);

-- ---------------------------------------------------------------------------
-- 3. Bank Account Validation
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION `YOUR_PROJECT.YOUR_DATASET.intelligentdata_validate_bank`(
    account_number STRING,
    country STRING,
    routing_number STRING,
    iban STRING,
    bank_code STRING
)
RETURNS JSON
REMOTE WITH CONNECTION `YOUR_PROJECT.YOUR_LOCATION.intelligentdata_connection`
OPTIONS (
    endpoint = 'YOUR_CF_URL',
    user_defined_context = [("endpoint", "validate_bank")]
);

-- ---------------------------------------------------------------------------
-- 4. Business Registration Lookup
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION `YOUR_PROJECT.YOUR_DATASET.intelligentdata_lookup_business`(
    company_name STRING,
    country STRING,
    registration_number STRING,
    state STRING
)
RETURNS JSON
REMOTE WITH CONNECTION `YOUR_PROJECT.YOUR_LOCATION.intelligentdata_connection`
OPTIONS (
    endpoint = 'YOUR_CF_URL',
    user_defined_context = [("endpoint", "lookup_business")]
);

-- ---------------------------------------------------------------------------
-- 5. Prohibited / Sanctions Screening
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION `YOUR_PROJECT.YOUR_DATASET.intelligentdata_lookup_prohibited`(
    entity_name STRING,
    entity_type STRING,
    country STRING
)
RETURNS JSON
REMOTE WITH CONNECTION `YOUR_PROJECT.YOUR_LOCATION.intelligentdata_connection`
OPTIONS (
    endpoint = 'YOUR_CF_URL',
    user_defined_context = [("endpoint", "lookup_prohibited")]
);

-- ---------------------------------------------------------------------------
-- 6. Disqualified Directors Validation
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION `YOUR_PROJECT.YOUR_DATASET.intelligentdata_validate_directors`(
    company_name STRING,
    country STRING,
    registration_number STRING
)
RETURNS JSON
REMOTE WITH CONNECTION `YOUR_PROJECT.YOUR_LOCATION.intelligentdata_connection`
OPTIONS (
    endpoint = 'YOUR_CF_URL',
    user_defined_context = [("endpoint", "validate_directors")]
);


-- =============================================================================
-- Usage Examples
-- =============================================================================

-- Validate addresses from a vendor master table
SELECT
    v.vendor_id,
    v.vendor_name,
    `YOUR_PROJECT.YOUR_DATASET.intelligentdata_validate_address`(
        v.address_line1,
        v.city,
        v.country,
        v.address_line2,
        v.state,
        v.postal_code
    ) AS address_validation
FROM `YOUR_PROJECT.YOUR_DATASET.vendor_master` v
WHERE v.country IS NOT NULL
LIMIT 100;

-- Validate tax IDs for US suppliers
SELECT
    s.supplier_id,
    s.tax_id,
    `YOUR_PROJECT.YOUR_DATASET.intelligentdata_validate_tax`(
        s.tax_id,
        'US',
        NULL
    ) AS tax_validation
FROM `YOUR_PROJECT.YOUR_DATASET.suppliers` s
WHERE s.country = 'US' AND s.tax_id IS NOT NULL
LIMIT 50;

-- Validate bank accounts
SELECT
    p.payee_id,
    p.payee_name,
    `YOUR_PROJECT.YOUR_DATASET.intelligentdata_validate_bank`(
        p.account_number,
        p.country,
        p.routing_number,
        p.iban,
        NULL
    ) AS bank_validation
FROM `YOUR_PROJECT.YOUR_DATASET.payee_accounts` p
LIMIT 50;

-- Look up business registrations
SELECT
    v.vendor_id,
    v.company_name,
    `YOUR_PROJECT.YOUR_DATASET.intelligentdata_lookup_business`(
        v.company_name,
        v.country,
        v.registration_number,
        v.state
    ) AS registration_data
FROM `YOUR_PROJECT.YOUR_DATASET.vendor_master` v
WHERE v.company_name IS NOT NULL
LIMIT 50;

-- Screen vendors against sanctions / prohibited party lists
SELECT
    v.vendor_id,
    v.vendor_name,
    `YOUR_PROJECT.YOUR_DATASET.intelligentdata_lookup_prohibited`(
        v.vendor_name,
        'organization',
        v.country
    ) AS sanctions_result
FROM `YOUR_PROJECT.YOUR_DATASET.vendor_master` v
LIMIT 100;

-- Check for disqualified directors (UK companies)
SELECT
    v.vendor_id,
    v.company_name,
    `YOUR_PROJECT.YOUR_DATASET.intelligentdata_validate_directors`(
        v.company_name,
        v.country,
        v.registration_number
    ) AS directors_check
FROM `YOUR_PROJECT.YOUR_DATASET.vendor_master` v
WHERE v.country = 'GB'
LIMIT 50;

-- Extract specific fields from JSON results
SELECT
    v.vendor_id,
    v.vendor_name,
    JSON_VALUE(addr_result, '$.status') AS validation_status,
    CAST(JSON_VALUE(addr_result, '$.matchScore') AS FLOAT64) AS match_score,
    JSON_VALUE(addr_result, '$.normalizedAddress') AS normalized_address
FROM (
    SELECT
        vendor_id,
        vendor_name,
        `YOUR_PROJECT.YOUR_DATASET.intelligentdata_validate_address`(
            address_line1, city, country, address_line2, state, postal_code
        ) AS addr_result
    FROM `YOUR_PROJECT.YOUR_DATASET.vendor_master`
    WHERE country IS NOT NULL
    LIMIT 50
) v;
