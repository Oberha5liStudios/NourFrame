import 'package:dio/dio.dart';
import 'package:html/parser.dart';
import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';

/// Render the operator's published policy with Flutter text and navigation.
class PrivacyPage extends StatefulWidget {
  const PrivacyPage({super.key});
  @override
  State<PrivacyPage> createState() => _PrivacyPageState();
}

class _PrivacyPageState extends State<PrivacyPage> {
  final client = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      followRedirects: false,
      responseType: ResponseType.plain,
    ),
  );
  bool deletion = false;
  late Future<List<String>> policy = load();
  Future<List<String>> load() async {
    final base = Uri.parse(ApiService.publicBaseUrl);
    if (base.scheme != 'https' &&
        !['localhost', '127.0.0.1', '::1'].contains(base.host)) {
      throw StateError('Invalid API URL');
    }
    final response = await client.getUri<String>(
      base.resolve(deletion ? '/account-deletion' : '/privacy'),
    );
    final paragraphs = parse(response.data)
        .querySelectorAll('main p')
        .map((p) => p.text.trim())
        .toList();
    if (paragraphs.isEmpty) throw StateError('Unavailable');
    return paragraphs;
  }

  @override
  void dispose() {
    client.close(force: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(deletion ? 'Account deletion' : 'Privacy policy'),
    ),
    body: FutureBuilder<List<String>>(
      future: policy,
      builder: (context, state) {
        if (state.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.hasError) {
          return Center(
            child: TextButton(
              onPressed: () => setState(() => policy = load()),
              child: const Text('Could not load. Try again'),
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(22),
          children: [
            for (final p in state.requireData)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: SelectableText(p),
              ),
            if (!deletion)
              TextButton(
                onPressed: () => setState(() {
                  deletion = true;
                  policy = load();
                }),
                child: const Text('Account deletion'),
              ),
          ],
        );
      },
    ),
  );
}
