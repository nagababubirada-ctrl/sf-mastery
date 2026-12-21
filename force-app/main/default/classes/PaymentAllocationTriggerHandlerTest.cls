/**
 * Tests for PaymentAllocationTrigger, PaymentAllocationTriggerHandler and the
 * before-save flow Invoice_Set_Payment_Status (it runs when Apex updates the invoice).
 *
 * Test DML uses "as system" so the tests don't depend on the running admin's field access.
 * The agent test uses "as user" on purpose: it proves an agent can log payments with the
 * Collections_Agent permission set, and that Total Paid still counts rows the agent can't see.
 */
@IsTest
private class PaymentAllocationTriggerHandlerTest {

    @TestSetup
    static void makeData() {
        List<Invoice__c> invoices = new List<Invoice__c>{
            new Invoice__c(Amount__c = 1000, Status__c = 'Sent'),
            new Invoice__c(Amount__c = 500, Status__c = 'Sent')
        };
        insert as system invoices;
        insert as system new Payment__c(Amount__c = 1500, Payment_Date__c = Date.today());
    }

    // ---------- helpers ----------

    private static List<Invoice__c> invoices() {
        return [SELECT Id, Amount__c, Total_Paid__c, Status__c FROM Invoice__c WITH SYSTEM_MODE ORDER BY Amount__c DESC];
    }

    private static Invoice__c reload(Id invoiceId) {
        return [SELECT Id, Total_Paid__c, Status__c FROM Invoice__c WHERE Id = :invoiceId WITH SYSTEM_MODE];
    }

    // Total Paid as a number: a never-touched invoice counts as 0 even if the field is blank.
    private static Decimal paid(Id invoiceId) {
        Decimal value = reload(invoiceId).Total_Paid__c;
        return value == null ? 0 : value;
    }

    private static Payment__c payment() {
        return [SELECT Id FROM Payment__c WITH SYSTEM_MODE LIMIT 1];
    }

    private static Payment_Allocation__c allocation(Id paymentId, Id invoiceId, Decimal amount) {
        return new Payment_Allocation__c(Payment__c = paymentId, Invoice__c = invoiceId, Amount_Allocated__c = amount);
    }

    // ---------- tests ----------

    @IsTest
    static void insertSetsTotalPaidAndStatus() {
        Invoice__c big = invoices()[0]; // Amount 1000
        Id paymentId = payment().Id;

        Test.startTest();
        insert as system allocation(paymentId, big.Id, 400);
        Invoice__c afterFirst = reload(big.Id);
        insert as system allocation(paymentId, big.Id, 600);
        Test.stopTest();

        Assert.areEqual(400, afterFirst.Total_Paid__c, 'Total Paid after the first allocation');
        Assert.areEqual('Partially Paid', afterFirst.Status__c, 'Flow sets Partially Paid');
        Invoice__c afterSecond = reload(big.Id);
        Assert.areEqual(1000, afterSecond.Total_Paid__c, 'Total Paid after the second allocation');
        Assert.areEqual('Paid', afterSecond.Status__c, 'Flow sets Paid when Total Paid covers Amount');
    }

    @IsTest
    static void reparentRecalculatesOldAndNewInvoice() {
        List<Invoice__c> both = invoices();
        Payment_Allocation__c row = allocation(payment().Id, both[0].Id, 400);
        insert as system row;

        Test.startTest();
        row.Invoice__c = both[1].Id;
        update as system row;
        Test.stopTest();

        Invoice__c oldInvoice = reload(both[0].Id);
        Invoice__c newInvoice = reload(both[1].Id);
        Assert.areEqual(0, oldInvoice.Total_Paid__c, 'Old invoice loses the amount');
        Assert.areEqual('Sent', oldInvoice.Status__c, 'Flow moves an invoice with no payments back to Sent');
        Assert.areEqual(400, newInvoice.Total_Paid__c, 'New invoice gets the amount');
    }

