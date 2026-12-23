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

        // 1. Turn each good row into a Payment__c. A row with no SAP payment number goes to errors instead.

        // 2. Save all payments in one go. One bad row must not stop the others.

        // 3. Count created and updated, and add one error for each payment that failed.

        return result;
    }
}
