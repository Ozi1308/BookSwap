import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'firebase_options.dart';
import 'providers/book_provider.dart';
import 'screens/add_book_screen.dart';
import 'screens/ai_eval_screen.dart';
import 'screens/book_detail_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const BookSwapApp());
}

class BookSwapApp extends StatelessWidget {
  const BookSwapApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<BookProvider>(
      create: (_) => BookProvider(),
      child: Builder(
        builder: (context) {
          final bookProvider = context.read<BookProvider>();

          final router = GoRouter(
            initialLocation: '/login',
            redirect: (context, state) {
              final loggedIn = bookProvider.currentUser != null;
              final onLogin = state.matchedLocation == '/login';
              if (!loggedIn && !onLogin) return '/login';
              if (loggedIn && onLogin) return '/home';
              return null;
            },
            routes: <RouteBase>[
              GoRoute(
                path: '/login',
                builder: (context, state) => const LoginScreen(),
              ),
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomeScreen(),
              ),
              GoRoute(
                path: '/add-book',
                builder: (context, state) => const AddBookScreen(),
              ),
              GoRoute(
                path: '/ai-eval',
                builder: (context, state) => const AiEvalScreen(),
              ),
              GoRoute(
                path: '/book/:id',
                builder: (context, state) {
                  final id = state.pathParameters['id'] ?? '';
                  return BookDetailScreen(bookId: id);
                },
              ),
            ],
          );

          return MaterialApp.router(
            title: 'BookSwap',
            theme: ThemeData(
              colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
              useMaterial3: true,
            ),
            routerConfig: router,
          );
        },
      ),
    );
  }
}