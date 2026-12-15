import 'dart:convert';

import 'package:flutter/material.dart';
import 'desktop_layout.dart' show connectPageBar;
import 'package:http/http.dart' as http;

import 'account_api.dart';
import 'assets_api.dart'
    show AssetError, Json, Market, fetchMarkets, newClientKey;
import 'service_categories.dart';

final _endpoint = Uri.parse('$apiOrigin/api/v1/me/services/provider');
const _timeout = Duration(seconds: 15);

String _error(Object error) => switch (error) {
  AccountError() => error.message,
  AssetError() => error.message,
  _ => 'Could not reach the service. Check your connection and try again.',
};

void _check(http.Response response) {
  if (response.statusCode == 200) return;
  if (response.statusCode == 401) {
    throw const AccountError('Your session has expired. Sign in again.');
  }
  if (response.statusCode == 400 || response.statusCode == 409) {
    final message = jsonDecode(utf8.decode(response.bodyBytes))['message'];
    if (message is String) throw AccountError(message);
  }
  throw const AccountError(
    'The provider profile is unavailable. Please try again.',
  );
}

class _Area {
  _Area(this.name);
  String name;
}

class _Service {
  _Service(this.key, this.name, this.price);
  _Service.empty() : this(newClientKey(), '', '');
  final String key;
  String name, price;
}

class ProviderProfilePage extends StatefulWidget {
  const ProviderProfilePage({super.key, required this.token});
  final String token;

  @override
  State<ProviderProfilePage> createState() => _ProviderProfilePageState();
}

class _ProviderProfilePageState extends State<ProviderProfilePage> {
  final form = GlobalKey<FormState>();
  final areas = <_Area>[];
  final services = <_Service>[];
  String name = '', description = '';
  String? category, loadError, saveError;
  Market? market;
  List<Market> markets = [];
  bool loading = true, saving = false, existing = false, available = true;

