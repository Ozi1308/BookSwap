import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'chat/chat_repository.dart';
import 'firebase_options.dart';
import 'notifications/push_listener.dart';
import 'notifications/push_registration.dart';
import 'notifications/push_service.dart';
import 'providers/book_provider.dart';
import 'providers/chat_provider.dart';
import 'screens/add_book_screen.dart';
import 'screens/ai_eval_screen.dart';
import 'screens/book_detail_screen.dart';
import 'screens/chat_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/my_chats_screen.dart';

const String _appCheckDebugToken = String.fromEnvironment(
  'APP_CHECK_DEBUG_TOKEN',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  // Firebase AI Logic (Gemini) only accepts requests with a valid App Check
  // token. Until the app is on Google Play (Play Integrity), we use the debug
  // provider: its token must be added in the Firebase console under
  // App Check > Apps > Manage debug tokens. For a release build, pass a
  // registered token with --dart-define=APP_CHECK_DEBUG_TOKEN=<token>;
  // the token is never committed. See docs/RELEASE.md.
  await FirebaseAppCheck.instance.activate(
    providerAndroid: AndroidDebugProvider(
      debugToken: _appCheckDebugToken.isEmpty ? null : _appCheckDebugToken,
    ),
  );
  runApp(const BookSwapApp());
}

class BookSwapApp extends StatelessWidget {
  const BookSwapApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<BookProvider>(create: (_) => BookProvider()),
        Provider<ChatRepository>(create: (_) => FirestoreChatRepository()),
        ChangeNotifierProvider<ChatProvider>(
          create: (context) => ChatProvider(
            repository: context.read<ChatRepository>(),
            uidChanges: FirebaseAuth.instance
                .authStateChanges()
                .map((user) => user?.uid),
            initialUid: FirebaseAuth.instance.currentUser?.uid,
          ),
        ),
        Provider<PushRegistration>(
          create: (_) => PushRegistration(
            service: FirebasePushService(),
            store: FirestorePushTokenStore(),
            uidChanges: FirebaseAuth.instance
                .authStateChanges()
                .map((user) => user?.uid),
            initialUid: FirebaseAuth.instance.currentUser?.uid,
          ),
          dispose: (_, push) => push.dispose(),
        ),
      ],
      child: const BookSwapView(),
    );
  }
}

/// The app without its Firebase providers, so the integration test can run it
/// with fakes.
class BookSwapView extends StatefulWidget {
  const BookSwapView({super.key});

  @override
  State<BookSwapView> createState() => _BookSwapViewState();
}

class _BookSwapViewState extends State<BookSwapView> {
  late final GoRouter _router = _buildRouter(context.read<BookProvider>());

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  static GoRouter _buildRouter(BookProvider bookProvider) {
    return GoRouter(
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
        GoRoute(
          path: '/chats',
          builder: (context, state) => const MyChatsScreen(),
        ),
        GoRoute(
          path: '/chats/:chatId',
          builder: (context, state) {
            final chatId = state.pathParameters['chatId'] ?? '';
            return ChatScreen(chatId: chatId);
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'BookSwap',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
        useMaterial3: true,
      ),
      routerConfig: _router,
      builder: (context, child) =>
          PushListener(router: _router, child: child ?? const SizedBox()),
    );
  }
}
