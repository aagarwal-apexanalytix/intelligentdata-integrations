--------------------------------------------------------------------------------
-- INTELLIGENTDATA_PKG
--
-- Oracle PL/SQL package for calling the apexanalytix Intelligent Data API.
-- Wraps all six endpoints: address validation, tax-ID validation,
-- bank-account validation, business-registration lookup,
-- prohibited-party (sanctions) screening, and disqualified-directors check.
--
-- Prerequisites:
--   1. Oracle Wallet configured for HTTPS (see setup section below)
--   2. ACL granting connect privilege to the executing schema
--   3. API key from https://portal.smartvmapi.com
--------------------------------------------------------------------------------

--------------------------------------------------------------------------------
-- ACL SETUP (run as SYS or a DBA with DBMS_NETWORK_ACL_ADMIN privilege)
--
-- For Oracle 12c+:
--   BEGIN
--     DBMS_NETWORK_ACL_ADMIN.APPEND_HOST_ACE(
--       host       => 'api.smartvmapi.com',
--       lower_port => 443,
--       upper_port => 443,
--       ace        => xs$ace_type(
--                       privilege_list => xs$name_list('connect', 'resolve'),
--                       principal_name => 'YOUR_SCHEMA',
--                       principal_type => xs_acl.ptype_db
--                     )
--     );
--   END;
--   /
--
-- For Oracle 11g:
--   BEGIN
--     DBMS_NETWORK_ACL_ADMIN.CREATE_ACL(
--       acl         => 'intelligentdata_acl.xml',
--       description => 'ACL for Intelligent Data API',
--       principal   => 'YOUR_SCHEMA',
--       is_grant    => TRUE,
--       privilege   => 'connect'
--     );
--     DBMS_NETWORK_ACL_ADMIN.ADD_PRIVILEGE(
--       acl       => 'intelligentdata_acl.xml',
--       principal => 'YOUR_SCHEMA',
--       is_grant  => TRUE,
--       privilege => 'resolve'
--     );
--     DBMS_NETWORK_ACL_ADMIN.ASSIGN_ACL(
--       acl  => 'intelligentdata_acl.xml',
--       host => 'api.smartvmapi.com',
--       lower_port => 443,
--       upper_port => 443
--     );
--     COMMIT;
--   END;
--   /
--
-- WALLET SETUP (for HTTPS / TLS):
--   The Oracle Wallet must contain the CA certificates that sign
--   api.smartvmapi.com. Create or update the wallet:
--
--   $ orapki wallet create -wallet /opt/oracle/wallet -pwd WalletPassword123 -auto_login
--   $ orapki wallet add -wallet /opt/oracle/wallet -trusted_cert -cert /path/to/ca-bundle.crt -pwd WalletPassword123
--
--   Then reference the wallet path in UTL_HTTP.SET_WALLET or pass it
--   to the package constructor (gv_wallet_path / gv_wallet_password).
--------------------------------------------------------------------------------

CREATE OR REPLACE PACKAGE intelligentdata_pkg
AS
    -- Configuration: set these after package creation or via the init procedure
    gv_base_url       VARCHAR2(200) := 'https://api.smartvmapi.com';
    gv_api_key        VARCHAR2(200) := 'YOUR_API_KEY';
    gv_wallet_path    VARCHAR2(500) := 'file:/opt/oracle/wallet';
    gv_wallet_password VARCHAR2(200) := NULL;  -- NULL if auto_login wallet
    gv_timeout        PLS_INTEGER   := 30;     -- seconds

    -- Initialise configuration at runtime
    PROCEDURE init(
        p_api_key         IN VARCHAR2,
        p_base_url        IN VARCHAR2 DEFAULT 'https://api.smartvmapi.com',
        p_wallet_path     IN VARCHAR2 DEFAULT 'file:/opt/oracle/wallet',
        p_wallet_password IN VARCHAR2 DEFAULT NULL,
        p_timeout         IN PLS_INTEGER DEFAULT 30
    );

    -- POST /api/address/validate
    FUNCTION validate_address(
        p_address_line1 IN VARCHAR2,
        p_city          IN VARCHAR2,
        p_country       IN VARCHAR2,
        p_address_line2 IN VARCHAR2 DEFAULT NULL,
        p_state         IN VARCHAR2 DEFAULT NULL,
        p_postal_code   IN VARCHAR2 DEFAULT NULL
    ) RETURN CLOB;

    -- POST /api/tax/validate
    FUNCTION validate_tax_id(
        p_tax_id      IN VARCHAR2,
        p_country     IN VARCHAR2,
        p_tax_id_type IN VARCHAR2 DEFAULT NULL
    ) RETURN CLOB;

    -- POST /api/bank/validate
    FUNCTION validate_bank_account(
        p_account_number IN VARCHAR2,
        p_country        IN VARCHAR2,
        p_routing_number IN VARCHAR2 DEFAULT NULL,
        p_iban           IN VARCHAR2 DEFAULT NULL,
        p_bank_code      IN VARCHAR2 DEFAULT NULL
    ) RETURN CLOB;

    -- POST /api/businessregistration/lookup
    FUNCTION lookup_business(
        p_company_name        IN VARCHAR2,
        p_country             IN VARCHAR2,
        p_registration_number IN VARCHAR2 DEFAULT NULL,
        p_state               IN VARCHAR2 DEFAULT NULL
    ) RETURN CLOB;

    -- POST /api/prohibited/lookup
    FUNCTION check_sanctions(
        p_entity_name IN VARCHAR2,
        p_entity_type IN VARCHAR2 DEFAULT NULL,
        p_country     IN VARCHAR2 DEFAULT NULL
    ) RETURN CLOB;

    -- POST /api/disqualifieddirectors/validate
    FUNCTION check_directors(
        p_company_name        IN VARCHAR2,
        p_country             IN VARCHAR2,
        p_registration_number IN VARCHAR2 DEFAULT NULL
    ) RETURN CLOB;

