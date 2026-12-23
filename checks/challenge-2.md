# Challenge 2: load SAP payments safely

A4 3.3 (data management). Hands-on block, 24 Dec 2026, 45 minutes.

## Business need

Every night SAP sends a list of payments. Sometimes the network drops and SAP sends the same list again. Finance wants no duplicates, no lost payments, and a clear message for each row that could not be saved.

## What is ready

- `Payment__c.SAP_Payment_Number__c` and `Account.SAP_Customer_Number__c`: both External ID and Unique
- `SapPaymentLoader.cls`: the class, with `load()` left empty for you

## What you write: the body of `load()` (about 20 lines)

1. A new SAP payment number creates a payment.
2. The same SAP payment number again updates that payment. It never creates a second one.
3. The payment is linked to the right customer, using the SAP customer number. **No SOQL query.**
4. One bad row (for example, an unknown customer) does not stop the good rows.
5. A row with no SAP payment number is not saved. It becomes an error.
6. `createdCount` and `updatedCount` are correct. Each failed row adds one error, and the error contains that row's SAP payment number.
7. 200 rows use one DML statement.

## Decide first (5 minutes)

- Which `Database` method, which match field, and all-or-nothing or not?
- How will you know which result belongs to which row? Rows you skipped in step 5 are not in the results.

## Check it

```
bash go.sh dev 2
```
