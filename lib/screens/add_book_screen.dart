import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../ai/book_tools.dart';
import '../ai/condition_classifier.dart';
import '../ai/mock_price_assistant.dart';
import '../ai/price_agent.dart';
import '../ai/price_rules.dart';
import '../providers/book_provider.dart';

class AddBookScreen extends StatefulWidget {
  const AddBookScreen({super.key});

  @override
  State<AddBookScreen> createState() => _AddBookScreenState();
}

class _AddBookScreenState extends State<AddBookScreen> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _authorController = TextEditingController();
  final TextEditingController _editionController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();
  String _condition = 'Good';

  // AI helpers (Track A: condition model on the phone, Track B: Gemini).
  final ConditionClassifier _classifier = ConditionClassifier();
  Uint8List? _photo;
  bool _aiBusy = false;
  String? _aiMessage;
  ConditionPrediction? _conditionPrediction;
  AgentResult? _priceResult;

  @override
  void initState() {
    super.initState();
    _classifier.load().then((_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _authorController.dispose();
    _editionController.dispose();
    _priceController.dispose();
    _classifier.close();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final file = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1024,
      imageQuality: 85,
    );
    if (file == null) {
      return;
    }
    final bytes = await file.readAsBytes();
    if (!mounted) {
      return;
    }
    setState(() {
      _photo = bytes;
      _aiBusy = true;
      _aiMessage = 'Reading the cover...';
      _conditionPrediction = null;
    });

    // Track A: our own model, on the phone (no network).
    final prediction = _classifier.classify(bytes);

    // Track B: Gemini reads the cover and returns structured JSON.
    String message;
    try {
      final info = await CoverRecognizer().recognize(
        bytes,
        file.mimeType ?? 'image/jpeg',
      );
      if (info == null) {
        message = 'Could not read the cover. Please type the details.';
      } else {
        if (info.title.isNotEmpty) _titleController.text = info.title;
        if (info.author.isNotEmpty) _authorController.text = info.author;
        if (info.edition.isNotEmpty) _editionController.text = info.edition;
        message = 'AI filled in the details. Please check them.';
      }
    } catch (e) {
      message = 'Cover recognition failed: $e';
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _aiBusy = false;
      _aiMessage = message;
      _conditionPrediction = prediction;
      if (prediction != null && kConditions.contains(prediction.label)) {
        _condition = prediction.label;
      }
    });
  }

  Future<void> _suggestPrice() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter the book title first.')),
      );
      return;
    }
    setState(() {
      _aiBusy = true;
      _aiMessage = 'Asking the price assistant...';
      _priceResult = null;
    });
    final listings = FirestoreListingSource();
    final edition = _editionController.text.trim();
    var result = await PriceAgent(listings: listings).ask(
      'I want to sell "$title"'
      '${edition.isEmpty ? '' : ', $edition'}'
      ' in $_condition condition. What price should I ask?',
    );
    String? message;
    if (result.error != null) {
      debugPrint('PriceAgent error: ${result.error}');
      // Gemini is not reachable: fall back to the mock assistant.
      message = 'Gemini is not available, using offline mode.';
      try {
        result = await MockPriceAssistant(listings).suggest(
          title: title,
          edition: edition,
          condition: _condition,
        );
      } catch (e) {
        message = 'Price suggestion failed: $e';
      }
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _aiBusy = false;
      _aiMessage = message;
      _priceResult = result;
    });
  }

  void _usePrice(Map<String, Object?> range) {
    final min = range['minPrice'] as num;
    final max = range['maxPrice'] as num;
    _priceController.text = ((min + max) / 2).round().toString();
  }

  Future<void> _saveBook() async {
    final price = double.tryParse(_priceController.text.trim());
    if (_titleController.text.trim().isEmpty || price == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a book title and valid price.'),
        ),
      );
      return;
    }

    final ok = await context.read<BookProvider>().addBook(
          title: _titleController.text,
          author: _authorController.text,
          edition: _editionController.text,
          condition: _condition,
          price: price,
        );

    if (ok && mounted) {
      context.pop();
    }
  }

  Widget _buildAiCard() {
    final prediction = _conditionPrediction;
    final priceResult = _priceResult;
    final range = priceResult?.toolPriceRange;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('AI helper', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            const Text(
              'The cover photo is sent to Google Gemini to read the title. '
              'The condition is predicted on your phone.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed:
                        _aiBusy ? null : () => _pickPhoto(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera),
                    label: const Text('Camera'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed:
                        _aiBusy ? null : () => _pickPhoto(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library),
                    label: const Text('Gallery'),
                  ),
                ),
              ],
            ),
            if (_photo != null) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.memory(_photo!, height: 140, fit: BoxFit.cover),
              ),
            ],
            if (prediction != null) ...[
              const SizedBox(height: 8),
              Text(
                'Condition model: ${prediction.label} '
                '(${(prediction.confidence * 100).toStringAsFixed(0)}%). '
                'You can change it below.',
              ),
            ] else if (_photo != null && !_classifier.isReady) ...[
              const SizedBox(height: 8),
              const Text(
                'Condition model is not in this build yet (Track A, see README).',
                style: TextStyle(fontSize: 12),
              ),
            ],
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _aiBusy ? null : _suggestPrice,
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Suggest a price (AI)'),
            ),
            if (_aiBusy) ...[
              const SizedBox(height: 8),
              const LinearProgressIndicator(),
            ],
            if (_aiMessage != null) ...[
              const SizedBox(height: 8),
              Text(_aiMessage!),
            ],
            if (priceResult != null && priceResult.error == null) ...[
              const SizedBox(height: 8),
              Text(
                range == null
                    ? 'No price range: not enough similar listings.'
                    : 'Suggested range: ${range['minPrice']}–'
                        '${range['maxPrice']} TL',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              Text(priceResult.explanation),
              const SizedBox(height: 4),
              Text(
                'Tools used: ${priceResult.toolCalls.map((c) => c.name).join(', ')}',
                style: const TextStyle(fontSize: 12),
              ),
              if (range != null)
                TextButton(
                  onPressed: () => _usePrice(range),
                  child: const Text('Use the middle of this range'),
                ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.watch<BookProvider>().isLoading;

    return Scaffold(
      appBar: AppBar(title: const Text('List a Textbook')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            _buildAiCard(),
            const SizedBox(height: 12),
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Book Title',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _authorController,
              decoration: const InputDecoration(
                labelText: 'Author',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _editionController,
              decoration: const InputDecoration(
                labelText: 'Edition (e.g. 3rd Edition)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              // The key makes the field show a value set by the AI.
              key: ValueKey<String>(_condition),
              initialValue: _condition,
              decoration: const InputDecoration(
                labelText: 'Condition',
                border: OutlineInputBorder(),
              ),
              items: const <DropdownMenuItem<String>>[
                DropdownMenuItem<String>(
                  value: 'Like New',
                  child: Text('Like New'),
                ),
                DropdownMenuItem<String>(value: 'Good', child: Text('Good')),
                DropdownMenuItem<String>(value: 'Fair', child: Text('Fair')),
              ],
              onChanged: (val) {
                if (val != null) {
                  setState(() => _condition = val);
                }
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _priceController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Price (TL)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: isLoading ? null : _saveBook,
              child: Text(isLoading ? 'Saving...' : 'Publish Listing'),
            ),
          ],
        ),
      ),
    );
  }
}
