/// Preview only. Live reminder timestamps always come from Firestore.
class GatewaySchedule {
  const GatewaySchedule();
  Map<String, DateTime> dates(DateTime accepted) {
    final first = accepted.toUtc().add(const Duration(hours: 24));
    return {'firstReminderDueAt': first, 'paymentNextActionAt': first};
  }
}
