import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:customer_support_rag/services/api.dart';
import 'package:customer_support_rag/providers/settings_provider.dart';
import 'package:customer_support_rag/providers/chat_provider.dart';
import 'package:customer_support_rag/themes/app_theme.dart';
import 'package:customer_support_rag/screens/chat_screen.dart';
import 'package:customer_support_rag/screens/splash_screen.dart';

void main() async {
  // Ensure Flutter binding is initialized
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize dynamic Base URL configurations
  await Api.init();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider(create: (_) => ChatProvider()),
      ],
      child: const CustomerSupportApp(),
    ),
  );
}

class CustomerSupportApp extends StatelessWidget {
  const CustomerSupportApp({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);

    return MaterialApp(
      title: 'Customer Support RAG',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: settings.themeMode,
      home: const SplashScreen(nextScreen: ChatScreen()),
    );
  }
}
