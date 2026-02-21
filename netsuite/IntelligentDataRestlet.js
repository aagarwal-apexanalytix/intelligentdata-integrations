/**
 * @NApiVersion 2.1
 * @NScriptType Restlet
 * @NModuleScope SameAccount
 *
 * Intelligent Data API RESTlet for NetSuite
 *
 * Provides vendor validation capabilities via the apexanalytix Intelligent Data API
 * (https://api.smartvmapi.com). Deploy as a RESTlet and call from SuiteScript clients,
 * Workflow Actions, or external systems.
 *
 * @description RESTlet that proxies validation requests to the Intelligent Data API.
 *              Supports address, tax ID, bank account, business registration,
 *              prohibited party, and disqualified directors operations.
 */
define(['N/https', 'N/log', 'N/runtime'], function (https, log, runtime) {

    /**
     * Base URL for the Intelligent Data API.
     * @constant {string}
     */
    var API_BASE_URL = 'https://api.smartvmapi.com';

    /**
     * Retrieves the API key from the script's deployment parameter or script parameter.
     * Configure a script parameter with ID 'custscript_id_api_key' (type: Free-Form Text, secret).
     *
     * @returns {string} The Intelligent Data API key.
     * @throws {Error} If the API key parameter is not configured.
     */
    function getApiKey() {
        var script = runtime.getCurrentScript();
        var apiKey = script.getParameter({ name: 'custscript_id_api_key' });
        if (!apiKey) {
            throw new Error(
                'Intelligent Data API key not configured. ' +
                'Set the custscript_id_api_key script parameter.'
            );
        }
        return apiKey;
    }

    /**
     * Makes a POST request to the Intelligent Data API.
     *
     * @param {string} endpoint - The API endpoint path (e.g., '/api/address/validate').
     * @param {Object} payload  - The request body object.
     * @returns {Object} Parsed JSON response from the API.
     * @throws {Error} If the API returns a non-200 status code.
     */
    function callApi(endpoint, payload) {
        var apiKey = getApiKey();
        var url = API_BASE_URL + endpoint;

        log.debug({
            title: 'IntelligentData API Request',
            details: 'POST ' + url + ' | payload: ' + JSON.stringify(payload)
        });

        var response = https.post({
            url: url,
            headers: {
                'Content-Type': 'application/json',
                'apikey': apiKey
            },
            body: JSON.stringify(payload)
        });

        log.debug({
            title: 'IntelligentData API Response',
            details: 'Status: ' + response.code + ' | Body: ' + response.body
        });

        if (response.code !== 200) {
            throw new Error(
                'Intelligent Data API returned HTTP ' + response.code + ': ' + response.body
            );
        }

        return JSON.parse(response.body);
    }

    /**
     * Validates a physical address.
     *
     * @param {Object} params
     * @param {string} params.addressLine1 - Street address line 1 (required).
     * @param {string} params.city         - City (required).
     * @param {string} params.country      - ISO country code (required).
     * @param {string} [params.addressLine2] - Street address line 2.
     * @param {string} [params.state]        - State or province.
     * @param {string} [params.postalCode]   - Postal / ZIP code.
     * @returns {Object} Validation result.
     */
    function validateAddress(params) {
        if (!params.addressLine1 || !params.city || !params.country) {
            throw new Error('addressLine1, city, and country are required for address validation.');
        }
        return callApi('/api/address/validate', {
            addressLine1: params.addressLine1,
            addressLine2: params.addressLine2 || undefined,
            city: params.city,
            state: params.state || undefined,
            postalCode: params.postalCode || undefined,
            country: params.country
        });
    }

    /**
     * Validates a tax identification number.
     *
     * @param {Object} params
     * @param {string} params.taxId   - The tax ID to validate (required).
     * @param {string} params.country - ISO country code (required).
     * @param {string} [params.taxIdType] - Type of tax ID (e.g., 'EIN', 'VAT').
     * @returns {Object} Validation result.
     */
    function validateTaxId(params) {
        if (!params.taxId || !params.country) {
            throw new Error('taxId and country are required for tax ID validation.');
        }
        return callApi('/api/tax/validate', {
            taxId: params.taxId,
            country: params.country,
            taxIdType: params.taxIdType || undefined
        });
    }

    /**
     * Validates a bank account.
     *
     * @param {Object} params
     * @param {string} params.accountNumber - Bank account number (required).
     * @param {string} params.country       - ISO country code (required).
     * @param {string} [params.routingNumber] - Routing / transit number.
     * @param {string} [params.iban]          - International Bank Account Number.
     * @param {string} [params.bankCode]      - Bank code / SWIFT / BIC.
     * @returns {Object} Validation result.
     */
    function validateBankAccount(params) {
        if (!params.accountNumber || !params.country) {
            throw new Error('accountNumber and country are required for bank validation.');
        }
        return callApi('/api/bank/validate', {
            accountNumber: params.accountNumber,
            country: params.country,
            routingNumber: params.routingNumber || undefined,
            iban: params.iban || undefined,
            bankCode: params.bankCode || undefined
        });
    }

    /**
     * Looks up a business registration.
     *
     * @param {Object} params
     * @param {string} params.companyName       - Company name (required).
     * @param {string} params.country           - ISO country code (required).
     * @param {string} [params.registrationNumber] - Business registration number.
     * @param {string} [params.state]              - State or province.
     * @returns {Object} Lookup result.
     */
    function lookupBusiness(params) {
        if (!params.companyName || !params.country) {
            throw new Error('companyName and country are required for business registration lookup.');
        }
        return callApi('/api/businessregistration/lookup', {
            companyName: params.companyName,
            country: params.country,
            registrationNumber: params.registrationNumber || undefined,
            state: params.state || undefined
        });
    }

    /**
     * Screens an entity against prohibited / sanctioned party lists.
     *
     * @param {Object} params
     * @param {string} params.entityName    - Name of the entity to screen (required).
     * @param {string} [params.entityType]  - Type of entity (e.g., 'organization', 'individual').
     * @param {string} [params.country]     - ISO country code.
     * @returns {Object} Screening result.
     */
    function checkSanctions(params) {
        if (!params.entityName) {
            throw new Error('entityName is required for sanctions screening.');
        }
        return callApi('/api/prohibited/lookup', {
            entityName: params.entityName,
            entityType: params.entityType || undefined,
            country: params.country || undefined
        });
    }

    /**
     * Checks for disqualified directors associated with a company.
     *
     * @param {Object} params
     * @param {string} params.companyName          - Company name (required).
     * @param {string} params.country              - ISO country code (required).
     * @param {string} [params.registrationNumber] - Business registration number.
     * @returns {Object} Directors check result.
     */
    function checkDirectors(params) {
        if (!params.companyName || !params.country) {
            throw new Error('companyName and country are required for disqualified directors check.');
        }
        return callApi('/api/disqualifieddirectors/validate', {
            companyName: params.companyName,
            country: params.country,
            registrationNumber: params.registrationNumber || undefined
        });
    }

    /**
     * RESTlet POST handler. Accepts a JSON body with an 'operation' field
     * and a 'params' object, then dispatches to the appropriate function.
     *
     * @param {Object} requestBody - The parsed JSON request body.
     * @param {string} requestBody.operation - One of: validateAddress, validateTaxId,
     *     validateBankAccount, lookupBusiness, checkSanctions, checkDirectors.
     * @param {Object} requestBody.params - Parameters for the chosen operation.
     * @returns {Object} The API response or an error object.
     */
    function post(requestBody) {
        log.audit({
            title: 'IntelligentData RESTlet',
            details: 'Operation: ' + requestBody.operation
        });

        try {
            var operation = requestBody.operation;
            var params = requestBody.params || {};

            switch (operation) {
                case 'validateAddress':
                    return { success: true, result: validateAddress(params) };

                case 'validateTaxId':
                    return { success: true, result: validateTaxId(params) };

                case 'validateBankAccount':
                    return { success: true, result: validateBankAccount(params) };

                case 'lookupBusiness':
                    return { success: true, result: lookupBusiness(params) };

                case 'checkSanctions':
                    return { success: true, result: checkSanctions(params) };

                case 'checkDirectors':
                    return { success: true, result: checkDirectors(params) };

                default:
                    return {
                        success: false,
                        error: 'Unknown operation: ' + operation + '. ' +
                            'Valid operations: validateAddress, validateTaxId, ' +
                            'validateBankAccount, lookupBusiness, checkSanctions, checkDirectors.'
                    };
            }
        } catch (e) {
            log.error({
                title: 'IntelligentData RESTlet Error',
                details: e.message + '\n' + e.stack
            });
            return {
                success: false,
                error: e.message
            };
        }
    }

    return {
        post: post
    };
});