    @IsTest
    static void deleteAndUndeleteRecalculate() {
        Invoice__c big = invoices()[0];
        Payment_Allocation__c row = allocation(payment().Id, big.Id, 400);
        insert as system row;

        Test.startTest();
        delete as system row;
        Decimal afterDelete = reload(big.Id).Total_Paid__c;
        undelete as system row;
        Test.stopTest();

        Assert.areEqual(0, afterDelete, 'Delete removes the amount');
        Assert.areEqual(400, reload(big.Id).Total_Paid__c, 'Undelete adds it back');
    }

    @IsTest
    static void overAllocationIsBlocked() {
        List<Invoice__c> both = invoices();
        Id paymentId = payment().Id; // Amount 1500
        insert as system allocation(paymentId, both[0].Id, 1000);

        Test.startTest();
        Database.SaveResult result = Database.insert(allocation(paymentId, both[1].Id, 600), false, AccessLevel.SYSTEM_MODE);
        Test.stopTest();

        Assert.isFalse(result.isSuccess(), '1000 + 600 is more than the 1500 payment');
        Assert.isTrue(
            result.getErrors()[0].getMessage().contains('more than the payment amount'),
            'Error explains why: ' + result.getErrors()[0].getMessage()
        );
        Assert.areEqual(0, paid(both[1].Id), 'Nothing was added to the second invoice');
    }

    @IsTest
    static void bulkInsertOf200Allocations() {
        List<Invoice__c> both = invoices();
        Payment__c bulkPayment = new Payment__c(Amount__c = 200, Payment_Date__c = Date.today());
        insert as system bulkPayment;

        List<Payment_Allocation__c> rows = new List<Payment_Allocation__c>();
        for (Integer i = 0; i < 200; i++) {
            rows.add(allocation(bulkPayment.Id, Math.mod(i, 2) == 0 ? both[0].Id : both[1].Id, 1));
        }

        Test.startTest();
        insert as system rows;
        Test.stopTest();

        Assert.areEqual(100, reload(both[0].Id).Total_Paid__c, '100 rows of 1 on the first invoice');
        Assert.areEqual(100, reload(both[1].Id).Total_Paid__c, '100 rows of 1 on the second invoice');
    }

    @IsTest
    static void agentTotalCountsAllocationsTheAgentCannotSee() {
        Invoice__c big = invoices()[0];

        // The admin's payment and allocation: Private, so the agent can't see them.
        insert as system allocation(payment().Id, big.Id, 300);

        User agent;
        System.runAs(new User(Id = UserInfo.getUserId())) { // setup-object DML in its own block
            agent = new User(
                Alias = 'agent1',
                Email = 'agent1@sfmastery.test',
                EmailEncodingKey = 'UTF-8',
                LastName = 'Agent',
                LanguageLocaleKey = 'en_US',
                LocaleSidKey = 'en_US',
                ProfileId = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1].Id,
                TimeZoneSidKey = 'Asia/Kolkata',
                Username = 'agent1.' + DateTime.now().getTime() + '@sfmastery.test'
            );
            insert agent;
            insert new PermissionSetAssignment(
                AssigneeId = agent.Id,
                PermissionSetId = [SELECT Id FROM PermissionSet WHERE Name = 'Collections_Agent' LIMIT 1].Id
            );
        }

        Integer rowsAgentCanSee;
        Test.startTest();
        System.runAs(agent) {
            Payment__c agentPayment = new Payment__c(Amount__c = 200, Payment_Date__c = Date.today());
            insert as user agentPayment;
            insert as user allocation(agentPayment.Id, big.Id, 200);
            rowsAgentCanSee = [SELECT COUNT() FROM Payment_Allocation__c WHERE Invoice__c = :big.Id WITH USER_MODE];
        }
        Test.stopTest();

        Assert.areEqual(1, rowsAgentCanSee, 'The agent sees only their own allocation');
        Assert.areEqual(500, reload(big.Id).Total_Paid__c, 'Total Paid counts both rows (300 + 200), not just the agent\'s');
    }
}
