/**
 * @description Backs the DeploymentLens Setup tab. Delegates to DeploymentOverviewSetupService.
 * Each credential write is its own @AuraEnabled method: ConnectApi allows one credential write
 * per transaction and no callout can follow it, so the LWC chains the calls.
 */
public with sharing class DeploymentOverviewSetupController {

    /**
     * @description Current state of the packaged credentials, for the Setup tab checklist.
     * @return the state; message is set when the credentials cannot be read
     */
    @AuraEnabled
    public static DeploymentSetupState getState() {
        return DeploymentOverviewSetupService.getState();
    }

    /**
     * @description Points the Named Credential at this org's My Domain URL.
     * @return the step result
     */
    @AuraEnabled
    public static DeploymentSetupStepResult setNamedCredentialUrl() {
        return DeploymentOverviewSetupService.setNamedCredentialUrl();
    }

    /**
     * @description Sets the External Credential's token endpoint to this org's OAuth token URL.
     * @return the step result
     */
    @AuraEnabled
    public static DeploymentSetupStepResult setTokenEndpoint() {
        return DeploymentOverviewSetupService.setTokenEndpoint();
    }

    /**
     * @description Saves the External Client App's consumer key and secret on the Admin principal.
     * @param clientId the consumer key
     * @param clientSecret the consumer secret
     * @return the step result
     */
    @AuraEnabled
    public static DeploymentSetupStepResult saveClientCredentials(String clientId, String clientSecret) {
        return DeploymentOverviewSetupService.saveClientCredentials(clientId, clientSecret);
    }

    /**
     * @description Tests the Named Credential connection and explains any failure.
     * @return the step result
     */
    @AuraEnabled
    public static DeploymentSetupStepResult testConnection() {
        return DeploymentOverviewSetupService.testConnection();
    }
}
