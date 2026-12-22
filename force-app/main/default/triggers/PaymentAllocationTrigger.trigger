/**
 * One trigger per object. All logic lives in PaymentAllocationTriggerHandler.
 */
trigger PaymentAllocationTrigger on Payment_Allocation__c ( before insert, before update, after insert, after update, after delete, after undelete ) {

    if(Trigger.isAfter) {
        if(Trigger.isInsert || Trigger.isUpdate || Trigger.isDelete || Trigger.isUndelete) {
            PaymentAllocationTriggerHandler.run();
        }
    } 
     
}
