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
  const ServicesPage({
    super.key,
    required this.market,
    required this.token,
    this.initialCategory = '',
  });
  final String initialCategory;
  final Market market;
  final String token;
  @override
  State<ServicesPage> createState() => _ServicesPageState();
}

class _ServicesPageState extends State<ServicesPage> {
  final area = TextEditingController();
  final form = GlobalKey<FormState>();
  late String category = widget.initialCategory;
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

  void broadenSearch() {
    area.text = search!['area']!;
    setState(() => category = '');
    load();
  }

  Widget searchCard(bool wide) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: colors.outlineVariant),
    );
    final field = TextFormField(
      controller: area,
      maxLength: 120,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        labelText: 'Service area',
        hintText: 'Neighbourhood or town',
        counterText: '',
        prefixIcon: const Icon(Icons.place_outlined),
        border: border,
        enabledBorder: border,
      ),
      validator: (v) =>
          (v ?? '').trim().isEmpty ? 'Enter your service area.' : null,
      onFieldSubmitted: (_) => load(),
    );
    final button = FilledButton.icon(
      onPressed: () => load(),
      icon: const Icon(Icons.search),
      label: const Text('Find providers'),
    );
    final choices = {'': ('All categories', Icons.apps), ...serviceCategories};
    final controls = Padding(
      padding: EdgeInsets.all(wide ? 24 : 16),
      child: Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Find a provider in ${widget.market.name}',
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 20),
            if (wide)
              Row(
                children: [
                  Expanded(child: field),
                  const SizedBox(width: 12),
                  button,
                ],
              )
            else
              field,
            const SizedBox(height: 16),
            if (wide) ...[
              Text('Service category', style: theme.textTheme.titleSmall),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final entry in choices.entries)
                    ChoiceChip(
                      avatar: Icon(
                        entry.value.$2,
                        size: 17,
                        color: category == entry.key
                            ? colors.onPrimary
                            : colors.primary,
                      ),
                      label: Text(entry.value.$1),
                      selected: category == entry.key,
                      showCheckmark: false,
                      selectedColor: colors.primary,
                      labelStyle: TextStyle(
                        color: category == entry.key
                            ? colors.onPrimary
                            : colors.onSurface,
                      ),
                      onSelected: (_) => setState(() => category = entry.key),
                    ),
                ],
              ),
            ] else ...[
              DropdownButtonFormField<String>(
                initialValue: category,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Service category',
                  border: border,
                  enabledBorder: border,
                ),
                items: [
                  for (final entry in choices.entries)
                    DropdownMenuItem(
                      value: entry.key,
                      child: Row(
                        children: [
                          Icon(entry.value.$2, size: 20, color: colors.primary),
                          const SizedBox(width: 8),
                          Flexible(child: Text(entry.value.$1)),
                        ],
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => category = v ?? ''),
              ),
              const SizedBox(height: 16),
              button,
            ],
          ],
        ),
      ),
    );
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: controls),
                Padding(
                  padding: const EdgeInsets.fromLTRB(0, 16, 16, 16),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.asset(
                      'assets/service-electrician.jpg',
                      width: 196,
                      height: 210,
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                    ),
                  ),
                ),
              ],
            )
          : controls,
    );
  }

  Widget providerCard(Json row) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (label, icon) =
        serviceCategories[row['category']] ?? ('Other', Icons.build_outlined);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => _ProviderPage(
              id: row['id'],
              market: widget.market.code,
              area: search!['area']!,
              token: widget.token,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: colors.primaryContainer,
                    foregroundColor: colors.primary,
                    child: Icon(icon),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        Text(row['name'], style: theme.textTheme.titleLarge),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
              const Divider(height: 24),
              Wrap(
                spacing: 16,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    "From ${formatPrice(row['currency'], row['startingPrice'])}",
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (row['ratings'] case final Json ratings)
                    Wrap(
                      spacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (ratings['count'] != 0)
                          Icon(
                            Icons.star_rounded,
                            size: 17,
                            color: colors.onSurfaceVariant,
                          ),
                        Text(
                          _ratingSummary(ratings),
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final wide =
        isDesktop(context) && MediaQuery.textScalerOf(context).scale(16) <= 22;
    return Scaffold(
      backgroundColor: const Color(0xfff5f8fd),
      appBar: connectPageBar(context, title: const Text('Services')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                wide ? 24 : 14,
                wide ? 24 : 16,
                wide ? 24 : 14,
                32,
              ),
              children: [
                searchCard(wide),
                if (search != null) ...[
                  const SizedBox(height: 24),
                  Text(
                    "Providers in ${search!['area']}",
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                ],
                if (items.isNotEmpty)
                  MarketplaceCards(
                    children: [for (final row in items) providerCard(row)],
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
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          Icon(
                            Icons.search_off_outlined,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'No providers found for this area and category.',
                            textAlign: TextAlign.center,
                          ),
                          if (search!.containsKey('category'))
                            TextButton(
                              onPressed: broadenSearch,
                              child: const Text('Search all categories'),
                            ),
                        ],
                      ),
                    ),
                  ),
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
    required this.market,
    required this.area,
    required this.token,
  });
  final int id;
  final String market, area, token;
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

  Widget providerSummary(Json provider) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (category, icon) =
        serviceCategories[provider['category']] ?? serviceCategories['OTHER']!;
    final areas = (provider['areas'] as List)
        .map((area) => area['name'])
        .join(', ');
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: colors.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icon, color: colors.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          category,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: colors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    provider['name'],
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(provider['description'], style: theme.textTheme.bodyLarge),
                if (areas.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text('Service areas', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.place_outlined,
                        size: 19,
                        color: colors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(areas, style: theme.textTheme.bodyMedium),
                      ),
                    ],
                  ),
                ],
                const Divider(height: 24),
              ],
            ),
          ),
          ListTile(
            contentPadding: const EdgeInsets.fromLTRB(20, 0, 16, 8),
            leading: Icon(Icons.star_outline_rounded, color: colors.primary),
            title: const Text('Customer reviews'),
            subtitle: provider['ratings'] == null
                ? null
                : Text(_ratingSummary(provider['ratings'])),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => _ProviderReviews(
                  id: widget.id,
                  name: provider['name'],
                  market: widget.market,
                  area: widget.area,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget serviceOptions(Json provider) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final options = (provider['services'] as List).cast<Json>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Choose a service', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 12),
        if (options.isEmpty)
          const Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('This provider has no services listed.'),
            ),
          ),
        for (final option in options)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 8,
              ),
              title: Text(option['name'], style: theme.textTheme.titleLarge),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  "From ${formatPrice(provider['currency'], option['startingPrice'])}",
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colors.primary,
                  ),
                ),
              ),
              trailing: Icon(
                Icons.arrow_forward_rounded,
                color: colors.primary,
              ),
              onTap: () => request(provider, option),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xfff5f8fd),
    appBar: connectPageBar(context, title: const Text('Provider profile')),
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
          final provider = snapshot.requireData;
          return ServiceDetailLayout(
            summary: providerSummary(provider),
            content: serviceOptions(provider),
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
      appBar: connectPageBar(
        context,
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
    final colors = Theme.of(context).colorScheme;
    final outline = OutlineInputBorder(borderRadius: BorderRadius.circular(12));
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
          alignLabelWithHint: key == 'description',
          enabledBorder: outline.copyWith(
            borderSide: BorderSide(color: colors.outlineVariant),
          ),
          border: outline,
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

  Widget summaryCard(Json? saved, String currency) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final price =
        saved?['startingPrice'] ??
        widget.draft.pending?['expectedStartingPrice'] ??
        widget.service['startingPrice'];
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: colors.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        serviceCategories[widget.provider['category']]?.$2 ??
                            Icons.handyman_outlined,
                        color: colors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Selected service',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: colors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    saved?['serviceName'] ?? widget.service['name'],
                    style: theme.textTheme.headlineSmall,
                  ),
                  Text(
                    saved?['providerName'] ?? widget.provider['name'],
                    style: theme.textTheme.bodyLarge,
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Starting price', style: theme.textTheme.labelLarge),
                Text(
                  formatPrice(currency, price),
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      Icons.place_outlined,
                      size: 19,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(child: Text(saved?['area'] ?? widget.area)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget requestForm(String currency) {
    final theme = Theme.of(context);
    return Form(
      key: form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Job details', style: theme.textTheme.headlineSmall),
          const SizedBox(height: 20),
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
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  error!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            ),
          if (busy)
            const LinearProgressIndicator(semanticsLabel: 'Sending request')
          else
            FilledButton.icon(
              onPressed: review ? () => Navigator.pop(context, true) : submit,
              icon: Icon(
                review ? Icons.person_outline : Icons.send_outlined,
                size: 18,
              ),
              label: Text(
                review
                    ? 'Review provider'
                    : widget.draft.pending == null
                    ? 'Send request'
                    : 'Retry request',
              ),
            ),
        ],
      ),
    );
  }

  Widget confirmation(Json saved, String currency) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.check_circle_outline, color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                "Request #${saved['id']}",
                style: theme.textTheme.headlineSmall,
              ),
            ),
          ],
        ),
        const Divider(height: 28),
        Text(saved['title'], style: theme.textTheme.titleLarge),
        const SizedBox(height: 6),
        Text(saved['description'], style: theme.textTheme.bodyLarge),
        if (saved['preferredTime'] != null) ...[
          const SizedBox(height: 16),
          Text('Preferred time', style: theme.textTheme.labelLarge),
          Text(saved['preferredTime']),
        ],
        if (saved['budget'] != null) ...[
          const SizedBox(height: 16),
          Text('Budget', style: theme.textTheme.labelLarge),
          Text(formatPrice(currency, saved['budget'])),
        ],
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back, size: 18),
          label: const Text('Back to provider'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final saved = receipt;
    final currency =
        (saved?['currency'] ?? widget.provider['currency']) as String;
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        backgroundColor: const Color(0xfff5f8fd),
        appBar: connectPageBar(
          context,
          title: Text(saved == null ? 'Request service' : 'Request received'),
        ),
        body: SafeArea(
          child: ServiceDetailLayout(
            summary: summaryCard(saved, currency),
            content: Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: saved == null
                    ? requestForm(currency)
                    : confirmation(saved, currency),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
