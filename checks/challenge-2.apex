// ===== Challenge 2 checker: SapPaymentLoader.load() =====
// Run:  bash go.sh dev 2
// Creates test records, checks each requirement, prints PASS / FAIL,
// then rolls everything back so the org stays clean.

class CheckException extends Exception {}

List<String> lines = new List<String>();

String check(String label, Object expected, Object actual) {
    Boolean ok = actual != null && String.valueOf(actual) == String.valueOf(expected);
    return (ok ? 'PASS  ' : 'FAIL  ') + label + ' (expected ' + expected + ', got ' + actual + ')';
}

Integer savedCount(String prefix) {
    String likeText = prefix + '%';
    return [SELECT COUNT() FROM Payment__c WHERE SAP_Payment_Number__c LIKE :likeText];
}

Boolean anyErrorHas(SapPaymentLoader.LoadResult result, String text) {
    for (String message : result.errors) {
        if (message != null && message.contains(text)) {
            return true;
        }
    }
    return false;
}

Savepoint beforeChecks = Database.setSavepoint();
try {
    Date runDate = Date.today();
    Account customerA = new Account(Name = 'Checker A', SAP_Customer_Number__c = 'CHKCUST-A');
    Account customerB = new Account(Name = 'Checker B', SAP_Customer_Number__c = 'CHKCUST-B');
    insert new List<Account>{ customerA, customerB };

    // ---- First load ----
    List<SapPaymentLoader.SapRow> firstLoad = new List<SapPaymentLoader.SapRow>{
        new SapPaymentLoader.SapRow('CHK1-001', 'CHKCUST-A', 100, runDate),
        new SapPaymentLoader.SapRow('CHK1-002', 'CHKCUST-B', 200, runDate),
        new SapPaymentLoader.SapRow('CHK1-003', 'CHKCUST-A', 200, runDate)
    };
    SapPaymentLoader.LoadResult result = SapPaymentLoader.load(firstLoad);
    lines.add(check('1. First load: payments saved', 3, savedCount('CHK1-')));
    lines.add(check('2. First load: createdCount', 3, result.createdCount));
    List<Payment__c> found = [SELECT Customer__c FROM Payment__c WHERE SAP_Payment_Number__c = 'CHK1-002'];
    lines.add(check('3. Payment is linked to the right customer', customerB.Id, found.isEmpty() ? null : found[0].Customer__c));

    // ---- SAP sends the same list again, one amount changed ----
    firstLoad[0].amount = 150;
    result = SapPaymentLoader.load(firstLoad);
    lines.add(check('4. Same list again: still 3 payments, no duplicates', 3, savedCount('CHK1-')));
    lines.add(check('5. Same list again: updatedCount', 3, result.updatedCount));
    lines.add(check('6. Same list again: createdCount', 0, savedCount('CHK1-') == 0 ? null : result.createdCount));
    found = [SELECT Amount__c FROM Payment__c WHERE SAP_Payment_Number__c = 'CHK1-001'];
    lines.add(check('7. Changed amount is saved', true, !found.isEmpty() && found[0].Amount__c == 150));

    // ---- Bad rows mixed with good rows ----
    result = SapPaymentLoader.load(new List<SapPaymentLoader.SapRow>{
        new SapPaymentLoader.SapRow(null, 'CHKCUST-A', 7777, runDate),
        new SapPaymentLoader.SapRow('CHK2-GOOD1', 'CHKCUST-A', 10, runDate),
        new SapPaymentLoader.SapRow('CHK2-BAD', 'CHKCUST-UNKNOWN', 20, runDate),
        new SapPaymentLoader.SapRow('CHK2-GOOD2', 'CHKCUST-B', 30, runDate)
    });
    lines.add(check('8. Bad rows do not stop the 2 good rows', 2, savedCount('CHK2-')));
    lines.add(check('9. Two bad rows give two errors', 2, result.errors.size()));
    lines.add(check('10. The error names the row that failed', true, anyErrorHas(result, 'CHK2-BAD')));
    lines.add(check('11. The error does not blame a good row', true, !result.errors.isEmpty() && !anyErrorHas(result, 'CHK2-GOOD')));
    Integer noNumber = [SELECT COUNT() FROM Payment__c WHERE SAP_Payment_Number__c = null AND Amount__c = 7777 AND Customer__c = :customerA.Id];
    lines.add(check('12. Row with no SAP number is not saved', true, noNumber == 0 && !result.errors.isEmpty()));

    // ---- 200 rows ----
    List<SapPaymentLoader.SapRow> bigLoad = new List<SapPaymentLoader.SapRow>();
    for (Integer i = 0; i < 200; i++) {
        bigLoad.add(new SapPaymentLoader.SapRow('CHK3-' + i, 'CHKCUST-A', 1, runDate));
    }
    Integer dmlBefore = Limits.getDmlStatements();
    Integer queriesBefore = Limits.getQueries();
    SapPaymentLoader.load(bigLoad);
    Integer dmlUsed = Limits.getDmlStatements() - dmlBefore;
    Integer queriesUsed = Limits.getQueries() - queriesBefore;
    Integer bigSaved = savedCount('CHK3-');
    lines.add(check('13. 200 rows saved', 200, bigSaved));
    lines.add(check('14. 200 rows use 1 DML statement', 1, dmlUsed));
    lines.add(check('15. No SOQL query needed', 0, bigSaved == 0 ? null : queriesUsed));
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
System.debug(LoggingLevel.ERROR, 'Challenge 2: ' + (lines.size() - failures) + ' of ' + lines.size() + ' checks passed.');
