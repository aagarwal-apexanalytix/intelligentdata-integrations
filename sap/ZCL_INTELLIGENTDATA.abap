"! <p class="shorttext synchronized">Intelligent Data API Client</p>
"! ABAP class for calling the apexanalytix Intelligent Data API.
"! Wraps all six endpoints: address validation, tax-ID validation,
"! bank-account validation, business-registration lookup,
"! prohibited-party screening, and disqualified-directors check.
"!
"! <p>Requires RFC destination <strong>IntelligentData</strong> of type HTTP
"! pointing to <code>https://api.smartvmapi.com</code>.</p>
CLASS zcl_intelligentdata DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.

    TYPES:
      BEGIN OF ty_name_value,
        name  TYPE string,
        value TYPE string,
      END OF ty_name_value,
      tt_name_value TYPE STANDARD TABLE OF ty_name_value WITH EMPTY KEY.

    "! <p class="shorttext synchronized">Constructor</p>
    "! @parameter iv_destination | RFC destination name (default: IntelligentData)
    "! @parameter iv_apikey      | API key (overrides destination header if supplied)
    METHODS constructor
      IMPORTING
        iv_destination TYPE string DEFAULT 'IntelligentData'
        iv_apikey      TYPE string OPTIONAL.

    "! POST /api/address/validate
    METHODS validate_address
      IMPORTING
        iv_address_line1 TYPE string
        iv_address_line2 TYPE string OPTIONAL
        iv_city          TYPE string
        iv_state         TYPE string OPTIONAL
        iv_postal_code   TYPE string OPTIONAL
        iv_country       TYPE string
      RETURNING
        VALUE(rv_json)   TYPE string
      RAISING
        cx_root.

    "! POST /api/tax/validate
    METHODS validate_tax_id
      IMPORTING
        iv_tax_id      TYPE string
        iv_country     TYPE string
        iv_tax_id_type TYPE string OPTIONAL
      RETURNING
        VALUE(rv_json) TYPE string
      RAISING
        cx_root.

    "! POST /api/bank/validate
    METHODS validate_bank_account
      IMPORTING
        iv_account_number TYPE string
        iv_country        TYPE string
        iv_routing_number TYPE string OPTIONAL
        iv_iban           TYPE string OPTIONAL
        iv_bank_code      TYPE string OPTIONAL
      RETURNING
        VALUE(rv_json)    TYPE string
      RAISING
        cx_root.

    "! POST /api/businessregistration/lookup
    METHODS lookup_business
      IMPORTING
        iv_company_name        TYPE string
        iv_country             TYPE string
        iv_registration_number TYPE string OPTIONAL
        iv_state               TYPE string OPTIONAL
      RETURNING
        VALUE(rv_json)         TYPE string
      RAISING
        cx_root.

    "! POST /api/prohibited/lookup
    METHODS check_sanctions
      IMPORTING
        iv_entity_name TYPE string
        iv_entity_type TYPE string OPTIONAL
        iv_country     TYPE string OPTIONAL
      RETURNING
        VALUE(rv_json) TYPE string
      RAISING
        cx_root.

    "! POST /api/disqualifieddirectors/validate
    METHODS check_directors
      IMPORTING
        iv_company_name        TYPE string
        iv_country             TYPE string
        iv_registration_number TYPE string OPTIONAL
      RETURNING
        VALUE(rv_json)         TYPE string
      RAISING
        cx_root.

  PRIVATE SECTION.

    DATA mv_destination TYPE string.
    DATA mv_apikey      TYPE string.

    "! Generic POST helper
    METHODS post
      IMPORTING
        iv_path        TYPE string
        iv_body        TYPE string
      RETURNING
        VALUE(rv_json) TYPE string
      RAISING
        cx_root.

    "! Build a JSON object from name/value pairs (skips blank values)
    METHODS build_json
      IMPORTING
        it_fields      TYPE tt_name_value
      RETURNING
        VALUE(rv_json) TYPE string.

ENDCLASS.


