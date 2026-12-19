/**
 * @description DTO for the Setup tab checklist: the values the admin needs and whether each
 * packaged credential is already pointed at this org.
 */
public with sharing class DeploymentSetupState {
    @AuraEnabled public String orgUrl;
    @AuraEnabled public String tokenEndpoint;
    @AuraEnabled public String callbackUrl;
    @AuraEnabled public String namedCredential;
    @AuraEnabled public String externalCredential;
    @AuraEnabled public Boolean found = false;
    @AuraEnabled public Boolean urlReady = false;
    @AuraEnabled public Boolean tokenReady = false;
    @AuraEnabled public Boolean secretSaved = false;
    @AuraEnabled public String message;
}
