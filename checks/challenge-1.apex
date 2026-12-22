// ===== Challenge 1 checker: Payment__c.Unallocated_Amount__c =====
// Run:  sf apex run --file checks/challenge-1.apex --target-org sfm-dev
// Creates test records, checks each requirement, prints PASS / FAIL,
// then rolls everything back so the org stays clean.
// The field is read dynamically, so this script compiles even before the field exists.

class CheckException extends Exception {}

Decimal readUnallocated(Id paymentId) {
    List<SObject> rows = Database.query(
        'SELECT Unallocated_Amount__c FROM Payment__c WHERE Id = :paymentId WITH USER_MODE'
    );
    return (Decimal) rows[0].get('Unallocated_Amount__c');
}

String check(String label, Decimal expected, Decimal actual) {
    Boolean ok = actual != null && actual == expected;
    return (ok ? 'PASS  ' : 'FAIL  ') + label + ' (expected ' + expected + ', got ' + actual + ')';
}

List<String> lines = new List<String>();

// ---- Field exists, is readable, and users can't type over it ----
Schema.SObjectField unallocatedField =
    Schema.SObjectType.Payment__c.fields.getMap().get('unallocated_amount__c');
if (unallocatedField == null) {
    throw new CheckException('FAIL  Payment__c.Unallocated_Amount__c does not exist in this org. Deploy it, then run the checker again.');
}
Schema.DescribeFieldResult unallocatedDescribe = unallocatedField.getDescribe();
lines.add((unallocatedDescribe.isAccessible() ? 'PASS  ' : 'FAIL  ') + 'You can read the field (field access granted)');
lines.add((!unallocatedDescribe.isUpdateable() ? 'PASS  ' : 'FAIL  ') + 'You can\'t edit the field by hand (read-only)');

Savepoint beforeChecks = Database.setSavepoint();
try {
    Invoice__c invoiceA = new Invoice__c(Amount__c = 5000, Status__c = 'Sent');
    Invoice__c invoiceB = new Invoice__c(Amount__c = 5000, Status__c = 'Sent');
    insert new List<Invoice__c>{ invoiceA, invoiceB };

    Payment__c payment1 = new Payment__c(Amount__c = 1000, Payment_Date__c = Date.today());
    insert payment1;
    lines.add(check('1. New payment, no allocations: shows the full Amount', 1000, readUnallocated(payment1.Id)));

    Payment_Allocation__c alloc1 = new Payment_Allocation__c(Payment__c = payment1.Id, Invoice__c = invoiceA.Id, Amount_Allocated__c = 300);
    insert alloc1;
    lines.add(check('2. Insert allocation of 300', 700, readUnallocated(payment1.Id)));

    Payment_Allocation__c alloc2 = new Payment_Allocation__c(Payment__c = payment1.Id, Invoice__c = invoiceB.Id, Amount_Allocated__c = 200);
    insert alloc2;
    lines.add(check('3. Insert second allocation of 200', 500, readUnallocated(payment1.Id)));

    alloc1.Amount_Allocated__c = 400;
    update alloc1;
    lines.add(check('4. Edit allocation 300 -> 400', 400, readUnallocated(payment1.Id)));

    alloc2.Invoice__c = invoiceA.Id;
    update alloc2;
    lines.add(check('5. Move an allocation to another invoice (same payment)', 400, readUnallocated(payment1.Id)));

    delete alloc1;
    lines.add(check('6. Delete the 400 allocation', 800, readUnallocated(payment1.Id)));

    undelete alloc1;
    lines.add(check('7. Undelete it', 400, readUnallocated(payment1.Id)));

    payment1.Amount__c = 1200;
    update payment1;
    lines.add(check('8. Payment Amount 1000 -> 1200', 600, readUnallocated(payment1.Id)));

    Payment__c payment3 = new Payment__c(Amount__c = 100, Payment_Date__c = Date.today());
    insert payment3;
    Payment_Allocation__c alloc3 = new Payment_Allocation__c(Payment__c = payment3.Id, Invoice__c = invoiceB.Id, Amount_Allocated__c = 50);
    insert alloc3;
    alloc3.Payment__c = payment1.Id;
    update alloc3;
    lines.add(check('9a. Move an allocation to another payment: new payment goes down', 550, readUnallocated(payment1.Id)));
    lines.add(check('9b. Move an allocation to another payment: old payment goes back up', 100, readUnallocated(payment3.Id)));

    Payment__c payment2 = new Payment__c(Amount__c = 200, Payment_Date__c = Date.today());
    insert payment2;
    List<Payment_Allocation__c> bulkRows = new List<Payment_Allocation__c>();
    for (Integer i = 0; i < 200; i++) {
        bulkRows.add(new Payment_Allocation__c(Payment__c = payment2.Id, Invoice__c = invoiceB.Id, Amount_Allocated__c = 1));
    }
    insert bulkRows;
    lines.add(check('10. Bulk insert of 200 allocations of 1', 0, readUnallocated(payment2.Id)));
} catch (Exception e) {
    lines.add('FAIL  The checks stopped early: ' + e.getTypeName() + ': ' + e.getMessage());
} finally {
    Database.rollback(beforeChecks);
}

// Requirement 5 (allocations owned by other users) is checked in the code review,
// because this script runs as you, and you can see every record.

Integer failures = 0;
for (String line : lines) {
    System.debug(LoggingLevel.ERROR, line);
    if (line.startsWith('FAIL')) {
        failures++;
    }
}
String summary = 'Challenge 1: ' + (lines.size() - failures) + ' of ' + lines.size() + ' checks passed.';
System.debug(LoggingLevel.ERROR, summary);
if (failures > 0) {
    throw new CheckException(summary + ' Failed: ' + String.join(lines, ' | '));
}
