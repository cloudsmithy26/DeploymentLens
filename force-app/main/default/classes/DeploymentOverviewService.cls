/**
 * @description Builds the DeploymentLens views: the recent-deployments list, search by Id,
 * and the component-level drill-down. Callers validate input and check access first.
 */
public with sharing class DeploymentOverviewService {

    /**
     * @description Returns the most recent deployments in the org.
     * @param safeQueryLimit number of rows, already clamped by the caller
     * @return one summary per deployment, newest first
     */
    public static List<DeploymentSummary> getRecentDeployments(Integer safeQueryLimit) {
        return toSummaries(DeploymentRequestSelector.selectRecent(safeQueryLimit));
    }

    /**
     * @description Returns one deployment by Id.
     * @param validatedDeploymentId a deployment Id already checked against the 0Af pattern
     * @return a list with the deployment, or an empty list when it does not exist
     */
    public static List<DeploymentSummary> findDeploymentById(String validatedDeploymentId) {
        return toSummaries(DeploymentRequestSelector.selectById(validatedDeploymentId));
    }

    /**
     * @description Returns component and test detail for one deployment from the Metadata
     * REST API deployRequest resource.
     * @param validatedDeploymentId a deployment Id already checked against the 0Af pattern
     * @return the deployment detail
     * @throws DeploymentOverviewException when the callout fails or the payload is unexpected
     */
    public static DeploymentDetail getDeploymentDetails(String validatedDeploymentId) {
        Map<String, Object> mapResponseBody = DeploymentOverviewCalloutClient.getJson(
            DeploymentOverviewCalloutClient.deployRequestDetailPath(validatedDeploymentId));
        // NOTE: the API returns the payload under "deployResult" (not "deploymentResult").
        Map<String, Object> mapDeployResult = (Map<String, Object>) mapResponseBody.get('deployResult');
        if (mapDeployResult == null) {
            throw new DeploymentOverviewException('Unexpected response shape from Metadata API.');
        }
        return DeploymentDetail.fromDeployResult(mapDeployResult);
    }

    private static List<DeploymentSummary> toSummaries(List<Map<String, Object>> listDeployRecords) {
        List<DeploymentSummary> listDeploymentSummaries = new List<DeploymentSummary>();
        if (listDeployRecords.isEmpty()) {
            return listDeploymentSummaries;
        }
        for (Map<String, Object> mapDeployRecord : listDeployRecords) {
            listDeploymentSummaries.add(DeploymentSummary.fromToolingRecord(mapDeployRecord));
        }
        return listDeploymentSummaries;
    }
}
