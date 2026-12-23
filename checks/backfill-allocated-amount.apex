Set<Id> paymentIds = new Map<Id, Payment__c>([SELECT Id FROM Payment__c]).keySet();
PaymentAllocationTriggerHandler.reCalculateAllocatedAmount(paymentIds);
System.debug('Payments recalculated: ' + paymentIds.size());
