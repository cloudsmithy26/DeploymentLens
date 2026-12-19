/**
 * @description Unit tests for DeploymentOverviewSetupController and DeploymentOverviewSetupService,
 * with ConnectApi replaced by an in-memory gateway.
 */
@IsTest
private class DeploymentOverviewSetupControllerTest {

    private static final String PACKAGED_URL = 'https://login.salesforce.com';
    private static final String PACKAGED_TOKEN_URL = 'https://login.salesforce.com/services/oauth2/token';

    /** In-memory stand-in for ConnectApi.NamedCredentials. */
    private class FakeGateway extends DeploymentOverviewCredentialGateway {
        String currentNamedCredentialUrl = PACKAGED_URL;
        String currentTokenUrl = PACKAGED_TOKEN_URL;
        Boolean isSecretSaved = false;
        Boolean isFailingWrites = false;
        Boolean isFailingReads = false;
        Integer writeCount = 0;
        Integer createCount = 0;
        Integer updateCount = 0;
        ConnectApi.NamedCredentialInput lastNamedCredentialInput;
        ConnectApi.ExternalCredentialInput lastExternalCredentialInput;
        ConnectApi.CredentialInput lastCredentialInput;

        public override ConnectApi.NamedCredential getNamedCredential(String namedCredentialName) {
            failIfReading();
            ConnectApi.NamedCredential namedCredential = new ConnectApi.NamedCredential();
            namedCredential.developerName = namedCredentialName;
            namedCredential.masterLabel = 'DeploymentLens Self';
            namedCredential.calloutUrl = currentNamedCredentialUrl;
            ConnectApi.ExternalCredential linkedCredential = new ConnectApi.ExternalCredential();
            linkedCredential.developerName = 'Deployment_Overview_Self_EC';
            namedCredential.externalCredentials = new List<ConnectApi.ExternalCredential>{ linkedCredential };
            ConnectApi.NamedCredentialCalloutOptions calloutOptions = new ConnectApi.NamedCredentialCalloutOptions();
            calloutOptions.generateAuthorizationHeader = true;
            calloutOptions.allowMergeFieldsInHeader = false;
            calloutOptions.allowMergeFieldsInBody = false;
            namedCredential.calloutOptions = calloutOptions;
            return namedCredential;
        }

        public override ConnectApi.ExternalCredential getExternalCredential(String externalCredentialName) {
            failIfReading();
            ConnectApi.ExternalCredential externalCredential = new ConnectApi.ExternalCredential();
            externalCredential.developerName = externalCredentialName;
            externalCredential.masterLabel = 'DeploymentLens Self EC';
            ConnectApi.ExternalCredentialParameter tokenParameter = new ConnectApi.ExternalCredentialParameter();
            tokenParameter.parameterName = 'AuthProviderUrl';
            tokenParameter.parameterType = ConnectApi.ExternalCredentialParameterType.AuthProviderUrl;
            tokenParameter.parameterValue = currentTokenUrl;
            ConnectApi.ExternalCredentialParameter variantParameter = new ConnectApi.ExternalCredentialParameter();
            variantParameter.parameterName = 'Oauth';
            variantParameter.parameterType = ConnectApi.ExternalCredentialParameterType.AuthParameter;
            variantParameter.parameterValue = 'ClientCredentialsClientSecretBasic';
            externalCredential.parameters =
                new List<ConnectApi.ExternalCredentialParameter>{ variantParameter, tokenParameter };
            ConnectApi.ExternalCredentialPrincipal adminPrincipal = new ConnectApi.ExternalCredentialPrincipal();
            adminPrincipal.principalName = 'Admin';
            adminPrincipal.sequenceNumber = 1;
            externalCredential.principals = new List<ConnectApi.ExternalCredentialPrincipal>{ adminPrincipal };
            return externalCredential;
        }

        public override ConnectApi.Credential getPrincipalCredential(String externalCredentialName, String principalName) {
            failIfReading();
            ConnectApi.Credential savedCredential = new ConnectApi.Credential();
            savedCredential.credentials = new Map<String, ConnectApi.CredentialValue>();
            if (isSecretSaved) {
                savedCredential.credentials.put('clientId', new ConnectApi.CredentialValue());
            }
            return savedCredential;
        }

