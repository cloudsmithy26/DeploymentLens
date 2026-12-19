/**
 * @description Unit tests for DeploymentOverviewController and the service, selector and
 * callout client behind it. Uses HttpCalloutMock; no org data dependencies.
 */
@IsTest
private class DeploymentOverviewControllerTest {

    private static final String DEPLOY_ID = '0Af000000000001AAA';
    private static final String NO_ACCESS_LAST_NAME = 'DeploymentLensNoAccess';
    private static final String WITH_ACCESS_LAST_NAME = 'DeploymentLensWithAccess';
    private static final Integer BULK_COMPONENT_COUNT = 200;

    static {
        // Most tests run without the permission set assigned; bypass the gate here and
        // verify the gate itself in the permission tests below.
        DeploymentOverviewController.bypassAccessCheck = true;
    }

    private class ApiMock implements HttpCalloutMock {
        Integer statusCode;
        String body;
        String redirectLocation;
        ApiMock(Integer statusCode, String body) {
            this.statusCode = statusCode;
            this.body = body;
        }
        public HttpResponse respond(HttpRequest calloutRequest) {
            HttpResponse mockResponse = new HttpResponse();
            mockResponse.setStatusCode(statusCode);
            mockResponse.setHeader('Content-Type', 'application/json');
            if (redirectLocation != null) {
                mockResponse.setHeader('Location', redirectLocation);
            }
            mockResponse.setBody(body);
            return mockResponse;
        }
    }

    private class FlakyTokenMock implements HttpCalloutMock {
        Integer callCount = 0;
        String successBody;
        FlakyTokenMock(String successBody) {
            this.successBody = successBody;
        }
        public HttpResponse respond(HttpRequest calloutRequest) {
            callCount++;
            HttpResponse mockResponse = new HttpResponse();
            mockResponse.setHeader('Content-Type', 'application/json');
            if (callCount == 1) {
                mockResponse.setStatusCode(401);
                mockResponse.setBody('{"message":"Session expired or invalid","errorCode":"INVALID_SESSION_ID"}');
            } else {
                mockResponse.setStatusCode(200);
                mockResponse.setBody(successBody);
            }
            return mockResponse;
        }
    }

