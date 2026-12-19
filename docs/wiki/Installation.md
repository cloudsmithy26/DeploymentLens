# Installation

## Requirements

- Salesforce org on API v67.0+ (Summer '26 or later), Lightning Experience
- System Administrator access for installation and the one-time setup (Connect
  edits the packaged credentials)

## Install the package

Log into the target org, then open the install URL:

| Org type | Install URL |
|---|---|
| Production / Developer Edition | https://login.salesforce.com/packaging/installPackage.apexp?p0=04tbm00000105K5AAI |
| Sandbox | https://test.salesforce.com/packaging/installPackage.apexp?p0=04tbm00000105K5AAI |

These links install version 0.1.1 (v1.1.1). Get the latest `04t…` version Id from the [Releases page](https://github.com/cloudsmithy26/DeploymentLens/releases).
Choose **Install for Admins Only** (recommended) — access is granted per-user
via the permission set.

CLI alternative:

```bash
sf package install -p 04tbm00000105K5AAI -o TargetOrg -w 10
```

## Assign access

Setup → Permission Sets → **DeploymentLens User** → Manage Assignments → add
every user who should see the app. The permission set bundles Apex class
access, tab visibility, the app's custom permission, and External Credential
principal access — one assignment covers everything.

```bash
sf org assign permset -n Deployment_Overview_User -o TargetOrg
```

## Next step

The app shows no data until the org is configured — continue to
**[Configuration](Configuration.md)**.