        public override void updateNamedCredential(String namedCredentialName, ConnectApi.NamedCredentialInput namedCredentialInput) {
            recordWrite();
            lastNamedCredentialInput = namedCredentialInput;
            currentNamedCredentialUrl = namedCredentialInput.calloutUrl;
        }

        public override void updateExternalCredential(String externalCredentialName,
                ConnectApi.ExternalCredentialInput externalCredentialInput) {
            recordWrite();
            lastExternalCredentialInput = externalCredentialInput;
            for (ConnectApi.ExternalCredentialParameterInput parameterInput : externalCredentialInput.parameters) {
                if (parameterInput.parameterType == ConnectApi.ExternalCredentialParameterType.AuthProviderUrl) {
                    currentTokenUrl = parameterInput.parameterValue;
                }
            }
        }

        public override void createCredential(ConnectApi.CredentialInput credentialInput) {
            recordWrite();
            createCount++;
            lastCredentialInput = credentialInput;
            isSecretSaved = true;
        }

        public override void updateCredential(ConnectApi.CredentialInput credentialInput) {
            recordWrite();
            updateCount++;
            lastCredentialInput = credentialInput;
        }

        private void recordWrite() {
            if (isFailingWrites) {
                throw new DeploymentOverviewException('Insufficient privileges');
            }
            writeCount++;
        }

        private void failIfReading() {
            if (isFailingReads) {
                throw new DeploymentOverviewException('Named credential not found');
            }
        }
    }

    private class StatusCodeMock implements HttpCalloutMock {
        Integer statusCode;
        String redirectLocation;
        StatusCodeMock(Integer statusCode, String redirectLocation) {
            this.statusCode = statusCode;
            this.redirectLocation = redirectLocation;
        }
        public HttpResponse respond(HttpRequest calloutRequest) {
            HttpResponse mockResponse = new HttpResponse();
            mockResponse.setStatusCode(statusCode);
            if (redirectLocation != null) {
                mockResponse.setHeader('Location', redirectLocation);
            }
            mockResponse.setBody('{}');
            return mockResponse;
        }
    }

    private class FailingCalloutMock implements HttpCalloutMock {
        String errorMessage;
        FailingCalloutMock(String errorMessage) {
            this.errorMessage = errorMessage;
        }
        public HttpResponse respond(HttpRequest calloutRequest) {
            throw new CalloutException(errorMessage);
        }
    }

    private static FakeGateway useFakeGateway() {
        FakeGateway fakeGateway = new FakeGateway();
        DeploymentOverviewSetupService.credentialGateway = fakeGateway;
        return fakeGateway;
    }

    private static DeploymentSetupStepResult runConnectionTest(HttpCalloutMock calloutMock) {
        Test.setMock(HttpCalloutMock.class, calloutMock);
        Test.startTest();
        DeploymentSetupStepResult stepResult = DeploymentOverviewSetupController.testConnection();
        Test.stopTest();
        return stepResult;
    }

    private static String orgUrl() {
        return Url.getOrgDomainUrl().toExternalForm();
    }

    @IsTest
    static void stateReportsOrgValuesBeforeSetup() {
        useFakeGateway();
        DeploymentSetupState setupState = DeploymentOverviewSetupController.getState();
        Assert.isTrue(setupState.found, 'Credentials must be found');
        Assert.isFalse(setupState.urlReady, 'Packaged URL is login.salesforce.com, not this org');
        Assert.isFalse(setupState.tokenReady, 'Packaged token endpoint is not this org');
        Assert.isFalse(setupState.secretSaved, 'No secret saved yet');
        Assert.areEqual(orgUrl(), setupState.orgUrl, 'Org URL must come from My Domain');
        Assert.isTrue(setupState.tokenEndpoint.endsWith('/services/oauth2/token'), 'Token endpoint path');
        Assert.areEqual(orgUrl() + '/services/authcallback/DeploymentLens', setupState.callbackUrl,
            'Callback URL must be on this org and name the app');
        Assert.areEqual('Deployment_Overview_Self', setupState.namedCredential, 'Packaged Named Credential name');
        Assert.areEqual('Deployment_Overview_Self_EC', setupState.externalCredential, 'Packaged External Credential name');
    }

