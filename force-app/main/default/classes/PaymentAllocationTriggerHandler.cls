/**
 * Keeps Invoice__c.Total_Paid__c correct and stops a payment from being over-allocated.
 *
 * Design decisions (Salesforce Mastery, A4, 21 Dec 2026):
 * - Payment__c and Payment_Allocation__c are Private. An agent can only see their own rows.
 * - From API 67.0, Apex database operations run in user mode by default. If this code ran as the
 *   agent, SUM() would only count the agent's own allocations and save a total that is too low,
 *   with no error. So this class is "without sharing", every query uses WITH SYSTEM_MODE, and the
 *   invoice update uses "update as system".
 * - Totals are always recalculated from the database (full SUM), never "old total + amount".
 *   Adding goes wrong when two loads touch the same invoice at the same time.
 * - When an allocation moves to another invoice, both the old and the new invoice are recalculated.
 */
public without sharing class PaymentAllocationTriggerHandler {

    public static void run() {
        if (Trigger.isBefore && (Trigger.isInsert || Trigger.isUpdate)) {
            preventOverAllocation((List<Payment_Allocation__c>) Trigger.new);
            return;
        }
        if (Trigger.isAfter) {
            if (Trigger.isUndelete) {
                // Restored rows are already back in the database, so they are checked here.
                preventOverAllocation((List<Payment_Allocation__c>) Trigger.new);
            }
            recalculateTotalPaid(collectInvoiceIds());
            reCalculateAllocatedAmount(collectPaymentIds());
        }
    }

    /**
     * Invoices whose Total Paid can have changed in this trigger run.
     */
    private static Set<Id> collectInvoiceIds() {
        Set<Id> invoiceIds = new Set<Id>();
        if (Trigger.isUpdate) {
            Map<Id, Payment_Allocation__c> oldMap = (Map<Id, Payment_Allocation__c>) Trigger.oldMap;

            for (Payment_Allocation__c allocation : (List<Payment_Allocation__c>) Trigger.new) {

                Payment_Allocation__c previous = oldMap.get(allocation.Id);
                Boolean invoiceChanged = allocation.Invoice__c != previous.Invoice__c;
                Boolean amountChanged = allocation.Amount_Allocated__c != previous.Amount_Allocated__c;
                if (invoiceChanged || amountChanged) {
                    invoiceIds.add(allocation.Invoice__c);
                    invoiceIds.add(previous.Invoice__c);
                }
            }

        } else {
            List<Payment_Allocation__c> rows = Trigger.isDelete
                ? (List<Payment_Allocation__c>) Trigger.old
                : (List<Payment_Allocation__c>) Trigger.new;
            for (Payment_Allocation__c allocation : rows) {
                invoiceIds.add(allocation.Invoice__c);
            }
        }
        invoiceIds.remove(null);
        return invoiceIds;
    }

 
    /**
     * Sets Total Paid on each invoice to the full SUM of its allocations.
     */
    @TestVisible
    private static void recalculateTotalPaid(Set<Id> invoiceIds) {
        if (invoiceIds == null || invoiceIds.isEmpty()) {
            return;
        }
        Map<Id, Decimal> totals = new Map<Id, Decimal>();
        for (Id invoiceId : invoiceIds) {
            totals.put(invoiceId, 0); // an invoice with no allocations left goes back to 0
        }
        for (AggregateResult row : [
            SELECT Invoice__c invoiceId, SUM(Amount_Allocated__c) allocated
            FROM Payment_Allocation__c
            WHERE Invoice__c IN :invoiceIds
            WITH SYSTEM_MODE
            GROUP BY Invoice__c
        ]) {
            Decimal allocated = (Decimal) row.get('allocated');
            totals.put((Id) row.get('invoiceId'), allocated == null ? 0 : allocated);
        }

        List<Invoice__c> invoicesToUpdate = new List<Invoice__c>();
        for (Id invoiceId : totals.keySet()) {
            invoicesToUpdate.add(new Invoice__c(Id = invoiceId, Total_Paid__c = totals.get(invoiceId)));
        }
        update as system invoicesToUpdate;
    }

    private static Set<Id> collectPaymentIds() {
        set<Id> paymentIds = new Set<Id>();
        
        if(Trigger.isInsert || Trigger.isUpdate || Trigger.isUndelete) {
            for (Payment_Allocation__c eachPA : (List<Payment_Allocation__c>) Trigger.new) {
                if(Trigger.isUpdate) {
                    Map<Id, Payment_Allocation__c> oldMap = (Map<Id, Payment_Allocation__c>)Trigger.OldMap;
                    if(eachPA.Amount_Allocated__c != oldMap.get(eachPA.Id).Amount_Allocated__c || eachPA.Payment__c != oldMap.get(eachPA.Id).Payment__c) {
                       paymentIds.add(eachPA.Payment__c);
                         if(eachPA.Payment__c != oldMap.get(eachPA.Id).Payment__c) {
                            paymentIds.add(oldMap.get(eachPA.Id).Payment__c);
                         }
                    } 
                   
                } else {
					paymentIds.add(eachPA.Payment__c);                    
                }
            }
        } else { 
            for (Payment_Allocation__c eachPA : (List<Payment_Allocation__c>) Trigger.old) {
                paymentIds.add(eachPA.Payment__c);
            }
        }
        
        return paymentIds;
    }

    public static void reCalculateAllocatedAmount(Set<Id> paymentIds) {
        if(paymentIds == null || paymentIds.isEmpty()) return;
      
        List<AggregateResult> allocationAggregate = [SELECT  Sum(Amount_Allocated__c) sumVal, Payment__c paymentIdVal from Payment_Allocation__c WHERE Payment__c IN :paymentIds WITH SYSTEM_MODE group by Payment__c];
        
        
        Map<Id, Decimal> paymentIdToAllocation = new Map<Id,Decimal>();
        for(Id eachId :paymentIds) {
            paymentIdToAllocation.put(eachId, 0);
        }

        for(AggregateResult ear :allocationAggregate) {
            Decimal allocatedSum = (decimal) ear.get('sumVal');
            Id paymentId = (Id)ear.get('paymentIdVal');
            paymentIdToAllocation.put(paymentId, allocatedSum != null? allocatedSum : 0);
        }

        List<Payment__c> paymentRecordsToUpdate = new List<Payment__c>();
        for(Id eachKey : paymentIdToAllocation.keySet()) {
            paymentRecordsToUpdate.add(new Payment__c(Id = eachKey, Allocated_Amount__c = paymentIdToAllocation.get(eachKey)));
        }

        if(!paymentRecordsToUpdate.isEmpty()) {
            update as system paymentRecordsToUpdate;
        }
    }

    /**
     * Adds an error to any allocation that would make its payment's allocations
     * add up to more than the payment amount.
     */
    private static void preventOverAllocation(List<Payment_Allocation__c> allocations) {
        Set<Id> paymentIds = new Set<Id>();
        Set<Id> rowsInThisRun = new Set<Id>();
        Map<Id, Decimal> incomingByPayment = new Map<Id, Decimal>();

        for (Payment_Allocation__c allocation : allocations) {
            if (allocation.Payment__c == null) {
                continue; // the required-field check reports this one
            }
            paymentIds.add(allocation.Payment__c);
            if (allocation.Id != null) {
                rowsInThisRun.add(allocation.Id);
            }
            Decimal amount = allocation.Amount_Allocated__c == null ? 0 : allocation.Amount_Allocated__c;
            Decimal soFar = incomingByPayment.containsKey(allocation.Payment__c)
                ? incomingByPayment.get(allocation.Payment__c)
                : 0;
            incomingByPayment.put(allocation.Payment__c, soFar + amount);
        }
        if (paymentIds.isEmpty()) {
            return;
        }

        // Rows already saved for these payments, not counting the rows in this run
        // (their new amounts are in incomingByPayment).
        Map<Id, Decimal> savedByPayment = new Map<Id, Decimal>();
        for (AggregateResult row : [
            SELECT Payment__c paymentId, SUM(Amount_Allocated__c) allocated
            FROM Payment_Allocation__c
            WHERE Payment__c IN :paymentIds AND Id NOT IN :rowsInThisRun
            WITH SYSTEM_MODE
            GROUP BY Payment__c
        ]) {
            Decimal allocated = (Decimal) row.get('allocated');
            savedByPayment.put((Id) row.get('paymentId'), allocated == null ? 0 : allocated);
        }

        Map<Id, Payment__c> payments = new Map<Id, Payment__c>([
            SELECT Id, Amount__c
            FROM Payment__c
            WHERE Id IN :paymentIds
            WITH SYSTEM_MODE
        ]);

        for (Payment_Allocation__c allocation : allocations) {
            Payment__c payment = payments.get(allocation.Payment__c);
            if (payment == null || payment.Amount__c == null) {
                continue;
            }
            Decimal saved = savedByPayment.containsKey(payment.Id) ? savedByPayment.get(payment.Id) : 0;
            Decimal total = saved + incomingByPayment.get(payment.Id);
            if (total > payment.Amount__c) {
                allocation.addError(
                    'Allocations for this payment (' + total.setScale(2) +
                    ') would be more than the payment amount (' + payment.Amount__c.setScale(2) + ').'
                );
            }  
        }
    }

        
}
