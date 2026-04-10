import 'package:cloud_firestore/cloud_firestore.dart';

class DatabaseService {
  final String childId;
  DatabaseService({required this.childId});

  // Collection reference
  final CollectionReference activityCollection = FirebaseFirestore.instance.collection('activities');
  final CollectionReference alertsCollection = FirebaseFirestore.instance.collection('alerts');

  // Update activity log
  Future updateActivityLog(String appName, int timeSpentSeconds, String riskLevel) async {
    return await activityCollection.doc(childId).collection('sessions').add({
      'appName': appName,
      'timeSpentSeconds': timeSpentSeconds,
      'riskLevel': riskLevel,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  // Log an alert
  Future logAlert(String title, String description, String severity) async {
    return await alertsCollection.doc(childId).collection('history').add({
      'title': title,
      'description': description,
      'severity': severity, // e.g., 'Warning', 'Unsafe'
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  // Stream activity logs
  Stream<QuerySnapshot> get activities {
    return activityCollection.doc(childId).collection('sessions').orderBy('timestamp', descending: true).snapshots();
  }
  
  // Stream alerts
  Stream<QuerySnapshot> get alerts {
    return alertsCollection.doc(childId).collection('history').orderBy('timestamp', descending: true).snapshots();
  }
}