    @IsTest
    static void connectConfiguresEverythingOnceAndIsIdempotent() {
        FakeGateway fakeGateway = useFakeGateway();

        Assert.isTrue(DeploymentOverviewSetupController.setNamedCredentialUrl().changed, 'URL must be written');
        Assert.isTrue(DeploymentOverviewSetupController.setTokenEndpoint().changed, 'Token URL must be written');
        Assert.isTrue(DeploymentOverviewSetupController.saveClientCredentials(' key ', ' secret ').success,
            'Key and secret must be saved');

        DeploymentSetupState setupState = DeploymentOverviewSetupController.getState();
        Assert.isTrue(setupState.urlReady, 'URL must now point at this org');
        Assert.isTrue(setupState.tokenReady, 'Token endpoint must now point at this org');
        Assert.isTrue(setupState.secretSaved, 'Secret must now be saved');

        Assert.isFalse(DeploymentOverviewSetupController.setNamedCredentialUrl().changed, 'URL already set');
        Assert.isFalse(DeploymentOverviewSetupController.setTokenEndpoint().changed, 'Token URL already set');
        Assert.areEqual(3, fakeGateway.writeCount, 'One write per step, none when nothing changed');
        Assert.areEqual(1, fakeGateway.createCount, 'First save creates the credential');
    }

    @IsTest
    static void writesKeepTheRestOfEachCredential() {
        FakeGateway fakeGateway = useFakeGateway();
        DeploymentOverviewSetupController.setNamedCredentialUrl();
        DeploymentOverviewSetupController.setTokenEndpoint();
        DeploymentOverviewSetupController.saveClientCredentials(' key ', ' secret ');

        ConnectApi.NamedCredentialInput namedCredentialInput = fakeGateway.lastNamedCredentialInput;
        Assert.areEqual(orgUrl(), namedCredentialInput.calloutUrl, 'Named Credential URL must be this org');
        Assert.areEqual('Deployment_Overview_Self_EC', namedCredentialInput.externalCredentials[0].developerName,
            'Link to the External Credential must be kept');
        Assert.isTrue(namedCredentialInput.calloutOptions.generateAuthorizationHeader,
            'Authorization header setting must be kept');

        ConnectApi.ExternalCredentialInput externalCredentialInput = fakeGateway.lastExternalCredentialInput;
        Assert.areEqual(2, externalCredentialInput.parameters.size(), 'Every parameter must be kept');
        Assert.areEqual('ClientCredentialsClientSecretBasic', externalCredentialInput.parameters[0].parameterValue,
            'Other parameters must keep their values');
        Assert.areEqual(orgUrl() + '/services/oauth2/token', externalCredentialInput.parameters[1].parameterValue,
            'Token endpoint must be this org');
        Assert.areEqual('Admin', externalCredentialInput.principals[0].principalName,
            'Principals must be kept so permission set access survives');

        ConnectApi.CredentialInput credentialInput = fakeGateway.lastCredentialInput;
        Assert.areEqual('Admin', credentialInput.principalName, 'Secret goes on the Admin principal');
        Assert.areEqual('key', credentialInput.credentials.get('clientId').value, 'Key must be trimmed');
        Assert.isFalse(credentialInput.credentials.get('clientId').encrypted, 'Key is not a secret');
        Assert.areEqual('secret', credentialInput.credentials.get('clientSecret').value, 'Secret must be trimmed');
        Assert.isTrue(credentialInput.credentials.get('clientSecret').encrypted, 'Secret must be stored encrypted');
    }

    @IsTest
    static void savingAgainUpdatesTheExistingCredential() {
        FakeGateway fakeGateway = useFakeGateway();
        fakeGateway.isSecretSaved = true;
        Assert.isTrue(DeploymentOverviewSetupController.saveClientCredentials('key', 'secret').success,
            'Saving over an existing secret must succeed');
        Assert.areEqual(1, fakeGateway.updateCount, 'An existing credential must be updated');
        Assert.areEqual(0, fakeGateway.createCount, 'No second credential must be created');
    }

