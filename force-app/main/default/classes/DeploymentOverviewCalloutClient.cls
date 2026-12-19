/**
 * @description Sends the loopback REST callouts DeploymentLens makes against its own org.
 * Every callout goes through the Deployment_Overview_Self Named Credential; the session Id
 * is never used (AppExchange security review requirement).
 */
public with sharing class DeploymentOverviewCalloutClient {

    public static final String NAMED_CREDENTIAL_NAME = 'Deployment_Overview_Self';
    public static final String EXTERNAL_CREDENTIAL_NAME = 'Deployment_Overview_Self_EC';
    public static final String API_VERSION = 'v67.0';
    public static final Integer DEFAULT_TIMEOUT_MS = 120000;

    private static final String CALLOUT_PREFIX = 'callout:' + NAMED_CREDENTIAL_NAME;
    private static final String DATA_SERVICES_PATH = '/services/data/' + API_VERSION;
    private static final Integer HTTP_OK = 200;
    private static final Integer HTTP_REDIRECT = 302;
    private static final Integer HTTP_UNAUTHORIZED = 401;

    /**
     * @description Builds the resource path of a Tooling API query.
     * @param soqlQuery Tooling SOQL built only from constants and validated values
     * @return the URL-encoded resource path, relative to the Named Credential
     */
    public static String toolingQueryPath(String soqlQuery) {
        return DATA_SERVICES_PATH + '/tooling/query/?q=' + EncodingUtil.urlEncode(soqlQuery, 'UTF-8');
    }

    /**
     * @description Builds the resource path of the Metadata REST deployRequest detail call.
     * @param validatedDeploymentId a deployment Id already checked against the 0Af pattern
     * @return the resource path, relative to the Named Credential
     */
    public static String deployRequestDetailPath(String validatedDeploymentId) {
        return DATA_SERVICES_PATH + '/metadata/deployRequest/' + validatedDeploymentId + '?includeDetails=true';
    }

    /**
     * @description Sends one GET request and returns the raw response, whatever its status.
     * @param resourcePath path relative to the Named Credential
     * @param timeoutMs callout timeout in milliseconds
     * @return the HTTP response
     */
    public static HttpResponse send(String resourcePath, Integer timeoutMs) {
        HttpRequest calloutRequest = new HttpRequest();
        calloutRequest.setEndpoint(CALLOUT_PREFIX + resourcePath);
        calloutRequest.setMethod('GET');
        calloutRequest.setHeader('Accept', 'application/json');
        calloutRequest.setTimeout(timeoutMs);
        return new Http().send(calloutRequest);
    }

    /**
     * @description Sends one GET request, retries once on HTTP 401, and returns the parsed
     * JSON body of a 200 response.
     * @param resourcePath path relative to the Named Credential
     * @return the response body as an untyped map
     * @throws DeploymentOverviewException when the callout fails or the status is not 200
     */
    public static Map<String, Object> getJson(String resourcePath) {
        HttpResponse calloutResponse;
        try {
            calloutResponse = send(resourcePath, DEFAULT_TIMEOUT_MS);
            // The shared Client Credentials token can go stale between calls (e.g. the
            // Run-As user's session was invalidated out-of-band). Retrying once gives the
            // External Credential a chance to detect the 401 and mint a fresh token.
            if (calloutResponse.getStatusCode() == HTTP_UNAUTHORIZED) {
                calloutResponse = send(resourcePath, DEFAULT_TIMEOUT_MS);
            }
        } catch (System.CalloutException calloutException) {
            throw new DeploymentOverviewException('Callout failed: ' + calloutException.getMessage()
                + '. Verify the ' + NAMED_CREDENTIAL_NAME + ' Named Credential is configured.');
        }
        Integer statusCode = calloutResponse.getStatusCode();
        if (statusCode == HTTP_REDIRECT) {
            throw new DeploymentOverviewException('Redirected to ' + calloutResponse.getHeader('Location')
                + ' — the Named Credential URL host is wrong. Open the DeploymentLens '
                + 'Setup tab for the correct value.');
        }
        if (statusCode != HTTP_OK) {
            throw new DeploymentOverviewException('API returned HTTP ' + statusCode
                + ': ' + calloutResponse.getStatus());
        }
        return (Map<String, Object>) JSON.deserializeUntyped(calloutResponse.getBody());
    }
}
