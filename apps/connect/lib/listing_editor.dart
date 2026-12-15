import 'dart:typed_data';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'desktop_layout.dart' show connectPageBar;
import 'browser_text_selection.dart';
import 'listing_cover.dart';

import 'assets_api.dart';

class ListingEditor extends StatefulWidget {
  const ListingEditor({super.key, required this.token, this.listing});
  final String token;
  final Listing? listing;

  @override
  State<ListingEditor> createState() => _ListingEditorState();
}

class _ListingEditorState extends State<ListingEditor> {
  final form = GlobalKey<FormState>();
  final detailsKey = GlobalKey();
  final pricingKey = GlobalKey();
  final photoKey = GlobalKey();
  final publishingKey = GlobalKey();
  late final key = widget.listing?.key ?? newClientKey();
  late final title = TextEditingController(text: widget.listing?.title);
  late final area = TextEditingController(text: widget.listing?.area);
  late final price = TextEditingController(text: widget.listing?.price);
  late final description = TextEditingController(
    text: widget.listing?.description,
  );
  late String category = widget.listing?.category ?? 'HOME';
  late String term = widget.listing?.term ?? 'SALE';
  late String status = widget.listing?.status ?? 'DRAFT';
  late String? marketCode = widget.listing?.market;
  List<Market> markets = [];
  bool loading = true, saving = false;
  String? marketError, photoError, error;
  Uint8List? cover;
  bool removeCover = false, choosingPhoto = false;

  Future<void> choosePhoto() async {
    setState(() {
      choosingPhoto = true;
      photoError = null;
    });
    try {
      const images = XTypeGroup(
        label: 'Photos',
        extensions: ['jpg', 'jpeg', 'png', 'webp'],
        mimeTypes: ['image/jpeg', 'image/png', 'image/webp'],
        uniformTypeIdentifiers: [
          'public.jpeg',
          'public.png',
          'org.webmproject.webp',
        ],
      );
      final file = await openFile(acceptedTypeGroups: [images]);
      if (file == null) return;
      if (await file.length() > 5 * 1024 * 1024) {
        throw const AssetError('Choose a photo of 5 MB or less.');
      }
      final bytes = await file.readAsBytes();
      if (mounted) {
        setState(() {
          cover = bytes;
          removeCover = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => photoError = e is AssetError
              ? e.message
              : 'Could not open that photo.',
        );
      }
    } finally {
      if (mounted) setState(() => choosingPhoto = false);
    }
  }

  @override
  void initState() {
    super.initState();
    loadMarkets();
  }

  Future<void> loadMarkets() async {
    setState(() {
      loading = true;
      marketError = null;
    });
    try {
      final available = await fetchMarkets();
      if (!mounted) return;
      setState(() {
        markets = available;
        if (!markets.any((m) => m.code == marketCode)) {
          marketCode = widget.listing == null && markets.length == 1
              ? markets.single.code
              : null;
        }
        loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          loading = false;
          marketError = assetMessage(e);
        });
      }
    }
  }

