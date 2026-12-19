/**
 * @description Raised by the DeploymentLens service layer when a callout or an API
 * response cannot be used. Controllers turn it into an AuraHandledException for the LWC.
 */
public with sharing class DeploymentOverviewException extends Exception {
}
