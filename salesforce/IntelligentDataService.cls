/**
 * IntelligentDataService.cls
 *
 * Apex service class for the apexanalytix Intelligent Data API.
 * Wraps all six endpoints: address validation, tax-ID validation,
 * bank-account validation, business-registration lookup,
 * prohibited-party (sanctions) screening, and disqualified-directors check.
 *
 * Prerequisites:
 *   - Named Credential "IntelligentData" configured (see .namedCredential-meta.xml)
 *   - Remote Site Setting for https://api.smartvmapi.com
 *
 * Usage:
 *   Map<String, Object> result = IntelligentDataService.validateAddress(
 *       '123 Main St', null, 'Springfield', 'IL', '62701', 'US'
 *   );
 */
public with sharing class IntelligentDataService {

    // ── helpers ──────────────────────────────────────────────────────────

    private static final String NAMED_CREDENTIAL = 'callout:IntelligentData';

    /**
     * Executes a POST request against the Intelligent Data API.
     * The apikey header is injected automatically by the Named Credential.
     */
    private static Map<String, Object> post(String path, Map<String, Object> body) {
        HttpRequest req = new HttpRequest();
        req.setEndpoint(NAMED_CREDENTIAL + path);
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setHeader('Accept', 'application/json');
        req.setBody(JSON.serialize(body));
        req.setTimeout(30000);

        Http http = new Http();
        HttpResponse res;
        try {
            res = http.send(req);
        } catch (System.CalloutException e) {
            throw new IntelligentDataException(
                'Callout failed for ' + path + ': ' + e.getMessage(), e
            );
        }

        Integer status = res.getStatusCode();
        if (status < 200 || status >= 300) {
            throw new IntelligentDataException(
                'HTTP ' + status + ' from ' + path + ': ' + res.getBody()
            );
        }

        return (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
    }

    /** Adds a key/value pair to the map only when the value is non-null. */
    private static void putIfNotNull(Map<String, Object> m, String key, String value) {
        if (value != null) {
            m.put(key, value);
        }
    }

    // ── public methods ───────────────────────────────────────────────────

    /**
     * POST /api/address/validate
     *
     * @param addressLine1  Street address line 1 (required)
     * @param addressLine2  Street address line 2 (optional)
     * @param city          City name (required)
     * @param state         State / province (optional)
     * @param postalCode    Postal / ZIP code (optional)
     * @param country       ISO-3166 country code (required)
     * @return Parsed JSON response as a Map
     */
    public static Map<String, Object> validateAddress(
        String addressLine1,
        String addressLine2,
        String city,
        String state,
        String postalCode,
        String country
    ) {
        if (String.isBlank(addressLine1) || String.isBlank(city) || String.isBlank(country)) {
            throw new IntelligentDataException(
                'addressLine1, city, and country are required for address validation.'
            );
        }

        Map<String, Object> body = new Map<String, Object>{
            'addressLine1' => addressLine1,
            'city'         => city,
            'country'      => country
        };
        putIfNotNull(body, 'addressLine2', addressLine2);
        putIfNotNull(body, 'state', state);
        putIfNotNull(body, 'postalCode', postalCode);

        return post('/api/address/validate', body);
    }

    /**
     * POST /api/tax/validate
     *
     * @param taxId     Tax identifier (required)
     * @param country   ISO-3166 country code (required)
     * @param taxIdType Tax-ID type hint (optional)
     * @return Parsed JSON response as a Map
     */
    public static Map<String, Object> validateTaxId(
        String taxId,
        String country,
        String taxIdType
    ) {
        if (String.isBlank(taxId) || String.isBlank(country)) {
            throw new IntelligentDataException(
                'taxId and country are required for tax-ID validation.'
            );
        }

        Map<String, Object> body = new Map<String, Object>{
            'taxId'   => taxId,
            'country' => country
        };
        putIfNotNull(body, 'taxIdType', taxIdType);

        return post('/api/tax/validate', body);
    }

    /**
     * POST /api/bank/validate
     *
     * @param accountNumber Bank account number (required)
     * @param country       ISO-3166 country code (required)
     * @param routingNumber ABA routing number (optional)
     * @param iban          IBAN (optional)
     * @param bankCode      Bank/SWIFT code (optional)
     * @return Parsed JSON response as a Map
     */
    public static Map<String, Object> validateBankAccount(
        String accountNumber,
        String country,
        String routingNumber,
        String iban,
        String bankCode
    ) {
        if (String.isBlank(accountNumber) || String.isBlank(country)) {
            throw new IntelligentDataException(
                'accountNumber and country are required for bank validation.'
            );
        }

        Map<String, Object> body = new Map<String, Object>{
            'accountNumber' => accountNumber,
            'country'       => country
        };
        putIfNotNull(body, 'routingNumber', routingNumber);
        putIfNotNull(body, 'iban', iban);
        putIfNotNull(body, 'bankCode', bankCode);

        return post('/api/bank/validate', body);
    }

    /**
     * POST /api/businessregistration/lookup
     *
     * @param companyName        Company legal name (required)
     * @param country            ISO-3166 country code (required)
     * @param registrationNumber Company registration / incorporation number (optional)
     * @param state              State / province (optional)
     * @return Parsed JSON response as a Map
     */
    public static Map<String, Object> lookupBusiness(
        String companyName,
        String country,
        String registrationNumber,
        String state
    ) {
        if (String.isBlank(companyName) || String.isBlank(country)) {
            throw new IntelligentDataException(
                'companyName and country are required for business lookup.'
            );
        }

        Map<String, Object> body = new Map<String, Object>{
            'companyName' => companyName,
            'country'     => country
        };
        putIfNotNull(body, 'registrationNumber', registrationNumber);
        putIfNotNull(body, 'state', state);

        return post('/api/businessregistration/lookup', body);
    }

    /**
     * POST /api/prohibited/lookup
     *
     * @param entityName Name of the entity to screen (required)
     * @param entityType Entity type filter (optional, e.g. "individual", "organization")
     * @param country    ISO-3166 country code filter (optional)
     * @return Parsed JSON response as a Map
     */
    public static Map<String, Object> checkSanctions(
        String entityName,
        String entityType,
        String country
    ) {
        if (String.isBlank(entityName)) {
            throw new IntelligentDataException(
                'entityName is required for sanctions screening.'
            );
        }

        Map<String, Object> body = new Map<String, Object>{
            'entityName' => entityName
        };
        putIfNotNull(body, 'entityType', entityType);
        putIfNotNull(body, 'country', country);

        return post('/api/prohibited/lookup', body);
    }

    /**
     * POST /api/disqualifieddirectors/validate
     *
     * @param companyName        Company legal name (required)
     * @param country            ISO-3166 country code (required)
     * @param registrationNumber Company registration number (optional)
     * @return Parsed JSON response as a Map
     */
    public static Map<String, Object> checkDirectors(
        String companyName,
        String country,
        String registrationNumber
    ) {
        if (String.isBlank(companyName) || String.isBlank(country)) {
            throw new IntelligentDataException(
                'companyName and country are required for director checks.'
            );
        }

        Map<String, Object> body = new Map<String, Object>{
            'companyName' => companyName,
            'country'     => country
        };
        putIfNotNull(body, 'registrationNumber', registrationNumber);

        return post('/api/disqualifieddirectors/validate', body);
    }

    // ── custom exception ─────────────────────────────────────────────────

    public class IntelligentDataException extends Exception {}
}
