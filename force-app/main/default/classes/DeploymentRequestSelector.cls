/**
 * @description Holds the Tooling API queries on DeployRequest. Tooling queries are sent over
 * REST, so they cannot use bind variables: callers validate or clamp every value first, and
 * string values are escaped here as a second guard.
 */
public with sharing class DeploymentRequestSelector {

    public static final String CONNECTION_TEST_QUERY = 'SELECT Id FROM DeployRequest LIMIT 1';

    private static final String DEPLOY_REQUEST_FIELDS =
        'SELECT Id, Status, CheckOnly, CreatedDate, StartDate, CompletedDate, '
        + 'CreatedBy.Name, NumberComponentsTotal, NumberComponentsDeployed, '
        + 'NumberComponentErrors, NumberTestsTotal, NumberTestsCompleted, NumberTestErrors '
        + 'FROM DeployRequest ';

    /**
     * @description Returns the most recent deployments, newest first.
     * @param safeQueryLimit number of rows, already clamped by the caller
     * @return the DeployRequest records as untyped maps
     */
    public static List<Map<String, Object>> selectRecent(Integer safeQueryLimit) {
        return queryRecords(DEPLOY_REQUEST_FIELDS + 'ORDER BY CreatedDate DESC LIMIT ' + safeQueryLimit);
    }

    /**
     * @description Returns the deployment with the given Id, if it exists.
     * @param validatedDeploymentId a deployment Id already checked against the 0Af pattern
     * @return zero or one DeployRequest record as an untyped map
     */
    public static List<Map<String, Object>> selectById(String validatedDeploymentId) {
        return queryRecords(DEPLOY_REQUEST_FIELDS
            + 'WHERE Id = \'' + String.escapeSingleQuotes(validatedDeploymentId) + '\'');
    }

    private static List<Map<String, Object>> queryRecords(String soqlQuery) {
        Map<String, Object> mapResponseBody = DeploymentOverviewCalloutClient.getJson(
            DeploymentOverviewCalloutClient.toolingQueryPath(soqlQuery));
        List<Map<String, Object>> listRecords = new List<Map<String, Object>>();
        Object recordsValue = mapResponseBody.get('records');
        if (recordsValue == null) {
            return listRecords;
        }
        for (Object recordItem : (List<Object>) recordsValue) {
            listRecords.add((Map<String, Object>) recordItem);
        }
        return listRecords;
    }
}
