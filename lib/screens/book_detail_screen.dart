import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../books/listing_logic.dart';
import '../chat/chat_logic.dart';
import '../providers/book_provider.dart';
import '../providers/chat_provider.dart';
import '../widgets/sold_label.dart';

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
                  if (book.sold) ...[
                    const SizedBox(height: 8),
                    const SoldLabel(),
                  ],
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
                  if (canMarkAsSold(
                    uid: uid,
                    ownerId: book.ownerId,
                    sold: book.sold,
                  )) ...[
                    const SizedBox(height: 16),
                    _MarkAsSoldButton(bookId: book.id),
                  ],
                  if (uid != null &&
                      !book.sold &&
                      canMessageSeller(uid, book.ownerId)) ...[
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

class _MarkAsSoldButton extends StatefulWidget {
  final String bookId;

  const _MarkAsSoldButton({required this.bookId});

  @override
  State<_MarkAsSoldButton> createState() => _MarkAsSoldButtonState();
}

class _MarkAsSoldButtonState extends State<_MarkAsSoldButton> {
  bool _saving = false;

  Future<void> _confirmAndSave() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Is this book sold?'),
        content: const Text(
          'It will be shown as sold to buyers. You cannot undo this.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _saving = true);
    final saved = await context.read<BookProvider>().markAsSold(widget.bookId);
    // After a success this button is usually gone already.
    if (!mounted) return;
    setState(() => _saving = false);
    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(kMarkAsSoldError)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: _saving ? null : _confirmAndSave,
      child: Text(_saving ? 'Saving...' : 'Mark as sold'),
    );
  }
}
