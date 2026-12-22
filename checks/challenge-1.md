# Challenge 1: Unallocated Amount on Payment

A4 3.2 (advanced data model design). Hands-on block, 22 Dec 2026.

## Business need

Collections agents keep asking "how much of this payment is still free to allocate?" They want to see it on the payment record and filter list views by it.

## Requirements

1. A field `Payment__c.Unallocated_Amount__c` (Currency) that always equals **Amount minus the sum of Amount Allocated** of the payment's allocations.
2. It is correct after every change that can affect it:
   - an allocation is created, edited (new amount), deleted or undeleted
   - an allocation is moved to another invoice, or to another **payment**
   - the payment's own Amount changes
   - 200 allocations are saved in one go (bulk)
3. A new payment with no allocations shows its full Amount (not blank).
4. Users can read the field but can't type over it. Add it to both permission sets.
5. It counts **every** allocation, including ones the current user can't see (remember the Total Paid trap from 21 Dec).

## The design decision is yours

A roll-up summary field isn't possible here: Payment Allocation uses lookups, not master-detail. Pick one design, write down why, and what you give up. Options to think about:

- a stored field kept up to date by Apex
- a stored "Allocated Amount" kept by Apex, plus a formula field for Unallocated Amount
- something else you can defend

## When you're done

1. Retrieve what you built from the org and push it:
   ```
   sf project retrieve start --metadata CustomField:Payment__c.Unallocated_Amount__c
   git add . && git commit -m "Challenge 1: Unallocated Amount on Payment" && git push
   ```
   Retrieve anything else you created or changed too (Apex classes, other fields, permission sets, layouts).
2. Run the checker and paste the output:
   ```
   sf apex run --file checks/challenge-1.apex --target-org sfm-dev
   ```
   It creates test records, checks each requirement, prints PASS or FAIL per check, then rolls everything back.
3. Answer the block's questions in Growth OS.

The checker proves it works. The review of your pushed files checks the design (security, bulk safety, what breaks at scale).
