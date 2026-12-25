import 'package:dartz/dartz.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../core/error/failures.dart';
import '../../../auth/domain/entities/user_entity.dart';
import '../../domain/entities/chat_entities.dart';
import '../../domain/repositories/chat_repository.dart';

class ChatRepositoryImpl implements ChatRepository {
  final FirebaseFirestore firestore;
  final FirebaseAuth firebaseAuth;

  ChatRepositoryImpl({
    required this.firestore,
    required this.firebaseAuth,
  });

  @override
  Stream<List<ChatSummary>> getChats() {
    final currentUser = firebaseAuth.currentUser;
    if (currentUser == null) {
      return Stream.value([]);
    }

    return firestore
        .collection('chats')
        .where('participants', arrayContains: currentUser.uid)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) {
            final data = doc.data();
            final participants = List<String>.from(data['participants'] ?? []);
            final names = Map<String, dynamic>.from(data['participantNames'] ?? {});
            final photos = Map<String, dynamic>.from(data['participantPhotos'] ?? {});

            final otherUid = participants.firstWhere((id) => id != currentUser.uid, orElse: () => '');
            final otherName = names[otherUid] as String? ?? 'Teammate';
            final otherPhoto = photos[otherUid] as String? ?? '';

            final lastMessagePreview = data['lastMessage'] as String? ?? '';

            final lastTime = data['lastMessageTime'] as Timestamp?;
            final friendlyTime = lastTime != null ? _formatFriendlyTime(lastTime.toDate()) : '';

            final pins = Map<String, dynamic>.from(data['isPinned'] ?? {});
            final isPinned = pins[currentUser.uid] as bool? ?? false;

            final typing = Map<String, dynamic>.from(data['typingStatus'] ?? {});
            final isTyping = typing[otherUid] as bool? ?? false;

            final unread = Map<String, dynamic>.from(data['unreadCounts'] ?? {});
            final unreadCount = unread[currentUser.uid] as int? ?? 0;

            return ChatSummary(
              id: doc.id,
              name: otherName,
              lastMessagePreview: lastMessagePreview,
              timestamp: friendlyTime,
              isPinned: isPinned,
              status: ChatStatus.online,
              avatarUrl: otherPhoto,
              isTyping: isTyping,
              unreadCount: unreadCount,
            );
          }).toList();
        });
  }

  @override
  Stream<List<ChatMessage>> getMessages(String chatId) {
    final currentUser = firebaseAuth.currentUser;
    if (currentUser == null) {
      return Stream.value([]);
    }

    return firestore
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .orderBy('timestamp', descending: false)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) {
            final data = doc.data();
            final senderId = data['senderId'] as String? ?? '';
            final senderName = data['senderName'] as String? ?? 'Sender';
            final text = data['message'] as String? ?? '';
            final timestamp = data['timestamp'] as Timestamp?;

            final messageTime = timestamp != null ? _formatFriendlyTime(timestamp.toDate()) : '';
            final isMine = senderId == currentUser.uid;

            return ChatMessage(
              id: doc.id,
              sender: senderName,
              message: text,
              time: messageTime,
              isMine: isMine,
            );
          }).toList();
        });
  }

  @override
  Future<Either<Failure, void>> sendMessage(String chatId, String text) async {
    try {
      final currentUser = firebaseAuth.currentUser;
      if (currentUser == null) {
        return Left(ServerFailure('User is not authenticated'));
      }

      final userDoc = await firestore.collection('users').doc(currentUser.uid).get();
      final senderName = '${userDoc.data()?['firstName'] ?? ''} ${userDoc.data()?['lastName'] ?? ''}'.trim();
      final senderNameFinal = senderName.isNotEmpty ? senderName : (currentUser.email ?? 'User');

      final messageId = firestore.collection('chats').doc(chatId).collection('messages').doc().id;
      final timestamp = FieldValue.serverTimestamp();

      final messageData = {
        'id': messageId,
        'senderId': currentUser.uid,
        'senderName': senderNameFinal,
        'message': text,
        'timestamp': timestamp,
        'type': 'text',
      };

      final chatRef = firestore.collection('chats').doc(chatId);
      final batch = firestore.batch();

      batch.set(chatRef.collection('messages').doc(messageId), messageData);

      final chatDoc = await chatRef.get();
      final participants = List<String>.from(chatDoc.data()?['participants'] ?? []);
      final unreadCounts = Map<String, dynamic>.from(chatDoc.data()?['unreadCounts'] ?? {});
      for (final p in participants) {
        if (p != currentUser.uid) {
          unreadCounts[p] = (unreadCounts[p] as int? ?? 0) + 1;
        }
      }

      batch.update(chatRef, {
        'lastMessage': text,
        'lastSenderId': currentUser.uid,
        'lastMessageTime': timestamp,
        'unreadCounts': unreadCounts,
      });

      await batch.commit();

      if (chatId.contains('worldassets_support')) {
        _simulateSupportReply(chatId, text);
      }

      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, String>> startChatWith(UserEntity teammate) async {
    try {
      final currentUser = firebaseAuth.currentUser;
      if (currentUser == null) {
        return Left(ServerFailure('User is not authenticated'));
      }

      final userDoc = await firestore.collection('users').doc(currentUser.uid).get();
      final currentUserName = '${userDoc.data()?['firstName'] ?? ''} ${userDoc.data()?['lastName'] ?? ''}'.trim();
      final currentUserNameFinal = currentUserName.isNotEmpty ? currentUserName : (currentUser.email ?? 'User');
      final currentUserPhoto = userDoc.data()?['photoUrl'] as String? ?? '';

      final teammateName = '${teammate.firstName ?? ''} ${teammate.lastName ?? ''}'.trim();
      final teammateNameFinal = teammateName.isNotEmpty ? teammateName : teammate.email;
      final teammatePhoto = teammate.photoUrl ?? '';

      final ids = [currentUser.uid, teammate.id]..sort();
      final chatId = ids.join('_');

      final chatRef = firestore.collection('chats').doc(chatId);
      final doc = await chatRef.get();
      final isNewChat = !doc.exists;

      if (isNewChat) {
        await chatRef.set({
          'id': chatId,
          'participants': ids,
          'participantNames': {
            currentUser.uid: currentUserNameFinal,
            teammate.id: teammateNameFinal,
          },
          'participantPhotos': {
            currentUser.uid: currentUserPhoto,
            teammate.id: teammatePhoto,
          },
          'lastMessage': '',
          'lastSenderId': '',
          'lastMessageTime': FieldValue.serverTimestamp(),
          'unreadCounts': {
            currentUser.uid: 0,
            teammate.id: 0,
          },
          'typingStatus': {
            currentUser.uid: false,
            teammate.id: false,
          },
          'isPinned': {
            currentUser.uid: false,
            teammate.id: false,
          },
        });

        // Send a Firestore notification to the other user
        try {
          final notifRef = firestore
              .collection('users')
              .doc(teammate.id)
              .collection('notifications')
              .doc();
          await notifRef.set({
            'id': notifRef.id,
            'type': 'new_chat',
            'title': 'New Chat Request',
            'body': '$currentUserNameFinal started a conversation with you.',
            'senderName': currentUserNameFinal,
            'senderId': currentUser.uid,
            'chatId': chatId,
            'isRead': false,
            'createdAt': FieldValue.serverTimestamp(),
          });
        } catch (_) {
          // notification write failure should not block chat
        }
      }

      return Right(chatId);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }


  @override
  Future<Either<Failure, void>> markAsRead(String chatId) async {
    try {
      final currentUser = firebaseAuth.currentUser;
      if (currentUser == null) {
        return Left(ServerFailure('User is not authenticated'));
      }

      final chatRef = firestore.collection('chats').doc(chatId);
      final doc = await chatRef.get();
      if (doc.exists) {
        final unreadCounts = Map<String, dynamic>.from(doc.data()?['unreadCounts'] ?? {});
        unreadCounts[currentUser.uid] = 0;
        await chatRef.update({'unreadCounts': unreadCounts});
      }
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<UserEntity>>> getAllUsers() async {
    try {
      final currentUser = firebaseAuth.currentUser;
      if (currentUser == null) {
        return Left(ServerFailure('User is not authenticated'));
      }

      final userDoc = await firestore.collection('users').doc(currentUser.uid).get();
      final orgId = userDoc.data()?['orgId'] as String?;

      final QuerySnapshot<Map<String, dynamic>> userQuery;
      if (orgId != null) {
        userQuery = await firestore
            .collection('users')
            .where('orgId', isEqualTo: orgId)
            .get()
            .timeout(const Duration(seconds: 4));
      } else {
        userQuery = await firestore.collection('users').get().timeout(const Duration(seconds: 4));
      }

      final List<UserEntity> allUsers = userQuery.docs.map((doc) {
        final data = doc.data();
        return UserEntity(
          id: doc.id,
          email: data['email'] as String? ?? '',
          firstName: data['firstName'] as String?,
          lastName: data['lastName'] as String?,
          jobTitle: data['jobTitle'] as String?,
          role: data['role'] as String?,
          photoUrl: data['photoUrl'] as String?,
        );
      }).toList();
      return Right(allUsers);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  String _formatFriendlyTime(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);
    if (diff.inDays == 0) {
      final hour = date.hour > 12 ? date.hour - 12 : (date.hour == 0 ? 12 : date.hour);
      final amPm = date.hour >= 12 ? 'PM' : 'AM';
      final minute = date.minute.toString().padLeft(2, '0');
      return '$hour:$minute $amPm';
    } else if (diff.inDays == 1) {
      return 'Yesterday';
    } else if (diff.inDays < 7) {
      const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      return days[date.weekday - 1];
    } else {
      const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      return '${date.day} ${months[date.month - 1]}';
    }
  }

  @override
  Stream<bool> getTypingStatus(String chatId) {
    final currentUser = firebaseAuth.currentUser;
    if (currentUser == null) {
      return Stream.value(false);
    }
    return firestore
        .collection('chats')
        .doc(chatId)
        .snapshots()
        .map((snapshot) {
          if (!snapshot.exists) return false;
          final data = snapshot.data();
          if (data == null) return false;
          final participants = List<String>.from(data['participants'] ?? []);
          final otherUid = participants.firstWhere((id) => id != currentUser.uid, orElse: () => '');
          final typing = Map<String, dynamic>.from(data['typingStatus'] ?? {});
          return typing[otherUid] as bool? ?? false;
        });
  }

  void _simulateSupportReply(String chatId, String userText) async {
    try {
      final currentUser = firebaseAuth.currentUser;
      if (currentUser == null) return;

      // 1. Wait 1 second before showing typing indicator
      await Future.delayed(const Duration(seconds: 1));

      // 2. Set typingStatus.worldassets_support = true
      await firestore.collection('chats').doc(chatId).update({
        'typingStatus.worldassets_support': true,
      });

      // 3. Wait 2.5 seconds (simulating typing response)
      await Future.delayed(const Duration(milliseconds: 2500));

      // Determine response language and message
      final isArabic = RegExp(r'[\u0600-\u06FF]').hasMatch(userText);
      final query = userText.toLowerCase().trim();
      String response = '';

      if (isArabic) {
        if (query.contains('صيانه') || query.contains('صيانة') || query.contains('تصليح')) {
          response = 'مرحباً بك! بخصوص الصيانة، يمكنك تسجيل عملية صيانة جديدة لأي أصل من خلال الذهاب إلى علامة التبويب "الصيانة" والضغط على زر "إضافة صيانة". هل تواجه مشكلة في أصل معين؟';
        } else if (query.contains('تقرير') || query.contains('تقارير') || query.contains('تحميل') || query.contains('تصدير')) {
          response = 'مرحباً! يمكنك إنشاء وتصدير كافة التقارير (مثل تقرير الأصول الثابتة، الاستهلاك، أو الصيانات) من خلال قسم "التقارير" في القائمة الجانبية وتصديرها بصيغة PDF أو Excel.';
        } else if (query.contains('أصل') || query.contains('اصل') || query.contains('إضافة') || query.contains('اضافه') || query.contains('تسجيل')) {
          response = 'أهلاً بك! لتسجيل أصل جديد، اضغط على زر "تسجيل أصل" في القائمة أو شاشة الأصول، وقم بتعبئة بيانات الأصل. إذا كانت قيمة الأصل أقل من حد الرأسملة، فسيتم احتسابه كمصروف تلقائياً.';
        } else if (query.contains('سلام') || query.contains('مرحبا') || query.contains('أهلاً') || query.contains('اهلا') || query.contains('هلو')) {
          response = 'أهلاً بك في الدعم الفني لـ WorldAssets! كيف يمكنني مساعدتك اليوم في تتبع أصولك أو إدارة عمليات الصيانة؟';
        } else {
          response = 'شكراً لتواصلك مع الدعم الفني لـ WorldAssets. لقد تلقينا استفسارك وسيقوم أحد ممثلي الدعم بمراجعة التفاصيل والرد عليك في أقرب وقت.';
        }
      } else {
        if (query.contains('maintenance') || query.contains('repair') || query.contains('maint')) {
          response = 'Hello! Regarding maintenance, you can log a new service record by navigating to the "Maintenance" screen and tapping "Add Maintenance". Do you need help with a specific asset code?';
        } else if (query.contains('report') || query.contains('analytics') || query.contains('export') || query.contains('pdf')) {
          response = 'Hi there! You can generate and export all compliance reports (like Fixed Asset Register, Depreciation Schedules) from the "Reports" screen in the sidebar. Let me know if you face any issues exporting.';
        } else if (query.contains('register') || query.contains('add asset') || query.contains('new asset')) {
          response = 'Hello! To register a new asset, tap "Register Asset" on the dashboard or sidebar, and fill in the custodian and cost details. The system automatically handles depreciation based on category.';
        } else if (query.contains('hello') || query.contains('hi') || query.contains('hey')) {
          response = 'Hello from WorldAssets Support! How can I assist you today with tracking your assets or managing your work orders?';
        } else {
          response = 'Thank you for contacting WorldAssets Support. We have received your message and a support representative will get back to you shortly.';
        }
      }

      // 4. Save reply message
      final messageId = firestore.collection('chats').doc(chatId).collection('messages').doc().id;
      final timestamp = FieldValue.serverTimestamp();

      final messageData = {
        'id': messageId,
        'senderId': 'worldassets_support',
        'senderName': 'WorldAssets Support',
        'message': response,
        'timestamp': timestamp,
        'type': 'text',
      };

      final chatRef = firestore.collection('chats').doc(chatId);
      final batch = firestore.batch();

      batch.set(chatRef.collection('messages').doc(messageId), messageData);

      final chatDoc = await chatRef.get();
      final unreadCounts = Map<String, dynamic>.from(chatDoc.data()?['unreadCounts'] ?? {});
      unreadCounts[currentUser.uid] = (unreadCounts[currentUser.uid] as int? ?? 0) + 1;

      batch.update(chatRef, {
        'lastMessage': response,
        'lastSenderId': 'worldassets_support',
        'lastMessageTime': timestamp,
        'unreadCounts': unreadCounts,
        'typingStatus.worldassets_support': false,
      });

      await batch.commit();
    } catch (_) {
      // Quietly catch errors in background simulation
    }
  }
}
