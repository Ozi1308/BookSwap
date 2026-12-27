import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../books/listing_logic.dart';
import '../notifications/push_registration.dart';
import '../providers/book_provider.dart';
import '../widgets/sold_label.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BookProvider>();
    final books = provider.books
        .where(
          (book) => matchesSearch(
            query: _search.text,
            title: book.title,
            author: book.author,
          ),
        )
        .toList();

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
              // Null in screen tests.
              await context.read<PushRegistration?>()?.unregister();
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
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: TextField(
                        controller: _search,
                        onChanged: (_) => setState(() {}),
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Search by title or author',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: _search.text.isEmpty
                              ? null
                              : IconButton(
                                  icon: const Icon(Icons.clear),
                                  tooltip: 'Clear search',
                                  onPressed: () => setState(_search.clear),
                                ),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ),
                    Expanded(
                      child: books.isEmpty
                          ? const Center(
                              child: Text('No listings match your search.'),
                            )
                          : ListView.builder(
                              itemCount: books.length,
                              itemBuilder: (context, index) =>
                                  _BookTile(book: books[index]),
                            ),
                    ),
                  ],
                ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.push('/add-book'),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _BookTile extends StatelessWidget {
  final BookListing book;

  const _BookTile({required this.book});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(book.title),
      subtitle: Text(
        '${book.author} · ${book.edition.isEmpty ? 'Standard' : book.edition} · ${book.condition}',
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (book.sold) ...[const SoldLabel(), const SizedBox(width: 8)],
          Text('${book.price.toStringAsFixed(0)} TL'),
        ],
      ),
      onTap: () => context.push('/book/${book.id}'),
    );
  }
}
