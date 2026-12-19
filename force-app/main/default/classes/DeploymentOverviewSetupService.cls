/**
 * @description Logic behind the DeploymentLens Setup tab.
 *
 * The External Credential (Deployment_Overview_Self_EC) and Named Credential
 * (Deployment_Overview_Self) ship with the package pointing at login.salesforce.com. This class
 * points them at this org and saves the External Client App's consumer key and secret on the
 * Admin principal, so creating that app is the only manual step.
 *
 * Each write is a separate public method, called from its own @AuraEnabled call: ConnectApi
 * allows one credential write per transaction, and a callout cannot follow a write in the same
 * transaction. Keep the diagnosis texts in step with the README Troubleshooting table.
 */
public with sharing class DeploymentOverviewSetupService {

    @TestVisible
    private static final String PRINCIPAL_NAME = 'Admin';
    @TestVisible
    private static DeploymentOverviewCredentialGateway credentialGateway = new DeploymentOverviewCredentialGateway();

    private static final String NAMED_CREDENTIAL_NAME = DeploymentOverviewCalloutClient.NAMED_CREDENTIAL_NAME;
    private static final String EXTERNAL_CREDENTIAL_NAME = DeploymentOverviewCalloutClient.EXTERNAL_CREDENTIAL_NAME;
    private static final String TOKEN_PATH = '/services/oauth2/token';
    private static final String CALLBACK_PATH = '/services/authcallback/DeploymentLens';
    private static final String CLIENT_ID_KEY = 'clientId';
    private static final String CLIENT_SECRET_KEY = 'clientSecret';
    private static final Integer CONNECTION_TEST_TIMEOUT_MS = 60000;
    private static final Integer HTTP_OK = 200;
    private static final Integer HTTP_MOVED = 301;
    private static final Integer HTTP_REDIRECT = 302;
    private static final Integer HTTP_UNAUTHORIZED = 401;
    private static final Integer HTTP_FORBIDDEN = 403;
    private static final String WRITE_FAILED_ADVICE =
        'Run setup as a System Administrator (Customize Application and Manage Named Credentials).';

    /**
     * @description Current state of the packaged credentials, for the Setup tab checklist.
     * @return the state; message is set when the credentials cannot be read
     */
    public static DeploymentSetupState getState() {
        DeploymentSetupState setupState = new DeploymentSetupState();
        setupState.orgUrl = orgUrl();
        setupState.tokenEndpoint = setupState.orgUrl + TOKEN_PATH;
        setupState.callbackUrl = setupState.orgUrl + CALLBACK_PATH;
        setupState.namedCredential = NAMED_CREDENTIAL_NAME;
        setupState.externalCredential = EXTERNAL_CREDENTIAL_NAME;
        try {
            setupState.urlReady = sameUrl(
                credentialGateway.getNamedCredential(NAMED_CREDENTIAL_NAME).calloutUrl, setupState.orgUrl);
            setupState.tokenReady = sameUrl(
                tokenUrl(credentialGateway.getExternalCredential(EXTERNAL_CREDENTIAL_NAME)), setupState.tokenEndpoint);
            setupState.secretSaved = hasSavedSecret();
            setupState.found = true;
        } catch (Exception readException) {
            // Shown on the Setup tab, for example when the credentials were not deployed
            // or the user cannot view setup.
            setupState.message = readException.getMessage();
        }
        return setupState;
    }

    /**
     * @description Step A: points the Named Credential at this org's My Domain URL.
     * @return the step result
     */
    public static DeploymentSetupStepResult setNamedCredentialUrl() {
        String targetUrl = orgUrl();
        try {
            ConnectApi.NamedCredential currentCredential = credentialGateway.getNamedCredential(NAMED_CREDENTIAL_NAME);
            if (sameUrl(currentCredential.calloutUrl, targetUrl)) {
                return DeploymentSetupStepResult.succeeded('Named Credential already points to ' + targetUrl + '.', false);
            }
            credentialGateway.updateNamedCredential(NAMED_CREDENTIAL_NAME,
                buildNamedCredentialInput(currentCredential, targetUrl));
            return DeploymentSetupStepResult.succeeded('Named Credential now points to ' + targetUrl + '.', true);
        } catch (Exception writeException) {
            return DeploymentSetupStepResult.failed(writeException.getMessage(), WRITE_FAILED_ADVICE);
        }
    }

    /**
     * @description Step B: sets the External Credential's token endpoint to this org's OAuth token URL.
     * @return the step result
     */
    public static DeploymentSetupStepResult setTokenEndpoint() {
        String targetTokenUrl = orgUrl() + TOKEN_PATH;
        try {
            ConnectApi.ExternalCredential currentCredential =
                credentialGateway.getExternalCredential(EXTERNAL_CREDENTIAL_NAME);
            if (sameUrl(tokenUrl(currentCredential), targetTokenUrl)) {
                return DeploymentSetupStepResult.succeeded('Token endpoint already set.', false);
            }
            credentialGateway.updateExternalCredential(EXTERNAL_CREDENTIAL_NAME,
                buildExternalCredentialInput(currentCredential, targetTokenUrl));
            return DeploymentSetupStepResult.succeeded('Token endpoint set to ' + targetTokenUrl + '.', true);
        } catch (Exception writeException) {
            return DeploymentSetupStepResult.failed(writeException.getMessage(), WRITE_FAILED_ADVICE);
        }
    }

    /**
     * @description Step C: saves the External Client App's consumer key and secret on the Admin principal.
     * @param clientId the consumer key
     * @param clientSecret the consumer secret; Salesforce stores it encrypted
     * @return the step result
     */
    public static DeploymentSetupStepResult saveClientCredentials(String clientId, String clientSecret) {
        if (String.isBlank(clientId) || String.isBlank(clientSecret)) {
            return DeploymentSetupStepResult.failed('Consumer key and consumer secret are both required.',
                'Copy them from the External Client App: Settings > OAuth Settings > Consumer Key and Secret.');
        }
        try {
            ConnectApi.CredentialInput credentialInput = buildCredentialInput(clientId.trim(), clientSecret.trim());
            if (hasSavedSecret()) {
                credentialGateway.updateCredential(credentialInput);
            } else {
                credentialGateway.createCredential(credentialInput);
            }
            return DeploymentSetupStepResult.succeeded('Consumer key and secret saved.', true);
        } catch (Exception writeException) {
            return DeploymentSetupStepResult.failed(writeException.getMessage(), WRITE_FAILED_ADVICE);
        }
    }

    /**
     * @description Step D: runs one Tooling API query through the Named Credential and diagnoses
     * the result. Never throws: every failure comes back as a result with advice.
     * @return the step result
     */
    public static DeploymentSetupStepResult testConnection() {
        HttpResponse calloutResponse;
        try {
            calloutResponse = DeploymentOverviewCalloutClient.send(
                DeploymentOverviewCalloutClient.toolingQueryPath(DeploymentRequestSelector.CONNECTION_TEST_QUERY),
                CONNECTION_TEST_TIMEOUT_MS);
        } catch (System.CalloutException calloutException) {
            return diagnoseCalloutException(calloutException.getMessage());
        }
        return diagnoseStatus(calloutResponse.getStatusCode(), calloutResponse.getStatus(),
            calloutResponse.getHeader('Location'));
    }

    // ---------------------------------------------------------------- diagnosis

    @TestVisible
    private static DeploymentSetupStepResult diagnoseCalloutException(String errorMessage) {
        String errorText = errorMessage == null ? '' : errorMessage;
        if (errorText.containsIgnoreCase('no client credentials user')) {
            return DeploymentSetupStepResult.failed(errorText,
                'The External Client App has no Run As user. Open the app > Policies > Edit, enable '
                + 'Client Credentials Flow and set Run As to an admin user.');
        }
        if (errorText.containsIgnoreCase('invalid_client')) {
            return DeploymentSetupStepResult.failed(errorText,
                'Salesforce does not know this consumer key yet. New apps take 2-10 minutes to become '
                + 'active; wait and click Test connection again. If it persists, paste the key and secret again.');
        }
        if (errorText.containsIgnoreCase('credential')) {
            return DeploymentSetupStepResult.failed(errorText,
                'The key and secret are missing, or your permission set has no access to the '
                + EXTERNAL_CREDENTIAL_NAME + ' Admin principal. Click Connect with the key and secret, '
                + 'and check that you have the DeploymentLens User permission set.');
        }
        return DeploymentSetupStepResult.failed(errorText,
            'The callout did not reach Salesforce. Check that the Named Credential is named exactly '
            + NAMED_CREDENTIAL_NAME + ', then click Connect again.');
    }

    @TestVisible
    private static DeploymentSetupStepResult diagnoseStatus(Integer statusCode, String statusText, String redirectLocation) {
        if (statusCode == HTTP_OK) {
            return DeploymentSetupStepResult.succeeded('Connected. The DeploymentLens tab is ready to use.', false);
        }
        if (statusCode == HTTP_MOVED || statusCode == HTTP_REDIRECT) {
            return DeploymentSetupStepResult.failed('HTTP ' + statusCode + ' redirect to ' + redirectLocation,
                'The Named Credential URL is not this org\'s My Domain URL. Click Connect again.');
        }
        if (statusCode == HTTP_UNAUTHORIZED) {
            return DeploymentSetupStepResult.failed('HTTP 401',
                'Login rejected. Check the consumer key and secret, and that Client Credentials Flow is enabled '
                + 'on the External Client App (Settings and Policies) with a Run As user.');
        }
        if (statusCode == HTTP_FORBIDDEN) {
            return DeploymentSetupStepResult.failed('HTTP 403',
                'Logged in, but the Run As user cannot read deployments. Give it API Enabled and '
                + 'Modify Metadata (or similar deploy-visibility) permissions.');
        }
        return DeploymentSetupStepResult.failed('HTTP ' + statusCode + ' ' + statusText,
            'Unexpected response from the Tooling API. Click Connect again, then Test connection.');
    }

    // ---------------------------------------------------------------- ConnectApi inputs

    @TestVisible
    private static ConnectApi.NamedCredentialInput buildNamedCredentialInput(
            ConnectApi.NamedCredential currentCredential, String targetUrl) {
        ConnectApi.NamedCredentialInput credentialInput = new ConnectApi.NamedCredentialInput();
        credentialInput.developerName = currentCredential.developerName;
        credentialInput.masterLabel = currentCredential.masterLabel;
        credentialInput.type = currentCredential.type;
        credentialInput.calloutUrl = targetUrl;
        credentialInput.externalCredentials = new List<ConnectApi.ExternalCredentialInput>();
        for (ConnectApi.ExternalCredential linkedCredential : currentCredential.externalCredentials) {
            ConnectApi.ExternalCredentialInput credentialReference = new ConnectApi.ExternalCredentialInput();
            credentialReference.developerName = linkedCredential.developerName;
            credentialInput.externalCredentials.add(credentialReference);
        }
        ConnectApi.NamedCredentialCalloutOptionsInput calloutOptions = new ConnectApi.NamedCredentialCalloutOptionsInput();
        calloutOptions.generateAuthorizationHeader = currentCredential.calloutOptions.generateAuthorizationHeader;
        calloutOptions.allowMergeFieldsInHeader = currentCredential.calloutOptions.allowMergeFieldsInHeader;
        calloutOptions.allowMergeFieldsInBody = currentCredential.calloutOptions.allowMergeFieldsInBody;
        credentialInput.calloutOptions = calloutOptions;
        return credentialInput;
    }

    @TestVisible
    private static ConnectApi.ExternalCredentialInput buildExternalCredentialInput(
            ConnectApi.ExternalCredential currentCredential, String targetTokenUrl) {
        ConnectApi.ExternalCredentialInput credentialInput = new ConnectApi.ExternalCredentialInput();
        credentialInput.developerName = currentCredential.developerName;
        credentialInput.masterLabel = currentCredential.masterLabel;
        credentialInput.authenticationProtocol = currentCredential.authenticationProtocol;
        credentialInput.authenticationProtocolVariant = currentCredential.authenticationProtocolVariant;
        credentialInput.parameters = new List<ConnectApi.ExternalCredentialParameterInput>();
        for (ConnectApi.ExternalCredentialParameter currentParameter : currentCredential.parameters) {
            ConnectApi.ExternalCredentialParameterInput parameterCopy = new ConnectApi.ExternalCredentialParameterInput();
            parameterCopy.parameterName = currentParameter.parameterName;
            parameterCopy.parameterType = currentParameter.parameterType;
            parameterCopy.parameterValue =
                currentParameter.parameterType == ConnectApi.ExternalCredentialParameterType.AuthProviderUrl
                ? targetTokenUrl : currentParameter.parameterValue;
            credentialInput.parameters.add(parameterCopy);
        }
        // Principal access granted by permission sets is kept by the update.
        credentialInput.principals = new List<ConnectApi.ExternalCredentialPrincipalInput>();
        for (ConnectApi.ExternalCredentialPrincipal currentPrincipal : currentCredential.principals) {
            ConnectApi.ExternalCredentialPrincipalInput principalCopy = new ConnectApi.ExternalCredentialPrincipalInput();
            principalCopy.principalName = currentPrincipal.principalName;
            principalCopy.principalType = currentPrincipal.principalType;
            principalCopy.sequenceNumber = currentPrincipal.sequenceNumber;
            credentialInput.principals.add(principalCopy);
        }
        return credentialInput;
    }

    @TestVisible
    private static ConnectApi.CredentialInput buildCredentialInput(String clientId, String clientSecret) {
        ConnectApi.CredentialInput credentialInput = new ConnectApi.CredentialInput();
        credentialInput.externalCredential = EXTERNAL_CREDENTIAL_NAME;
        credentialInput.principalName = PRINCIPAL_NAME;
        credentialInput.principalType = ConnectApi.CredentialPrincipalType.NamedPrincipal;
        credentialInput.authenticationProtocol = ConnectApi.CredentialAuthenticationProtocol.OAuth;
        credentialInput.authenticationProtocolVariant =
            ConnectApi.CredentialAuthenticationProtocolVariant.ClientCredentialsClientSecretBasic;
        ConnectApi.CredentialValueInput clientIdValue = new ConnectApi.CredentialValueInput();
        clientIdValue.value = clientId;
        clientIdValue.encrypted = false;
        ConnectApi.CredentialValueInput clientSecretValue = new ConnectApi.CredentialValueInput();
        clientSecretValue.value = clientSecret;
        clientSecretValue.encrypted = true;
        credentialInput.credentials = new Map<String, ConnectApi.CredentialValueInput>{
            CLIENT_ID_KEY => clientIdValue,
            CLIENT_SECRET_KEY => clientSecretValue
        };
        return credentialInput;
    }

    // ---------------------------------------------------------------- helpers

    private static Boolean hasSavedSecret() {
        ConnectApi.Credential savedCredential =
            credentialGateway.getPrincipalCredential(EXTERNAL_CREDENTIAL_NAME, PRINCIPAL_NAME);
        return savedCredential != null && savedCredential.credentials != null
            && savedCredential.credentials.containsKey(CLIENT_ID_KEY);
    }

    private static String tokenUrl(ConnectApi.ExternalCredential externalCredential) {
        if (externalCredential.parameters == null) {
            return null;
        }
        for (ConnectApi.ExternalCredentialParameter currentParameter : externalCredential.parameters) {
            if (currentParameter.parameterType == ConnectApi.ExternalCredentialParameterType.AuthProviderUrl) {
                return currentParameter.parameterValue;
            }
        }
        return null;
    }

    private static String orgUrl() {
        return Url.getOrgDomainUrl().toExternalForm();
    }

    private static Boolean sameUrl(String firstUrl, String secondUrl) {
        return String.isNotBlank(firstUrl) && String.isNotBlank(secondUrl)
            && firstUrl.removeEnd('/').equalsIgnoreCase(secondUrl.removeEnd('/'));
    }
}
