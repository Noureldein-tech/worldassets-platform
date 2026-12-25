import 'package:equatable/equatable.dart';
import '../../../auth/domain/entities/user_entity.dart';
import '../../domain/entities/chat_entities.dart';

abstract class ChatEvent extends Equatable {
  const ChatEvent();

  @override
  List<Object?> get props => [];
}

class LoadChatsEvent extends ChatEvent {}

class UpdateChatsListEvent extends ChatEvent {
  final List<ChatSummary> chats;
  const UpdateChatsListEvent(this.chats);

  @override
  List<Object?> get props => [chats];
}

class StartChatWithTeammateEvent extends ChatEvent {
  final UserEntity teammate;
  const StartChatWithTeammateEvent(this.teammate);

  @override
  List<Object?> get props => [teammate];
}

class LoadMessagesEvent extends ChatEvent {
  final String chatId;
  const LoadMessagesEvent(this.chatId);

  @override
  List<Object?> get props => [chatId];
}

class UpdateMessagesListEvent extends ChatEvent {
  final List<ChatMessage> messages;
  const UpdateMessagesListEvent(this.messages);

  @override
  List<Object?> get props => [messages];
}

class SendTextMessageEvent extends ChatEvent {
  final String chatId;
  final String text;
  const SendTextMessageEvent({required this.chatId, required this.text});

  @override
  List<Object?> get props => [chatId, text];
}

class FetchTeammatesEvent extends ChatEvent {
  final String orgId;
  const FetchTeammatesEvent(this.orgId);

  @override
  List<Object?> get props => [orgId];
}
