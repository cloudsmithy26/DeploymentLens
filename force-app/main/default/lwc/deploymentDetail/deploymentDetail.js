import { LightningElement, api } from 'lwc';
import getDeploymentDetails from '@salesforce/apex/DeploymentOverviewController.getDeploymentDetails';
import { callApexWithRetry } from 'c/apexCalloutRetry';

const SUCCESS_COLUMNS = [
    { label: 'Type', fieldName: 'componentType', initialWidth: 180, sortable: true },
    { label: 'Name', fieldName: 'fullName', sortable: true },
    { label: 'File', fieldName: 'fileName', sortable: true },
    { label: 'Action', fieldName: 'action', initialWidth: 110, sortable: true }
];

const SORT_ASCENDING = 'asc';

// Case-insensitive, natural ("Class2" before "Class10"); blank values sort last.
function compareText(firstValue, secondValue) {
    const firstText = firstValue || '';
    const secondText = secondValue || '';
    if (!firstText || !secondText) {
        return firstText ? -1 : secondText ? 1 : 0;
    }
    return firstText.localeCompare(secondText, undefined, { sensitivity: 'base', numeric: true });
}

const FAILURE_COLUMNS = [
    { label: 'Type', fieldName: 'componentType', initialWidth: 180 },
    { label: 'Name', fieldName: 'fullName' },
    { label: 'Problem Type', fieldName: 'problemType', initialWidth: 130 },
    { label: 'Problem', fieldName: 'problem', wrapText: true }
];

const TEST_COLUMNS = [
    { label: 'Test Class', fieldName: 'apexClassName', initialWidth: 220 },
    { label: 'Method', fieldName: 'methodName' },
    { label: 'Outcome', fieldName: 'outcome', initialWidth: 100,
        cellAttributes: { class: { fieldName: 'outcomeClass' } } },
    { label: 'Time (ms)', fieldName: 'timeMs', type: 'number', initialWidth: 110 },
    { label: 'Message', fieldName: 'message', wrapText: true }
];

export default class DeploymentDetail extends LightningElement {
    successColumns = SUCCESS_COLUMNS;
    failureColumns = FAILURE_COLUMNS;
    testColumns = TEST_COLUMNS;

    detail;
    error;
    isLoading = false;
    filterTerm = '';
    successSortedBy;
    successSortDirection = SORT_ASCENDING;

    _deploymentId;

    @api
    get deploymentId() { return this._deploymentId; }
    set deploymentId(value) {
        this._deploymentId = value;
        if (value) { this.load(); }
    }

    get statusLabel() { return this.detail ? this.detail.status : ''; }

    get statusBadgeClass() {
        if (!this.detail) { return ''; }
        if (this.detail.status === 'Succeeded') { return 'slds-badge slds-theme_success'; }
        if (this.detail.status === 'Failed') { return 'slds-badge slds-theme_error'; }
        return 'slds-badge';
    }

    get successes() {
        return (this.detail?.componentSuccesses || []).map((component, index) => ({
            ...component,
            key: `s-${index}`,
            action: component.created ? 'Created'
                : component.deleted ? 'Deleted'
                : component.changed ? 'Changed'
                : 'No change'
        }));
    }

    get filteredSuccesses() {
        const term = this.filterTerm.toLowerCase();
        const matchingSuccesses = !term ? this.successes : this.successes.filter(
            (component) =>
                (component.fullName || '').toLowerCase().includes(term) ||
                (component.componentType || '').toLowerCase().includes(term)
        );
        return this.sortComponents(matchingSuccesses);
    }

    sortComponents(listComponents) {
        if (!this.successSortedBy) { return listComponents; }
        const sortField = this.successSortedBy;
        const directionFactor = this.successSortDirection === SORT_ASCENDING ? 1 : -1;
        // Ties keep the next column's order so equal Types are grouped by Name.
        return [...listComponents].sort((firstComponent, secondComponent) =>
            directionFactor * compareText(firstComponent[sortField], secondComponent[sortField])
            || compareText(firstComponent.fullName, secondComponent.fullName));
    }

    handleSuccessSort(event) {
        this.successSortedBy = event.detail.fieldName;
        this.successSortDirection = event.detail.sortDirection;
    }

    get failures() {
        return (this.detail?.componentFailures || []).map((component, index) => ({ ...component, key: `f-${index}` }));
    }

    get tests() {
        const passedTests = (this.detail?.testSuccesses || []).map((testResult, index) => ({
            ...testResult, key: `tp-${index}`, outcomeClass: 'slds-text-color_success'
        }));
        const failedTests = (this.detail?.testFailures || []).map((testResult, index) => ({
            ...testResult, key: `tf-${index}`, outcomeClass: 'slds-text-color_error'
        }));
        return [...failedTests, ...passedTests];
    }

    get successTabLabel() { return `Successes (${this.successes.length})`; }
    get failureTabLabel() { return `Failures (${this.failures.length})`; }
    get testTabLabel() { return `Apex Tests (${this.tests.length})`; }

    handleFilterChange(event) {
        this.filterTerm = event.detail.value || '';
    }

    async load() {
        this.isLoading = true;
        this.error = undefined;
        this.detail = undefined;
        try {
            this.detail = await callApexWithRetry(getDeploymentDetails, { deploymentId: this._deploymentId });
        } catch (caughtError) {
            this.error = (caughtError && caughtError.body && caughtError.body.message)
                || 'Unable to load deployment detail.';
        } finally {
            this.isLoading = false;
        }
    }
}
