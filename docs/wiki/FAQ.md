# FAQ

**Why do I have to create the External Client App myself?**
Salesforce prohibits packages from shipping OAuth consumer secrets — every org
must own its credentials. DeploymentLens packages everything it legally can
(External Credential, Named Credential, principal access), and the Setup
Assistant fills in the org URL, token endpoint, key and secret for you when
you click Connect.

**Does it work in scratch orgs and sandboxes?**
Yes — same setup, different org URL. Connect uses the My Domain URL of
whatever org it runs in, so the format differences are handled. After a
sandbox refresh, click Connect again.

**Why is history limited to ~30 days?**
The dashboard reads the Salesforce Tooling API `DeployRequest` object, which
the platform only retains for about 30 days. A permanent audit trail
(snapshots to a custom object) is a roadmap candidate.

**Does it see deployments from CI/CD tools (Gearset, Copado, sf CLI…)?**
Yes. Anything that deploys through the Metadata API creates a `DeployRequest`
record — DeploymentLens shows them all regardless of source.

**Can it cancel or retry a deployment?**
No — it's deliberately read-only. Visibility, not deployment execution.

**What does it cost in API calls?**
One call per dashboard load/refresh, plus one per drill-down. A call that
hits a stale-token 401 is retried, which can add up to three more. There is
no background polling.

**Who should get the permission set?**
Release managers, developers, and admins. Component names and test failures
reveal org internals, so treat it as a technical-audience tool.

**Is it AppExchange-ready?**
The code follows security-review requirements (no session Ids, permission
gating, input validation, `with sharing`). Listing it requires converting to
a managed package with a registered namespace — see
[DEVELOPMENT.md](https://github.com/cloudsmithy26/DeploymentLens/blob/main/DEVELOPMENT.md).
