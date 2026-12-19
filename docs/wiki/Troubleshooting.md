# Troubleshooting

The Setup Assistant's **Test connection** button diagnoses most of these
automatically. Full reference:

## Setup and connection errors

| Symptom | Cause | Fix |
|---|---|---|
| `invalid_grant: no client credentials user enabled` | The External Client App has no Run-As user | App → **Policies** tab → Edit → OAuth Policies → enable Client Credentials Flow **and** set Run As |
| `invalid_client_id` | New External Client App still activating | Wait 2–10 minutes, then click **Test connection** |
| HTTP 302 / "Redirected to …" | The Named Credential URL isn't this org's My Domain URL (for example after a sandbox refresh) | Click **Connect** again |
| HTTP 401 that clears on refresh | The cached OAuth token went stale | DeploymentLens retries automatically (once in Apex, then twice from the page). If it still shows, wait a few seconds and refresh |
| HTTP 401 every time | Wrong consumer key/secret, or Client Credentials Flow not enabled in the app's OAuth settings | Paste the key and secret again and click **Connect**; verify both flow checkboxes (Settings **and** Policies) |
| HTTP 403 | Run-As user lacks permissions | Give the Run-As user API Enabled and deploy-visibility permissions (or use an admin) |
| "We couldn't access the credential(s)…" | User lacks External Credential principal access, or no key and secret were saved | Assign the **DeploymentLens User** permission set; paste the key and secret and click **Connect** |
| "Insufficient privileges" on a Connect step | The user running setup can't edit credentials | Run setup as a System Administrator (Customize Application and Manage Named Credentials) |
| "You do not have permission to view deployment details" | Missing the app's custom permission | Assign the **DeploymentLens User** permission set |

## Data questions

| Symptom | Explanation |
|---|---|
| Dashboard is empty, no error | No deployments in the last ~30 days — Salesforce only retains recent history. Deploy anything and refresh. |
| A deployment I know happened isn't listed | Same retention limit, or it ran in a different org (each org only sees its own deployments). |
| Drill-down fails on a huge deployment | Deployments with 10,000+ components can exceed platform response-size limits. |
| Search says "Invalid deployment Id" | Ids must start with `0Af` — copy the full 15/18-character Id. |

## Still stuck?

Open an issue with the exact error text, your org type (production / sandbox /
scratch), and which step of [Configuration](Configuration.md) you completed.
