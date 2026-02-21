# frozen_string_literal: true

# Intelligent Data API by apexanalytix -- Workato Custom Connector
# Base URL: https://api.smartvmapi.com
# Auth: apikey header
#
# Operations:
#   1. Address Validation      POST /api/address/validate
#   2. Tax ID Validation       POST /api/tax/validate
#   3. Bank Account Validation POST /api/bank/validate
#   4. Business Registration   POST /api/businessregistration/lookup
#   5. Prohibited Party        POST /api/prohibited/lookup
#   6. Disqualified Directors  POST /api/disqualifieddirectors/validate

{
  title: "Intelligent Data API",

  connection: {
    fields: [
      {
        name: "api_key",
        label: "API Key",
        hint: "Enter your Intelligent Data API key from portal.smartvmapi.com",
        optional: false,
        control_type: "password"
      }
    ],

    base_uri: lambda do
      "https://api.smartvmapi.com"
    end,

    authorization: {
      type: "custom_auth",

      apply: lambda do |connection|
        headers("apikey" => connection["api_key"])
      end
    }
  },

  test: lambda do |_connection|
    post("/api/address/validate")
      .headers("Content-Type" => "application/json")
      .payload(
        addressLine1: "1600 Pennsylvania Avenue NW",
        city: "Washington",
        country: "US"
      )
      .after_error_response(/.*/) do |_code, body, _header, message|
        error("Connection test failed: #{message} - #{body}")
      end
  end,

  object_definitions: {
    # ---- Address Validation ----
    address_validate_input: {
      fields: lambda do
        [
          { name: "addressLine1", label: "Address Line 1", type: "string",
            optional: false, hint: "Primary street address" },
          { name: "addressLine2", label: "Address Line 2", type: "string",
            optional: true, hint: "Secondary address line (suite, unit, etc.)" },
          { name: "city", label: "City", type: "string",
            optional: false },
          { name: "state", label: "State/Province", type: "string",
            optional: true },
          { name: "postalCode", label: "Postal Code", type: "string",
            optional: true },
          { name: "country", label: "Country", type: "string",
            optional: false, hint: "ISO 3166-1 country code (e.g., US, GB, DE)" }
        ]
      end
    },

    address_validate_output: {
      fields: lambda do
        [
          { name: "isValid", label: "Is Valid", type: "boolean" },
          { name: "confidence", label: "Confidence Score", type: "number" },
          { name: "standardizedAddress", label: "Standardized Address", type: "object",
            properties: [
              { name: "addressLine1", type: "string" },
              { name: "addressLine2", type: "string" },
              { name: "city", type: "string" },
              { name: "state", type: "string" },
              { name: "postalCode", type: "string" },
              { name: "country", type: "string" }
            ] },
          { name: "messages", label: "Messages", type: "array", of: "string" }
        ]
      end
    },

    # ---- Tax ID Validation ----
    tax_validate_input: {
      fields: lambda do
        [
          { name: "taxId", label: "Tax ID", type: "string",
            optional: false, hint: "Tax identification number" },
          { name: "country", label: "Country", type: "string",
            optional: false, hint: "ISO 3166-1 country code" },
          { name: "taxIdType", label: "Tax ID Type", type: "string",
            optional: true, hint: "Type of tax ID (e.g., EIN, VAT, GST)" }
        ]
      end
    },

    tax_validate_output: {
      fields: lambda do
        [
          { name: "isValid", label: "Is Valid", type: "boolean" },
          { name: "taxIdDetails", label: "Tax ID Details", type: "object",
            properties: [
              { name: "taxId", type: "string" },
              { name: "taxIdType", type: "string" },
              { name: "country", type: "string" },
              { name: "registeredName", type: "string" }
            ] },
          { name: "messages", label: "Messages", type: "array", of: "string" }
        ]
      end
    },

    # ---- Bank Account Validation ----
    bank_validate_input: {
      fields: lambda do
        [
          { name: "accountNumber", label: "Account Number", type: "string",
            optional: false, hint: "Bank account number" },
          { name: "country", label: "Country", type: "string",
            optional: false, hint: "ISO 3166-1 country code" },
          { name: "routingNumber", label: "Routing Number", type: "string",
            optional: true, hint: "ABA routing transit number (US)" },
          { name: "iban", label: "IBAN", type: "string",
            optional: true, hint: "International Bank Account Number" },
          { name: "bankCode", label: "Bank Code", type: "string",
            optional: true, hint: "Bank identifier code (SWIFT/BIC)" }
        ]
      end
    },

    bank_validate_output: {
      fields: lambda do
        [
          { name: "isValid", label: "Is Valid", type: "boolean" },
          { name: "bankDetails", label: "Bank Details", type: "object",
            properties: [
              { name: "bankName", type: "string" },
              { name: "branchName", type: "string" },
              { name: "country", type: "string" },
              { name: "routingNumber", type: "string" },
              { name: "swift", type: "string" }
            ] },
          { name: "ownershipVerified", label: "Ownership Verified", type: "boolean" },
          { name: "messages", label: "Messages", type: "array", of: "string" }
        ]
      end
    },

    # ---- Business Registration Lookup ----
    business_registration_input: {
      fields: lambda do
        [
          { name: "companyName", label: "Company Name", type: "string",
            optional: false, hint: "Legal company name" },
          { name: "country", label: "Country", type: "string",
            optional: false, hint: "ISO 3166-1 country code" },
          { name: "registrationNumber", label: "Registration Number", type: "string",
            optional: true, hint: "Company registration number" },
          { name: "state", label: "State/Province", type: "string",
            optional: true, hint: "State or province of registration" }
        ]
      end
    },

    business_registration_output: {
      fields: lambda do
        [
          { name: "found", label: "Found", type: "boolean" },
          { name: "registrationDetails", label: "Registration Details", type: "object",
            properties: [
              { name: "companyName", type: "string" },
              { name: "registrationNumber", type: "string" },
              { name: "incorporationDate", type: "date" },
              { name: "registeredAddress", type: "string" },
              { name: "jurisdiction", type: "string" }
            ] },
          { name: "companyStatus", label: "Company Status", type: "string" },
          { name: "messages", label: "Messages", type: "array", of: "string" }
        ]
      end
    },

    # ---- Prohibited Party Screening ----
    prohibited_lookup_input: {
      fields: lambda do
        [
          { name: "entityName", label: "Entity Name", type: "string",
            optional: false, hint: "Name of the entity to screen" },
          { name: "entityType", label: "Entity Type", type: "string",
            optional: true, hint: "Type of entity (individual, organization)" },
          { name: "country", label: "Country", type: "string",
            optional: true, hint: "ISO 3166-1 country code" }
        ]
      end
    },

    prohibited_lookup_output: {
      fields: lambda do
        [
          { name: "isProhibited", label: "Is Prohibited", type: "boolean" },
          { name: "matches", label: "Matches", type: "array", of: "object",
            properties: [
              { name: "listName", type: "string" },
              { name: "matchedName", type: "string" },
              { name: "matchScore", type: "number" },
              { name: "listType", type: "string" }
            ] },
          { name: "screenedLists", label: "Screened Lists", type: "array", of: "string" },
          { name: "messages", label: "Messages", type: "array", of: "string" }
        ]
      end
    },

    # ---- Disqualified Directors Validation ----
    disqualified_directors_input: {
      fields: lambda do
        [
          { name: "companyName", label: "Company Name", type: "string",
            optional: false, hint: "Legal company name" },
          { name: "country", label: "Country", type: "string",
            optional: false, hint: "ISO 3166-1 country code" },
          { name: "registrationNumber", label: "Registration Number", type: "string",
            optional: true, hint: "Company registration number" }
        ]
      end
    },

    disqualified_directors_output: {
      fields: lambda do
        [
          { name: "hasDisqualifiedDirectors", label: "Has Disqualified Directors",
            type: "boolean" },
          { name: "directors", label: "Directors", type: "array", of: "object",
            properties: [
              { name: "name", type: "string" },
              { name: "isDisqualified", type: "boolean" },
              { name: "disqualificationDetails", type: "string" },
              { name: "effectiveDate", type: "date" },
              { name: "expirationDate", type: "date" }
            ] },
          { name: "messages", label: "Messages", type: "array", of: "string" }
        ]
      end
    }
  },

  actions: {
    # ==================================================================
    # Action 1: Address Validation
    # ==================================================================
    validate_address: {
      title: "Validate Address",
      subtitle: "Validate and standardize a postal address",
      description: "Validates a postal address and returns the standardized " \
                   "version with a confidence score.",
      help: "Provide the address fields to validate. The API will return " \
            "a standardized address and a confidence score indicating the " \
            "match quality.",

      input_fields: lambda do |object_definitions|
        object_definitions["address_validate_input"]
      end,

      execute: lambda do |_connection, input|
        payload = {
          addressLine1: input["addressLine1"],
          city: input["city"],
          country: input["country"]
        }
        payload["addressLine2"] = input["addressLine2"] if input["addressLine2"].present?
        payload["state"] = input["state"] if input["state"].present?
        payload["postalCode"] = input["postalCode"] if input["postalCode"].present?

        post("/api/address/validate")
          .headers("Content-Type" => "application/json")
          .payload(payload)
          .after_error_response(/[4-5]\d{2}/) do |code, body, _header, message|
            error("#{code}: #{message} - #{body}")
          end
      end,

      output_fields: lambda do |object_definitions|
        object_definitions["address_validate_output"]
      end,

      sample_output: lambda do
        {
          isValid: true,
          confidence: 95.5,
          standardizedAddress: {
            addressLine1: "1600 Pennsylvania Avenue NW",
            addressLine2: nil,
            city: "Washington",
            state: "DC",
            postalCode: "20500",
            country: "US"
          },
          messages: ["Address validated successfully"]
        }
      end
    },

    # ==================================================================
    # Action 2: Tax ID Validation
    # ==================================================================
    validate_tax_id: {
      title: "Validate Tax ID",
      subtitle: "Validate a tax identification number",
      description: "Validates a tax identification number (EIN, VAT, GST, " \
                   "etc.) against official registries.",
      help: "Provide the tax ID and country code. Optionally specify the " \
            "tax ID type for more precise validation.",

      input_fields: lambda do |object_definitions|
        object_definitions["tax_validate_input"]
      end,

      execute: lambda do |_connection, input|
        payload = {
          taxId: input["taxId"],
          country: input["country"]
        }
        payload["taxIdType"] = input["taxIdType"] if input["taxIdType"].present?

        post("/api/tax/validate")
          .headers("Content-Type" => "application/json")
          .payload(payload)
          .after_error_response(/[4-5]\d{2}/) do |code, body, _header, message|
            error("#{code}: #{message} - #{body}")
          end
      end,

      output_fields: lambda do |object_definitions|
        object_definitions["tax_validate_output"]
      end,

      sample_output: lambda do
        {
          isValid: true,
          taxIdDetails: {
            taxId: "12-3456789",
            taxIdType: "EIN",
            country: "US",
            registeredName: "Acme Corporation"
          },
          messages: ["Tax ID validated successfully"]
        }
      end
    },

    # ==================================================================
    # Action 3: Bank Account Validation
    # ==================================================================
    validate_bank_account: {
      title: "Validate Bank Account",
      subtitle: "Validate a bank account and verify ownership",
      description: "Validates a bank account number against financial " \
                   "institution records and optionally verifies account " \
                   "ownership.",
      help: "Provide the account number and country. For US accounts, " \
            "include the routing number. For international accounts, " \
            "include the IBAN or bank code (SWIFT/BIC).",

      input_fields: lambda do |object_definitions|
        object_definitions["bank_validate_input"]
      end,

      execute: lambda do |_connection, input|
        payload = {
          accountNumber: input["accountNumber"],
          country: input["country"]
        }
        payload["routingNumber"] = input["routingNumber"] if input["routingNumber"].present?
        payload["iban"] = input["iban"] if input["iban"].present?
        payload["bankCode"] = input["bankCode"] if input["bankCode"].present?

        post("/api/bank/validate")
          .headers("Content-Type" => "application/json")
          .payload(payload)
          .after_error_response(/[4-5]\d{2}/) do |code, body, _header, message|
            error("#{code}: #{message} - #{body}")
          end
      end,

      output_fields: lambda do |object_definitions|
        object_definitions["bank_validate_output"]
      end,

      sample_output: lambda do
        {
          isValid: true,
          bankDetails: {
            bankName: "JPMorgan Chase Bank",
            branchName: "Main Branch",
            country: "US",
            routingNumber: "021000021",
            swift: "CHASUS33"
          },
          ownershipVerified: true,
          messages: ["Bank account validated successfully"]
        }
      end
    },

    # ==================================================================
    # Action 4: Business Registration Lookup
    # ==================================================================
    lookup_business_registration: {
      title: "Business Registration Lookup",
      subtitle: "Look up company registration details",
      description: "Looks up a company's registration details including " \
                   "incorporation date, registered address, and current status.",
      help: "Provide the company name and country. Optionally include the " \
            "registration number or state for more precise results.",

      input_fields: lambda do |object_definitions|
        object_definitions["business_registration_input"]
      end,

      execute: lambda do |_connection, input|
        payload = {
          companyName: input["companyName"],
          country: input["country"]
        }
        payload["registrationNumber"] = input["registrationNumber"] if input["registrationNumber"].present?
        payload["state"] = input["state"] if input["state"].present?

        post("/api/businessregistration/lookup")
          .headers("Content-Type" => "application/json")
          .payload(payload)
          .after_error_response(/[4-5]\d{2}/) do |code, body, _header, message|
            error("#{code}: #{message} - #{body}")
          end
      end,

      output_fields: lambda do |object_definitions|
        object_definitions["business_registration_output"]
      end,

      sample_output: lambda do
        {
          found: true,
          registrationDetails: {
            companyName: "Acme Corporation",
            registrationNumber: "C1234567",
            incorporationDate: "2010-03-15",
            registeredAddress: "100 Main Street, Wilmington, DE 19801",
            jurisdiction: "Delaware"
          },
          companyStatus: "Active",
          messages: ["Company registration found"]
        }
      end
    },

    # ==================================================================
    # Action 5: Prohibited Party Screening
    # ==================================================================
    screen_prohibited_party: {
      title: "Prohibited Party Screening",
      subtitle: "Screen an entity against sanctioned party lists",
      description: "Screens an entity (individual or organization) against " \
                   "OFAC, EU, UN, and other prohibited/sanctioned party lists.",
      help: "Provide the entity name to screen. Optionally specify the " \
            "entity type and country for more targeted screening.",

      input_fields: lambda do |object_definitions|
        object_definitions["prohibited_lookup_input"]
      end,

      execute: lambda do |_connection, input|
        payload = {
          entityName: input["entityName"]
        }
        payload["entityType"] = input["entityType"] if input["entityType"].present?
        payload["country"] = input["country"] if input["country"].present?

        post("/api/prohibited/lookup")
          .headers("Content-Type" => "application/json")
          .payload(payload)
          .after_error_response(/[4-5]\d{2}/) do |code, body, _header, message|
            error("#{code}: #{message} - #{body}")
          end
      end,

      output_fields: lambda do |object_definitions|
        object_definitions["prohibited_lookup_output"]
      end,

      sample_output: lambda do
        {
          isProhibited: false,
          matches: [],
          screenedLists: %w[OFAC_SDN OFAC_CONSOLIDATED EU_SANCTIONS UN_SANCTIONS],
          messages: ["No matches found on any screened list"]
        }
      end
    },

    # ==================================================================
    # Action 6: Disqualified Directors Validation
    # ==================================================================
    validate_disqualified_directors: {
      title: "Disqualified Directors Validation",
      subtitle: "Check for disqualified directors at a company",
      description: "Checks whether any directors of the specified company " \
                   "appear on disqualified directors registries.",
      help: "Provide the company name and country. Optionally include the " \
            "registration number for more precise results.",

      input_fields: lambda do |object_definitions|
        object_definitions["disqualified_directors_input"]
      end,

      execute: lambda do |_connection, input|
        payload = {
          companyName: input["companyName"],
          country: input["country"]
        }
        payload["registrationNumber"] = input["registrationNumber"] if input["registrationNumber"].present?

        post("/api/disqualifieddirectors/validate")
          .headers("Content-Type" => "application/json")
          .payload(payload)
          .after_error_response(/[4-5]\d{2}/) do |code, body, _header, message|
            error("#{code}: #{message} - #{body}")
          end
      end,

      output_fields: lambda do |object_definitions|
        object_definitions["disqualified_directors_output"]
      end,

      sample_output: lambda do
        {
          hasDisqualifiedDirectors: false,
          directors: [
            {
              name: "Jane Smith",
              isDisqualified: false,
              disqualificationDetails: nil,
              effectiveDate: nil,
              expirationDate: nil
            }
          ],
          messages: ["No disqualified directors found"]
        }
      end
    }
  }
}
