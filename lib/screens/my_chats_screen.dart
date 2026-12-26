import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../chat/chat_logic.dart';
import '../providers/chat_provider.dart';

class MyChatsScreen extends StatelessWidget {
  const MyChatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My chats')),
      body: _buildBody(context, context.watch<ChatProvider>()),
    );
  }

  Widget _buildBody(BuildContext context, ChatProvider provider) {
    final uid = provider.uid;
    if (uid == null) {
      return const Center(child: Text('Please sign in to see your chats.'));
    }
    if (provider.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    final error = provider.errorMessage;
    if (error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(error, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            TextButton(
              onPressed: provider.retry,
              child: const Text('Try again'),
            ),
          ],
        ),
      );
    }
    final chats = provider.chats;
    if (chats.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'No chats yet. Open a listing and tap "Message seller".',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView.builder(
      itemCount: chats.length,
      itemBuilder: (context, index) {
        final chat = chats[index];
        final other = otherPersonLabel(
          uid: uid,
          sellerId: chat.sellerId,
          buyerId: chat.buyerId,
        );
        return ListTile(
          title: Text(
            chat.bookTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            '$other · ${chat.lastMessage}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: Text(formatChatTime(chat.updatedAt)),
          onTap: () => context.push('/chats/${Uri.encodeComponent(chat.id)}'),
        );
      },
    );
  }
}
