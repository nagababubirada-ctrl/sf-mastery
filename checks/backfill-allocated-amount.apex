  Map<Id, Payment__c> paymentMap = new Map<Id, Payment__c>([SELECT Id FROM Payment__c with system_mode]);
  Set<Id> paymentIdSet = paymentMap.keySet();

  Map<Id, Decimal> paymentIdToAllocationAmount = new Map<Id, Decimal>();
  for(Id eachid :paymentIdSet) {
    paymentIdToAllocationAmount.put(eachid, 0);
  }

  List<AggregateResult> paymentAggregation = [SELECT Payment__c paymentIdVla, SUM(Amount_Allocated__c) allocationVal FROM Payment_Allocation__c WHERE Payment__c  IN :paymentIdSet WITH SYSTEM_MODE group by Payment__c];
  List<Payment__c> paymentsToUpdate = new List<Payment__c>();
  for(AggregateResult agr : paymentAggregation) {
    paymentIdToAllocationAmount.put( (Id)agr.get('paymentIdVla'), (Decimal)agr.get('allocationVal') );
  }
  
  for(Id eachPaymentId : paymentIdToAllocationAmount.keySet()) {
     paymentsToUpdate.add(new Payment__c(Id = eachPaymentId, Allocated_Amount__c = paymentIdToAllocationAmount.get(eachPaymentId)));
  }
  update as system paymentsToUpdate;