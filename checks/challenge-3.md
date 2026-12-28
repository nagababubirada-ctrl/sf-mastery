# Challenge 3: warn about a possible duplicate payment

A4 master data. Hands-on block, 28 Dec 2026, 45 minutes. Clicks only, no code.

## The business problem

Payments reach Salesforce in two ways: SAP sends them every night, and agents type them in by hand.
Sometimes an agent types a payment that is already there. The customer then looks like they paid twice.

| Payment | Who added it | Customer | Amount | Date | Same payment? |
|---|---|---|---|---|---|
| 1 | SAP | Acme | 5,000 | 28 Dec | |
| 2 | Agent Ravi | Acme | 5,000 | 28 Dec | Maybe. Warn Ravi |
| 3 | Agent Ravi | Acme | 5,000 | 29 Dec | No, different date |

A customer can really pay the same amount twice in one day. So the agent gets a warning, but can still save.

## What each thing does

| Thing | Its job |
|---|---|
| Duplicate Key (field, ready) | One text value that holds customer, amount and date together |
| Flow | Fills the key before the payment is saved |
| Matching rule | Says when two payments look the same: their keys are equal |
| Duplicate rule | Says what happens then: show a warning |

Why a key? Salesforce Help does not list Currency or Date as field types a matching rule can compare.

## What you build (use these exact names, so the script can find them)

**1. Flow `Payment_Set_Duplicate_Key`**
- Runs when a payment is created or updated, before it is saved
- Fills Duplicate Key from the customer, the amount and the date, for every payment, SAP ones too
- No customer: the key stays empty, because we can't tell whose payment it is
- If the amount changes later, the key changes too

**2. Matching rule `Payment_Same_Key`** on Payment
- Compares Duplicate Key, exact match. Two empty keys are not a match
- Activate it and wait until its status is Active

**3. Duplicate rule `Possible_Duplicate_Payment`** on Payment
- On create: allow, and show an alert
- On edit: allow, with no alert (our Apex also updates payments, and an alert would stop it)
- Does not run for a payment that comes from SAP. SAP can't click "Save anyway"
- Agents can only see their own payments, but must still be warned about a payment someone else added. One setting decides this
- Activate it

## Check it

```
bash go.sh admin 3
```

The checker can't test the setting about other people's payments. Claude checks that one in your files.

## Explain it

1. Why does the rule compare a text key?
2. How do SAP payments get saved without being stopped?
3. Payments saved before today have no key. What does that mean for the warning, and what would you do?
