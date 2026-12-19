/**
 * @description DTO for the outcome of one Setup tab step, with advice when it failed.
 */
public with sharing class DeploymentSetupStepResult {
    @AuraEnabled public Boolean success;
    @AuraEnabled public Boolean changed = false;
    @AuraEnabled public String detail;
    @AuraEnabled public String advice;

    /**
     * @description Builds a successful result.
     * @param detail what was done or found
     * @param changed true when the step wrote something
     * @return the result
     */
    public static DeploymentSetupStepResult succeeded(String detail, Boolean changed) {
        DeploymentSetupStepResult stepResult = new DeploymentSetupStepResult();
        stepResult.success = true;
        stepResult.changed = changed;
        stepResult.detail = detail;
        return stepResult;
    }

    /**
     * @description Builds a failed result.
     * @param detail what went wrong
     * @param advice what the admin should do about it
     * @return the result
     */
    public static DeploymentSetupStepResult failed(String detail, String advice) {
        DeploymentSetupStepResult stepResult = new DeploymentSetupStepResult();
        stepResult.success = false;
        stepResult.detail = detail;
        stepResult.advice = advice;
        return stepResult;
    }
}
