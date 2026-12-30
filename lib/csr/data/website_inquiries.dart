import 'package:cloud_firestore/cloud_firestore.dart';
import 'csr_models.dart';

/// Website backend creates one document per successful submission.
class WebsiteInquiries {
  WebsiteInquiries(this.db);
  final FirebaseFirestore db;
  CollectionReference<Map<String, dynamic>> get collection =>
      db.collection('websiteInquiries');
  Stream<List<TeamNotice>> watch() => collection
      .where('teamSeen', isEqualTo: false)
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            TeamNotice(
              id: 'inquiry-${doc.id}',
              inquiryId: doc.id,
              userId: '',
              title: 'Website inquiry · ${doc.data()['name'] ?? 'Visitor'}',
              body:
                  [
                        doc.data()['message'],
                        doc.data()['email'],
                        doc.data()['phone'],
                      ]
                      .whereType<String>()
                      .where((s) => s.trim().isNotEmpty)
                      .join('\n'),
              at:
                  dateFrom(doc.data()['createdAt']) ??
                  DateTime.fromMillisecondsSinceEpoch(0),
            ),
        ],
      );
  Future<void> markSeen(String id) =>
      collection.doc(id).update({'teamSeen': true});
}
