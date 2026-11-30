import '../../tdlib/td_models.dart';

/// Whether [messages] at [index] should paint the sender's name above its
/// bubble in a group transcript.
///
/// Telegram draws the author once per run: consecutive messages from the same
/// sender share one header, and a date/time gap, a service message, or a change
/// of sender starts a new run. A message from us never carries a group header.
bool showsSenderNameForMessage({
  required List<ChatMessage> messages,
  required int index,
  required bool isGroup,
  required int separatorGap,
}) {
  if (!isGroup || index < 0 || index >= messages.length) return false;
  final message = messages[index];
  if (message.isOutgoing || message.senderName == null) return false;
  if (index == 0) return true;
  final previous = messages[index - 1];
  if (message.date - previous.date > separatorGap) return true;
  if (message.forumTopicId != previous.forumTopicId) return true;
  if (previous.isService || previous.isOutgoing) return true;
  final previousSender = previous.senderId;
  final sender = message.senderId;
  if (previousSender != null && sender != null) {
    return previousSender != sender;
  }
  return previous.senderName != message.senderName;
}

/// Whether [messages] at [index] should paint the sender's avatar beside its
/// bubble. Telegram shows one avatar per run: the first message carries it,
/// and later messages from the same sender (same date/topic run) do not repeat
/// it. A gap, service message, direction switch or sender change starts a new
/// run. This applies in private chats too, where the repeated peer avatar was
/// as noisy as the repeated name in groups.
bool showsAvatarForMessage({
  required List<ChatMessage> messages,
  required int index,
  required int separatorGap,
}) {
  if (index < 0 || index >= messages.length) return false;
  if (index == 0) return true;
  final message = messages[index];
  final previous = messages[index - 1];
  if (message.isService || previous.isService) return true;
  if (message.date - previous.date > separatorGap) return true;
  if (message.forumTopicId != previous.forumTopicId) return true;
  if (message.isOutgoing != previous.isOutgoing) return true;
  final previousSender = previous.senderId;
  final sender = message.senderId;
  if (previousSender != null && sender != null) {
    return previousSender != sender;
  }
  return previous.senderName != message.senderName;
}
