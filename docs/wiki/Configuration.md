# Configuration

One-time setup per org, about 5 minutes, as a System Administrator. The
package ships the External Credential and Named Credential; Salesforce never
allows packages to include OAuth secrets or org URLs, so the Setup Assistant
fills those in for you.

| Comes with the package | You create |
|---|---|
| Named Credential **DeploymentLens Self** | One External Client App |
| External Credential **DeploymentLens Self EC** (OAuth, Client Credentials) | |
| Principal access in the DeploymentLens User permission set | |
| **DeploymentLens Setup** tab that fills in the URLs, key and secret | |

**Open App Launcher → DeploymentLens Setup first.** It shows a checklist, the
Callback URL with a copy button, and the Connect button.

## Step 1 — Create the External Client App

Setup → **External Client App Manager** → **New External Client App**:

1. Name: **DeploymentLens**. Contact Email: your email. Distribution State: **Local**.
2. Expand **API (Enable OAuth Settings)** → check **Enable OAuth**.
3. **Callback URL**: paste the value from the Setup Assistant (required field, unused by this flow).
4. **OAuth Scopes**: add **Manage user data via APIs (api)**.
5. **Flow Enablement**: check **Enable Client Credentials Flow** → **Create**.

Then the policies — a separate tab, and the most-missed step:

6. **Policies** tab → **Edit** → OAuth Policies: check **Enable Client
   Credentials Flow** and set **Run As** to an admin user. Save.
7. **Settings** tab → OAuth Settings → **Consumer Key and Secret**: copy both values.

## Step 2 — Connect

In the Setup Assistant, paste the **Consumer Key** and **Consumer Secret** and
click **Connect**. The page then:

1. Points **DeploymentLens Self** at this org's My Domain URL (always
   `…my.salesforce.com`, never the `.lightning.force.com` UI domain).
2. Sets the **DeploymentLens Self EC** token endpoint to
   `https://<your-my-domain>/services/oauth2/token`.
3. Saves the key and secret on the **Admin** principal (Salesforce stores the
   secret encrypted).
4. Tests a Tooling API query.

Each step shows a green or red result with a fix, and the checklist turns
green as each part is done. A green **Connection** result means you are done —
open the **DeploymentLens** tab.

> New External Client Apps take 2–10 minutes to become active. If the test
> reports `invalid_client_id`, wait and click **Test connection** again — no
> need to paste the key again.

Connect is safe to run again: steps that are already done are skipped. Leave
the key and secret blank to keep the saved ones.

## After a sandbox refresh

The org URL changes, so open the Setup Assistant and click **Connect** again.
If the test then fails with a key error, paste the key and secret from the
sandbox's External Client App.

On failure, see **[Troubleshooting](Troubleshooting.md)**.
