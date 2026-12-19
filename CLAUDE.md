# DeploymentLens

Salesforce-native app (Apex + LWC), shipped as an unlocked package, that shows recent deployments
(DeployRequest) and their component-level successes, failures and Apex test results. Read-only: it
only reads deployment history through the Tooling and Metadata REST APIs.

- User docs, setup steps and troubleshooting: README.md. Dev workflow, architecture, packaging:
  DEVELOPMENT.md. Demo media: docs/media/.
- `force-app/`: the whole package (no other package directories).
- API version 67.0 everywhere: sfdx-project.json, every `-meta.xml`, and the callout paths in Apex
  (`API_VERSION` in `DeploymentOverviewCalloutClient`). A version bump changes all of them.
- Default org (`.sf/config.json`): `CloudSmithy26`, also the Dev Hub. Scratch org alias: `lensDev`.

## Commands

Run `sf` from PowerShell. In Git Bash it fails with `'C:\Program' is not recognized`.

```powershell
# Compile check, no tests, no org changes
sf project deploy start --source-dir force-app --target-org CloudSmithy26 --dry-run --test-level NoTestRun
# Full validation with all local tests (do this before saying a change is done)
sf project deploy validate --source-dir force-app --target-org CloudSmithy26 --test-level RunLocalTests --wait 30
# Anonymous Apex (save the file as UTF-8 without BOM, or compilation fails on line 1)
sf apex run --target-org CloudSmithy26 --file script.apex
```

There is no package.json, so there are no npm lint or Prettier scripts.

The user deploys to their org, and creates and promotes package versions, themselves. Validate
(dry-run/validate) freely, but don't run a real deploy, `sf package version create/promote`, or
change org config unless asked. If you test something in the org, clean it up.

## Architecture

- LWC `deploymentOverview` (container on the DeploymentLens tab; row limit set in App Builder) hosts
  `deploymentList` (recent list + Id search) and `deploymentDetail` (drill-down). `setupAssistant`
  backs the DeploymentLens Setup tab.
- Apex layers: `DeploymentOverviewController` (access check, input validation) →
  `DeploymentOverviewService` → `DeploymentRequestSelector` (Tooling `DeployRequest` queries) and
  `DeploymentOverviewCalloutClient` (all HTTP: Named Credential, API version, 401 retry, status
  handling). The service layer throws `DeploymentOverviewException`, and controllers turn it into
  an `AuraHandledException` with `setMessage`.
- Drill-down: `GET /services/data/v67.0/metadata/deployRequest/{id}?includeDetails=true` (the
  payload key is `deployResult`, not `deploymentResult`). DTOs: `DeploymentSummary`,
  `DeploymentDetail`.
- `DeploymentOverviewSetupController` → `DeploymentOverviewSetupService`: setup checklist
  (`DeploymentSetupState`), the Connect steps, and a connection test that maps each failure (302,
  401, 403, `invalid_client`, missing Run-As user, missing principal) to a fix
  (`DeploymentSetupStepResult`). Keep these messages in step with the README Troubleshooting table.
- All callouts are loopback calls through the `Deployment_Overview_Self` Named Credential and the
  `Deployment_Overview_Self_EC` External Credential (OAuth Client Credentials, `Admin` principal).
- 401 handling has two layers: Apex retries once in the same transaction, and `c/apexCalloutRetry`
  (`callApexWithRetry`) retries from the LWC as a new transaction after 1.5 s and 4 s, because the
  platform-cached token isn't refreshed within one transaction. Wrap every LWC call to callout
  methods in `callApexWithRetry`.

## Named Credential / ConnectApi

- `Deployment_Overview_Self` and `Deployment_Overview_Self_EC` ship pointing at login.salesforce.com.
  The admin creates only the External Client App; **Connect** on the Setup tab repoints the
  credentials with `ConnectApi.NamedCredentials` and saves the key and secret on the `Admin`
  principal.
- ConnectApi allows one credential write per transaction, and no callout can follow a write in the
  same transaction. Keep each write its own `@AuraEnabled` call (`setNamedCredentialUrl`,
  `setTokenEndpoint`, `saveClientCredentials`, then `testConnection`); the LWC chains them.
