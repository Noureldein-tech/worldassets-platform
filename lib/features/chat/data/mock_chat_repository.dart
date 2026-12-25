import '../domain/entities/chat_entities.dart';

class MockChatRepository {
  const MockChatRepository();

  List<ChatSummary> fetchPinnedChats() {
    return const [];
  }

  List<ChatSummary> fetchRecentChats() {
    return const [];
  }

  List<ChatMessage> fetchMessages(String chatId) {
    return const [];
  }
}

