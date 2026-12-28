// ===== Challenge 3 checker: possible duplicate payment warning =====
// Run:  bash go.sh admin 3
// Creates test records, checks each requirement, prints PASS / FAIL,
// then rolls everything back so the org stays clean.

List<String> lines = new List<String>();

String check(String label, Object expected, Object actual) {
    Boolean ok = actual != null && String.valueOf(actual) == String.valueOf(expected);
    return (ok ? 'PASS  ' : 'FAIL  ') + label + ' (expected ' + expected + ', got ' + actual + ')';
}

// Saves one payment and says what happened: SAVED, WARNED or the error code.
String save(Payment__c payment, Boolean saveAnyway) {
    Database.DMLOptions options = new Database.DMLOptions();
    options.optAllOrNone = false;
    options.duplicateRuleHeader.allowSave = saveAnyway;
    Database.SaveResult result = Database.insert(payment, options);
    if (result.isSuccess()) {
        return 'SAVED';
    }
    String code = String.valueOf(result.getErrors()[0].getStatusCode());
    return code == 'DUPLICATES_DETECTED' ? 'WARNED' : code + ': ' + result.getErrors()[0].getMessage();
}

String keyOf(Id paymentId) {
    return [SELECT Duplicate_Key__c FROM Payment__c WHERE Id = :paymentId].Duplicate_Key__c;
}

Savepoint beforeChecks = Database.setSavepoint();
try {
    Date day1 = Date.today();
    Account customerA = new Account(Name = 'Checker A', SAP_Customer_Number__c = 'CHK3CUST-A');
    Account customerB = new Account(Name = 'Checker B', SAP_Customer_Number__c = 'CHK3CUST-B');
    insert new List<Account>{ customerA, customerB };

    // ---- An agent types payments ----
    Payment__c first = new Payment__c(Customer__c = customerA.Id, Amount__c = 5000, Payment_Date__c = day1);
    lines.add(check('1. First payment is saved, no warning', 'SAVED', save(first, false)));
    String firstKey = first.Id == null ? null : keyOf(first.Id);
    lines.add(check('2. The flow filled Duplicate Key', true, String.isNotBlank(firstKey)));
    lines.add(check('3. Same customer, amount and date: warning', 'WARNED',
        save(new Payment__c(Customer__c = customerA.Id, Amount__c = 5000, Payment_Date__c = day1), false)));
    Payment__c savedAnyway = new Payment__c(Customer__c = customerA.Id, Amount__c = 5000, Payment_Date__c = day1);
    lines.add(check('4. The agent can still choose Save anyway', 'SAVED', save(savedAnyway, true)));
    lines.add(check('5. Different amount: no warning', 'SAVED',
        save(new Payment__c(Customer__c = customerA.Id, Amount__c = 5001, Payment_Date__c = day1), false)));
    lines.add(check('6. Different date: no warning', 'SAVED',
        save(new Payment__c(Customer__c = customerA.Id, Amount__c = 5000, Payment_Date__c = day1.addDays(-1)), false)));
    lines.add(check('7. Different customer: no warning', 'SAVED',
        save(new Payment__c(Customer__c = customerB.Id, Amount__c = 5000, Payment_Date__c = day1), false)));

    // ---- No customer ----
    Payment__c noCustomer = new Payment__c(Amount__c = 777, Payment_Date__c = day1);
    save(noCustomer, false);
    lines.add(check('8. No customer: the key stays empty', true, noCustomer.Id != null && String.isBlank(keyOf(noCustomer.Id))));
    lines.add(check('9. Two payments with no customer: no warning', 'SAVED',
        save(new Payment__c(Amount__c = 777, Payment_Date__c = day1), false)));

    // ---- SAP ----
    List<SapPaymentLoader.SapRow> sapRows = new List<SapPaymentLoader.SapRow>{
        new SapPaymentLoader.SapRow('CHK3-SAP1', 'CHK3CUST-A', 5000, day1),
        new SapPaymentLoader.SapRow('CHK3-SAP2', 'CHK3CUST-B', 6000, day1)
    };
    SapPaymentLoader.LoadResult loaded = SapPaymentLoader.load(sapRows);
    lines.add(check('10. SAP payments are saved, even one that looks like a duplicate', 2, loaded.createdCount));
    lines.add(check('11. An agent types a payment SAP already sent: warning', 'WARNED',
        save(new Payment__c(Customer__c = customerB.Id, Amount__c = 6000, Payment_Date__c = day1), false)));
    loaded = SapPaymentLoader.load(sapRows);
    lines.add(check('12. SAP sends the same list again: 2 updated', 2, loaded.updatedCount));

    // ---- Later changes ----
    String newKey;
    if (first.Id != null) {
        update new Payment__c(Id = first.Id, Amount__c = 5500);
        newKey = keyOf(first.Id);
    }
    lines.add(check('13. Amount changed: the key changed too', true, String.isNotBlank(newKey) && newKey != firstKey));
    Invoice__c invoice = new Invoice__c(Amount__c = 1000, Status__c = 'Sent');
    insert invoice;
    String allocated = 'not tested, check 4 failed';
    if (savedAnyway.Id != null) {
        Database.SaveResult result = Database.insert(
            new Payment_Allocation__c(Payment__c = savedAnyway.Id, Invoice__c = invoice.Id, Amount_Allocated__c = 100), false);
        allocated = result.isSuccess() ? 'SAVED' : result.getErrors()[0].getMessage();
    }
    lines.add(check('14. A payment saved anyway can still be allocated', 'SAVED', allocated));
} catch (Exception e) {
    lines.add('FAIL  The checks stopped early: ' + e.getTypeName() + ': ' + e.getMessage());
} finally {
    Database.rollback(beforeChecks);
}

Integer failures = 0;
for (String line : lines) {
    System.debug(LoggingLevel.ERROR, line);
    if (line.startsWith('FAIL')) {
        failures++;
    }
}
System.debug(LoggingLevel.ERROR, 'Challenge 3: ' + (lines.size() - failures) + ' of ' + lines.size() + ' checks passed.');
