import 'package:cloud_firestore/cloud_firestore.dart';

class FirebaseService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ==========================================
  // CHATBOT LOGGING & REAL-TIME (Module 3)
  // ==========================================

  // Log Chatbot interaction (Manglish Intent & Sentiment)
  Future<void> logChatbotInteraction({
    required String userId,
    required String userQuery,
    required String aiResponse,
    required String sentimentLabel,
  }) async {
    await _firestore.collection('Chatbot_Log').add({
      'UserID': userId,
      'UserQuery': userQuery,
      'AIResponse': aiResponse,
      'SentimentLabel': sentimentLabel,
      'Timestamp': FieldValue.serverTimestamp(),
    });
  }

  // Real-time stream to listen to chat history
  Stream<QuerySnapshot> getChatHistoryStream(String userId) {
    return _firestore
        .collection('Chatbot_Log')
        .where('UserID', isEqualTo: userId)
        .orderBy('Timestamp', descending: true)
        .snapshots();
  }
}