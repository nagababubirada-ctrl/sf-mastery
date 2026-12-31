// ===== Challenge 5 checker: one team's payments, read only =====
// Run:  bash go.sh admin 5
// Only reads the org. It creates and changes nothing.

List<String> lines = new List<String>();

String check(String label, Object expected, Object actual) {
    Boolean ok = actual != null && String.valueOf(actual) == String.valueOf(expected);
    return (ok ? 'PASS  ' : 'FAIL  ') + label + ' (expected ' + expected + ', got ' + actual + ')';
}

try {
    // ---- The starting point ----
    String openToAll = [SELECT InternalSharingModel FROM EntityDefinition WHERE QualifiedApiName = 'Payment__c' LIMIT 1].InternalSharingModel;
    lines.add(check('1. Payments are still Private for everyone else', 'Private', openToAll));

    Set<Id> hyderabadIds = new Set<Id>();
    Set<Id> chennaiIds = new Set<Id>();
    for (Payment__c payment : [
        SELECT Id, Team__c FROM Payment__c
        WHERE SAP_Payment_Number__c IN ('CH5-HYD-1', 'CH5-HYD-2', 'CH5-CHE-1') AND OwnerId = :UserInfo.getUserId()
    ]) {
        if (payment.Team__c == 'Hyderabad') { hyderabadIds.add(payment.Id); }
        if (payment.Team__c == 'Chennai') { chennaiIds.add(payment.Id); }
    }
    lines.add(check('2. Practice payments: Hyderabad and Chennai', '2 and 1', hyderabadIds.size() + ' and ' + chennaiIds.size()));

    // ---- The public group ----
    Id readersId;
    for (Group readers : [SELECT Id FROM Group WHERE DeveloperName = 'Hyderabad_Payment_Readers' AND Type = 'Regular' LIMIT 1]) {
        readersId = readers.Id;
    }
    lines.add(check('3. The public group Hyderabad_Payment_Readers exists', true, readersId != null));

    // Ravi = the active user, not you, who has the group from challenge 4.
    Id raviId;
    for (PermissionSetAssignment given : [
        SELECT AssigneeId FROM PermissionSetAssignment
        WHERE PermissionSetGroup.DeveloperName = 'Collections_Team' AND Assignee.IsActive = true AND AssigneeId != :UserInfo.getUserId()
        ORDER BY Assignee.CreatedDate LIMIT 1
    ]) {
        raviId = given.AssigneeId;
    }
    Integer raviInGroup = 0;
    if (readersId != null && raviId != null) {
        raviInGroup = [SELECT COUNT() FROM GroupMember WHERE GroupId = :readersId AND UserOrGroupId = :raviId];
    }
    lines.add(check('4. Ravi is in the public group', 1, raviInGroup));

    // ---- What the sharing rule did ----
    Integer sharedByRule = 0;
    Set<String> levels = new Set<String>();
    if (readersId != null) {
        for (Payment__Share share : [
            SELECT ParentId, AccessLevel FROM Payment__Share
            WHERE ParentId IN :hyderabadIds AND UserOrGroupId = :readersId AND RowCause = 'Rule'
        ]) {
            sharedByRule++;
            levels.add(share.AccessLevel);
        }
    }
    lines.add(check('5. Hyderabad payments shared with the group by a rule', 2, sharedByRule));
    lines.add(check('6. The rule gives', 'Read', levels.isEmpty() ? 'nothing' : String.join(new List<String>(levels), ', ')));

    // ---- What Ravi can really do ----
    Integer canRead = 0;
    Integer canEdit = 0;
    Integer canReadChennai = 0;
    Set<Id> allIds = new Set<Id>(hyderabadIds);
    allIds.addAll(chennaiIds);
    if (raviId != null && !allIds.isEmpty()) {
        for (UserRecordAccess result : [
            SELECT RecordId, HasReadAccess, HasEditAccess FROM UserRecordAccess WHERE UserId = :raviId AND RecordId IN :allIds
        ]) {
            if (hyderabadIds.contains(result.RecordId)) {
                if (result.HasReadAccess) { canRead++; }
                if (result.HasEditAccess) { canEdit++; }
            } else if (result.HasReadAccess) {
                canReadChennai++;
            }
        }
    }
    lines.add(check('7. Hyderabad payments Ravi can read', 2, canRead));
    lines.add(check('8. Hyderabad payments Ravi can edit', 0, raviId == null ? -1 : canEdit));
    lines.add(check('9. Chennai payments Ravi can read', 0, raviId == null || chennaiIds.isEmpty() ? -1 : canReadChennai));

    // ---- No master key ----
    Set<Id> raviSetIds = new Set<Id>();
    for (PermissionSetAssignment given : [SELECT PermissionSetId FROM PermissionSetAssignment WHERE AssigneeId = :raviId]) {
        raviSetIds.add(given.PermissionSetId);
    }
    Integer masterKeys = [
        SELECT COUNT() FROM ObjectPermissions
        WHERE ParentId IN :raviSetIds AND SobjectType = 'Payment__c'
        AND (PermissionsViewAllRecords = true OR PermissionsModifyAllRecords = true)
    ];
    lines.add(check('10. Ravi has View All or Modify All on Payment', 'no', raviId == null ? 'no Ravi' : (masterKeys == 0 ? 'no' : 'yes')));
} catch (Exception e) {
    lines.add('FAIL  The checks stopped early: ' + e.getTypeName() + ': ' + e.getMessage());
}

Integer failures = 0;
for (String line : lines) {
    System.debug(LoggingLevel.ERROR, line);
    if (line.startsWith('FAIL')) {
        failures++;
    }
}
System.debug(LoggingLevel.ERROR, 'Challenge 5: ' + (lines.size() - failures) + ' of ' + lines.size() + ' checks passed.');