END intelligentdata_pkg;
/


CREATE OR REPLACE PACKAGE BODY intelligentdata_pkg
AS

    ---------------------------------------------------------------------------
    -- Internal: escape a string value for JSON embedding
    ---------------------------------------------------------------------------
    FUNCTION json_escape(p_value IN VARCHAR2) RETURN VARCHAR2
    IS
        lv_result VARCHAR2(32767);
    BEGIN
        IF p_value IS NULL THEN
            RETURN NULL;
        END IF;
        lv_result := REPLACE(p_value, '\', '\\');
        lv_result := REPLACE(lv_result, '"', '\"');
        lv_result := REPLACE(lv_result, CHR(10), '\n');
        lv_result := REPLACE(lv_result, CHR(13), '\r');
        lv_result := REPLACE(lv_result, CHR(9), '\t');
        RETURN lv_result;
    END json_escape;

    ---------------------------------------------------------------------------
    -- Internal: append a JSON key/value pair (skips NULL values)
    ---------------------------------------------------------------------------
    PROCEDURE json_add(
        p_json  IN OUT NOCOPY VARCHAR2,
        p_sep   IN OUT NOCOPY VARCHAR2,
        p_key   IN VARCHAR2,
        p_value IN VARCHAR2
    )
    IS
    BEGIN
        IF p_value IS NOT NULL THEN
            p_json := p_json || p_sep || '"' || p_key || '":"' || json_escape(p_value) || '"';
            p_sep  := ',';
        END IF;
    END json_add;

    ---------------------------------------------------------------------------
    -- Internal: execute an HTTP POST and return the response body
    ---------------------------------------------------------------------------
    FUNCTION http_post(
        p_path IN VARCHAR2,
        p_body IN VARCHAR2
    ) RETURN CLOB
    IS
        l_req      UTL_HTTP.REQ;
        l_resp     UTL_HTTP.RESP;
        l_body     CLOB;
        l_chunk    VARCHAR2(32767);
        l_status   PLS_INTEGER;
    BEGIN
        -- Configure wallet for TLS
        IF gv_wallet_password IS NOT NULL THEN
            UTL_HTTP.SET_WALLET(gv_wallet_path, gv_wallet_password);
        ELSE
            UTL_HTTP.SET_WALLET(gv_wallet_path);
        END IF;

        -- Set default timeout
        UTL_HTTP.SET_TRANSFER_TIMEOUT(gv_timeout);

        -- Open request
        l_req := UTL_HTTP.BEGIN_REQUEST(
            url          => gv_base_url || p_path,
            method       => 'POST',
            http_version => 'HTTP/1.1'
        );

        -- Set headers
        UTL_HTTP.SET_HEADER(l_req, 'Content-Type',   'application/json');
        UTL_HTTP.SET_HEADER(l_req, 'Accept',         'application/json');
        UTL_HTTP.SET_HEADER(l_req, 'apikey',          gv_api_key);
        UTL_HTTP.SET_HEADER(l_req, 'Content-Length',  LENGTH(p_body));

        -- Write request body
        UTL_HTTP.WRITE_TEXT(l_req, p_body);

        -- Get response
        l_resp := UTL_HTTP.GET_RESPONSE(l_req);
        l_status := l_resp.status_code;

        -- Read response body
        DBMS_LOB.CREATETEMPORARY(l_body, TRUE);
        BEGIN
            LOOP
                UTL_HTTP.READ_TEXT(l_resp, l_chunk, 32767);
                DBMS_LOB.WRITEAPPEND(l_body, LENGTH(l_chunk), l_chunk);
            END LOOP;
        EXCEPTION
            WHEN UTL_HTTP.END_OF_BODY THEN
                NULL;
        END;

        UTL_HTTP.END_RESPONSE(l_resp);

        -- Check for HTTP errors
        IF l_status < 200 OR l_status >= 300 THEN
            RAISE_APPLICATION_ERROR(
                -20001,
                'Intelligent Data API HTTP ' || l_status || ': ' ||
                DBMS_LOB.SUBSTR(l_body, 4000, 1)
            );
        END IF;

        RETURN l_body;

    EXCEPTION
        WHEN UTL_HTTP.TOO_MANY_REQUESTS THEN
            RAISE_APPLICATION_ERROR(-20002, 'Intelligent Data API rate limit exceeded.');
        WHEN UTL_HTTP.REQUEST_FAILED THEN
            RAISE_APPLICATION_ERROR(-20003, 'Intelligent Data API request failed: ' || SQLERRM);
        WHEN OTHERS THEN
            -- Ensure response is closed on unexpected errors
            BEGIN
                UTL_HTTP.END_RESPONSE(l_resp);
            EXCEPTION
                WHEN OTHERS THEN NULL;
            END;
            RAISE;
    END http_post;

    ---------------------------------------------------------------------------
    -- init
    ---------------------------------------------------------------------------
    PROCEDURE init(
        p_api_key         IN VARCHAR2,
        p_base_url        IN VARCHAR2 DEFAULT 'https://api.smartvmapi.com',
        p_wallet_path     IN VARCHAR2 DEFAULT 'file:/opt/oracle/wallet',
        p_wallet_password IN VARCHAR2 DEFAULT NULL,
        p_timeout         IN PLS_INTEGER DEFAULT 30
    )
    IS
    BEGIN
        gv_api_key         := p_api_key;
        gv_base_url        := p_base_url;
        gv_wallet_path     := p_wallet_path;
        gv_wallet_password := p_wallet_password;
        gv_timeout         := p_timeout;
    END init;

    ---------------------------------------------------------------------------
    -- validate_address
    ---------------------------------------------------------------------------
    FUNCTION validate_address(
        p_address_line1 IN VARCHAR2,
        p_city          IN VARCHAR2,
        p_country       IN VARCHAR2,
        p_address_line2 IN VARCHAR2 DEFAULT NULL,
        p_state         IN VARCHAR2 DEFAULT NULL,
        p_postal_code   IN VARCHAR2 DEFAULT NULL
    ) RETURN CLOB
    IS
        lv_json VARCHAR2(32767);
        lv_sep  VARCHAR2(1) := '';
    BEGIN
        IF p_address_line1 IS NULL OR p_city IS NULL OR p_country IS NULL THEN
            RAISE_APPLICATION_ERROR(-20010, 'addressLine1, city, and country are required.');
        END IF;

        lv_json := '{';
        json_add(lv_json, lv_sep, 'addressLine1', p_address_line1);
        json_add(lv_json, lv_sep, 'addressLine2', p_address_line2);
        json_add(lv_json, lv_sep, 'city',         p_city);
        json_add(lv_json, lv_sep, 'state',        p_state);
        json_add(lv_json, lv_sep, 'postalCode',   p_postal_code);
        json_add(lv_json, lv_sep, 'country',      p_country);
        lv_json := lv_json || '}';

        RETURN http_post('/api/address/validate', lv_json);
    END validate_address;

    ---------------------------------------------------------------------------
    -- validate_tax_id
    ---------------------------------------------------------------------------
    FUNCTION validate_tax_id(
        p_tax_id      IN VARCHAR2,
        p_country     IN VARCHAR2,
        p_tax_id_type IN VARCHAR2 DEFAULT NULL
    ) RETURN CLOB
    IS
        lv_json VARCHAR2(32767);
        lv_sep  VARCHAR2(1) := '';
    BEGIN
        IF p_tax_id IS NULL OR p_country IS NULL THEN
            RAISE_APPLICATION_ERROR(-20011, 'taxId and country are required.');
        END IF;

        lv_json := '{';
        json_add(lv_json, lv_sep, 'taxId',     p_tax_id);
        json_add(lv_json, lv_sep, 'country',   p_country);
        json_add(lv_json, lv_sep, 'taxIdType', p_tax_id_type);
        lv_json := lv_json || '}';

        RETURN http_post('/api/tax/validate', lv_json);
    END validate_tax_id;

    ---------------------------------------------------------------------------
    -- validate_bank_account
    ---------------------------------------------------------------------------
    FUNCTION validate_bank_account(
        p_account_number IN VARCHAR2,
        p_country        IN VARCHAR2,
        p_routing_number IN VARCHAR2 DEFAULT NULL,
        p_iban           IN VARCHAR2 DEFAULT NULL,
        p_bank_code      IN VARCHAR2 DEFAULT NULL
    ) RETURN CLOB
    IS
        lv_json VARCHAR2(32767);
        lv_sep  VARCHAR2(1) := '';
    BEGIN
        IF p_account_number IS NULL OR p_country IS NULL THEN
            RAISE_APPLICATION_ERROR(-20012, 'accountNumber and country are required.');
        END IF;

        lv_json := '{';
        json_add(lv_json, lv_sep, 'accountNumber', p_account_number);
        json_add(lv_json, lv_sep, 'country',       p_country);
        json_add(lv_json, lv_sep, 'routingNumber', p_routing_number);
        json_add(lv_json, lv_sep, 'iban',          p_iban);
        json_add(lv_json, lv_sep, 'bankCode',      p_bank_code);
        lv_json := lv_json || '}';

        RETURN http_post('/api/bank/validate', lv_json);
    END validate_bank_account;

    ---------------------------------------------------------------------------
    -- lookup_business
    ---------------------------------------------------------------------------
    FUNCTION lookup_business(
        p_company_name        IN VARCHAR2,
        p_country             IN VARCHAR2,
        p_registration_number IN VARCHAR2 DEFAULT NULL,
        p_state               IN VARCHAR2 DEFAULT NULL
    ) RETURN CLOB
    IS
        lv_json VARCHAR2(32767);
        lv_sep  VARCHAR2(1) := '';
    BEGIN
        IF p_company_name IS NULL OR p_country IS NULL THEN
            RAISE_APPLICATION_ERROR(-20013, 'companyName and country are required.');
        END IF;

        lv_json := '{';
        json_add(lv_json, lv_sep, 'companyName',        p_company_name);
        json_add(lv_json, lv_sep, 'country',            p_country);
        json_add(lv_json, lv_sep, 'registrationNumber', p_registration_number);
        json_add(lv_json, lv_sep, 'state',              p_state);
        lv_json := lv_json || '}';

        RETURN http_post('/api/businessregistration/lookup', lv_json);
    END lookup_business;

    ---------------------------------------------------------------------------
    -- check_sanctions
    ---------------------------------------------------------------------------
    FUNCTION check_sanctions(
        p_entity_name IN VARCHAR2,
        p_entity_type IN VARCHAR2 DEFAULT NULL,
        p_country     IN VARCHAR2 DEFAULT NULL
    ) RETURN CLOB
    IS
        lv_json VARCHAR2(32767);
        lv_sep  VARCHAR2(1) := '';
    BEGIN
        IF p_entity_name IS NULL THEN
            RAISE_APPLICATION_ERROR(-20014, 'entityName is required.');
        END IF;

        lv_json := '{';
        json_add(lv_json, lv_sep, 'entityName', p_entity_name);
        json_add(lv_json, lv_sep, 'entityType', p_entity_type);
        json_add(lv_json, lv_sep, 'country',    p_country);
        lv_json := lv_json || '}';

        RETURN http_post('/api/prohibited/lookup', lv_json);
    END check_sanctions;

    ---------------------------------------------------------------------------
    -- check_directors
    ---------------------------------------------------------------------------
    FUNCTION check_directors(
        p_company_name        IN VARCHAR2,
        p_country             IN VARCHAR2,
        p_registration_number IN VARCHAR2 DEFAULT NULL
    ) RETURN CLOB
    IS
        lv_json VARCHAR2(32767);
        lv_sep  VARCHAR2(1) := '';
    BEGIN
        IF p_company_name IS NULL OR p_country IS NULL THEN
            RAISE_APPLICATION_ERROR(-20015, 'companyName and country are required.');
        END IF;

        lv_json := '{';
        json_add(lv_json, lv_sep, 'companyName',        p_company_name);
        json_add(lv_json, lv_sep, 'country',            p_country);
        json_add(lv_json, lv_sep, 'registrationNumber', p_registration_number);
        lv_json := lv_json || '}';

        RETURN http_post('/api/disqualifieddirectors/validate', lv_json);
    END check_directors;

END intelligentdata_pkg;
/