    @IsTest
    static void rejectsBlankSecretsAndReportsWriteErrors() {
        FakeGateway fakeGateway = useFakeGateway();
        fakeGateway.isFailingWrites = true;

        DeploymentSetupStepResult blankResult = DeploymentOverviewSetupController.saveClientCredentials('key', ' ');
        Assert.isFalse(blankResult.success, 'A blank secret must be rejected');
        Assert.areEqual(0, fakeGateway.writeCount, 'Nothing must be written for blank input');

        DeploymentSetupStepResult urlResult = DeploymentOverviewSetupController.setNamedCredentialUrl();
        Assert.isFalse(urlResult.success, 'A failed write must fail the step');
        Assert.isTrue(urlResult.advice.contains('System Administrator'), 'Got: ' + urlResult.advice);
        Assert.isFalse(DeploymentOverviewSetupController.setTokenEndpoint().success, 'Token write failure');
        Assert.isFalse(DeploymentOverviewSetupController.saveClientCredentials('key', 'secret').success,
            'Secret write failure');
    }

    @IsTest
    static void stateReportsUnreadableCredentials() {
        FakeGateway fakeGateway = useFakeGateway();
        fakeGateway.isFailingReads = true;
        DeploymentSetupState setupState = DeploymentOverviewSetupController.getState();
        Assert.isFalse(setupState.found, 'Unreadable credentials must not count as found');
        Assert.areEqual('Named credential not found', setupState.message, 'The read error must be shown');
        Assert.isNotNull(setupState.callbackUrl, 'Org values must still be shown');
    }

    @IsTest
    static void realGatewayReadsDoNotBreakTheSetupTab() {
        // ConnectApi may not be available in tests; either way getState must return a state.
        DeploymentSetupState setupState = DeploymentOverviewSetupController.getState();
        Assert.isTrue(setupState.found || setupState.message != null,
            'getState must report the credentials or the reason it cannot read them');
    }

    @IsTest
    static void testConnectionSuccess() {
        DeploymentSetupStepResult stepResult = runConnectionTest(new StatusCodeMock(200, null));
        Assert.isTrue(stepResult.success, 'HTTP 200 must report success');
    }

    @IsTest
    static void testConnectionDiagnoses302() {
        DeploymentSetupStepResult stepResult =
            runConnectionTest(new StatusCodeMock(302, 'https://correct.my.salesforce.com'));
        Assert.isFalse(stepResult.success, 'A redirect must fail');
        Assert.isTrue(stepResult.detail.contains('302'), 'Detail must name the status');
        Assert.isTrue(stepResult.advice.contains('My Domain URL'), 'Got: ' + stepResult.advice);
    }

    @IsTest
    static void testConnectionDiagnosesStatusCodes() {
        Assert.isTrue(DeploymentOverviewSetupService.diagnoseStatus(301, 'Moved', 'https://example.com').detail.contains('301'),
            '301 must be treated as a redirect');
        Assert.isTrue(DeploymentOverviewSetupService.diagnoseStatus(401, 'Unauthorized', null).advice.contains('consumer key'),
            '401 must point at the key and secret');
        Assert.isTrue(DeploymentOverviewSetupService.diagnoseStatus(403, 'Forbidden', null).advice.contains('Run As user'),
            '403 must point at the Run As user');
        Assert.isFalse(DeploymentOverviewSetupService.diagnoseStatus(500, 'Server Error', null).success,
            'Unexpected status must fail');
    }

    @IsTest
    static void testConnectionDiagnosesMissingRunAsUser() {
        DeploymentSetupStepResult stepResult = runConnectionTest(
            new FailingCalloutMock('invalid_grant: no client credentials user enabled'));
        Assert.isFalse(stepResult.success, 'A callout exception must fail');
        Assert.isTrue(stepResult.advice.contains('Run As'), 'Got: ' + stepResult.advice);
    }

    @IsTest
    static void testConnectionDiagnosesCalloutExceptions() {
        Assert.isTrue(DeploymentOverviewSetupService.diagnoseCalloutException('invalid_client_id').advice.contains('minutes'),
            'A new app must be explained as still activating');
        Assert.isTrue(DeploymentOverviewSetupService.diagnoseCalloutException('We couldn\'t access the credential(s)')
            .advice.contains('permission set'), 'Credential access must point at the permission set');
        Assert.isTrue(DeploymentOverviewSetupService.diagnoseCalloutException('Unauthorized endpoint')
            .advice.contains('Deployment_Overview_Self'), 'Blocked callout must name the Named Credential');
        Assert.isFalse(DeploymentOverviewSetupService.diagnoseCalloutException(null).success,
            'A missing message must still fail');
    }
}
