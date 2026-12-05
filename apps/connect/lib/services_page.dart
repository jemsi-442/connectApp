import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'account_api.dart';
import 'assets_api.dart' show Json, Market, formatPrice, newClientKey;

import 'service_categories.dart';
import 'desktop_layout.dart';

String _message(Object e) => e is AccountError
    ? e.message
    : 'Could not reach the service. Please try again.';

Future<Json> _providers(String path, Map<String, String> query) async {
  final uri = Uri.parse(
    '$apiOrigin/api/v1/services/providers$path',
  ).replace(queryParameters: query);
  final res = await http.get(uri).timeout(const Duration(seconds: 15));
  if (res.statusCode == 404) {
    throw const AccountError(
      'This provider is no longer available in this area.',
    );
  }
  if (res.statusCode != 200) {
    throw const AccountError('Could not load providers. Please try again.');
  }
  return jsonDecode(utf8.decode(res.bodyBytes)) as Json;
}

String _ratingSummary(Json ratings) {
  final count = ratings['count'];
  if (count == 0) return 'No reviews yet';
  return "${ratings['average']} / 5 · $count ${count == 1 ? 'review' : 'reviews'}";
}

class ServicesPage extends StatefulWidget {
  const ServicesPage({super.key, required this.market, required this.token});
  final Market market;
  final String token;
  @override
  State<ServicesPage> createState() => _ServicesPageState();
}

class _ServicesPageState extends State<ServicesPage> {
  final area = TextEditingController();
  final form = GlobalKey<FormState>();
  String category = '';
  Map<String, String>? search;
  final items = <Json>[];
  int? next;
  bool busy = false, retryMore = false;
  int revision = 0;
  String? error;
  @override
  void dispose() {
    area.dispose();
    super.dispose();
  }

