// Practice data for challenge 5: three payments that belong to you, not to Ravi.
// Run:  sf apex run --file checks/challenge-5-data.apex --target-org sfm-dev
// Safe to run again: it finds the same payments by SAP number and updates them.

List<Payment__c> payments = new List<Payment__c>{
    new Payment__c(SAP_Payment_Number__c = 'CH5-HYD-1', Team__c = 'Hyderabad', Amount__c = 1100, Payment_Date__c = Date.today()),
    new Payment__c(SAP_Payment_Number__c = 'CH5-HYD-2', Team__c = 'Hyderabad', Amount__c = 1200, Payment_Date__c = Date.today()),
    new Payment__c(SAP_Payment_Number__c = 'CH5-CHE-1', Team__c = 'Chennai', Amount__c = 1300, Payment_Date__c = Date.today())
};
upsert payments SAP_Payment_Number__c;
System.debug(LoggingLevel.ERROR, 'Ready: ' + payments.size() + ' practice payments.');
