/**
 * Intelligent Data API - HubSpot Custom Workflow Action
 *
 * Custom coded action for HubSpot Operations Hub workflows.
 * Validates and enriches contact/company records using the
 * apexanalytix Intelligent Data API.
 *
 * Base URL: https://api.smartvmapi.com
 * Auth:     apikey header
 *
 * Requirements:
 *   - HubSpot Operations Hub Professional or Enterprise
 *   - API key stored as a workflow action secret named "INTELLIGENTDATA_API_KEY"
 *
 * Usage:
 *   Add a "Custom Code" action in your HubSpot workflow, paste this code,
 *   and map the input/output properties as described below.
 */

const axios = require('axios');

const BASE_URL = 'https://api.smartvmapi.com';

/**
 * Make an authenticated POST request to the Intelligent Data API.
 *
 * @param {string} endpoint - API path (e.g. "/api/address/validate").
 * @param {object} payload  - Request body.
 * @param {string} apiKey   - API key for authentication.
 * @returns {Promise<object>} Parsed response data.
 */
async function apiPost(endpoint, payload, apiKey) {
  const response = await axios({
    method: 'POST',
    url: `${BASE_URL}${endpoint}`,
    headers: {
      'apikey': apiKey,
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    },
    data: payload,
    timeout: 30000,
    validateStatus: () => true, // handle all status codes manually
  });

  if (response.status >= 200 && response.status < 300) {
    return { success: true, data: response.data };
  }

  return {
    success: false,
    statusCode: response.status,
    message: typeof response.data === 'string' ? response.data : JSON.stringify(response.data),
  };
}

// -----------------------------------------------------------------------------
// Validation & Lookup Functions
// -----------------------------------------------------------------------------

/**
 * Validate a physical address.
 */
async function validateAddress(apiKey, params) {
  const payload = {
    addressLine1: params.addressLine1,
    city: params.city,
    country: params.country,
  };
  if (params.addressLine2) payload.addressLine2 = params.addressLine2;
  if (params.state) payload.state = params.state;
  if (params.postalCode) payload.postalCode = params.postalCode;

  return apiPost('/api/address/validate', payload, apiKey);
}

/**
 * Validate a tax identification number.
 */
async function validateTax(apiKey, params) {
  const payload = {
    taxId: params.taxId,
    country: params.country,
  };
  if (params.taxIdType) payload.taxIdType = params.taxIdType;

  return apiPost('/api/tax/validate', payload, apiKey);
}

/**
 * Validate a bank account.
 */
async function validateBank(apiKey, params) {
  const payload = {
    accountNumber: params.accountNumber,
    country: params.country,
  };
  if (params.routingNumber) payload.routingNumber = params.routingNumber;
  if (params.iban) payload.iban = params.iban;
  if (params.bankCode) payload.bankCode = params.bankCode;

  return apiPost('/api/bank/validate', payload, apiKey);
}

/**
 * Look up a business registration record.
 */
async function lookupBusinessRegistration(apiKey, params) {
  const payload = {
    companyName: params.companyName,
    country: params.country,
  };
  if (params.registrationNumber) payload.registrationNumber = params.registrationNumber;
  if (params.state) payload.state = params.state;

  return apiPost('/api/businessregistration/lookup', payload, apiKey);
}

/**
 * Screen an entity against prohibited/sanctioned party lists.
 */
async function lookupProhibited(apiKey, params) {
  const payload = {
    entityName: params.entityName,
  };
  if (params.entityType) payload.entityType = params.entityType;
  if (params.country) payload.country = params.country;

  return apiPost('/api/prohibited/lookup', payload, apiKey);
}

/**
 * Check if company directors are disqualified.
 */
async function validateDisqualifiedDirectors(apiKey, params) {
  const payload = {
    companyName: params.companyName,
    country: params.country,
  };
  if (params.registrationNumber) payload.registrationNumber = params.registrationNumber;

  return apiPost('/api/disqualifieddirectors/validate', payload, apiKey);
}

// -----------------------------------------------------------------------------
// HubSpot Workflow Entry Point
// -----------------------------------------------------------------------------