- ConnectApi is wrapped in `DeploymentOverviewCredentialGateway` (one ConnectApi call per method) so
  tests can replace it with a fake. Build the ConnectApi inputs in `DeploymentOverviewSetupService`,
  not in the gateway, so tests can check them.
- Updating the External Credential must copy its parameters and principals, or permission set
  principal access is lost.
- Connect needs Customize Application and Manage Named Credentials (a System Administrator).

## Apex coding guidelines

### Naming
- No one- or two-letter names anywhere: not for variables, loop counters, parameters or caught
  exceptions. Write `index`, `accountRecord`, `caughtException`, never `i`, `a`, `e`, `ex`, `nc`.
- Every name says what it holds: `openFindingCount`, not `count` or `tmp`.
- Collections carry their type as a prefix:
  - `List`: `listAccounts`, `listFindings`
  - `Set`: `setAccountIds`, `setFieldNames`
  - `Map`: `mapAccountsById`, `mapTouchesByField` (name it `map<Values>By<Key>`)
- Every component uses the `Deployment_Overview` prefix: `Deployment_Overview_*` for metadata
  (custom permissions, credentials, tabs, permission sets), `DeploymentOverview*` or `Deployment*`
  for classes. User-facing labels say "DeploymentLens".
- Never rename or delete a packaged component: installed orgs upgrade by API name.
- Classes and interfaces `PascalCase` (`DeploymentOverviewController`); methods and variables
  `camelCase`; constants `UPPER_SNAKE_CASE` and `static final` (`MAX_RETRY_COUNT`).
- Tests are named `<ClassName>Test`. LWC bundles start with `deployment` (`deploymentList`), except
  shared helpers (`apexCalloutRetry`) and `setupAssistant`.
- Exception: `@AuraEnabled` DTO properties (`id`, `status`, `checkOnly`, ...) keep their names; the LWC reads them as JSON.
- Reserved words that break compiles: `from`, `any`, `inner`, `hint`, and `COLLECT` as an enum
  value. Apex is case-insensitive, so an enum `Stage` clashes with a field `stage`.

### Class design
- Small, single-purpose classes:
  - Controllers (`*Controller`) stay thin: validate input, call a service, return.
  - Services (`*Service`) hold the logic and orchestrate DML and callouts.
  - Reusable SOQL goes in one place (a `*Selector` class) instead of being repeated.
  - Triggers: one trigger per object, no logic in the `.trigger` file. Delegate to
    `<Object>TriggerHandler`.
- In this app: controllers `DeploymentOverviewController` / `DeploymentOverviewSetupController`,
  services `DeploymentOverviewService` / `DeploymentOverviewSetupService`, selector
  `DeploymentRequestSelector`, HTTP in `DeploymentOverviewCalloutClient`. `DeploymentSummary` and
  `DeploymentDetail` are the DTOs and build themselves from the API payload.
- Settings that change behaviour belong in Custom Metadata, not hard-coded values.

### Bulkification and governor limits
- No SOQL, SOSL, DML, callouts or `System.enqueueJob` inside loops.
- Collect Ids or keys into a `Set` first, query once, then match results in memory with a `Map`.
- Methods take collections (`List<SObject>`, `Set<Id>`), not single records.
- Return early on empty input: `if (listRecords.isEmpty()) { return; }`.
- Recursion guards are a static `Set<Id>`, not a Boolean (a Boolean breaks on chunks over 200).
- In this app: one list callout and one detail callout per user action; clamp sizes from the UI
  (`limitSize` 1..50, default 10).

### Security and sharing
- `with sharing` on every class. Use `without sharing` only when required, with the reason in the
  class ApexDoc.
- SOQL uses `WITH USER_MODE`; DML uses `insert as user` / `AccessLevel.USER_MODE`. SYSTEM_MODE only
  for housekeeping, with a comment saying why.
- Run `Security.stripInaccessible()` on records that come from LWC or external payloads.
- Dynamic SOQL: bind variables (`:value`) only. Validate object and field names against the describe
  or escape them with `String.escapeSingleQuotes()`. Tooling API queries sent by callout can't bind:
  build them only from constants and validated values (deployment Ids must match
  `DEPLOY_ID_PATTERN`, numbers are clamped) and URL-encode them.
