/**
 * @description Thin wrapper over ConnectApi.NamedCredentials, so tests can replace it with a fake.
 * Each method is one ConnectApi call; the inputs are built in DeploymentOverviewSetupService.
 * ConnectApi allows one credential write per transaction, and no callout can follow a write in
 * the same transaction, so callers make each write in its own @AuraEnabled call.
 */
public virtual with sharing class DeploymentOverviewCredentialGateway {

    /**
     * @description Reads a Named Credential.
     * @param namedCredentialName the developer name
     * @return the Named Credential
     */
    public virtual ConnectApi.NamedCredential getNamedCredential(String namedCredentialName) {
        return ConnectApi.NamedCredentials.getNamedCredential(namedCredentialName);
    }

    /**
     * @description Reads an External Credential, with its parameters and principals.
     * @param externalCredentialName the developer name
     * @return the External Credential
     */
    public virtual ConnectApi.ExternalCredential getExternalCredential(String externalCredentialName) {
        return ConnectApi.NamedCredentials.getExternalCredential(externalCredentialName);
    }

    /**
     * @description Reads the credential saved on a named principal.
     * @param externalCredentialName the External Credential developer name
     * @param principalName the principal name
     * @return the saved credential (secret values are not returned)
     */
    public virtual ConnectApi.Credential getPrincipalCredential(String externalCredentialName, String principalName) {
        return ConnectApi.NamedCredentials.getCredential(
            externalCredentialName, principalName, ConnectApi.CredentialPrincipalType.NamedPrincipal);
    }

    /**
     * @description Updates a Named Credential.
     * @param namedCredentialName the developer name
     * @param namedCredentialInput the complete new definition
     */
    public virtual void updateNamedCredential(String namedCredentialName, ConnectApi.NamedCredentialInput namedCredentialInput) {
        ConnectApi.NamedCredentials.updateNamedCredential(namedCredentialName, namedCredentialInput);
    }

    /**
     * @description Updates an External Credential.
     * @param externalCredentialName the developer name
     * @param externalCredentialInput the complete new definition
     */
    public virtual void updateExternalCredential(String externalCredentialName,
            ConnectApi.ExternalCredentialInput externalCredentialInput) {
        ConnectApi.NamedCredentials.updateExternalCredential(externalCredentialName, externalCredentialInput);
    }

    /**
     * @description Saves a credential on a principal that has none yet.
     * @param credentialInput the credential, with the secret marked encrypted
     */
    public virtual void createCredential(ConnectApi.CredentialInput credentialInput) {
        ConnectApi.NamedCredentials.createCredential(credentialInput);
    }

    /**
     * @description Replaces the credential saved on a principal.
     * @param credentialInput the credential, with the secret marked encrypted
     */
    public virtual void updateCredential(ConnectApi.CredentialInput credentialInput) {
        ConnectApi.NamedCredentials.updateCredential(credentialInput);
    }
}
