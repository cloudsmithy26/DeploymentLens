# Architecture

## The problem it solves

Salesforce does not expose full deployment component detail via standard Apex
SObjects, so DeploymentLens makes **loopback REST callouts** — the org calling
its own APIs — authenticated through a Named Credential.

## Data flow

```
LWC dashboard (deploymentList / deploymentDetail)
   └─ callApexWithRetry  (retries a 401 as a new transaction after 1.5 s and 4 s)
        └─ Apex DeploymentOverviewController   (permission check, input validation)
             └─ DeploymentOverviewService
                  ├─ recent list / search: DeploymentRequestSelector
                  │     GET /services/data/v67.0/tooling/query/?q=SELECT … FROM DeployRequest
                  └─ drill-down:
                        GET /services/data/v67.0/metadata/deployRequest/{id}?includeDetails=true
                        (payload arrives under the "deployResult" key)
                  all HTTP via DeploymentOverviewCalloutClient (retries a 401 once in Apex)
                     └─ callout:Deployment_Overview_Self  (Named Credential)
                          └─ External Credential (OAuth 2.0 Client Credentials Flow)
                               └─ External Client App with a Run-As user
```

## Components

| Component | Role |
|---|---|
| `deploymentOverview` (LWC) | Container: search bar, row-limit selector, list/detail switching; App Builder-configurable |
| `deploymentList` (LWC) | Recent-deployments datatable |
| `deploymentDetail` (LWC) | Successes / Failures / Apex Tests tabs |
| `setupAssistant` (LWC) | Guided setup with org-computed values and diagnosed connection test |
| `apexCalloutRetry` (LWC module) | `callApexWithRetry`: retries Apex calls that fail with a stale-token 401 |
| `DeploymentOverviewController` | Thin controller: checks the custom permission, validates the Id and row limit, calls the service |
| `DeploymentOverviewService` | Builds the list, search and drill-down views |
| `DeploymentRequestSelector` | The Tooling API `DeployRequest` queries |
| `DeploymentOverviewCalloutClient` | All HTTP: Named Credential, API version, 401 retry, status handling |
| `DeploymentOverviewSetupController` / `DeploymentOverviewSetupService` | Setup checklist, Connect steps (Named Credential URL, token endpoint, key and secret), connection diagnostics |
| `DeploymentOverviewCredentialGateway` | Thin wrapper over `ConnectApi.NamedCredentials`, replaced by a fake in tests |
| `DeploymentSetupState` / `DeploymentSetupStepResult` | DTOs for the setup checklist and each step's result |
| `DeploymentSummary` / `DeploymentDetail` | Typed DTOs parsed from the JSON payloads |
| `DeploymentOverviewException` | Service-layer error, turned into `AuraHandledException` by the controller |

## Why two retry layers

The Named Credential's OAuth token is cached by the platform and refreshed on
its own schedule. A stale token gives HTTP 401. Apex retries once straight
away, which fixes a token the External Credential can refresh in place. If
that still fails, the LWC waits and calls Apex again as a new transaction,
giving the platform time to replace the cached token.

## How Connect works

The packaged credentials point at login.salesforce.com. **Connect** on the
Setup tab repoints them with `ConnectApi.NamedCredentials`:

1. Named Credential URL → this org's My Domain URL.
2. External Credential token endpoint → `https://<my-domain>/services/oauth2/token`
   (parameters and principals are copied, so permission set access is kept).
3. Consumer key and secret → the `Admin` principal (secret stored encrypted).
4. A Tooling API test query.

ConnectApi allows one credential write per transaction, and no callout can
follow a write in the same transaction. So each step is its own Apex call, and
the LWC chains them, stopping at the first failure. Steps already done are
skipped.

## Security posture

- **No session Ids** — all callouts use the Named Credential (AppExchange
  security review requirement).
- **Access gating** — every `@AuraEnabled` method that reads deployment data
  checks the `Deployment_Overview_Access` custom permission.
- **Input validation** — deployment Ids are validated against the `0Af` key
  prefix and row limits are clamped (1–50) before any query is built.
- **`with sharing`** on all classes; errors surface as `AuraHandledException`
  with a message that says what to check.
- Secrets live only in the org's External Credential principal — never in
  code, metadata, or the package. The secret is sent once from the Setup tab,
  saved encrypted, and never read back.

## Naming note

Internal API names use the `Deployment_Overview` / `deploymentOverview`
prefix (upgrade stability from the original working name); all user-facing
labels say DeploymentLens.