  @override
  void dispose() {
    title.dispose();
    area.dispose();
    price.dispose();
    description.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (saving || choosingPhoto) return;
    final invalid = form.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      await Scrollable.ensureVisible(
        invalid.first.context,
        alignment: .15,
        duration: const Duration(milliseconds: 200),
      );
      return;
    }
    if (marketCode == null) return;
    FocusScope.of(context).unfocus();
    await write(
      () => saveListing(
        widget.token,
        key,
        {
          'market': marketCode!,
          'title': title.text.trim(),
          'area': area.text.trim(),
          'price': price.text.trim(),
          'description': description.text.trim(),
          'category': category,
          'terms': term,
          'status': status,
        },
        cover: cover,
        removeCover: removeCover,
      ),
    );
  }

  Future<void> remove() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => connectAlertDialog(
        title: const Text('Delete listing?'),
        content: Text('“${widget.listing!.title}” will be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await write(() => deleteListing(widget.token, key));
    }
  }

  Future<void> write(Future<void> Function() action) async {
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await action();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          saving = false;
          error = assetMessage(e);
        });
      }
    }
  }

  InputDecoration decoration(String label) {
    final colors = Theme.of(context).colorScheme;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: colors.outlineVariant),
    );
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: colors.surface,
      border: border,
      enabledBorder: border,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
    );
  }

  Widget field(
    String label,
    TextEditingController controller,
    int max, {
    bool money = false,
    int lines = 1,
  }) => TextFormField(
    controller: controller,
    maxLength: max,
    maxLines: lines,
    enabled: !saving,
    keyboardType: money
        ? const TextInputType.numberWithOptions(decimal: true)
        : null,
    decoration: decoration(label),
    validator: (value) {
      final text = value?.trim() ?? '';
      if (text.isEmpty) return 'This field is required.';
      if (money &&
          (!RegExp(r'^\d{1,14}(\.\d{1,4})?$').hasMatch(text) ||
              !RegExp('[1-9]').hasMatch(text))) {
        return 'Enter a positive price with up to four decimal places.';
      }
      return null;
    },
  );

  Widget select(
    String label,
    String? value,
    Map<String, String> choices,
    ValueChanged<String> changed,
  ) => DropdownButtonFormField<String>(
    initialValue: value,
    isExpanded: true,
    decoration: decoration(label),
    items: [
      for (final entry in choices.entries)
        DropdownMenuItem(value: entry.key, child: Text(entry.value)),
    ],
    onChanged: saving
        ? null
        : (next) {
            if (next != null) setState(() => changed(next));
          },
    validator: (value) =>
        value == null ? 'Choose a ${label.toLowerCase()}.' : null,
  );

  Widget section(
    GlobalKey key,
    IconData icon,
    String heading,
    List<Widget> children,
  ) {
    final theme = Theme.of(context);
    return Card(
      key: key,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: theme.colorScheme.primary, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(heading, style: theme.textTheme.titleLarge),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget photoSection() {
    final hasCover =
        cover != null || (!removeCover && widget.listing?.coverId != null);
    return section(photoKey, Icons.photo_outlined, 'Cover photo', [
      if (hasCover) ...[
        AspectRatio(
          aspectRatio: 1.8,
          child: cover == null
              ? ListingCover(listing: widget.listing!, token: widget.token)
              : ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.memory(
                    cover!,
                    fit: BoxFit.cover,
                    semanticLabel: 'Selected cover photo',
                    errorBuilder: (_, _, _) =>
                        const Center(child: Text('Photo preview unavailable')),
                  ),
                ),
        ),
        const SizedBox(height: 12),
      ],
      Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          OutlinedButton.icon(
            onPressed: saving || choosingPhoto ? null : choosePhoto,
            icon: const Icon(Icons.add_photo_alternate_outlined, size: 19),
            label: Text(hasCover ? 'Change cover photo' : 'Add cover photo'),
          ),
          if (hasCover)
            IconButton(
              tooltip: 'Remove cover photo',
              icon: const Icon(Icons.delete_outline),
              onPressed: saving || choosingPhoto
                  ? null
                  : () => setState(() {
                      cover = null;
                      photoError = null;
                      removeCover = widget.listing?.coverId != null;
                    }),
            ),
        ],
      ),
      if (!hasCover) ...[
        const SizedBox(height: 8),
        Text(
          'JPG, PNG or WebP · Up to 5 MB',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
      if (photoError != null) errorText(photoError!),
    ]);
  }

  Widget errorText(String message) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Semantics(
      liveRegion: true,
      child: Text(
        message,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final currency = markets
        .where((m) => m.code == marketCode)
        .firstOrNull
        ?.currency;
    const gap = SizedBox(height: 16);
    final details =
        section(detailsKey, Icons.article_outlined, 'Listing details', [
          field('Title', title, 120),
          gap,
          select('Category', category, categories, (v) => category = v),
          gap,
          field('Description', description, 3000, lines: 3),
        ]);
    final pricing = section(
      pricingKey,
      Icons.sell_outlined,
      'Location & pricing',
      [
        LayoutBuilder(
          builder: (context, box) {
            final paired =
                box.maxWidth >= 480 &&
                MediaQuery.textScalerOf(context).scale(16) <= 20;
            final width = paired ? (box.maxWidth - 16) / 2 : box.maxWidth;
            final fields = <Widget>[
              if (loading)
                const LinearProgressIndicator()
              else if (marketError != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    errorText(marketError!),
                    TextButton(
                      onPressed: loadMarkets,
                      child: const Text('Retry markets'),
                    ),
                  ],
                )
              else if (markets.isEmpty)
                const Text('No markets are currently accepting listings.')
              else
                select('Market', marketCode, {
                  for (final m in markets) m.code: m.name,
                }, (v) => marketCode = v),
              field('Area', area, 120),
              select('Terms', term, terms, (v) => term = v),
              field(
                currency == null ? 'Price' : 'Price ($currency)',
                price,
                19,
                money: true,
              ),
            ];
            return Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                for (final field in fields)
                  SizedBox(width: width, child: field),
              ],
            );
          },
        ),
      ],
    );
    final photo = photoSection();
    final publishing = section(
      publishingKey,
      Icons.visibility_outlined,
      'Publishing',
      [
        select('Visibility', status, {
          'DRAFT': 'Draft · Only you',
          'PUBLISHED': 'Published · Visible to everyone',
        }, (v) => status = v),
        gap,
        if (error != null) errorText(error!),
        FilledButton.icon(
          onPressed: saving || choosingPhoto || loading || markets.isEmpty
              ? null
              : save,
          icon: Icon(
            status == 'DRAFT' ? Icons.save_outlined : Icons.publish,
            size: 19,
          ),
          label: Text(
            saving
                ? 'Please wait…'
                : status == 'DRAFT'
                ? 'Save draft'
                : 'Save and publish',
          ),
        ),
        if (widget.listing != null) ...[
          const Divider(height: 28),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              onPressed: saving ? null : remove,
              icon: const Icon(Icons.delete_outline, size: 18),
              label: const Text('Delete listing'),
            ),
          ),
        ],
      ],
    );

    return PopScope(
      canPop: !saving,
      child: Scaffold(
        backgroundColor: const Color(0xfff5f8fd),
        appBar: connectPageBar(
          context,
          title: Text(widget.listing == null ? 'New listing' : 'Edit listing'),
        ),
        body: SafeArea(
          child: Form(
            key: form,
            child: SingleChildScrollView(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1112),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
                    child: LayoutBuilder(
                      builder: (context, box) {
                        if (box.maxWidth < 800 ||
                            MediaQuery.textScalerOf(context).scale(16) > 22) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              photo,
                              gap,
                              details,
                              gap,
                              pricing,
                              gap,
                              publishing,
                            ],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 3,
                              child: Column(children: [details, gap, pricing]),
                            ),
                            const SizedBox(width: 20),
                            Expanded(
                              flex: 2,
                              child: Column(children: [photo, gap, publishing]),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