  Future<void> load({bool more = false, bool retry = false}) async {
    if (!retry && !more && !form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final fresh = !more && !retry;
    final query = fresh
        ? {
            'market': widget.market.code,
            'area': area.text.trim(),
            if (category.isNotEmpty) 'category': category,
          }
        : search!;
    final request = ++revision;
    setState(() {
      if (fresh) {
        items.clear();
        next = null;
      }
      search = query;
      busy = true;
      retryMore = more;
      error = null;
    });
    try {
      final data = await _providers('', {
        ...query,
        if (more) 'before': next.toString(),
      });
      if (!mounted || request != revision) return;
      setState(() {
        items.addAll((data['items'] as List).cast<Json>());
        next = data['nextCursor'] as int?;
      });
    } catch (e) {
      if (mounted && request == revision) setState(() => error = _message(e));
    } finally {
      if (mounted && request == revision) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final banner = MarketplaceBanner(
      title: 'Find a provider in ${widget.market.name}',
      photo: 'assets/service-electrician.jpg',
    );
    final filters = <Widget>[
      Form(
        key: form,
        child: TextFormField(
          controller: area,
          maxLength: 120,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            labelText: 'Service area',
            border: OutlineInputBorder(),
            counterText: '',
          ),
          validator: (v) =>
              (v ?? '').trim().isEmpty ? 'Enter your service area.' : null,
          onFieldSubmitted: (_) => load(),
        ),
      ),
      const SizedBox(height: 12),
      if (isDesktop(context)) ...[
        Text('Service category', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final entry in {
              '': ('All categories', Icons.apps),
              ...serviceCategories,
            }.entries)
              ChoiceChip(
                avatar: Icon(entry.value.$2, size: 16),
                label: Text(entry.value.$1),
                selected: category == entry.key,
                showCheckmark: false,
                onSelected: (_) => setState(() => category = entry.key),
              ),
          ],
        ),
      ] else
        DropdownButtonFormField<String>(
          initialValue: category,
          decoration: const InputDecoration(
            labelText: 'Service category',
            border: OutlineInputBorder(),
          ),
          items: [
            const DropdownMenuItem(value: '', child: Text('All categories')),
            for (final entry in serviceCategories.entries)
              DropdownMenuItem(
                value: entry.key,
                child: Row(
                  children: [
                    Icon(entry.value.$2),
                    const SizedBox(width: 8),
                    Text(entry.value.$1),
                  ],
                ),
              ),
          ],
          onChanged: (v) => setState(() => category = v ?? ''),
        ),
      const SizedBox(height: 12),
      FilledButton.icon(
        onPressed: () => load(),
        icon: const Icon(Icons.search),
        label: const Text('Find providers'),
      ),
    ];
    final results = <Widget>[
      if (isDesktop(context) && search == null)
        const Text('Enter a service area to find providers near you.'),
      if (search != null) ...[
        const SizedBox(height: 16),
        Text(
          'Providers in ${search!['area']}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ],
      MarketplaceCards(
        children: [
          for (final row in items)
            Card(
              child: ListTile(
                leading: Icon(
                  serviceCategories[row['category']]?.$2 ??
                      Icons.build_outlined,
                ),
                title: Text(row['name']),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "${serviceCategories[row['category']]?.$1 ?? 'Other'} · From ${formatPrice(row['currency'], row['startingPrice'])}",
                    ),
                    if (row['ratings'] case final Json ratings)
                      Text(_ratingSummary(ratings)),
                  ],
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => _ProviderPage(
                      id: row['id'],
                      name: row['name'],
                      market: widget.market.code,
                      area: search!['area']!,
                      token: widget.token,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      if (busy)
        const LinearProgressIndicator()
      else if (error != null) ...[
        Text(error!),
        TextButton(
          onPressed: () => load(more: retryMore, retry: true),
          child: const Text('Try again'),
        ),
      ] else if (next != null)
        TextButton(
          onPressed: () => load(more: true),
          child: const Text('More providers'),
        )
      else if (search != null && items.isEmpty)
        const Text('No providers found for this area and category.'),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Services')),
      body: SafeArea(
        child: isDesktop(context)
            ? DesktopBrowse(
                filterTitle: 'Find a service',
                filters: filters,
                heading: banner,
                results: results,
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      banner,
                      const SizedBox(height: 16),
                      ...filters,
                      ...results,
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class _ProviderLayout extends StatelessWidget {
  const _ProviderLayout({
    required this.summaryTitle,
    required this.summary,
    required this.contentTitle,
    required this.content,
  });

  final String summaryTitle, contentTitle;
  final List<Widget> summary, content;

  @override
  Widget build(BuildContext context) {
    if (isDesktop(context)) {
      return DesktopBrowse(
        filterTitle: summaryTitle,
        filters: summary,
        resultsTitle: contentTitle,
        results: content,
      );
    }
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ...summary,
            const SizedBox(height: 16),
            Text(contentTitle, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            ...content,
          ],
        ),
      ),
    );
  }
}

class _ProviderPage extends StatefulWidget {
  const _ProviderPage({
    required this.id,
    required this.name,
    required this.market,
    required this.area,
    required this.token,
  });
  final int id;
  final String name, market, area, token;
  @override
  State<_ProviderPage> createState() => _ProviderPageState();
}

class _ProviderPageState extends State<_ProviderPage> {
  final drafts = <String, _RequestDraft>{};
  late Future<Json> profile = fetch();
  Future<Json> fetch() => _providers('/${widget.id}', {
    'market': widget.market,
    'area': widget.area,
  });
  void refresh() => setState(() {
    profile = fetch();
  });
  Future<void> request(Json provider, Json service) async {
    final key = service['key'] as String;
    final draft = drafts.putIfAbsent(key, _RequestDraft.new);
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _JobForm(
          token: widget.token,
          area: widget.area,
          provider: provider,
          service: service,
          draft: draft,
        ),
      ),
    );
    if (draft.pending == null && changed != true) drafts.remove(key);
    if (mounted && changed == true) refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.name)),
    body: SafeArea(
      child: FutureBuilder<Json>(
        future: profile,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_message(snapshot.error!)),
                  TextButton(
                    onPressed: refresh,
                    child: const Text('Try again'),
                  ),
                ],
              ),
            );
          }
          final p = snapshot.requireData;
          final rating = p['ratings'];
          return _ProviderLayout(
            summaryTitle: 'Provider profile',
            summary: [
              Align(
                alignment: Alignment.centerLeft,
                child: CircleAvatar(
                  child: Icon(
                    serviceCategories[p['category']]?.$2 ??
                        Icons.build_outlined,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                serviceCategories[p['category']]?.$1 ?? 'Other',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(p['description']),
              const SizedBox(height: 8),
              Text(
                'Service areas · ${(p['areas'] as List).map((a) => a['name']).join(', ')}',
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.star_outline),
                title: const Text('Customer reviews'),
                subtitle: rating == null ? null : Text(_ratingSummary(rating)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => _ProviderReviews(
                      id: widget.id,
                      name: widget.name,
                      market: widget.market,
                      area: widget.area,
                    ),
                  ),
                ),
              ),
            ],
            contentTitle: 'Choose a service',
            content: [
              if ((p['services'] as List).isEmpty)
                const Text('This provider has no services listed.'),
              MarketplaceCards(
                children: [
                  for (final option in p['services'])
                    Card(
                      child: ListTile(
                        title: Text(option['name']),
                        subtitle: Text(
                          "From ${formatPrice(p['currency'], option['startingPrice'])}",
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => request(p, option),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _ProviderReviews extends StatefulWidget {
  const _ProviderReviews({
    required this.id,
    required this.name,
    required this.market,
    required this.area,
  });
  final int id;
  final String name, market, area;
  @override
  State<_ProviderReviews> createState() => _ProviderReviewsState();
}

class _ProviderReviewsState extends State<_ProviderReviews> {
  final items = <Json>[];
  Json? ratings;
  int? rating, next;
  int revision = 0;
  bool loading = false, retryMore = false;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load({bool more = false}) async {
    final request = ++revision;
    setState(() {
      loading = true;
      retryMore = more;
      error = null;
    });
    try {
      final page = await _providers('/${widget.id}/reviews', {
        'market': widget.market,
        'area': widget.area,
        if (rating != null) 'rating': rating.toString(),
        if (more) 'before': next.toString(),
      });
      if (!mounted || request != revision) return;
      setState(() {
        if (!more) items.clear();
        items.addAll((page['items'] as List).cast<Json>());
        ratings = page['ratings'];
        next = page['nextCursor'];
      });
    } catch (e) {
      if (mounted && request == revision) setState(() => error = _message(e));
    } finally {
      if (mounted && request == revision) setState(() => loading = false);
    }
  }

  void select(int? value) {
    if (value == rating) return;
    setState(() {
      rating = value;
      items.clear();
      next = null;
    });
    load();
  }

  @override
  Widget build(BuildContext context) {
    final summary = ratings;
    final locale = MaterialLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Customer reviews'),
        actions: [
          IconButton(
            tooltip: 'Refresh reviews',
            icon: const Icon(Icons.refresh),
            onPressed: loading ? null : () => load(),
          ),
        ],
      ),
      body: SafeArea(
        child: _ProviderLayout(
          summaryTitle: 'Ratings',
          summary: [
            Text(widget.name, style: Theme.of(context).textTheme.headlineSmall),
            if (summary != null &&
                (summary['count'] > 0 || rating != null)) ...[
              Text(_ratingSummary(summary)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  ChoiceChip(
                    label: const Text('All ratings'),
                    selected: rating == null,
                    onSelected: (_) => select(null),
                  ),
                  for (int stars = 5; stars >= 1; stars--)
                    ChoiceChip(
                      label: Text(
                        "$stars ★ (${summary['distribution'][stars - 1]})",
                      ),
                      tooltip: stars == 1 ? '1 star' : '$stars stars',
                      selected: rating == stars,
                      onSelected: (_) => select(stars),
                    ),
                ],
              ),
            ],
          ],
          contentTitle: 'Reviews',
          content: [
            for (final review in items)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        review['authorName'],
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        "${review['rating']} / 5 · ${review['serviceName']}",
                      ),
                      Text(
                        locale.formatMediumDate(
                          DateTime.parse(review['createdAt']).toLocal(),
                        ),
                      ),
                      if (review['comment'] != null) ...[
                        const SizedBox(height: 8),
                        Text(review['comment']),
                      ],
                    ],
                  ),
                ),
              ),
            if (loading)
              const LinearProgressIndicator()
            else if (error != null) ...[
              Text(error!),
              TextButton(
                onPressed: () => load(more: retryMore),
                child: const Text('Try again'),
              ),
            ] else if (items.isEmpty)
              Text(
                rating == null
                    ? 'No reviews yet'
                    : 'No reviews with this rating.',
              )
            else if (next != null)
              TextButton(
                onPressed: () => load(more: true),
                child: const Text('More reviews'),
              ),
          ],
        ),
      ),
    );
  }
}

class _RequestDraft {
  final fields = <String, String>{};
  String key = newClientKey();
  Json? pending;
}

class _JobForm extends StatefulWidget {
  const _JobForm({
    required this.token,
    required this.area,
    required this.provider,
    required this.service,
    required this.draft,
  });
  final String token, area;
  final Json provider, service;
  final _RequestDraft draft;
  @override
  State<_JobForm> createState() => _JobFormState();
}

class _JobFormState extends State<_JobForm> {
  final form = GlobalKey<FormState>();
  Json? receipt;
  bool busy = false, review = false;
  String? error;

