/**
* Challenge 2: saves the payments that SAP sends every night.
* The setup is done. You write the body of load().
*/
public with sharing class SapPaymentLoader {
    
    /** One payment from the SAP file. */
    public class SapRow {
        public String sapPaymentNumber;
        public String sapCustomerNumber;
        public Decimal amount;
        public Date paymentDate;
        
        public SapRow(String sapPaymentNumber, String sapCustomerNumber, Decimal amount, Date paymentDate) {
            this.sapPaymentNumber = sapPaymentNumber;
            this.sapCustomerNumber = sapCustomerNumber;
            this.amount = amount;
            this.paymentDate = paymentDate;
        }
    }
    
    /** What happened to the file. */
    public class LoadResult {
        public Integer createdCount = 0;
        public Integer updatedCount = 0;
        public List<String> errors = new List<String>(); // each error must contain the SAP payment number, if there is one
    }
    
    public static LoadResult load(List<SapRow> sapRows) {
        LoadResult result = new LoadResult();
         
            
            List<Payment__c> paymentList = new List<Payment__c>();
            for(SapRow eachRow :sapRows) {
                if(String.isBlank(eachRow.sapPaymentNumber)) {
                    result.errors.add('This Row has no SAP Payment Number '+JSON.serialize(eachRow));
                    continue;
                }
                paymentList.add(new Payment__c(
                    SAP_Payment_Number__c = eachRow.sapPaymentNumber,
                    Amount__c =  eachRow.amount,
                    Payment_Date__c =  eachRow.paymentDate,
                    Customer__r = new Account(SAP_Customer_Number__c =  eachRow.sapCustomerNumber)
                ) );
            }
            
            if(!paymentList.isEmpty()) {
                List<Database.UpsertResult> saveResult = Database.upsert(paymentList, Payment__c.SAP_Payment_Number__c, false);
                for(Integer x = 0; x< saveResult.size(); x++) {
                    if(saveResult[x].isSuccess()) {
                        if(saveResult[x].isCreated()) {
                            result.createdCount += 1;
                        } else {
                            result.updatedCount += 1;
                        }
                    } else {
                        result.errors.add('This SAP Row failed after processing : Id - '+paymentList[x].SAP_Payment_Number__c+' With Errors - '+JSON.serialize(saveResult[x].getErrors()));
                    }
                    
                }
            }

     
        return result;
    }
}
