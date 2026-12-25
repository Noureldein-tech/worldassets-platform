import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../../auth/domain/entities/user_entity.dart';
import '../entities/chat_entities.dart';

abstract class ChatRepository {
  Stream<List<ChatSummary>> getChats();
  Stream<List<ChatMessage>> getMessages(String chatId);
  Future<Either<Failure, void>> sendMessage(String chatId, String text);
  Future<Either<Failure, String>> startChatWith(UserEntity teammate);
  Future<Either<Failure, void>> markAsRead(String chatId);
  Stream<bool> getTypingStatus(String chatId);
  Future<Either<Failure, List<UserEntity>>> getAllUsers();
}
