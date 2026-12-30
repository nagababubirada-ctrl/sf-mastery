// ===== Challenge 4 checker: permission set group for the collections team =====
// Run:  bash go.sh admin 4
// Only reads the setup of the org. It creates and changes nothing.

List<String> lines = new List<String>();

String check(String label, Object expected, Object actual) {
    Boolean ok = actual != null && String.valueOf(actual) == String.valueOf(expected);
    return (ok ? 'PASS  ' : 'FAIL  ') + label + ' (expected ' + expected + ', got ' + actual + ')';
}

// What one permission set allows on one object, in words: "Read, Create, Edit".
String accessOn(Id permissionSetId, String objectName) {
    List<String> allowed = new List<String>();
    for (ObjectPermissions access : [
        SELECT PermissionsRead, PermissionsCreate, PermissionsEdit, PermissionsDelete,
               PermissionsViewAllRecords, PermissionsModifyAllRecords
        FROM ObjectPermissions
        WHERE ParentId = :permissionSetId AND SobjectType = :objectName
    ]) {
        if (access.PermissionsRead) { allowed.add('Read'); }
        if (access.PermissionsCreate) { allowed.add('Create'); }
        if (access.PermissionsEdit) { allowed.add('Edit'); }
        if (access.PermissionsDelete) { allowed.add('Delete'); }
        if (access.PermissionsViewAllRecords) { allowed.add('View All'); }
        if (access.PermissionsModifyAllRecords) { allowed.add('Modify All'); }
    }
    return allowed.isEmpty() ? 'nothing' : String.join(allowed, ', ');
}

try {
    // ---- The group ----
    List<PermissionSetGroup> teamGroups = [SELECT Id, Status FROM PermissionSetGroup WHERE DeveloperName = 'Collections_Team'];
    lines.add(check('1. The group Collections_Team exists', 1, teamGroups.size()));
    Id teamGroupId = teamGroups.isEmpty() ? null : teamGroups[0].Id;

    Set<String> members = new Set<String>();
    for (PermissionSetGroupComponent part : [
        SELECT PermissionSetId, PermissionSet.Name FROM PermissionSetGroupComponent WHERE PermissionSetGroupId = :teamGroupId
    ]) {
        members.add(part.PermissionSet.Name);
    }
    lines.add(check('2. The group holds Collections Agent', true, members.contains('Collections_Agent')));
    lines.add(check('3. The group holds Customer Viewer', true, members.contains('Customer_Viewer')));
    lines.add(check('4. Salesforce has finished calculating the group', 'Updated',
        teamGroups.isEmpty() ? 'no group' : teamGroups[0].Status));

    // ---- What the group gives after muting ----
    Id combinedId;
    if (teamGroupId != null) {
        for (PermissionSet combined : [SELECT Id FROM PermissionSet WHERE PermissionSetGroupId = :teamGroupId LIMIT 1]) {
            combinedId = combined.Id;
        }
    }
    lines.add(check('5. Group access on Payment Allocation', 'Read, Create, Edit', accessOn(combinedId, 'Payment_Allocation__c')));
    lines.add(check('6. Group access on Payment', 'Read, Create, Edit', accessOn(combinedId, 'Payment__c')));
    lines.add(check('7. Group access on Invoice', 'Read', accessOn(combinedId, 'Invoice__c')));
    lines.add(check('8. Group access on Customer (Account)', 'Read', accessOn(combinedId, 'Account')));

    // ---- Other people keep what they have ----
    Id agentSetId;
    for (PermissionSet agentSet : [SELECT Id FROM PermissionSet WHERE Name = 'Collections_Agent' AND NamespacePrefix = null LIMIT 1]) {
        agentSetId = agentSet.Id;
    }
    lines.add(check('9. The Collections Agent permission set is unchanged on Payment Allocation', 'Read, Create, Edit, Delete',
        accessOn(agentSetId, 'Payment_Allocation__c')));

    // ---- The test user ----
    Set<Id> testUserIds = new Set<Id>();
    if (teamGroupId != null) {
        for (PermissionSetAssignment given : [
            SELECT AssigneeId FROM PermissionSetAssignment
            WHERE PermissionSetGroupId = :teamGroupId AND Assignee.IsActive = true AND AssigneeId != :UserInfo.getUserId()
        ]) {
            testUserIds.add(given.AssigneeId);
        }
    }
    lines.add(check('10. A test user (not you) has the group', true, !testUserIds.isEmpty()));

    // Everything the test user has: profile, permission sets and groups.
    Set<Id> allSetIds = new Set<Id>();
    for (PermissionSetAssignment given : [SELECT PermissionSetId FROM PermissionSetAssignment WHERE AssigneeId IN :testUserIds]) {
        allSetIds.add(given.PermissionSetId);
    }
    if (combinedId != null) {
        allSetIds.add(combinedId);
    }
    List<String> deleteSources = new List<String>();
    for (ObjectPermissions access : [
        SELECT Parent.Label FROM ObjectPermissions
        WHERE ParentId IN :allSetIds AND SobjectType = 'Payment_Allocation__c' AND PermissionsDelete = true
    ]) {
        deleteSources.add(access.Parent.Label);
    }
    String deleteAnswer = deleteSources.isEmpty() ? 'no' : 'yes, from: ' + String.join(deleteSources, ', ');
    lines.add(check('11. The test user can delete allocations', 'no', testUserIds.isEmpty() ? 'no test user' : deleteAnswer));

    Integer tooStrong = [
        SELECT COUNT() FROM PermissionSet
        WHERE Id IN :allSetIds AND (PermissionsModifyAllData = true OR PermissionsViewAllData = true)
    ];
    String strongAnswer = tooStrong == 0 ? 'no' : 'yes';
    lines.add(check('12. The test user has View All Data or Modify All Data', 'no', testUserIds.isEmpty() ? 'no test user' : strongAnswer));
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
System.debug(LoggingLevel.ERROR, 'Challenge 4: ' + (lines.size() - failures) + ' of ' + lines.size() + ' checks passed.');
