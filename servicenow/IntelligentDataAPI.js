/**
 * Intelligent Data API - ServiceNow Script Include
 *
 * Server-side integration with the apexanalytix Intelligent Data API.
 * Provides vendor validation, tax ID verification, bank account validation,
 * business registration lookup, prohibited party screening, and
 * disqualified directors checks.
 *
 * Base URL: https://api.smartvmapi.com
 * Auth:     apikey header (stored in sys_properties)
 *
 * Setup:
 *   1. Create system property "x_intelligentdata.api_key" with your API key.
 *   2. Create a REST Message named "IntelligentDataAPI" with the base endpoint.
 *   3. Register this Script Include as "IntelligentDataAPI" (client-callable if needed).
 *
 * @class IntelligentDataAPI
 * @extends AbstractAjaxProcessor
 */
var IntelligentDataAPI = Class.create();
IntelligentDataAPI.prototype = Object.extendsObject(AbstractAjaxProcessor, {

    BASE_URL: 'https://api.smartvmapi.com',
    API_KEY_PROPERTY: 'x_intelligentdata.api_key',

    /**
     * Initialize and retrieve the API key from system properties.
     */
    initialize: function() {
        AbstractAjaxProcessor.prototype.initialize.apply(this, arguments);
        this.apiKey = gs.getProperty(this.API_KEY_PROPERTY, '');
        if (!this.apiKey) {
            gs.error('IntelligentDataAPI: API key not configured. Set system property "' +
                this.API_KEY_PROPERTY + '".');
        }
    },

    // -------------------------------------------------------------------------
    // Core HTTP helper
    // -------------------------------------------------------------------------

    /**
     * Send a POST request to the Intelligent Data API.
     *
     * @param {string} endpoint - API path (e.g. "/api/address/validate").
     * @param {object} payload  - Request body as a JavaScript object.
     * @returns {object} Parsed JSON response or error object.
     */
    _post: function(endpoint, payload) {
        if (!this.apiKey) {
            return { error: true, message: 'API key is not configured.' };
        }

        var rest = new sn_ws.RESTMessageV2();
        rest.setEndpoint(this.BASE_URL + endpoint);
        rest.setHttpMethod('POST');

        // Authentication
        rest.setRequestHeader('apikey', this.apiKey);

        // Content headers
        rest.setRequestHeader('Content-Type', 'application/json');
        rest.setRequestHeader('Accept', 'application/json');

        // Body
        rest.setRequestBody(JSON.stringify(payload));

        // Timeouts (ms)
        rest.setHttpTimeout(30000);

        try {
            var response = rest.execute();
            var statusCode = response.getStatusCode();
            var body = response.getBody();

            if (statusCode >= 200 && statusCode < 300) {
                return JSON.parse(body);
            }

            gs.error('IntelligentDataAPI: HTTP ' + statusCode + ' from ' + endpoint +
                ' - ' + body);
            return {
                error: true,
                statusCode: statusCode,
                message: body
            };
        } catch (ex) {
            gs.error('IntelligentDataAPI: Exception calling ' + endpoint + ' - ' +
                ex.getMessage());
            return {
                error: true,
                message: ex.getMessage()
            };
        }
    },

    // -------------------------------------------------------------------------
    // API Methods
    // -------------------------------------------------------------------------

    /**
     * Validate a physical address.
     *
     * @param {object} params
     * @param {string} params.addressLine1 - Street address (required).
     * @param {string} params.city         - City (required).
     * @param {string} params.country      - ISO country code (required).
     * @param {string} [params.addressLine2] - Additional address line.
     * @param {string} [params.state]        - State or province.
     * @param {string} [params.postalCode]   - ZIP / postal code.
     * @returns {object} Validation result.
     */
    validateAddress: function(params) {
        if (!params.addressLine1 || !params.city || !params.country) {
            gs.error('IntelligentDataAPI.validateAddress: addressLine1, city, and country are required.');
            return { error: true, message: 'addressLine1, city, and country are required.' };
        }

        var payload = {
            addressLine1: params.addressLine1,
            city: params.city,
            country: params.country
        };
        if (params.addressLine2) payload.addressLine2 = params.addressLine2;
        if (params.state) payload.state = params.state;
        if (params.postalCode) payload.postalCode = params.postalCode;

        return this._post('/api/address/validate', payload);
    },

    /**
     * Validate a tax identification number.
     *
     * @param {object} params
     * @param {string} params.taxId    - Tax ID (required).
     * @param {string} params.country  - ISO country code (required).
     * @param {string} [params.taxIdType] - Type of tax ID (e.g. "EIN", "VAT").
     * @returns {object} Validation result.
     */
    validateTax: function(params) {
        if (!params.taxId || !params.country) {
            gs.error('IntelligentDataAPI.validateTax: taxId and country are required.');
            return { error: true, message: 'taxId and country are required.' };
        }

        var payload = {
            taxId: params.taxId,
            country: params.country
        };
        if (params.taxIdType) payload.taxIdType = params.taxIdType;

        return this._post('/api/tax/validate', payload);
    },

    /**
     * Validate a bank account.
     *
     * @param {object} params
     * @param {string} params.accountNumber - Bank account number (required).
     * @param {string} params.country       - ISO country code (required).
     * @param {string} [params.routingNumber] - ABA routing number (US).
     * @param {string} [params.iban]          - IBAN (international).
     * @param {string} [params.bankCode]      - Bank/SWIFT/BIC code.
     * @returns {object} Validation result.
     */
    validateBank: function(params) {
        if (!params.accountNumber || !params.country) {
            gs.error('IntelligentDataAPI.validateBank: accountNumber and country are required.');
            return { error: true, message: 'accountNumber and country are required.' };
        }

        var payload = {
            accountNumber: params.accountNumber,
            country: params.country
        };
        if (params.routingNumber) payload.routingNumber = params.routingNumber;
        if (params.iban) payload.iban = params.iban;
        if (params.bankCode) payload.bankCode = params.bankCode;

        return this._post('/api/bank/validate', payload);
    },

    /**
     * Look up a business registration record.
     *
     * @param {object} params
     * @param {string} params.companyName        - Legal company name (required).
     * @param {string} params.country             - ISO country code (required).
     * @param {string} [params.registrationNumber] - Company registration number.
     * @param {string} [params.state]              - State or province.
     * @returns {object} Lookup result.
     */
    lookupBusinessRegistration: function(params) {
        if (!params.companyName || !params.country) {
            gs.error('IntelligentDataAPI.lookupBusinessRegistration: companyName and country are required.');
            return { error: true, message: 'companyName and country are required.' };
        }

        var payload = {
            companyName: params.companyName,
            country: params.country
        };
        if (params.registrationNumber) payload.registrationNumber = params.registrationNumber;
        if (params.state) payload.state = params.state;

        return this._post('/api/businessregistration/lookup', payload);
    },

    /**
     * Screen an entity against prohibited/sanctioned party lists (OFAC, etc.).
     *
     * @param {object} params
     * @param {string} params.entityName   - Name to screen (required).
     * @param {string} [params.entityType] - Entity type (e.g. "individual", "organization").
     * @param {string} [params.country]    - ISO country code.
     * @returns {object} Screening result.
     */
    lookupProhibited: function(params) {
        if (!params.entityName) {
            gs.error('IntelligentDataAPI.lookupProhibited: entityName is required.');
            return { error: true, message: 'entityName is required.' };
        }

        var payload = {
            entityName: params.entityName
        };
        if (params.entityType) payload.entityType = params.entityType;
        if (params.country) payload.country = params.country;

        return this._post('/api/prohibited/lookup', payload);
    },

    /**
     * Check if company directors are disqualified.
     *
     * @param {object} params
     * @param {string} params.companyName        - Company name (required).
     * @param {string} params.country             - ISO country code (required).
     * @param {string} [params.registrationNumber] - Company registration number.
     * @returns {object} Validation result.
     */
    validateDisqualifiedDirectors: function(params) {
        if (!params.companyName || !params.country) {
            gs.error('IntelligentDataAPI.validateDisqualifiedDirectors: companyName and country are required.');
            return { error: true, message: 'companyName and country are required.' };
        }

        var payload = {
            companyName: params.companyName,
            country: params.country
        };
        if (params.registrationNumber) payload.registrationNumber = params.registrationNumber;

        return this._post('/api/disqualifieddirectors/validate', payload);
    },

    // -------------------------------------------------------------------------
    // AJAX-callable wrappers (for client-side GlideAjax calls)
    // -------------------------------------------------------------------------

    /**
     * AJAX wrapper for validateAddress.
     * Callable from client scripts via GlideAjax.
     */
    ajaxValidateAddress: function() {
        var params = JSON.parse(this.getParameter('sysparm_params'));
        var result = this.validateAddress(params);
        return JSON.stringify(result);
    },

    /**
     * AJAX wrapper for validateTax.
     */
    ajaxValidateTax: function() {
        var params = JSON.parse(this.getParameter('sysparm_params'));
        var result = this.validateTax(params);
        return JSON.stringify(result);
    },

    /**
     * AJAX wrapper for lookupProhibited.
     */
    ajaxLookupProhibited: function() {
        var params = JSON.parse(this.getParameter('sysparm_params'));
        var result = this.lookupProhibited(params);
        return JSON.stringify(result);
    },

    type: 'IntelligentDataAPI'
});

