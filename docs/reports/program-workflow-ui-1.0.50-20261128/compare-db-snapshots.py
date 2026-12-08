import json,sys
before=json.load(open(sys.argv[1],encoding='utf-8'))
after=json.load(open(sys.argv[2],encoding='utf-8'))
bt=before['tables']; at=after['tables']
changed=[name for name in sorted(set(bt)|set(at)) if bt.get(name)!=at.get(name)]
print(json.dumps({'integrityAfter':after['integrity'],'foreignKeyViolationsAfter':after['foreign_key_violations'],'schemaVersionBefore':before['schema_version'],'schemaVersionAfter':after['schema_version'],'changedTables':changed,'outboxStatesBefore':before['outbox_states'],'outboxStatesAfter':after['outbox_states'],'outboxTableUnchanged':bt.get('sync_outbox')==at.get('sync_outbox'),'membersBefore':bt['members']['count'],'membersAfter':at['members']['count'],'subscriptionsBefore':bt['subscriptions']['count'],'subscriptionsAfter':at['subscriptions']['count'],'paymentsBefore':bt['payments']['count'],'paymentsAfter':at['payments']['count'],'refundsBefore':bt['refunds']['count'],'refundsAfter':at['refunds']['count'],'attendanceBefore':bt['attendance_visits']['count'],'attendanceAfter':at['attendance_visits']['count'],'auditLogsBefore':bt['audit_logs']['count'],'auditLogsAfter':at['audit_logs']['count']},ensure_ascii=False,indent=2))
