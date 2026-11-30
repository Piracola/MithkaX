//
//  topic_reply_accent_test.dart
//
//  A reply that quotes one of MY messages in a forum topic must carry MY
//  name colour on its reply marker. A topic switch restores the transcript
//  from a session snapshot and resolves its replies immediately; getMe is
//  still in flight at that point, so the marker used to keep the theme
//  fallback for ever. The identity must be patched in when getMe lands.
//

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mithka/chat/chat_view_model.dart';
import 'package:mithka/tdlib/td_client.dart';
import 'package:mithka/tdlib/td_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _chatId = -1004242;
const _topicId = 77;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Completer<Map<String, dynamic>> meGate;
  final updates = StreamController<Map<String, dynamic>>.broadcast();

  setUpAll(() {
    TdClient.shared.configureProxy(
      TdClientProxyTransport(
        accountSlot: 0,
        query: (request) async {
          switch (request['@type']) {
            case 'getMe':
              return meGate.future;
            case 'getChat':
              return {
                '@type': 'chat',
                'id': _chatId,
                'title': 'Topic forum',
                'type': {'@type': 'chatTypeSupergroup', 'supergroup_id': 1},
                'permissions': {
                  '@type': 'chatPermissions',
                  'can_send_basic_messages': true,
                },
                'view_as_topics': true,
              };
            case 'getChatHistory':
              return {'@type': 'messages', 'messages': <Object>[]};
            case 'getForumTopics':
              return {'@type': 'forumTopics', 'topics': <Object>[]};
            default:
              return {'@type': 'ok'};
          }
        },
        send: (_) async {},
        updates: updates.stream,
      ),
    );
  });

  tearDownAll(() async {
    await TdClient.shared.closeProxy();
    await updates.close();
  });

  test('a topic reply quoting me takes my accent once getMe lands', () async {
    SharedPreferences.setMockInitialValues({});
    await SharedPreferences.getInstance();
    meGate = Completer<Map<String, dynamic>>();

    final mine = ChatMessage(
      id: 10,
      isOutgoing: true,
      text: 'my message',
      date: 100,
      chatId: _chatId,
      forumTopicId: _topicId,
      senderName: 'Me',
    );
    final reply = ChatMessage(
      id: 11,
      isOutgoing: false,
      text: 'replying to you',
      date: 101,
      chatId: _chatId,
      forumTopicId: _topicId,
      replyToMessageId: 10,
      replyToChatId: _chatId,
    );
    final viewModel = ChatViewModel(
      chatId: _chatId,
      forumTopicId: _topicId,
      title: 'Topic forum',
      markReadOnOpen: false,
      sessionMessages: [reply, mine],
      sessionAnchoredHistory: true,
    );
    addTearDown(viewModel.dispose);

    viewModel.onAppear();
    await Future<void>.delayed(const Duration(milliseconds: 40));
    // The restored transcript has already resolved the quote while getMe was
    // still unanswered: that is the reported topic-only window.
    expect(
      viewModel.messageForId(11)!.replyToSenderAccentColorId,
      -1,
      reason: 'getMe has not answered yet',
    );

    meGate.complete({
      '@type': 'user',
      'id': 1,
      'first_name': 'Me',
      'accent_color_id': 5,
      'background_custom_emoji_id': 99,
    });
    await Future<void>.delayed(const Duration(milliseconds: 40));

    final anchor = viewModel.messageForId(11)!;
    expect(
      anchor.replyToSenderAccentColorId,
      5,
      reason: 'a reply quoting me must use my name colour',
    );
    expect(
      anchor.replyToSenderBackgroundEmojiId,
      99,
      reason: 'and my reply-header emoji',
    );
  });
}
