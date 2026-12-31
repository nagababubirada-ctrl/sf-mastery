# Challenge 5: let Ravi read one team's payments

A5 security, topic 4.2. Hands-on block, 31 Dec 2026, 45 minutes. Clicks only, no code.

## The business problem

The Hyderabad team is behind with its work. Ravi must check their payments every day.
Payments are Private, so today he sees only his own. The manager wants three things:

| Payments | Ravi today | Ravi after this |
|---|---|---|
| His own | Read and edit | Read and edit |
| Hyderabad team | Nothing | **Read only** |
| Chennai team | Nothing | Nothing |

More people may join Ravi next month. Adding them must not need a new rule.

## What is ready

- A new field on Payment: `Team` (Hyderabad or Chennai)
- Practice payments that you own: two for Hyderabad, one for Chennai. Create them with one command:

```
sf apex run --file checks/challenge-5-data.apex --target-org sfm-dev
```

## What you build (use these exact names, so the script can find them)

**1. Public group:** label `Hyderabad Payment Readers`, name `Hyderabad_Payment_Readers`. Ravi is a member.

**2. Sharing rule on Payment:** label `Hyderabad Team Payments`, name `Hyderabad_Team_Payments`
- It shares only what the manager allows, with the public group

Do not change: the org-wide default of Payment, the permission sets, the group from challenge 4.

## Test it as Ravi

1. Before you build: log in as Ravi and open the Payments list. Count the practice payments he sees.
2. After you build: log in as Ravi again. He must see two of the three.
3. Open a Hyderabad payment and try to change it.

## Check it

```
bash go.sh admin 5
```

The public group and the sharing rule are saved to Git. The members of the group are not: they are data.

## Explain it

1. Why a sharing rule, and not View All on Payment?
2. Ravi's permission set group gives Edit on Payment. Why can't he edit a Hyderabad payment?
3. Someone changes a payment's Team from Hyderabad to Chennai. What happens to Ravi's access?
