# DeploymentLens

See inside your Salesforce deployments — component-level successes, failures,
and Apex test results, natively in the org UI.

The native Deployment Status page tells you *that* a deployment ran.
DeploymentLens shows you *what* it did: every component, every test class,
every failure message, without leaving Salesforce.

- **Recent deployments dashboard** — status, deploy vs. validation, initiator,
  component progress, and test errors for the last 5/10/20 deployments.
- **Deployment Id search** — paste any `0Af…` Id to jump straight to it.
- **Component drill-down** — successes and failures in separate tabs with
  metadata type, API name, and failure messages, plus every Apex test method's
  pass/fail outcome, runtime, and stack trace.

## See it in action

This 24-second demo tests the connection in the Setup Assistant, opens
DeploymentLens and shows the last 10 deployments, sorts a validation's
components and opens its Apex test results, then opens a failed deployment.

![DeploymentLens demo: testing the connection, browsing recent deployments, and drilling into one](docs/media/demo.gif)

### Deployment list

The dashboard shows recent deployments with status, type (deploy or
validation), initiator, component progress, and test errors. Use the
Deployment Id search to jump straight to any `0Af…` deployment.

![Deployment list showing recent deployments with status and progress](docs/media/deployment-list.png)

### Deployment details

Open a deployment to see each component in Success and Failure tabs, with
its metadata type, API name, and failure message. Sort the Successes tab by
Type, Name, File or Action. Each Apex test method shows its outcome, runtime,
and stack trace.

![Deployment details showing the Successes tab sorted by Name](docs/media/deployment-details.png)

---

## Step 1 — Install the package

Install into your org with one of the following URLs (log in first):

| Org type | Install URL |
|---|---|
| Production / Developer Edition | https://login.salesforce.com/packaging/installPackage.apexp?p0=04tbm0000017n0DAAQ |
| Sandbox | https://test.salesforce.com/packaging/installPackage.apexp?p0=04tbm0000017n0DAAQ |

> **Upgrading from 0.1.x?** Version 1.0.0 is a new package, so it can't
> upgrade the earlier DeploymentLens package in place. Uninstall the old one
> first (Setup → Installed Packages → DeploymentLens → Uninstall), then install
> 1.0.0 and run the Setup Assistant again. You can keep your External Client
> App: paste its key and secret and click **Connect**.

After installing:

1. **Assign the permission set**: Setup → Permission Sets →
   **DeploymentLens User** → Manage Assignments → add your users.
2. **Open the Setup Assistant**: App Launcher → **DeploymentLens Setup**.
   It shows a checklist, the Callback URL with a copy button, and the
   Connect and Test connection buttons — keep it open for steps 2–3.

![Setup Assistant showing org-specific values with copy buttons and a successful connection test](docs/media/setup-assistant.png)

## Step 2 — Create an External Client App

This is the only thing you create by hand. Setup → **External Client App
Manager** → **New External Client App**:

1. Name: **DeploymentLens**. Contact Email: your email. Distribution State: **Local**.
2. Expand **API (Enable OAuth Settings)** and select **Enable OAuth**.
3. **Callback URL**: copy the value from the Setup Assistant (the field is
   required but unused by this flow).
4. **OAuth Scopes**: add **Manage user data via APIs (api)**.
5. **Flow Enablement**: select **Enable Client Credentials Flow**. Click **Create**.
6. **Policies** tab → **Edit** → OAuth Policies: select **Enable Client
   Credentials Flow** and set **Run As** to an admin user. Save.
7. **Settings** tab → OAuth Settings → **Consumer Key and Secret**: copy both.

## Step 3 — Connect

In the Setup Assistant, paste the **Consumer Key** and **Consumer Secret** and
click **Connect**. Run this as a System Administrator. The page then:

1. Points the **DeploymentLens Self** Named Credential at this org's My Domain URL.
2. Sets the **DeploymentLens Self EC** token endpoint to
   `https://<your-my-domain>/services/oauth2/token`.
3. Saves the key and secret on the **Admin** principal (Salesforce stores the
   secret encrypted).
4. Tests a Tooling API query.

A green **Connection** result means you are done — open the **DeploymentLens**
tab.

> New External Client Apps take 2–10 minutes to become active. If the test
> reports `invalid_client_id`, wait and click **Test connection** again.

## Troubleshooting

The Setup Assistant shows a fix with every failure. The common ones:

| Symptom | Cause and fix |
|---|---|
| `invalid_client_id` | The app is still activating. Wait a few minutes, then click **Test connection**. |
| `invalid_grant: no client credentials user enabled` | No Run-As user on the External Client App. Policies tab → OAuth Policies → set Run As (Step 2.6). |
| HTTP 302 / "Redirected to …" | The Named Credential URL isn't this org's My Domain URL. Click **Connect** again. |
| HTTP 401 every time | Wrong consumer key/secret, or Client Credentials Flow not enabled on both the app's Settings and Policies. Paste the key and secret and click **Connect** again. |
| HTTP 401 that clears on refresh | The cached OAuth token went stale. DeploymentLens retries automatically; if it still shows, wait a few seconds and refresh. |
| HTTP 403 | Run-As user lacks API Enabled or deploy-visibility permissions. |
| "We couldn't access the credential(s)" | The user is missing the DeploymentLens User permission set, or no key and secret were saved. |
| "Insufficient privileges" on Connect | Run setup as a System Administrator (Customize Application and Manage Named Credentials). |
| Empty dashboard, no error | No deployments in the last ~30 days — Salesforce only retains recent deployment history. Deploy anything and refresh. |

## Notes and limits

- Deployment history comes from the Salesforce Tooling API, which retains
  roughly 30 days — DeploymentLens is an operational view, not a permanent
  audit trail.
- Each refresh consumes one API call against your org's allocations.
- Very large deployments (10,000+ components) may exceed platform response
  limits on the drill-down view.
- After a sandbox refresh the org URL changes: open the Setup Assistant and
  click **Connect** again (paste the key and secret from the sandbox's app if
  the test then reports a key error).

## Contributing

Development, scratch org, and packaging instructions are in
[DEVELOPMENT.md](DEVELOPMENT.md). Issues and pull requests welcome.
