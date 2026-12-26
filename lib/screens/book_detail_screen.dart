import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../chat/chat_logic.dart';
import '../providers/book_provider.dart';
import '../providers/chat_provider.dart';

class BookDetailScreen extends StatelessWidget {
  final String bookId;

  const BookDetailScreen({super.key, required this.bookId});

  @override
  Widget build(BuildContext context) {
    final book = context.watch<BookProvider>().findBookById(bookId);
    final uid = context.select<ChatProvider, String?>((p) => p.uid);

    return Scaffold(
      appBar: AppBar(title: const Text('Book Details')),
      body: book == null
          ? const Center(child: Text('Listing not found.'))
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    book.title,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text('Author: ${book.author.isEmpty ? 'N/A' : book.author}'),
                  const SizedBox(height: 4),
                  Text('Edition: ${book.edition.isEmpty ? 'N/A' : book.edition}'),
                  const SizedBox(height: 4),
                  Text('Condition: ${book.condition}'),
                  const SizedBox(height: 4),
                  Text('Price: ${book.price.toStringAsFixed(0)} TL'),
                  const SizedBox(height: 4),
                  Text('Seller ID: ${book.ownerId}'),
                  if (uid != null && canMessageSeller(uid, book.ownerId)) ...[
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      icon: const Icon(Icons.chat_bubble_outline),
                      label: const Text('Message seller'),
                      onPressed: () {
                        final chatId = chatIdFor(book.id, uid);
                        context.push('/chats/${Uri.encodeComponent(chatId)}');
                      },
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}