CLASS zcl_intelligentdata IMPLEMENTATION.

  METHOD constructor.
    mv_destination = iv_destination.
    mv_apikey      = iv_apikey.
  ENDMETHOD.


  METHOD post.
    DATA: lo_client   TYPE REF TO if_http_client,
          lv_status   TYPE i,
          lv_reason   TYPE string.

    " Create HTTP client from RFC destination
    cl_http_client=>create_by_destination(
      EXPORTING
        destination = CONV rfcdest( mv_destination )
      IMPORTING
        client      = lo_client ).

    IF lo_client IS NOT BOUND.
      RAISE EXCEPTION TYPE cx_sy_dyn_call_error
        EXPORTING textid = cx_sy_dyn_call_error=>not_implemented.
    ENDIF.

    " Set URI path
    cl_http_utility=>set_request_uri(
      request = lo_client->request
      uri     = iv_path ).

    " Set HTTP method
    lo_client->request->set_method( if_http_request=>co_request_method_post ).

    " Headers
    lo_client->request->set_header_field(
      name  = 'Content-Type'
      value = 'application/json' ).

    lo_client->request->set_header_field(
      name  = 'Accept'
      value = 'application/json' ).

    " API key header (explicit key overrides destination-level header)
    IF mv_apikey IS NOT INITIAL.
      lo_client->request->set_header_field(
        name  = 'apikey'
        value = mv_apikey ).
    ENDIF.

    " Request body
    lo_client->request->set_cdata( iv_body ).

    " Send
    lo_client->send(
      EXCEPTIONS
        http_communication_failure = 1
        http_invalid_state         = 2
        http_processing_failed     = 3
        OTHERS                     = 4 ).

    IF sy-subrc <> 0.
      lo_client->close( ).
      RAISE EXCEPTION TYPE cx_sy_dyn_call_error
        EXPORTING textid = cx_sy_dyn_call_error=>not_implemented.
    ENDIF.

    " Receive
    lo_client->receive(
      EXCEPTIONS
        http_communication_failure = 1
        http_invalid_state         = 2
        http_processing_failed     = 3
        OTHERS                     = 4 ).

    IF sy-subrc <> 0.
      lo_client->close( ).
      RAISE EXCEPTION TYPE cx_sy_dyn_call_error
        EXPORTING textid = cx_sy_dyn_call_error=>not_implemented.
    ENDIF.

    " Check HTTP status
    lo_client->response->get_status(
      IMPORTING
        code   = lv_status
        reason = lv_reason ).

    rv_json = lo_client->response->get_cdata( ).
    lo_client->close( ).

    IF lv_status < 200 OR lv_status >= 300.
      DATA(lv_msg) = |HTTP { lv_status } { lv_reason }: { rv_json }|.
      RAISE EXCEPTION TYPE cx_sy_dyn_call_error
        EXPORTING textid = cx_sy_dyn_call_error=>not_implemented.
    ENDIF.
  ENDMETHOD.


  METHOD build_json.
    " Builds a flat JSON object from name/value pairs, skipping blank values.
    DATA lv_sep TYPE string.

    rv_json = `{`.
    lv_sep  = ``.

    LOOP AT it_fields INTO DATA(ls_field).
      IF ls_field-value IS NOT INITIAL.
        " Escape double quotes in the value
        DATA(lv_escaped) = replace( val = ls_field-value sub = `"` with = `\"` occ = 0 ).
        rv_json = rv_json && lv_sep && `"` && ls_field-name && `":"` && lv_escaped && `"`.
        lv_sep  = `,`.
      ENDIF.
    ENDLOOP.

    rv_json = rv_json && `}`.
  ENDMETHOD.


  METHOD validate_address.
    DATA(lt_fields) = VALUE tt_name_value(
      ( name = 'addressLine1' value = iv_address_line1 )
      ( name = 'addressLine2' value = iv_address_line2 )
      ( name = 'city'         value = iv_city )
      ( name = 'state'        value = iv_state )
      ( name = 'postalCode'   value = iv_postal_code )
      ( name = 'country'      value = iv_country )
    ).
    rv_json = post( iv_path = '/api/address/validate'
                    iv_body = build_json( lt_fields ) ).
  ENDMETHOD.


  METHOD validate_tax_id.
    DATA(lt_fields) = VALUE tt_name_value(
      ( name = 'taxId'     value = iv_tax_id )
      ( name = 'country'   value = iv_country )
      ( name = 'taxIdType' value = iv_tax_id_type )
    ).
    rv_json = post( iv_path = '/api/tax/validate'
                    iv_body = build_json( lt_fields ) ).
  ENDMETHOD.


  METHOD validate_bank_account.
    DATA(lt_fields) = VALUE tt_name_value(
      ( name = 'accountNumber' value = iv_account_number )
      ( name = 'country'       value = iv_country )
      ( name = 'routingNumber' value = iv_routing_number )
      ( name = 'iban'          value = iv_iban )
      ( name = 'bankCode'      value = iv_bank_code )
    ).
    rv_json = post( iv_path = '/api/bank/validate'
                    iv_body = build_json( lt_fields ) ).
  ENDMETHOD.


  METHOD lookup_business.
    DATA(lt_fields) = VALUE tt_name_value(
      ( name = 'companyName'        value = iv_company_name )
      ( name = 'country'            value = iv_country )
      ( name = 'registrationNumber' value = iv_registration_number )
      ( name = 'state'              value = iv_state )
    ).
    rv_json = post( iv_path = '/api/businessregistration/lookup'
                    iv_body = build_json( lt_fields ) ).
  ENDMETHOD.


  METHOD check_sanctions.
    DATA(lt_fields) = VALUE tt_name_value(
      ( name = 'entityName' value = iv_entity_name )
      ( name = 'entityType' value = iv_entity_type )
      ( name = 'country'    value = iv_country )
    ).
    rv_json = post( iv_path = '/api/prohibited/lookup'
                    iv_body = build_json( lt_fields ) ).
  ENDMETHOD.


  METHOD check_directors.
    DATA(lt_fields) = VALUE tt_name_value(
      ( name = 'companyName'        value = iv_company_name )
      ( name = 'country'            value = iv_country )
      ( name = 'registrationNumber' value = iv_registration_number )
    ).
    rv_json = post( iv_path = '/api/disqualifieddirectors/validate'
                    iv_body = build_json( lt_fields ) ).
  ENDMETHOD.

ENDCLASS.
