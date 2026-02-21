using System;
using System.Net.Http;
using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;
using Microsoft.Xrm.Sdk;

namespace Apexanalytix.IntelligentData.Dynamics365
{
    /// <summary>
    /// Dynamics 365 plugin that validates vendor data against the
    /// apexanalytix Intelligent Data API (https://api.smartvmapi.com).
    ///
    /// Register on the Vendor (account) entity for Create and Update messages.
    /// Store your API key in the plugin step's Secure Configuration.
    /// </summary>
    public class IntelligentDataPlugin : IPlugin
    {
        private static readonly HttpClient HttpClient = new HttpClient
        {
            BaseAddress = new Uri("https://api.smartvmapi.com"),
            Timeout = TimeSpan.FromSeconds(30)
        };

        private readonly string _apiKey;

        /// <summary>
        /// Constructor called by the Dynamics 365 plugin infrastructure.
        /// </summary>
        /// <param name="unsecureConfig">Unsecure configuration (not used).</param>
        /// <param name="secureConfig">
        /// Secure configuration — must contain the Intelligent Data API key.
        /// </param>
        public IntelligentDataPlugin(string unsecureConfig, string secureConfig)
        {
            if (string.IsNullOrWhiteSpace(secureConfig))
            {
                throw new InvalidPluginExecutionException(
                    "Intelligent Data API key must be provided in the Secure Configuration.");
            }

            _apiKey = secureConfig.Trim();
        }

        /// <summary>
        /// Main entry point executed by the Dynamics 365 pipeline.
        /// </summary>
        public void Execute(IServiceProvider serviceProvider)
        {
            var context = (IPluginExecutionContext)serviceProvider.GetService(typeof(IPluginExecutionContext));
            var tracingService = (ITracingService)serviceProvider.GetService(typeof(ITracingService));
            var serviceFactory = (IOrganizationServiceFactory)serviceProvider.GetService(typeof(IOrganizationServiceFactory));
            var orgService = serviceFactory.CreateOrganizationService(context.UserId);

            try
            {
                if (context.InputParameters.Contains("Target") &&
                    context.InputParameters["Target"] is Entity entity)
                {
                    tracingService.Trace("IntelligentDataPlugin: Processing {0} on {1}",
                        context.MessageName, entity.LogicalName);

                    // Address validation
                    if (entity.Contains("address1_line1") && entity.Contains("address1_country"))
                    {
                        tracingService.Trace("Validating address...");
                        var addressResult = ValidateAddress(
                            addressLine1: entity.GetAttributeValue<string>("address1_line1"),
                            city: entity.GetAttributeValue<string>("address1_city") ?? "",
                            country: entity.GetAttributeValue<string>("address1_country"),
                            addressLine2: entity.GetAttributeValue<string>("address1_line2"),
                            state: entity.GetAttributeValue<string>("address1_stateorprovince"),
                            postalCode: entity.GetAttributeValue<string>("address1_postalcode")
                        );
                        tracingService.Trace("Address validation result: {0}", addressResult);

                        var updateEntity = new Entity(entity.LogicalName, entity.Id);
                        updateEntity["new_addressvalidationresult"] = addressResult;
                        orgService.Update(updateEntity);
                    }

                    // Tax ID validation
                    if (entity.Contains("new_taxid") && entity.Contains("address1_country"))
                    {
                        tracingService.Trace("Validating tax ID...");
                        var taxResult = ValidateTaxId(
                            taxId: entity.GetAttributeValue<string>("new_taxid"),
                            country: entity.GetAttributeValue<string>("address1_country"),
                            taxIdType: entity.GetAttributeValue<string>("new_taxidtype")
                        );
                        tracingService.Trace("Tax ID validation result: {0}", taxResult);

                        var updateEntity = new Entity(entity.LogicalName, entity.Id);
                        updateEntity["new_taxvalidationresult"] = taxResult;
                        orgService.Update(updateEntity);
                    }

                    // Bank account validation
                    if (entity.Contains("new_bankaccountnumber") && entity.Contains("address1_country"))
                    {
                        tracingService.Trace("Validating bank account...");
                        var bankResult = ValidateBankAccount(
                            accountNumber: entity.GetAttributeValue<string>("new_bankaccountnumber"),
                            country: entity.GetAttributeValue<string>("address1_country"),
                            routingNumber: entity.GetAttributeValue<string>("new_bankroutingnumber"),
                            iban: entity.GetAttributeValue<string>("new_bankiban"),
                            bankCode: entity.GetAttributeValue<string>("new_bankcode")
                        );
                        tracingService.Trace("Bank validation result: {0}", bankResult);

                        var updateEntity = new Entity(entity.LogicalName, entity.Id);
                        updateEntity["new_bankvalidationresult"] = bankResult;
                        orgService.Update(updateEntity);
                    }

                    // Sanctions / prohibited party screening
                    if (entity.Contains("name"))
                    {
                        tracingService.Trace("Checking prohibited parties...");
                        var sanctionsResult = CheckProhibitedParties(
                            entityName: entity.GetAttributeValue<string>("name"),
                            entityType: "organization",
                            country: entity.GetAttributeValue<string>("address1_country")
                        );
                        tracingService.Trace("Prohibited party result: {0}", sanctionsResult);

                        var updateEntity = new Entity(entity.LogicalName, entity.Id);
                        updateEntity["new_sanctionsresult"] = sanctionsResult;
                        orgService.Update(updateEntity);
                    }

                    // Business registration lookup
                    if (entity.Contains("name") && entity.Contains("address1_country"))
                    {
                        tracingService.Trace("Looking up business registration...");
                        var regResult = LookupBusinessRegistration(
                            companyName: entity.GetAttributeValue<string>("name"),
                            country: entity.GetAttributeValue<string>("address1_country"),
                            registrationNumber: entity.GetAttributeValue<string>("new_registrationnumber"),
                            state: entity.GetAttributeValue<string>("address1_stateorprovince")
                        );
                        tracingService.Trace("Business registration result: {0}", regResult);

                        var updateEntity = new Entity(entity.LogicalName, entity.Id);
                        updateEntity["new_businessregistrationresult"] = regResult;
                        orgService.Update(updateEntity);
                    }

                    // Disqualified directors check
                    if (entity.Contains("name") && entity.Contains("address1_country"))
                    {
                        tracingService.Trace("Checking disqualified directors...");
                        var directorsResult = CheckDisqualifiedDirectors(
                            companyName: entity.GetAttributeValue<string>("name"),
                            country: entity.GetAttributeValue<string>("address1_country"),
                            registrationNumber: entity.GetAttributeValue<string>("new_registrationnumber")
                        );
                        tracingService.Trace("Disqualified directors result: {0}", directorsResult);

                        var updateEntity = new Entity(entity.LogicalName, entity.Id);
                        updateEntity["new_disqualifieddirectorsresult"] = directorsResult;
                        orgService.Update(updateEntity);
                    }

                    // Store overall validation timestamp
                    var timestampEntity = new Entity(entity.LogicalName, entity.Id);
                    timestampEntity["new_lastvalidationdate"] = DateTime.UtcNow;
                    orgService.Update(timestampEntity);

                    tracingService.Trace("IntelligentDataPlugin: Completed successfully.");
                }
            }
            catch (HttpRequestException ex)
            {
                tracingService.Trace("IntelligentDataPlugin HTTP error: {0}", ex.Message);
                throw new InvalidPluginExecutionException(
                    $"Intelligent Data API request failed: {ex.Message}", ex);
            }
            catch (TaskCanceledException ex)
            {
                tracingService.Trace("IntelligentDataPlugin timeout: {0}", ex.Message);
                throw new InvalidPluginExecutionException(
                    "Intelligent Data API request timed out.", ex);
            }
            catch (InvalidPluginExecutionException)
            {
                throw;
            }
            catch (Exception ex)
            {
                tracingService.Trace("IntelligentDataPlugin error: {0}", ex.ToString());
                throw new InvalidPluginExecutionException(
                    $"IntelligentDataPlugin encountered an error: {ex.Message}", ex);
            }
        }

