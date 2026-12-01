import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class GameProgressService {
  String? _loadedUid;
  bool _busy = false;

  Future<User> _getUser() async {
    final auth = FirebaseAuth.instance;
    final existing = auth.currentUser;

    if (existing != null) return existing;

    final result = await auth.signInAnonymously();

    if (result.user == null) {
      throw StateError('Authentication unavailable.');
    }

    return result.user!;
  }

  DocumentReference<Map<String, dynamic>> _document(
    String uid,
  ) {
    return FirebaseFirestore.instance
        .collection('hazard_hunter_progress')
        .doc(uid);
  }

  Future<Map<String, dynamic>> handle(
    Map<String, dynamic> request,
  ) async {
    if (_busy) {
      return {'status': 'busy'};
    }

    _busy = true;

    try {
      if (request['type'] == 'load') {
        _loadedUid = null;

        final user = await _getUser();

        final snapshot = await _document(user.uid).get(
          const GetOptions(source: Source.server),
        );

        if (FirebaseAuth.instance.currentUser?.uid != user.uid) {
          throw StateError('Player identity changed.');
        }

        final data = snapshot.data();

        if (data != null &&
            (data['schemaVersion'] != 1 ||
             !_validJson(data['campaign']) ||
             !_validJson(data['history']))) {
          throw StateError('Invalid saved progress.');
        }

        _loadedUid = user.uid;

        return {
          'status': 'loaded',
          'exists': snapshot.exists,
          'campaign': data?['campaign'],
          'history': data?['history'],
        };
      }

      if (request['type'] == 'save') {
        final uid = FirebaseAuth.instance.currentUser?.uid;

        if (uid == null || uid != _loadedUid) {
          return {'status': 'reload_required'};
        }

        final campaign = request['campaign'];
        final history = request['history'];

        if (!_validJson(campaign) || !_validJson(history)) {
          return {'status': 'invalid'};
        }

        final document = _document(uid);

        await FirebaseFirestore.instance.runTransaction<void>(
          (transaction) async {
            if (FirebaseAuth.instance.currentUser?.uid != uid) {
              throw StateError('Player identity changed.');
            }

            transaction.set(document, {
              'schemaVersion': 1,
              'campaign': campaign,
              'history': history,
              'updatedAt': FieldValue.serverTimestamp(),
            });
          },
        );

        return {'status': 'saved'};
      }

      return {'status': 'invalid'};
    } catch (_) {
      return {'status': 'unavailable'};
    } finally {
      _busy = false;
    }
  }

  bool _validJson(dynamic value) {
    if (value is! String || value.length > 16384) {
      return false;
    }

    try {
      return jsonDecode(value) is Map<String, dynamic>;
    } catch (_) {
      return false;
    }
  }
}