  Future<void> submit() async {
    if (busy || review || !form.currentState!.validate()) return;
    form.currentState!.save();
    FocusScope.of(context).unfocus();
    final body = widget.draft.pending ??= {
      'providerId': widget.provider['id'],
      'serviceKey': widget.service['key'],
      'expectedStartingPrice': widget.service['startingPrice'],
      'currency': widget.provider['currency'],
      'market': widget.provider['marketCode'],
      'area': widget.area,
      for (final e in widget.draft.fields.entries)
        if (e.value.isNotEmpty) e.key: e.value,
    };
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final res = await http
          .put(
            Uri.parse(
              '$apiOrigin/api/v1/me/services/requests/${widget.draft.key}',
            ),
            headers: {
              'Authorization': 'Bearer ${widget.token}',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));
      if (!mounted) return;
      final data = jsonDecode(utf8.decode(res.bodyBytes)) as Json;
      if (res.statusCode == 200) {
        receipt = data;
        widget.draft.pending = null;
      } else if (res.statusCode >= 400 && res.statusCode < 500) {
        widget.draft.pending = null;
        widget.draft.key = newClientKey();
        review = res.statusCode == 409 || res.statusCode == 404;
        error = res.statusCode == 401
            ? 'Sign in again to send a request.'
            : data['message'] is String
            ? data['message']
            : 'Check the request details.';
      } else {
        error = 'Confirmation unavailable. Retry to check the same request.';
      }
    } catch (_) {
      if (mounted) {
        error = 'Confirmation unavailable. Retry to check the same request.';
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget field(
    String key,
    String label,
    int limit, {
    bool optional = false,
    bool money = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        initialValue: widget.draft.fields[key],
        maxLength: limit,
        readOnly: busy || widget.draft.pending != null || review,
        maxLines: key == 'description' ? 3 : 1,
        keyboardType: money
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          counterText: '',
        ),
        validator: (input) {
          final value = (input ?? '').trim();
          if (value.isEmpty && !optional) {
            return 'Enter the ${label.toLowerCase()}.';
          }
          if (money &&
              value.isNotEmpty &&
              !RegExp(r'^\d{1,12}(\.\d{1,4})?$').hasMatch(value)) {
            return 'Enter a nonnegative amount with up to four decimal places.';
          }
          return null;
        },
        onSaved: (v) => widget.draft.fields[key] = (v ?? '').trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final saved = receipt;
    final currency = widget.provider['currency'] as String;
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(
          title: Text(saved == null ? 'Request service' : 'Request received'),
        ),
        body: SafeArea(
          child: _ProviderLayout(
            summaryTitle: 'Selected service',
            summary: [
              Text(
                saved?['serviceName'] ?? widget.service['name'],
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(saved?['providerName'] ?? widget.provider['name']),
              Text(
                "Starting price · ${formatPrice(currency, saved?['startingPrice'] ?? widget.draft.pending?['expectedStartingPrice'] ?? widget.service['startingPrice'])}",
              ),
              Text(saved?['area'] ?? widget.area),
            ],
            contentTitle: saved == null
                ? 'Job details'
                : "Request #${saved['id']}",
            content: [
              Card(
                elevation: 0,
                margin: EdgeInsets.zero,
                color: Theme.of(context).colorScheme.surface,
                child: Padding(
                  padding: EdgeInsets.all(isDesktop(context) ? 24 : 16),
                  child: Form(
                    key: form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (saved != null) ...[
                          Text(saved['title']),
                          Text(saved['description']),
                          if (saved['preferredTime'] != null)
                            Text("Preferred time · ${saved['preferredTime']}"),
                          if (saved['budget'] != null)
                            Text(
                              "Budget · ${formatPrice(currency, saved['budget'])}",
                            ),
                        ] else ...[
                          field('title', 'Job title', 120),
                          field('description', 'Job description', 2000),
                          field(
                            'preferredTime',
                            'Preferred time (optional)',
                            120,
                            optional: true,
                          ),
                          field(
                            'budget',
                            'Budget ($currency, optional)',
                            17,
                            optional: true,
                            money: true,
                          ),
                          if (error != null) Text(error!),
                          if (busy)
                            const LinearProgressIndicator()
                          else if (review)
                            FilledButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text('Review provider'),
                            )
                          else
                            FilledButton(
                              onPressed: submit,
                              child: Text(
                                widget.draft.pending == null
                                    ? 'Send request'
                                    : 'Retry request',
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