        #region API Helper Methods

        /// <summary>
        /// Validates a physical address.
        /// </summary>
        public string ValidateAddress(
            string addressLine1,
            string city,
            string country,
            string addressLine2 = null,
            string state = null,
            string postalCode = null)
        {
            var payload = new
            {
                addressLine1,
                addressLine2,
                city,
                state,
                postalCode,
                country
            };
            return CallApi("/api/address/validate", payload);
        }

        /// <summary>
        /// Validates a tax identification number.
        /// </summary>
        public string ValidateTaxId(
            string taxId,
            string country,
            string taxIdType = null)
        {
            var payload = new
            {
                taxId,
                country,
                taxIdType
            };
            return CallApi("/api/tax/validate", payload);
        }

        /// <summary>
        /// Validates a bank account.
        /// </summary>
        public string ValidateBankAccount(
            string accountNumber,
            string country,
            string routingNumber = null,
            string iban = null,
            string bankCode = null)
        {
            var payload = new
            {
                accountNumber,
                country,
                routingNumber,
                iban,
                bankCode
            };
            return CallApi("/api/bank/validate", payload);
        }

        /// <summary>
        /// Looks up a business registration.
        /// </summary>
        public string LookupBusinessRegistration(
            string companyName,
            string country,
            string registrationNumber = null,
            string state = null)
        {
            var payload = new
            {
                companyName,
                country,
                registrationNumber,
                state
            };
            return CallApi("/api/businessregistration/lookup", payload);
        }

        /// <summary>
        /// Screens an entity against prohibited/sanctioned party lists.
        /// </summary>
        public string CheckProhibitedParties(
            string entityName,
            string entityType = null,
            string country = null)
        {
            var payload = new
            {
                entityName,
                entityType,
                country
            };
            return CallApi("/api/prohibited/lookup", payload);
        }

        /// <summary>
        /// Checks for disqualified directors associated with a company.
        /// </summary>
        public string CheckDisqualifiedDirectors(
            string companyName,
            string country,
            string registrationNumber = null)
        {
            var payload = new
            {
                companyName,
                country,
                registrationNumber
            };
            return CallApi("/api/disqualifieddirectors/validate", payload);
        }

        #endregion

        #region Private Helpers

        private string CallApi(string endpoint, object payload)
        {
            var jsonOptions = new JsonSerializerOptions
            {
                DefaultIgnoreCondition = JsonIgnoreCondition.WhenWritingNull,
                PropertyNamingPolicy = JsonNamingPolicy.CamelCase
            };
            var json = JsonSerializer.Serialize(payload, jsonOptions);
            var content = new StringContent(json, Encoding.UTF8, "application/json");

            var request = new HttpRequestMessage(HttpMethod.Post, endpoint);
            request.Headers.Add("apikey", _apiKey);
            request.Content = content;

            var response = HttpClient.SendAsync(request).GetAwaiter().GetResult();
            var responseBody = response.Content.ReadAsStringAsync().GetAwaiter().GetResult();

            if (!response.IsSuccessStatusCode)
            {
                throw new InvalidPluginExecutionException(
                    $"Intelligent Data API returned {(int)response.StatusCode}: {responseBody}");
            }

            return responseBody;
        }

        #endregion
    }
}
