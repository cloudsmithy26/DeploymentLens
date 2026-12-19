# User guide

> Images on this page are illustrative mockups of the UI with sample data.

## Recent deployments dashboard

<img alt="Recent deployments dashboard" src="https://github.com/user-attachments/assets/38b067c7-2abb-49af-8ecd-5718959a1935" />

Open the **DeploymentLens** tab. The table shows your most recent deployments:

- **Deployment Id** — click to open the drill-down
- **Status** — Succeeded (green), Failed (red), In Progress
- **Type** — Deploy vs. Validation (check-only)
- **Started by / Started** — who initiated it and when
- **Components / Comp. Errors** — deployed vs. total, and failure count
- **Tests / Test Errors** — completed vs. total, and failure count

**Row limit**: switch between the last 5, 10, or 20 with the "Show last"
dropdown. Admins can set the default per placement in Lightning App Builder.

**Search**: paste a Deployment Id (starts with `0Af`) into the search box and
press Enter to jump straight to it — useful when a CI/CD pipeline reports an
Id and you want details.

## Deployment drill-down

Click any deployment to open three tabs:

<img alt="Component failures drill-down" src="https://github.com/user-attachments/assets/fafcfaab-d3e6-434c-bbfe-a357d8288e30" />

- **Successes** — every component deployed, with metadata type, API name,
  file, and action (Created / Changed / Deleted / No change). Filter by name
  or type with the search box, and click the Type, Name, File or Action
  header to sort (click again to reverse). The deployment's `package.xml`
  manifest is not listed, since it isn't a component.
- **Failures** — failed components with problem type and the full error
  message.
- **Apex Tests** — every test method that ran, with outcome, runtime, and for
  failures the message and stack trace. Failures sort first.

<img alt="Apex test results" src="https://github.com/user-attachments/assets/6586f098-bbe4-4cb9-9418-580644c9fe38" />

**Back to deployments** returns to the dashboard.

## Setup Assistant

<img alt="Setup Assistant" src="https://github.com/user-attachments/assets/45a3020b-1523-43d6-9f96-d1d4a822a6ea" />

Admins use the **DeploymentLens Setup** tab for the one-time org
configuration: create one External Client App, paste its key and secret, and
click **Connect**. The checklist shows which parts are done, and **Test
connection** re-checks the connection at any time — see
[Configuration](Configuration.md).

## Adding to Home pages and apps

Drag **DeploymentLens** onto any Home page or App page in Lightning App
Builder. The "Default number of deployments" property (5/10/20) is
configurable per placement. The **DeploymentLens Setup** component can be
added to App pages.

## Good to know

- History covers roughly the last 30 days (a Salesforce platform retention
  limit) — DeploymentLens is an operational view, not a permanent audit trail.
- Each refresh consumes one API call against org allocations (more if a
  stale-token 401 is retried).
- Access requires the **DeploymentLens User** permission set; users without it
  see a clear permission message rather than data.
