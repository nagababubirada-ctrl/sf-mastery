# Challenge 4: give the collections team only the access they need

A5 security. Hands-on block, 30 Dec 2026, 45 minutes. Clicks only, no code.

## The business problem

Ravi joins the collections team. Today an agent needs two permission sets, and an admin gives them one by one.
Finance also has a new rule: the collections team must not delete allocations. A deleted allocation changes what an invoice still owes.
Other people who have the Collections Agent permission set must keep the access they have today.

| Object | What Ravi must be able to do |
|---|---|
| Customer (Account) | Read |
| Invoice | Read |
| Payment | Read, create, edit |
| Payment Allocation | Read, create, edit. No delete |

## What is ready

| Permission set | What it gives |
|---|---|
| Collections Agent | Invoices, payments and allocations, with delete on allocations |
| Customer Viewer (new) | Read customers and their SAP number |

## What you build (use these exact names, so the script can find them)

**1. Permission set group:** label `Collections Team`, API name `Collections_Team`
- Holds both permission sets from the table above

**2. Muting permission set inside that group:** label `Collections Team Muted`, API name `Collections_Team_Muted`
- Takes away only what Finance does not allow
- Do not change the Collections Agent permission set

**3. A test user, Ravi**
- Profile: Minimum Access - Salesforce
- Use your own email. The username must look like an email and be unique in all of Salesforce
- Assign only the group. Do not assign the two permission sets directly

## Test it as Ravi

1. Setup, Users, click Login next to Ravi. No Login link? Look at Login Access Policies in Setup.
2. Ravi may not see an app for these objects. Open them by address: add `/lightning/o/Payment__c/list` or `/lightning/o/Payment_Allocation__c/list` after your org's address.
3. Create a payment, then an allocation for it. Both must work.
4. Try to delete the allocation. You should not find a way.
5. Log out as Ravi.

## Check it

```
bash go.sh admin 4
```

The group and the muting permission set are saved to Git. The user is not: users are data, not setup files.

## Explain it

1. Why mute inside the group, instead of changing the Collections Agent permission set?
2. An admin also gives Ravi the Collections Agent permission set directly. Can he delete allocations now? Why?
3. Ravi has Read on Payment, but he can't see a payment that Meera added. Is that a permission problem?