  Map<String, String> get headers => {
    'Authorization': 'Bearer ${widget.token}',
  };

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      loadError = null;
    });
    try {
      final response = await http
          .get(_endpoint, headers: headers)
          .timeout(_timeout);
      if (response.statusCode == 404) {
        final options = await fetchMarkets();
        if (!mounted) return;
        if (options.isEmpty) {
          throw const AccountError('No markets are available yet.');
        }
        markets = options;
        market = options.length == 1 ? options.single : null;
        areas.add(_Area(''));
        services.add(_Service.empty());
      } else {
        _check(response);
        if (!mounted) return;
        final p = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
        name = p['name'];
        description = p['description'];
        category = p['category'];
        available = p['available'];
        market = (
          code: p['marketCode'] as String,
          name: p['marketCode'] as String,
          currency: p['currency'] as String,
        );
        areas.addAll([for (final a in p['areas']) _Area(a['name'])]);
        services.addAll([
          for (final s in p['services'])
            _Service(s['key'], s['name'], s['startingPrice']),
        ]);
        existing = true;
      }
    } catch (error) {
      if (mounted) loadError = _error(error);
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  Future<void> save() async {
    if (saving) return;
    FocusScope.of(context).unfocus();
    final invalid = form.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      await Scrollable.ensureVisible(invalid.first.context, alignment: 0.2);
      return;
    }
    setState(() {
      saving = true;
      saveError = null;
    });
    try {
      final response = await http
          .put(
            _endpoint,
            headers: {...headers, 'Content-Type': 'application/json'},
            body: jsonEncode({
              'market': market!.code,
              'name': name.trim(),
              'description': description.trim(),
              'category': category,
              'available': available,
              'areas': [for (final a in areas) a.name.trim()],
              'services': [
                for (final s in services)
                  {
                    'key': s.key,
                    'name': s.name.trim(),
                    'startingPrice': s.price.trim(),
                  },
              ],
            }),
          )
          .timeout(_timeout);
      _check(response);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Provider profile saved')));
      Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        setState(() {
          saveError = _error(error);
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          saving = false;
        });
      }
    }
  }

  Widget field(
    String label,
    String initial,
    ValueChanged<String> change, {
    int maxLength = 120,
    int lines = 1,
    String? Function(String)? validate,
    bool price = false,
  }) => TextFormField(
    initialValue: initial,
    onChanged: change,
    enabled: !saving,
    decoration: InputDecoration(
      labelText: label,
      suffixText: price ? market?.currency : null,
    ),
    maxLines: lines,
    keyboardType: price
        ? const TextInputType.numberWithOptions(decimal: true)
        : null,
    validator: (value) {
      final text = value?.trim() ?? '';
      if (text.isEmpty) return 'Enter ${label.toLowerCase()}.';
      if (text.length > maxLength) return 'Use up to $maxLength characters.';
      return validate?.call(text);
    },
  );

  Widget section(String title, List<Widget> children) => Card(
    margin: const EdgeInsets.only(bottom: 16),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          ...children,
        ],
      ),
    ),
  );

  Widget editor() => Form(
    key: form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        section('Business details', [
          if (existing || markets.length == 1)
            Text('Market · ${market!.name} (${market!.currency})')
          else
            DropdownButtonFormField<Market>(
              initialValue: market,
              decoration: const InputDecoration(labelText: 'Market'),
              items: [
                for (final m in markets)
                  DropdownMenuItem(
                    value: m,
                    child: Text('${m.name} (${m.currency})'),
                  ),
              ],
              onChanged: saving
                  ? null
                  : (value) => setState(() {
                      market = value;
                    }),
              validator: (value) => value == null ? 'Choose a market.' : null,
            ),
          field('Business name', name, (v) => name = v),
          DropdownButtonFormField<String>(
            initialValue: category,
            decoration: const InputDecoration(labelText: 'Category'),
            items: [
              for (final e in serviceCategories.entries)
                DropdownMenuItem(value: e.key, child: Text(e.value.$1)),
            ],
            onChanged: saving ? null : (value) => category = value,
            validator: (value) => value == null ? 'Choose a category.' : null,
          ),
          field(
            'Description',
            description,
            (v) => description = v,
            maxLength: 1200,
            lines: 3,
          ),
        ]),
        section('Service areas', [
          for (final area in areas)
            Row(
              key: ObjectKey(area),
              children: [
                Expanded(
                  child: field(
                    'Area name',
                    area.name,
                    (v) => area.name = v,
                    validate: (v) =>
                        areas.any(
                          (other) =>
                              other != area &&
                              other.name.trim().toLowerCase() ==
                                  v.toLowerCase(),
                        )
                        ? 'This area is already listed.'
                        : null,
                  ),
                ),
                if (areas.length > 1)
                  IconButton(
                    tooltip: 'Remove area',
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: saving
                        ? null
                        : () => setState(() {
                            areas.remove(area);
                          }),
                  ),
              ],
            ),
          if (areas.length < 30)
            TextButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Add area'),
              onPressed: saving
                  ? null
                  : () => setState(() {
                      areas.add(_Area(''));
                    }),
            ),
        ]),
        section('Services and prices', [
          for (final s in services)
            Column(
              key: ValueKey(s.key),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                field('Service name', s.name, (v) => s.name = v),
                field(
                  'Starting price',
                  s.price,
                  (v) => s.price = v,
                  price: true,
                  validate: (v) => RegExp(r'^\d{1,12}(\.\d{1,4})?$').hasMatch(v)
                      ? null
                      : 'Use up to 12 digits and 4 decimal places.',
                ),
                if (services.length > 1)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: saving
                          ? null
                          : () => setState(() {
                              services.remove(s);
                            }),
                      child: const Text('Remove service'),
                    ),
                  ),
              ],
            ),
          if (services.length < 30)
            TextButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Add service'),
              onPressed: saving
                  ? null
                  : () => setState(() {
                      services.add(_Service.empty());
                    }),
            ),
        ]),
        SwitchListTile(
          title: const Text('Accept new requests'),
          value: available,
          subtitle: Text(
            available
                ? 'Customers can find you in your service areas.'
                : 'Your existing jobs stay in Service requests.',
          ),
          onChanged: saving
              ? null
              : (value) => setState(() {
                  available = value;
                }),
        ),
        if (saveError != null)
          Text(
            saveError!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: saving ? null : save,
          child: Text(saving ? 'Saving…' : 'Save profile'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: Scaffold(
      appBar: connectPageBar(context, title: const Text('My provider profile')),
      body: SafeArea(
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: loadError != null
                        ? Column(
                            children: [
                              Text(loadError!),
                              TextButton(
                                onPressed: load,
                                child: const Text('Retry'),
                              ),
                            ],
                          )
                        : editor(),
                  ),
                ),
              ),
      ),
    ),
  );
}