    private class FailingCalloutMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest calloutRequest) {
            throw new CalloutException('Unable to tunnel through proxy');
        }
    }

    @TestSetup
    static void createUsers() {
        Profile standardUserProfile = [SELECT Id FROM Profile WHERE Name = 'Standard User' WITH USER_MODE LIMIT 1];
        User userWithoutAccess = buildUser(standardUserProfile.Id, NO_ACCESS_LAST_NAME);
        User userWithAccess = buildUser(standardUserProfile.Id, WITH_ACCESS_LAST_NAME);
        insert as user new List<User>{ userWithoutAccess, userWithAccess };

        PermissionSet deploymentLensPermissionSet =
            [SELECT Id FROM PermissionSet WHERE Name = 'Deployment_Overview_User' WITH USER_MODE LIMIT 1];
        insert as user new PermissionSetAssignment(
            AssigneeId = userWithAccess.Id, PermissionSetId = deploymentLensPermissionSet.Id);
    }

    private static User buildUser(Id profileId, String lastName) {
        return new User(
            Alias = lastName.left(8), LastName = lastName,
            Email = lastName.toLowerCase() + '@example.com',
            Username = lastName.toLowerCase() + DateTime.now().getTime() + '@example.com',
            ProfileId = profileId, EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'America/Los_Angeles');
    }

    private static User findUser(String lastName) {
        return [SELECT Id FROM User WHERE LastName = :lastName WITH USER_MODE LIMIT 1];
    }

    private static String toolingQueryBody() {
        return '{"size":1,"records":[{"Id":"' + DEPLOY_ID + '","Status":"Succeeded",'
            + '"CheckOnly":false,"CreatedDate":"2026-08-01T10:00:00.000+0000",'
            + '"StartDate":"2026-08-01T10:00:05.000+0000",'
            + '"CompletedDate":"2026-08-01T10:02:00.000+0000",'
            + '"NumberComponentsTotal":12,"NumberComponentsDeployed":12,'
            + '"NumberComponentErrors":0,"NumberTestsTotal":8,'
            + '"NumberTestsCompleted":8,"NumberTestErrors":0,'
            + '"CreatedBy":{"Name":"Ven Reddy"}}]}';
    }

    private static String deployRequestBody() {
        return '{"deployResult":{"id":"' + DEPLOY_ID + '","status":"Succeeded","checkOnly":false,'
            + '"numberComponentsTotal":2,"numberComponentErrors":1,'
            + '"numberTestsTotal":2,"numberTestErrors":1,'
            + '"details":{'
            + '"componentSuccesses":[{"componentType":"ApexClass","fullName":"MyService",'
            + '"fileName":"classes/MyService.cls","created":false,"changed":true,"deleted":false},'
            + '{"componentType":"","fullName":"package.xml","fileName":"package.xml",'
            + '"created":false,"changed":true,"deleted":false}],'
            + '"componentFailures":[{"componentType":"ApexTrigger","fullName":"MyTrigger",'
            + '"fileName":"triggers/MyTrigger.trigger","problem":"Compile error",'
            + '"problemType":"Error","created":false,"changed":false,"deleted":false}],'
            + '"runTestResult":{"numTestsRun":2,'
            + '"successes":[{"name":"MyServiceTest","methodName":"testHappyPath","time":123.4}],'
            + '"failures":[{"name":"MyServiceTest","methodName":"testEdge",'
            + '"message":"Assertion failed","stackTrace":"line 42","time":88.0}]}}}}';
    }

    private static String bulkDeployRequestBody() {
        List<String> listComponentJson = new List<String>();
        for (Integer componentIndex = 0; componentIndex < BULK_COMPONENT_COUNT; componentIndex++) {
            listComponentJson.add('{"componentType":"ApexClass","fullName":"Class' + componentIndex
                + '","created":true}');
        }
        return '{"deployResult":{"id":"' + DEPLOY_ID + '","status":"Succeeded",'
            + '"numberComponentsTotal":' + BULK_COMPONENT_COUNT + ','
            + '"details":{"componentSuccesses":[' + String.join(listComponentJson, ',') + ']}}}';
    }

    private static String expectHandledException(String deploymentId) {
        try {
            DeploymentOverviewController.getDeploymentDetails(deploymentId);
        } catch (AuraHandledException handledException) {
            return handledException.getMessage();
        }
        Assert.fail('Expected an AuraHandledException');
        return null;
    }

    @IsTest
    static void recentDeploymentsParsesToolingResponse() {
        Test.setMock(HttpCalloutMock.class, new ApiMock(200, toolingQueryBody()));
        Test.startTest();
        List<DeploymentSummary> listDeployments = DeploymentOverviewController.getRecentDeployments(10);
        Test.stopTest();
        Assert.areEqual(1, listDeployments.size(), 'One record in the response must give one row');
        Assert.areEqual('Succeeded', listDeployments[0].status, 'Status must be mapped');
        Assert.areEqual('Ven Reddy', listDeployments[0].createdByName, 'CreatedBy.Name must be mapped');
        Assert.areEqual(12, listDeployments[0].componentsTotal, 'Component total must be mapped');
        Assert.isFalse(listDeployments[0].checkOnly, 'CheckOnly false must map to a deploy');
    }

    @IsTest
    static void recentDeploymentsClampsInvalidLimit() {
        Test.setMock(HttpCalloutMock.class, new ApiMock(200, toolingQueryBody()));
        Test.startTest();
        List<DeploymentSummary> listOversizedLimit = DeploymentOverviewController.getRecentDeployments(9999);
        List<DeploymentSummary> listNullLimit = DeploymentOverviewController.getRecentDeployments(null);
        Test.stopTest();
        Assert.areEqual(1, listOversizedLimit.size(), 'Clamped limit must still return data');
        Assert.areEqual(1, listNullLimit.size(), 'A missing limit must fall back to the default');
    }

    @IsTest
    static void recentDeploymentsHandlesResponseWithoutRecords() {
        Test.setMock(HttpCalloutMock.class, new ApiMock(200, '{"size":0}'));
        Test.startTest();
        List<DeploymentSummary> listDeployments = DeploymentOverviewController.getRecentDeployments(5);
        Test.stopTest();
        Assert.isTrue(listDeployments.isEmpty(), 'A response without records must give an empty list');
    }

    @IsTest
    static void findDeploymentByIdReturnsRow() {
        Test.setMock(HttpCalloutMock.class, new ApiMock(200, toolingQueryBody()));
        Test.startTest();
        List<DeploymentSummary> listDeployments = DeploymentOverviewController.findDeploymentById('  ' + DEPLOY_ID + ' ');
        Test.stopTest();
        Assert.areEqual(DEPLOY_ID, listDeployments[0].id, 'Search must return the matching deployment');
    }

    @IsTest
    static void detailsParseDeployResultPayload() {
        Test.setMock(HttpCalloutMock.class, new ApiMock(200, deployRequestBody()));
        Test.startTest();
        DeploymentDetail deploymentDetail = DeploymentOverviewController.getDeploymentDetails(DEPLOY_ID);
        Test.stopTest();
        Assert.areEqual(1, deploymentDetail.componentSuccesses.size(),
            'package.xml has no component type and must not be listed as a component');
        Assert.areEqual('MyService', deploymentDetail.componentSuccesses[0].fullName, 'The real component must stay');
        Assert.areEqual(1, deploymentDetail.componentFailures.size(), 'One component failure expected');
        Assert.areEqual('Compile error', deploymentDetail.componentFailures[0].problem, 'Problem must be mapped');
        Assert.areEqual(1, deploymentDetail.testSuccesses.size(), 'One test success expected');
        Assert.areEqual(1, deploymentDetail.testFailures.size(), 'One test failure expected');
        Assert.areEqual('Fail', deploymentDetail.testFailures[0].outcome, 'Failures must be marked Fail');
        Assert.areEqual(123.4, deploymentDetail.testSuccesses[0].timeMs, 'Test time must be mapped');
    }

    @IsTest
    static void detailsParseBulkPayload() {
        Test.setMock(HttpCalloutMock.class, new ApiMock(200, bulkDeployRequestBody()));
        Test.startTest();
        DeploymentDetail deploymentDetail = DeploymentOverviewController.getDeploymentDetails(DEPLOY_ID);
        Test.stopTest();
        Assert.areEqual(BULK_COMPONENT_COUNT, deploymentDetail.componentSuccesses.size(),
            'Every component in a large deployment must be returned');
        Assert.isTrue(deploymentDetail.testSuccesses.isEmpty(), 'No runTestResult must give no tests');
    }

    @IsTest
    static void detailsWithoutDeployResultThrow() {
        Test.setMock(HttpCalloutMock.class, new ApiMock(200, '{"somethingElse":{}}'));
        Test.startTest();
        String errorMessage = expectHandledException(DEPLOY_ID);
        Test.stopTest();
        Assert.isTrue(errorMessage.contains('Unexpected response shape'), 'Got: ' + errorMessage);
    }

    @IsTest
    static void invalidDeploymentIdIsRejected() {
        String errorMessage = expectHandledException('001abcDEF');
        Assert.isTrue(errorMessage.contains('Invalid deployment Id'),
            'Non-0Af Ids must be rejected before any callout. Got: ' + errorMessage);
    }

    @IsTest
    static void accessCheckBlocksUnpermittedUsers() {
        Test.setMock(HttpCalloutMock.class, new ApiMock(200, toolingQueryBody()));
        String errorMessage;
        System.runAs(findUser(NO_ACCESS_LAST_NAME)) {
            DeploymentOverviewController.bypassAccessCheck = false;
            try {
                DeploymentOverviewController.getRecentDeployments(5);
                Assert.fail('Users without the custom permission must be blocked');
            } catch (AuraHandledException handledException) {
                errorMessage = handledException.getMessage();
            } finally {
                DeploymentOverviewController.bypassAccessCheck = true;
            }
        }
        Assert.isTrue(errorMessage.contains('DeploymentLens User permission set'), 'Got: ' + errorMessage);
    }

    @IsTest
    static void accessCheckAllowsPermittedUsers() {
        Test.setMock(HttpCalloutMock.class, new ApiMock(200, toolingQueryBody()));
        List<DeploymentSummary> listDeployments;
        System.runAs(findUser(WITH_ACCESS_LAST_NAME)) {
            DeploymentOverviewController.bypassAccessCheck = false;
            try {
                Test.startTest();
                listDeployments = DeploymentOverviewController.getRecentDeployments(5);
                Test.stopTest();
            } finally {
                DeploymentOverviewController.bypassAccessCheck = true;
            }
        }
        Assert.areEqual(1, listDeployments.size(), 'Users with the permission set must see deployments');
    }

    @IsTest
    static void staleTokenRetriesOnceAndSucceeds() {
        FlakyTokenMock flakyMock = new FlakyTokenMock(toolingQueryBody());
        Test.setMock(HttpCalloutMock.class, flakyMock);
        Test.startTest();
        List<DeploymentSummary> listDeployments = DeploymentOverviewController.getRecentDeployments(5);
        Test.stopTest();
        Assert.areEqual(2, flakyMock.callCount, 'A 401 must trigger exactly one retry');
        Assert.areEqual(1, listDeployments.size(), 'The retried callout must still return data');
    }

    @IsTest
    static void redirectNamesTheWrongHost() {
        ApiMock redirectMock = new ApiMock(302, '');
        redirectMock.redirectLocation = 'https://example.lightning.force.com';
        Test.setMock(HttpCalloutMock.class, redirectMock);
        Test.startTest();
        String errorMessage = expectHandledException(DEPLOY_ID);
        Test.stopTest();
        Assert.isTrue(errorMessage.contains('Named Credential URL host is wrong'), 'Got: ' + errorMessage);
    }

    @IsTest
    static void calloutExceptionIsReported() {
        Test.setMock(HttpCalloutMock.class, new FailingCalloutMock());
        Test.startTest();
        String errorMessage = expectHandledException(DEPLOY_ID);
        Test.stopTest();
        Assert.isTrue(errorMessage.startsWith('Callout failed'), 'Got: ' + errorMessage);
    }

    @IsTest
    static void non200ResponseThrowsHandledException() {
        Test.setMock(HttpCalloutMock.class, new ApiMock(500, '{"message":"boom"}'));
        String errorMessage;
        Test.startTest();
        try {
            DeploymentOverviewController.getRecentDeployments(5);
            Assert.fail('Non-200 responses must surface as AuraHandledException');
        } catch (AuraHandledException handledException) {
            errorMessage = handledException.getMessage();
        }
        Test.stopTest();
        Assert.isTrue(errorMessage.contains('HTTP 500'), 'Got: ' + errorMessage);
    }
}