/**
 * Main handler for the HubSpot custom coded workflow action.
 *
 * Input properties (configured in the workflow action):
 *   - action_type:        Which API call to make. One of:
 *                          "address", "tax", "bank", "registration",
 *                          "prohibited", "directors"
 *   - company_name:       Company/entity name
 *   - address_line_1:     Street address
 *   - address_line_2:     Additional address line
 *   - city:               City
 *   - state:              State/province
 *   - postal_code:        ZIP/postal code
 *   - country:            ISO country code (e.g. "US", "GB")
 *   - tax_id:             Tax identification number
 *   - tax_id_type:        Tax ID type (e.g. "EIN", "VAT")
 *   - account_number:     Bank account number
 *   - routing_number:     ABA routing number
 *   - iban:               International bank account number
 *   - bank_code:          Bank/SWIFT/BIC code
 *   - registration_number: Company registration number
 *   - entity_name:        Name for prohibited party screening
 *   - entity_type:        Entity type ("individual" or "organization")
 *
 * Output properties:
 *   - is_valid:           Boolean indicating success
 *   - result_json:        Full API response as JSON string
 *   - error_message:      Error message if the call failed
 *
 * @param {object} event   - HubSpot workflow event.
 * @param {function} callback - Callback function: callback({ outputFields: {} }).
 */
exports.main = async (event, callback) => {
  // Retrieve the API key from secrets
  const apiKey = process.env.INTELLIGENTDATA_API_KEY;

  if (!apiKey) {
    return callback({
      outputFields: {
        is_valid: false,
        result_json: '{}',
        error_message: 'INTELLIGENTDATA_API_KEY secret is not configured.',
      },
    });
  }

  const props = event.inputFields;
  const actionType = (props.action_type || '').toLowerCase().trim();

  let result;

  try {
    switch (actionType) {
      case 'address':
        if (!props.address_line_1 || !props.city || !props.country) {
          throw new Error('address_line_1, city, and country are required for address validation.');
        }
        result = await validateAddress(apiKey, {
          addressLine1: props.address_line_1,
          addressLine2: props.address_line_2 || '',
          city: props.city,
          state: props.state || '',
          postalCode: props.postal_code || '',
          country: props.country,
        });
        break;

      case 'tax':
        if (!props.tax_id || !props.country) {
          throw new Error('tax_id and country are required for tax validation.');
        }
        result = await validateTax(apiKey, {
          taxId: props.tax_id,
          taxIdType: props.tax_id_type || '',
          country: props.country,
        });
        break;

      case 'bank':
        if (!props.account_number || !props.country) {
          throw new Error('account_number and country are required for bank validation.');
        }
        result = await validateBank(apiKey, {
          accountNumber: props.account_number,
          routingNumber: props.routing_number || '',
          iban: props.iban || '',
          bankCode: props.bank_code || '',
          country: props.country,
        });
        break;

      case 'registration':
        if (!props.company_name || !props.country) {
          throw new Error('company_name and country are required for registration lookup.');
        }
        result = await lookupBusinessRegistration(apiKey, {
          companyName: props.company_name,
          registrationNumber: props.registration_number || '',
          state: props.state || '',
          country: props.country,
        });
        break;

      case 'prohibited':
        if (!props.entity_name) {
          throw new Error('entity_name is required for prohibited party screening.');
        }
        result = await lookupProhibited(apiKey, {
          entityName: props.entity_name,
          entityType: props.entity_type || '',
          country: props.country || '',
        });
        break;

      case 'directors':
        if (!props.company_name || !props.country) {
          throw new Error('company_name and country are required for disqualified directors check.');
        }
        result = await validateDisqualifiedDirectors(apiKey, {
          companyName: props.company_name,
          registrationNumber: props.registration_number || '',
          country: props.country,
        });
        break;

      default:
        throw new Error(
          'Invalid action_type "' + actionType + '". ' +
          'Must be one of: address, tax, bank, registration, prohibited, directors.'
        );
    }

    callback({
      outputFields: {
        is_valid: result.success,
        result_json: JSON.stringify(result.data || result),
        error_message: result.success ? '' : (result.message || 'API call failed.'),
      },
    });
  } catch (err) {
    callback({
      outputFields: {
        is_valid: false,
        result_json: '{}',
        error_message: err.message || 'An unexpected error occurred.',
      },
    });
  }
};
