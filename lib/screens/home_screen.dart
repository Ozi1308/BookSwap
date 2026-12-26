import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../providers/book_provider.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BookProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('BookSwap Listings'),
        actions: [
          IconButton(
            icon: const Icon(Icons.chat_bubble_outline),
            tooltip: 'My chats',
            onPressed: () => context.push('/chats'),
          ),
          IconButton(
            icon: const Icon(Icons.fact_check),
            tooltip: 'AI evaluation',
            onPressed: () => context.push('/ai-eval'),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: provider.fetchBooks,
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Sign out',
            onPressed: () async {
              await provider.signOut();
              if (context.mounted) {
                context.go('/login');
              }
            },
          ),
        ],
      ),
      body: provider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : provider.books.isEmpty
              ? const Center(
                  child: Text('No textbook listings yet. Tap + to add one.'),
                )
              : ListView.builder(
                  itemCount: provider.books.length,
                  itemBuilder: (context, index) {
                    final book = provider.books[index];
                    return ListTile(
                      title: Text(book.title),
                      subtitle: Text(
                        '${book.author} · ${book.edition.isEmpty ? 'Standard' : book.edition} · ${book.condition}',
                      ),
                      trailing: Text('${book.price.toStringAsFixed(0)} TL'),
                      onTap: () => context.push('/book/${book.id}'),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.push('/add-book'),
        child: const Icon(Icons.add),
      ),
    );
  }
}