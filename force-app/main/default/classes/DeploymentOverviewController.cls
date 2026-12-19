/**
 * @description Server-side controller for the DeploymentLens app. Checks access, validates
 * input, and delegates to DeploymentOverviewService, which reads deployments through the
 * Tooling and Metadata REST APIs.
 *
 * SECURITY NOTES (AppExchange review):
 *  - No session-Id usage: all callouts go through the Deployment_Overview_Self Named Credential.
 *  - Access is gated by the Deployment_Overview_Access custom permission.
 *  - Deployment Ids are validated against a strict key-prefix pattern before use.
 */
public with sharing class DeploymentOverviewController {

    private static final Pattern DEPLOY_ID_PATTERN = Pattern.compile('^0Af[a-zA-Z0-9]{12,15}$');
    private static final Integer MAX_QUERY_LIMIT = 50;
    private static final Integer DEFAULT_QUERY_LIMIT = 10;
    private static final String ACCESS_PERMISSION = 'Deployment_Overview_Access';

    @TestVisible
    private static Boolean bypassAccessCheck = false;

    /**
     * @description Returns the most recent deployments in the org.
     * @param limitSize number of rows to return (clamped to 1..50, default 10)
     * @return one summary per deployment, newest first
     */
    @AuraEnabled
    public static List<DeploymentSummary> getRecentDeployments(Integer limitSize) {
        enforceAccess();
        Integer safeQueryLimit = (limitSize == null || limitSize < 1 || limitSize > MAX_QUERY_LIMIT)
            ? DEFAULT_QUERY_LIMIT : limitSize;
        try {
            return DeploymentOverviewService.getRecentDeployments(safeQueryLimit);
        } catch (DeploymentOverviewException serviceException) {
            throw toHandledException(serviceException.getMessage());
        }
    }

    /**
     * @description Returns one deployment by Id (search-by-Id use case).
     * @param deploymentId the deployment Id typed by the user; must start with 0Af
     * @return a list with the deployment, or an empty list when it does not exist
     */
    @AuraEnabled
    public static List<DeploymentSummary> findDeploymentById(String deploymentId) {
        enforceAccess();
        String validatedDeploymentId = validateDeploymentId(deploymentId);
        try {
            return DeploymentOverviewService.findDeploymentById(validatedDeploymentId);
        } catch (DeploymentOverviewException serviceException) {
            throw toHandledException(serviceException.getMessage());
        }
    }

    /**
     * @description Returns full component and test detail for one deployment.
     * @param deploymentId the deployment Id; must start with 0Af
     * @return the deployment detail with component and test results
     */
    @AuraEnabled
    public static DeploymentDetail getDeploymentDetails(String deploymentId) {
        enforceAccess();
        String validatedDeploymentId = validateDeploymentId(deploymentId);
        try {
            return DeploymentOverviewService.getDeploymentDetails(validatedDeploymentId);
        } catch (DeploymentOverviewException serviceException) {
            throw toHandledException(serviceException.getMessage());
        }
    }

    // ---------------------------------------------------------------- helpers

    private static void enforceAccess() {
        if (bypassAccessCheck) {
            return;
        }
        if (!FeatureManagement.checkPermission(ACCESS_PERMISSION)) {
            throw toHandledException(
                'You do not have permission to view deployment details. '
                + 'Ask your administrator for the DeploymentLens User permission set.');
        }
    }

    private static String validateDeploymentId(String deploymentId) {
        String trimmedDeploymentId = deploymentId == null ? '' : deploymentId.trim();
        if (!DEPLOY_ID_PATTERN.matcher(trimmedDeploymentId).matches()) {
            throw toHandledException('Invalid deployment Id. Expected an Id starting with "0Af".');
        }
        return trimmedDeploymentId;
    }

    private static AuraHandledException toHandledException(String message) {
        AuraHandledException handledException = new AuraHandledException(message);
        handledException.setMessage(message);
        return handledException;
    }
}
