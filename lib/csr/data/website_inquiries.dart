import 'package:cloud_firestore/cloud_firestore.dart';
import 'csr_models.dart';

class WebsiteInquiry {
  WebsiteInquiry(this.id, Map<String, dynamic> data)
    : name = _text(data['name'], 'Visitor'),
      message = _text(data['message']),
      email = _text(data['email']),
      phone = _text(data['phone']),
      service = _text(
        data['service'],
        _text(data['serviceTitle'], 'General enquiry'),
      ),
      at = dateFrom(data['createdAt']),
      seen = data['teamSeen'] == true,
      contacted = data['contactedAt'] != null;
  static String _text(Object? v, [String fallback = '']) =>
      v is String && v.trim().isNotEmpty ? v.trim() : fallback;
  final String id, name, message, email, phone, service;
  final DateTime? at;
  final bool seen, contacted;
  bool get unread => !seen && !contacted;

  Uri? get reply {
    if (!RegExp(
      r"^[a-zA-Z0-9._+'-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$",
    ).hasMatch(email))
      return null;
    final subject = service.replaceAll(RegExp(r'[\r\n]'), ' ');
    return Uri(
      scheme: 'mailto',
      path: email,
      query: 'subject=${Uri.encodeComponent("Re: $subject")}',
    );
  }
}

class WebsiteInquiries {
  WebsiteInquiries(this.db);
  final FirebaseFirestore db;
  CollectionReference<Map<String, dynamic>> get collection =>
      db.collection('websiteInquiries');
  Stream<List<WebsiteInquiry>> watch() => collection
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs) WebsiteInquiry(doc.id, doc.data()),
        ],
      );
  Future<void> markSeen(String id) =>
      collection.doc(id).update({'teamSeen': true});
  Future<void> markContacted(String id) => collection.doc(id).update({
    'teamSeen': true,
    'contactedAt': FieldValue.serverTimestamp(),
  });
}
