import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../settings/domain/repositories/organization_repository.dart';
import '../../../auth/domain/entities/user_entity.dart';
import '../../domain/repositories/chat_repository.dart';
import 'chat_event.dart';
import 'chat_state.dart';

class ChatBloc extends Bloc<ChatEvent, ChatState> {
  final ChatRepository chatRepository;
  final OrganizationRepository organizationRepository;

  StreamSubscription? _chatsSubscription;
  StreamSubscription? _messagesSubscription;

  ChatBloc({
    required this.chatRepository,
    required this.organizationRepository,
  }) : super(ChatInitial()) {
    on<LoadChatsEvent>(_onLoadChats);
    on<UpdateChatsListEvent>(_onUpdateChatsList);
    on<StartChatWithTeammateEvent>(_onStartChatWithTeammate);
    on<LoadMessagesEvent>(_onLoadMessages);
    on<UpdateMessagesListEvent>(_onUpdateMessagesList);
    on<SendTextMessageEvent>(_onSendTextMessage);
    on<FetchTeammatesEvent>(_onFetchTeammates);
  }

  Future<void> _onLoadChats(LoadChatsEvent event, Emitter<ChatState> emit) async {
    emit(ChatLoading());
    await _chatsSubscription?.cancel();
    _chatsSubscription = chatRepository.getChats().listen(
      (chats) {
        add(UpdateChatsListEvent(chats));
      },
      onError: (e) {
        emit(ChatErrorState(e.toString()));
      },
    );
  }

  void _onUpdateChatsList(UpdateChatsListEvent event, Emitter<ChatState> emit) {
    List<dynamic> teammates = [];
    if (state is ChatsLoadedState) {
      teammates = (state as ChatsLoadedState).teammates;
    }
    emit(ChatsLoadedState(chats: event.chats, teammates: List.from(teammates)));
  }

  Future<void> _onStartChatWithTeammate(StartChatWithTeammateEvent event, Emitter<ChatState> emit) async {
    emit(ChatLoading());
    final result = await chatRepository.startChatWith(event.teammate);
    result.fold(
      (failure) => emit(ChatErrorState(failure.message)),
      (chatId) {
        final contactName = '${event.teammate.firstName ?? ''} ${event.teammate.lastName ?? ''}'.trim();
        emit(ChatStartedState(
          chatId: chatId,
          contactName: contactName.isNotEmpty ? contactName : event.teammate.email,
        ));
      },
    );
  }

  Future<void> _onLoadMessages(LoadMessagesEvent event, Emitter<ChatState> emit) async {
    emit(ChatLoading());
    await _messagesSubscription?.cancel();
    await chatRepository.markAsRead(event.chatId);
    
    _messagesSubscription = chatRepository.getMessages(event.chatId).listen(
      (messages) {
        add(UpdateMessagesListEvent(messages));
      },
      onError: (e) {
        emit(ChatErrorState(e.toString()));
      },
    );
  }

  void _onUpdateMessagesList(UpdateMessagesListEvent event, Emitter<ChatState> emit) {
    emit(MessagesLoadedState(event.messages));
  }

  Future<void> _onSendTextMessage(SendTextMessageEvent event, Emitter<ChatState> emit) async {
    final result = await chatRepository.sendMessage(event.chatId, event.text);
    result.fold(
      (failure) => emit(ChatErrorState(failure.message)),
      (_) {},
    );
  }

  Future<void> _onFetchTeammates(FetchTeammatesEvent event, Emitter<ChatState> emit) async {
    final result = await chatRepository.getAllUsers();
    result.fold(
      (failure) => emit(ChatErrorState(failure.message)),
      (members) {
        const supportMember = UserEntity(
          id: 'worldassets_support',
          email: 'support@worldassets.com',
          firstName: 'WorldAssets',
          lastName: 'Support',
          jobTitle: 'Technical Support Representative',
          role: 'Support',
          photoUrl: 'https://images.unsplash.com/photo-1573496359142-b8d87734a5a2?w=150',
        );
        final List<UserEntity> updatedMembers = [supportMember, ...members];

        if (state is ChatsLoadedState) {
          final current = state as ChatsLoadedState;
          emit(ChatsLoadedState(chats: current.chats, teammates: updatedMembers));
        } else {
          emit(ChatsLoadedState(chats: const [], teammates: updatedMembers));
        }
      },
    );
  }

  @override
  Future<void> close() {
    _chatsSubscription?.cancel();
    _messagesSubscription?.cancel();
    return super.close();
  }
}