- No hard-coded Ids, URLs, keys or secrets. Use CMDT, Named Credentials or describe calls
  (`Url.getOrgDomainUrl()` for the org URL).
- Callouts go through the `Deployment_Overview_Self` Named Credential. Never use the session Id
  (AppExchange security review requirement).
- Every `@AuraEnabled` method that reads deployment data calls `enforceAccess()` first (the
  `Deployment_Overview_Access` custom permission).

### Errors and async
- Never leave a `catch` block empty. Record the error or rethrow. To LWC, throw
  `AuraHandledException` with `setMessage`.
- For bulk DML where one bad record must not roll back the rest, use `Database.insert(listRecords, false)`
  and check the `Database.SaveResult` list.
- Prefer Queueable over `@future`; chain jobs and add a `System.Finalizer`.
- Every callout sets a timeout and handles 200, 302 (wrong Named Credential host), 401 and other
  codes explicitly, with a message the admin can act on.

### Documentation and clean code
- ApexDoc on every public or global class and method: `@description`, `@param`, `@return`.
- No commented-out code, unused variables or leftover `System.debug` before committing.

## Tests

- Never use `SeeAllData=true`. Build data in `@TestSetup` or a test-data factory class.
- Cover the positive path, the error path and permissions (`System.runAs`).
- Bulk-test triggers and anything that takes records with 200 or more records.
- Use the `Assert` class (`Assert.areEqual`, `Assert.isTrue`, `Assert.fail`), not `System.assert*`.
- Assert behaviour, not just lines. Keep coverage at 85% or more (packaging requires 75%).
- Mock callouts with `HttpCalloutMock` (`ApiMock`, `FlakyTokenMock`, `FailingCalloutMock` in
  `DeploymentOverviewControllerTest`): each HTTP error path (302, 401 retry, non-200, callout
  exception) needs a test.
- Setup tests replace ConnectApi with `FakeGateway` (`DeploymentOverviewSetupService.credentialGateway`),
  which builds ConnectApi output objects and records every input written.
- `DeploymentOverviewControllerTest` creates two Standard Users in `@TestSetup`, one with
  `Deployment_Overview_User`, for the permission tests.
- Tests set `DeploymentOverviewController.bypassAccessCheck = true`; a dedicated test covers the
  custom permission gate. Keep it when changing access logic.

## LWC

- Use `lwc:if`, not `if:true`.
- Shared helpers live in their own bundles (`c/apexCalloutRetry`); don't copy them into components.
- New Apex classes, tabs or custom permissions used by the UI must be added to the
  `Deployment_Overview_User` permission set, or users get "insufficient access" errors.
- Every LWC bundle needs its `.js-meta.xml` (a missing one broke the 0.1.0 package build).

## Packaging and releases

- Unlocked package `DeploymentLens` (`0Hobm000000AOPFCA4`, created 2026-12-19, starts at 1.0.0).
  Versions are in `sfdx-project.json` (`versionNumber`, `packageAliases`). See DEVELOPMENT.md for
  the create/promote commands. Dev Hub alias: `Devhub`.
- The earlier package (`0Hobm00000055ThCAI`, versions 0.1.x) was renamed `DeploymentLens Legacy`;
  its aliases are `DeploymentLens-Legacy*`. There is no upgrade path between the two packages:
  orgs on 0.1.x must uninstall before installing 1.0.0. Don't build new versions of the legacy one.
- After a new `04t` version, update both install URLs in README.md and add the alias to
  `packageAliases`. Release commits read `Release DeploymentLens <package version> (v<release>): <summary>`,
  for example `Release DeploymentLens 0.1.1.1 (v1.1.1): Setup Assistant copy fix`.
- If packaged Named/External Credential XML is rejected, see the fallback in DEVELOPMENT.md.

## Metadata gotchas

- Any new field, class, tab or page must be added to `Deployment_Overview_User`; users see
  "No such column" or an access error otherwise.
- CustomApplication: don't add `isNav*` elements (invalid on recent API versions).
- Permission set XML elements stay in alphabetical order.
- `jsconfig.json` and `.eslintrc.json` are in `.forceignore`; don't deploy them.
