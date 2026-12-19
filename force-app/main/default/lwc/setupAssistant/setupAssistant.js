import { LightningElement } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getState from '@salesforce/apex/DeploymentOverviewSetupController.getState';
import setNamedCredentialUrl from '@salesforce/apex/DeploymentOverviewSetupController.setNamedCredentialUrl';
import setTokenEndpoint from '@salesforce/apex/DeploymentOverviewSetupController.setTokenEndpoint';
import saveClientCredentials from '@salesforce/apex/DeploymentOverviewSetupController.saveClientCredentials';
import testConnection from '@salesforce/apex/DeploymentOverviewSetupController.testConnection';
import { callApexWithRetry } from 'c/apexCalloutRetry';

/**
 * Setup tab. Each step is a separate Apex call because ConnectApi allows one credential
 * write per transaction, and a callout cannot follow a write in the same transaction.
 */
export default class SetupAssistant extends LightningElement {
    state;
    clientId = '';
    clientSecret = '';
    results = [];
    connected;
    busy = false;

    connectedCallback() {
        this.load();
    }

    async load() {
        this.busy = true;
        try {
            this.state = await getState();
        } catch (caughtError) {
            this.state = { message: this.errorMessage(caughtError) };
        } finally {
            this.busy = false;
        }
    }

    get checklist() {
        const setupState = this.state || {};
        const buildItem = (label, done) => ({
            label,
            icon: done ? 'utility:success' : 'utility:routing_offline',
            variant: done ? 'success' : ''
        });
        return [
            buildItem(`Named Credential ${setupState.namedCredential || ''} points to ${setupState.orgUrl || 'this org'}`,
                setupState.urlReady),
            buildItem(`External Credential ${setupState.externalCredential || ''} uses this org's token endpoint`,
                setupState.tokenReady),
            buildItem('Consumer key and secret saved', setupState.secretSaved),
            buildItem('Tooling API connection tested', this.connected === true)
        ];
    }

    get keyPlaceholder() {
        return this.state && this.state.secretSaved ? 'Saved. Leave blank to keep.' : '';
    }

    get hasResults() {
        return this.results.length > 0;
    }

    handleKeyChange(event) {
        this.clientId = event.target.value;
    }

    handleSecretChange(event) {
        this.clientSecret = event.target.value;
    }

    async handleConnect() {
        const hasNewSecret = Boolean(this.clientId && this.clientSecret);
        if (!hasNewSecret && !(this.state && this.state.secretSaved)) {
            this.toast('Paste the consumer key and secret first', 'Both come from the External Client App.', 'warning');
            return;
        }
        this.busy = true;
        this.results = [];
        try {
            const steps = [
                ['Named Credential URL', () => setNamedCredentialUrl()],
                ['Token endpoint', () => setTokenEndpoint()]
            ];
            if (hasNewSecret) {
                steps.push(['Key and secret',
                    () => saveClientCredentials({ clientId: this.clientId, clientSecret: this.clientSecret })]);
            }
            for (const [stepName, runStep] of steps) {
                // Each write must finish in its own transaction before the next one starts.
                // eslint-disable-next-line no-await-in-loop
                const stepResult = await this.runStep(stepName, runStep);
                if (!stepResult.success) {
                    return;
                }
            }
            this.clientSecret = '';
            await this.runTest();
        } finally {
            this.busy = false;
            this.load();
        }
    }

    async handleTest() {
        this.busy = true;
        this.results = [];
        try {
            await this.runTest();
        } finally {
            this.busy = false;
        }
    }

    async runTest() {
        const stepResult = await this.runStep('Connection', () => callApexWithRetry(testConnection));
        this.connected = stepResult.success;
        if (stepResult.success) {
            this.toast('DeploymentLens is connected', 'Open the DeploymentLens tab.', 'success');
        }
    }

    async runStep(stepName, runStep) {
        let stepResult;
        try {
            stepResult = await runStep();
        } catch (caughtError) {
            stepResult = { success: false, detail: this.errorMessage(caughtError), advice: '' };
        }
        this.results = [
            ...this.results,
            {
                key: stepName,
                step: stepName,
                detail: stepResult.detail,
                advice: stepResult.advice,
                boxClass: 'slds-box slds-box_x-small slds-var-m-bottom_x-small '
                    + (stepResult.success ? 'slds-theme_success' : 'slds-theme_error')
            }
        ];
        return stepResult;
    }

    errorMessage(caughtError) {
        return (caughtError && caughtError.body && caughtError.body.message) || 'Unexpected error';
    }

    async handleCopy(event) {
        const value = event.currentTarget.dataset.value;
        if (!value) { return; }

        let copied = false;
        // The async Clipboard API is often unavailable or blocked inside Lightning
        // (Locker/LWS, iframes, permissions policy), so fall back to execCommand.
        try {
            if (navigator.clipboard && navigator.clipboard.writeText) {
                await navigator.clipboard.writeText(value);
                copied = true;
            }
        } catch (clipboardError) {
            copied = false;
        }
        if (!copied) { copied = this.copyWithTextarea(value); }

        this.toast(copied ? 'Copied' : 'Copy failed',
            copied ? value : 'Select the value and copy it manually.',
            copied ? 'success' : 'error');
    }

    copyWithTextarea(value) {
        const host = this.template.querySelector('.copy-host');
        if (!host) { return false; }
        const textarea = document.createElement('textarea');
        textarea.value = value;
        textarea.setAttribute('readonly', '');
        textarea.style.position = 'fixed';
        textarea.style.top = '0';
        textarea.style.left = '0';
        textarea.style.opacity = '0';
        host.appendChild(textarea);
        let copied = false;
        try {
            textarea.focus();
            textarea.select();
            textarea.setSelectionRange(0, value.length);
            copied = document.execCommand('copy');
        } catch (copyError) {
            copied = false;
        } finally {
            host.removeChild(textarea);
        }
        return copied;
    }

    toast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}
