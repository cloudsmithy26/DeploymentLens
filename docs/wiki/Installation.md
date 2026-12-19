# Installation

## Requirements

- Salesforce org on API v67.0+ (Summer '26 or later), Lightning Experience
- System Administrator access for installation and the one-time setup (Connect
  edits the packaged credentials)

## Install the package

Log into the target org, then open the install URL:

| Org type | Install URL |
|---|---|
| Production / Developer Edition | https://login.salesforce.com/packaging/installPackage.apexp?p0=04tbm0000017n0DAAQ |
| Sandbox | https://test.salesforce.com/packaging/installPackage.apexp?p0=04tbm0000017n0DAAQ |

> **Upgrading from 0.1.x?** Version 1.0.0 is a new package, so it can't
> upgrade the earlier DeploymentLens package in place. Uninstall the old one
> first (Setup → Installed Packages → DeploymentLens → Uninstall), then install
> 1.0.0 and run the Setup Assistant again. You can keep your External Client
> App: paste its key and secret and click **Connect**.

These links install version 1.0.0. Get the latest `04t…` version Id from the [Releases page](https://github.com/cloudsmithy26/DeploymentLens/releases).
Choose **Install for Admins Only** (recommended) — access is granted per-user
via the permission set.

CLI alternative:

```bash
sf package install -p 04tbm0000017n0DAAQ -o TargetOrg -w 10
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
