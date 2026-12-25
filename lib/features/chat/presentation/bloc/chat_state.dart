import 'package:equatable/equatable.dart';
import '../../../auth/domain/entities/user_entity.dart';
import '../../domain/entities/chat_entities.dart';

abstract class ChatState extends Equatable {
  const ChatState();

  @override
  List<Object?> get props => [];
}

class ChatInitial extends ChatState {}

class ChatLoading extends ChatState {}

class ChatsLoadedState extends ChatState {
  final List<ChatSummary> chats;
  final List<UserEntity> teammates;
  const ChatsLoadedState({required this.chats, this.teammates = const []});

  @override
  List<Object?> get props => [chats, teammates];
}

class MessagesLoadedState extends ChatState {
  final List<ChatMessage> messages;
  const MessagesLoadedState(this.messages);

  @override
  List<Object?> get props => [messages];
}

class ChatErrorState extends ChatState {
  final String message;
  const ChatErrorState(this.message);

  @override
  List<Object?> get props => [message];
}

class ChatStartedState extends ChatState {
  final String chatId;
  final String contactName;
  const ChatStartedState({required this.chatId, required this.contactName});

  @override
  List<Object?> get props => [chatId, contactName];
}
