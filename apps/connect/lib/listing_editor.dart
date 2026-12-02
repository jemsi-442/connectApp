import 'dart:typed_data';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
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
  late final key = widget.listing?.key ?? newListingKey();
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
  String? marketError, error;
  Uint8List? cover;
  bool removeCover = false, choosingPhoto = false;

  Future<void> choosePhoto() async {
    setState(() {
      choosingPhoto = true;
      error = null;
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
          () => error = e is AssetError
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
    if (saving || !form.currentState!.validate() || marketCode == null) return;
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
      builder: (context) => AlertDialog(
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
    decoration: InputDecoration(labelText: label),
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
    decoration: InputDecoration(labelText: label),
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

  @override
  Widget build(BuildContext context) {
    final edit = widget.listing != null;
    final hasCover =
        cover != null || (!removeCover && widget.listing?.coverId != null);
    final currency = markets
        .where((m) => m.code == marketCode)
        .firstOrNull
        ?.currency;
    return PopScope(
      canPop: !saving,
      child: Scaffold(
        appBar: AppBar(title: Text(edit ? 'Edit listing' : 'New listing')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Form(
                key: form,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (loading)
                        const LinearProgressIndicator()
                      else if (marketError != null) ...[
                        Text(marketError!),
                        TextButton(
                          onPressed: loadMarkets,
                          child: const Text('Retry markets'),
                        ),
                      ] else if (markets.isEmpty)
                        const Text(
                          'No markets are currently accepting listings.',
                        )
                      else
                        select('Market', marketCode, {
                          for (final m in markets) m.code: m.name,
                        }, (v) => marketCode = v),
                      if (hasCover)
                        AspectRatio(
                          aspectRatio: 1.8,
                          child: cover == null
                              ? ListingCover(
                                  listing: widget.listing!,
                                  token: widget.token,
                                )
                              : ClipRRect(
                                  borderRadius: BorderRadius.circular(16),
                                  child: Image.memory(
                                    cover!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => const Center(
                                      child: Text('Photo preview unavailable'),
                                    ),
                                  ),
                                ),
                        ),
                      Wrap(
                        spacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: saving || choosingPhoto
                                ? null
                                : choosePhoto,
                            icon: const Icon(
                              Icons.add_photo_alternate_outlined,
                            ),
                            label: Text(
                              hasCover
                                  ? 'Change cover photo'
                                  : 'Add cover photo',
                            ),
                          ),
                          if (hasCover)
                            IconButton(
                              tooltip: 'Remove cover photo',
                              icon: const Icon(Icons.close),
                              onPressed: saving || choosingPhoto
                                  ? null
                                  : () => setState(() {
                                      cover = null;
                                      removeCover =
                                          widget.listing?.coverId != null;
                                    }),
                            ),
                        ],
                      ),
                      field('Title', title, 120),
                      field('Area', area, 120),
                      select(
                        'Category',
                        category,
                        categories,
                        (v) => category = v,
                      ),
                      select('Terms', term, terms, (v) => term = v),
                      field(
                        currency == null ? 'Price' : 'Price ($currency)',
                        price,
                        19,
                        money: true,
                      ),
                      field('Description', description, 3000, lines: 4),
                      select('Visibility', status, {
                        'DRAFT': 'Draft · Only you',
                        'PUBLISHED': 'Published · Visible to everyone',
                      }, (v) => status = v),
                      const SizedBox(height: 18),
                      if (error != null)
                        Semantics(liveRegion: true, child: Text(error!)),
                      FilledButton(
                        onPressed:
                            saving ||
                                choosingPhoto ||
                                loading ||
                                markets.isEmpty
                            ? null
                            : save,
                        child: Text(
                          saving
                              ? 'Please wait…'
                              : status == 'DRAFT'
                              ? 'Save draft'
                              : 'Save and publish',
                        ),
                      ),
                      if (edit)
                        TextButton(
                          onPressed: saving ? null : remove,
                          child: const Text('Delete listing'),
                        ),
                    ],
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
