# sf-mastery

Salesforce DX project for Nagababu's Salesforce Mastery hands-on work. Git is the source of truth: a Developer Edition org is deleted after 45 days without a login, so any org can be rebuilt from this repo.

## Module 1: Collections (Invoices, Payments, Allocations)

Designed in the A4 (data modelling) session, 21 Dec 2026.

| Object | Org-wide default | Purpose |
|---|---|---|
| `Invoice__c` | Public Read Only | A bill sent to a customer |
| `Payment__c` | Private | Money received; agents see only their own |
| `Payment_Allocation__c` | Private | Junction: how much of one payment pays one invoice |

Design decisions:

- **Lookups, not master-detail, on the allocation.** Master-detail would make allocations follow the invoice's sharing, so every agent who can see an invoice would see every allocation. Assumption: the business confirmed allocations are as private as payments.
- **"Don't allow deletion" on both lookups.** An invoice or payment with allocations can't be deleted, so no payment is ever left without its invoice.
- **Total Paid is kept by Apex** (`PaymentAllocationTriggerHandler`), not a roll-up summary, because roll-ups need master-detail. The handler is `without sharing`, queries `WITH SYSTEM_MODE` and saves with `update as system`. From API 67.0 Apex runs in user mode by default, so without this an agent's save would sum only the allocations they can see and store a total that is too low, with no error.
- **Full recalculation, never "old total + amount"**, and both invoices are recalculated when an allocation moves.
- **Over-allocation is blocked**: a payment's allocations can't add up to more than the payment.
- **Status** (Partially Paid, Paid, back to Sent) is set by the before-save flow `Invoice_Set_Payment_Status`.
- **Total Paid is read-only** in both permission sets.

Still to add: a nightly reconciliation job that recalculates every invoice and reports differences.

## Challenges

Hands-on challenges live in `checks/`. Each one has a requirements file (`challenge-N.md`) and a checker script (`challenge-N.apex`). Build the solution in your org, retrieve it into Git, push, then run the checker:

```
sf apex run --file checks/challenge-1.apex --target-org sfm-dev
```

The checker prints PASS or FAIL per requirement and rolls back its test records.

## Deploy to a Developer Edition org

1. Create a free Developer Edition org at developer.salesforce.com (Browse Trials).
2. Log in from VS Code's terminal: `sf org login web --alias sfm-dev`
3. Deploy: `sf project deploy start --source-dir force-app --target-org sfm-dev`
4. Give yourself access to the new fields: `sf org assign permset --name Collections_Admin --target-org sfm-dev`
5. Run the tests: `sf apex run test --class-names PaymentAllocationTriggerHandlerTest --target-org sfm-dev --result-format human --wait 10`
6. Open the org: `sf org open --target-org sfm-dev`