// =============================================================================
// Usage Example: Business Rule on Vendor Table
// =============================================================================
//
// Name:   "Validate Vendor via Intelligent Data API"
// Table:  core_company (or your vendor table)
// When:   before insert, before update
// Filter: current.vendor == true
//
// (function executeRule(current, previous) {
//
//     var api = new IntelligentDataAPI();
//
//     // --- Address Validation ---
//     var addressResult = api.validateAddress({
//         addressLine1: current.street.toString(),
//         city:         current.city.toString(),
//         state:        current.state.toString(),
//         postalCode:   current.zip.toString(),
//         country:      current.country.toString()
//     });
//
//     if (!addressResult.error) {
//         current.u_address_validated = true;
//         current.u_address_validation_details = JSON.stringify(addressResult);
//     } else {
//         gs.addInfoMessage('Address validation failed: ' + addressResult.message);
//     }
//
//     // --- Tax ID Validation ---
//     if (current.u_tax_id) {
//         var taxResult = api.validateTax({
//             taxId:   current.u_tax_id.toString(),
//             country: current.country.toString()
//         });
//
//         if (!taxResult.error) {
//             current.u_tax_validated = true;
//         }
//     }
//
//     // --- Prohibited Party Screening ---
//     var prohibitedResult = api.lookupProhibited({
//         entityName: current.name.toString(),
//         country:    current.country.toString()
//     });
//
//     if (!prohibitedResult.error) {
//         current.u_sanctions_screened = true;
//         current.u_sanctions_result = JSON.stringify(prohibitedResult);
//     }
//
// })(current, previous);
//
// =============================================================================
// Usage Example: Flow Designer - Custom Script Step
// =============================================================================
//
// In Flow Designer, add a "Script Step" action with the following:
//
// (function execute(inputs, outputs) {
//
//     var api = new IntelligentDataAPI();
//
//     // Validate bank account from flow inputs
//     var bankResult = api.validateBank({
//         accountNumber: inputs.account_number,
//         routingNumber: inputs.routing_number,
//         country:       inputs.country
//     });
//
//     outputs.is_valid    = !bankResult.error;
//     outputs.raw_result  = JSON.stringify(bankResult);
//
//     // Business registration lookup
//     var regResult = api.lookupBusinessRegistration({
//         companyName: inputs.company_name,
//         country:     inputs.country
//     });
//
//     outputs.registration_found   = !regResult.error;
//     outputs.registration_details = JSON.stringify(regResult);
//
// })(inputs, outputs);
//
// =============================================================================
// Usage Example: GlideAjax (Client Script)
// =============================================================================
//
// var ga = new GlideAjax('IntelligentDataAPI');
// ga.addParam('sysparm_name', 'ajaxValidateAddress');
// ga.addParam('sysparm_params', JSON.stringify({
//     addressLine1: g_form.getValue('street'),
//     city:         g_form.getValue('city'),
//     state:        g_form.getValue('state'),
//     postalCode:   g_form.getValue('zip'),
//     country:      g_form.getValue('country')
// }));
// ga.getXMLAnswer(function(answer) {
//     var result = JSON.parse(answer);
//     if (!result.error) {
//         g_form.showFieldMsg('street', 'Address validated successfully.', 'info');
//     } else {
//         g_form.showFieldMsg('street', 'Address validation failed.', 'error');
//     }
// });
