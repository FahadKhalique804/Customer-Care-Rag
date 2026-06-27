import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:customer_support_rag/providers/settings_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late TextEditingController _urlController;

  @override
  void initState() {
    super.initState();
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    _urlController = TextEditingController(text: settings.apiBaseUrl);
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  void _saveUrl() {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    settings.updateApiUrl(_urlController.text.trim());
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('API Base URL updated!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24.0),
        children: [
          // 1. Connection Config Card
          _buildCard(
            title: 'API Configuration',
            icon: Icons.lan_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'FastAPI Backend Base URL',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _urlController,
                        decoration: const InputDecoration(
                          hintText: 'http://localhost:8000/api',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.colorScheme.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      ),
                      onPressed: _saveUrl,
                      child: const Text('Save'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Use http://10.0.2.2:8000/api if running on Android Emulator.',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // 2. LLM Config Card
          _buildCard(
            title: 'LLM & Model Parameters',
            icon: Icons.psychology_rounded,
            child: Column(
              children: [
                // Model dropdown
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Groq LLM Model', style: TextStyle(fontWeight: FontWeight.w600)),
                    DropdownButton<String>(
                      value: settings.selectedModel,
                      onChanged: (String? newVal) {
                        if (newVal != null) settings.updateModel(newVal);
                      },
                      items: const [
                        DropdownMenuItem(
                          value: 'llama-3.3-70b-versatile',
                          child: Text('llama-3.3-70b-versatile'),
                        ),
                        DropdownMenuItem(
                          value: 'llama-3.1-8b-instant',
                          child: Text('llama-3.1-8b-instant'),
                        ),
                        DropdownMenuItem(
                          value: 'deepseek-r1-distill-llama-70b',
                          child: Text('deepseek-r1-distill-llama-70b'),
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(height: 24),
                // Temperature
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Temperature', style: TextStyle(fontWeight: FontWeight.w600)),
                        Text(settings.temperature.toStringAsFixed(1)),
                      ],
                    ),
                    Slider(
                      value: settings.temperature,
                      min: 0.0,
                      max: 1.0,
                      divisions: 10,
                      onChanged: (val) => settings.updateTemperature(val),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // 3. Retrieval Parameters
          _buildCard(
            title: 'Retrieval Settings',
            icon: Icons.search_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Top K Document Chunks', style: TextStyle(fontWeight: FontWeight.w600)),
                    Text(settings.topK.toString()),
                  ],
                ),
                Slider(
                  value: settings.topK.toDouble(),
                  min: 1,
                  max: 10,
                  divisions: 9,
                  onChanged: (val) => settings.updateTopK(val.toInt()),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // 4. Preferences & Styling
          _buildCard(
            title: 'App Preferences',
            icon: Icons.tune_rounded,
            child: Column(
              children: [
                // Dark mode toggle
                SwitchListTile(
                  title: const Text('Dark Mode Theme'),
                  value: settings.themeMode == ThemeMode.dark,
                  onChanged: (bool val) => settings.toggleTheme(val),
                  contentPadding: EdgeInsets.zero,
                ),
                const Divider(),
                // Language selection
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Interaction Language', style: TextStyle(fontWeight: FontWeight.w600)),
                    DropdownButton<String>(
                      value: settings.selectedLanguage,
                      onChanged: (String? newVal) {
                        if (newVal != null) settings.updateLanguage(newVal);
                      },
                      items: const [
                        DropdownMenuItem(value: 'en', child: Text('English')),
                        DropdownMenuItem(value: 'ur', child: Text('اردو (Urdu)')),
                        DropdownMenuItem(value: 'ar', child: Text('العربية (Arabic)')),
                        DropdownMenuItem(value: 'fr', child: Text('Français (French)')),
                        DropdownMenuItem(value: 'es', child: Text('Español (Spanish)')),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: theme.textTheme.titleLarge?.copyWith(fontSize: 16),
                ),
              ],
            ),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}
