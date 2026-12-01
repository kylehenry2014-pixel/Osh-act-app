import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';

import '../data/ad_service.dart';
import '../data/connectivity_service.dart';
import '../data/document_integrity.dart';
import '../data/download_allowance_service.dart';
import '../data/subscription_repository.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';

class _LibraryEntry {
  final String title, category, group, asset, filename;
  final bool appointments;
  const _LibraryEntry(this.title, this.category, this.group, this.asset,
      this.filename, this.appointments);
  factory _LibraryEntry.fromJson(Map<String, dynamic> data) => _LibraryEntry(
    data['title'] as String, data['category'] as String,
    data['group'] as String, data['asset'] as String,
    data['filename'] as String, data['appointments'] as bool,
  );
  String get extension => filename.split('.').last.toLowerCase();
  String get format => extension == 'xlsx' ? 'Excel (.xlsx)' : 'Word (.docx)';
}

class OhsDocumentLibraryScreen extends StatefulWidget {
  final bool appointments;
  const OhsDocumentLibraryScreen({super.key, this.appointments = false});
  @override
  State<OhsDocumentLibraryScreen> createState() => _OhsDocumentLibraryScreenState();
}

class _OhsDocumentLibraryScreenState extends State<OhsDocumentLibraryScreen> {
  List<_LibraryEntry>? _entries;
  bool _failed = false;
  @override
  void initState() {
    super.initState();
    _load();
  }
  Future<void> _load() async {
    setState(() { _failed = false; _entries = null; });
    try {
      final raw = await rootBundle.loadString('assets/ohs_document_library/catalog.json');
      final data = jsonDecode(raw) as List<dynamic>;
      final entries = data.map((item) => _LibraryEntry.fromJson(item as Map<String, dynamic>))
          .where((item) => item.appointments == widget.appointments).toList();
      if (entries.length != (widget.appointments ? 43 : 113)) {
        throw const FormatException('Incomplete document catalogue');
      }
      if (mounted) setState(() => _entries = entries);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }
  @override
  Widget build(BuildContext context) {
    final entries = _entries;
    final title = widget.appointments ? 'Legal Appointments' : 'Checklists';
    return Scaffold(
      backgroundColor: AppPalette.of(context).background,
      appBar: PremiumSectionAppBar(title: title),
      body: _failed ? Center(child: TextButton(onPressed: _load,
          child: const Text('Could not load library. Retry')))
          : entries == null ? const Center(child: CircularProgressIndicator())
          : _LibraryBrowser(entries: entries, categoryLevel: true),
    );
  }
}

class _LibraryPage extends StatelessWidget {
  final String title;
  final List<_LibraryEntry> entries;
  final bool groupLevel;
  const _LibraryPage({required this.title, required this.entries, this.groupLevel = false});
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppPalette.of(context).background,
    appBar: PremiumSectionAppBar(title: title),
    body: _LibraryBrowser(entries: entries, groupLevel: groupLevel),
  );
}

class _LibraryBrowser extends StatefulWidget {
  final List<_LibraryEntry> entries;
  final bool categoryLevel, groupLevel;
  const _LibraryBrowser({required this.entries, this.categoryLevel = false, this.groupLevel = false});
  @override
  State<_LibraryBrowser> createState() => _LibraryBrowserState();
}

class _LibraryBrowserState extends State<_LibraryBrowser> {
  String _query = '';
  void _openGroup(String name, List<_LibraryEntry> entries, bool groupLevel) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) =>
        _LibraryPage(title: name, entries: entries, groupLevel: groupLevel)));
  }
  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final query = _query.trim().toLowerCase();
    final grouped = (widget.categoryLevel || widget.groupLevel) && query.isEmpty;
    final Map<String, List<_LibraryEntry>> groups = {};
    if (grouped) {
      for (final entry in widget.entries) {
        final name = widget.categoryLevel ? entry.category : entry.group;
        groups.putIfAbsent(name, () => []).add(entry);
      }
    }
    final results = widget.entries.where((e) =>
      '${e.title} ${e.category} ${e.group} ${e.format}'.toLowerCase().contains(query)).toList();
    final names = groups.keys.toList();
    return SafeArea(top: false, child: Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 8), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${widget.entries.length} editable templates', style: AppText.headline(size: 19).copyWith(color: palette.text)),
          const SizedBox(height: 6),
          Text('Internet required to open or save. Shared daily allowance: 2 Free / 20 Pro.',
            style: AppText.body(size: 12, color: palette.secondaryText)),
          const SizedBox(height: 12),
          TextField(onChanged: (value) => setState(() => _query = value),
            decoration: const InputDecoration(hintText: 'Search documents', prefixIcon: Icon(AppIcons.search))),
        ],
      )),
      Expanded(child: !grouped && results.isEmpty ? const Center(child: Text('No matching documents.')) : ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: grouped ? names.length : results.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          if (grouped) {
            final name = names[index];
            final items = groups[name]!;
            return _tile(name, '${items.length} documents', AppIcons.folderOpenOutlined,
              () => _openGroup(name, items, widget.categoryLevel && items.any((e) => e.group.isNotEmpty)));
          }
          final entry = results[index];
          return _tile(entry.title, '${entry.format}  |  ${entry.group.isEmpty ? entry.category : entry.group}',
            AppIcons.descriptionOutlined, () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => _LibraryDocumentPage(entry: entry))));
        },
      )),
    ]));
  }
  Widget _tile(String title, String subtitle, IconData icon, VoidCallback onTap) {
    final palette = AppPalette.of(context);
    return Material(color: palette.surface, shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8), side: BorderSide(color: palette.border)),
      child: ListTile(onTap: onTap, leading: Icon(icon, color: palette.accent),
        title: Text(title, style: AppText.headline(size: 14, weight: FontWeight.w600).copyWith(color: palette.text)),
        subtitle: Text(subtitle, style: AppText.body(size: 12, color: palette.secondaryText)),
        trailing: Icon(AppIcons.chevronRight, color: palette.secondaryText)));
  }
}

class _LibraryDocumentPage extends StatefulWidget {
  final _LibraryEntry entry;
  const _LibraryDocumentPage({required this.entry});
  @override
  State<_LibraryDocumentPage> createState() => _LibraryDocumentPageState();
}

class _LibraryDocumentPageState extends State<_LibraryDocumentPage> {
  bool _busy = false;
  String? _status;
  bool get _active => mounted && ModalRoute.of(context)?.isCurrent == true;
  void _message(String message) {
    if (mounted) setState(() => _status = message);
  }
  Future<bool> _online() async {
    final connectivity = ConnectivityService.instance;
    connectivity.invalidateCache();
    return connectivity.isOnline();
  }
  Future<void> _deliver({required bool save}) async {
    if (_busy || !_active) return;
    setState(() { _busy = true; _status = null; });
    Directory? folder;
    var keepForExternalViewer = false;
    var consumed = false;
    try {
      if (!await _online()) { _message('Connect to the internet and try again.'); return; }
      if (!_active) return;
      final entry = widget.entry;
      final data = await rootBundle.load(entry.asset);
      if (!_active) return;
      folder = await (await getTemporaryDirectory()).createTemp('ohs_library_');
      final file = File('${folder.path}/${entry.filename}');
      await file.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), flush: true);
      if (await file.length() != data.lengthInBytes || data.lengthInBytes == 0) {
        throw StateError('Incomplete template');
      }
      await DocumentIntegrity.validateFile(file, expectedExtension: entry.extension);
      if (!_active) return;
      final feature = save ? 'ohs_library_save' : 'ohs_library_open';
      if (!SubscriptionRepository.instance.isPro) {
        final count = await AdService.instance.nextRequiredAdCount(feature);
        if (!mounted || !_active) return;
        final approved = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
          title: const Text('Watch an ad to continue'),
          content: Text('Complete ${count == 1 ? 'a short ad' : '$count ads'} to ${save ? 'save' : 'open'} this editable template. This uses one shared daily allowance.'),
          actions: [TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Watch'))],
        ));
        if (!_active || approved != true) return;
        if (!await AdService.instance.watchAds(count)) {
          _message('Advertisement unavailable or incomplete. Please try again.'); return;
        }
        await AdService.instance.recordUnlockedRequest(feature);
      } else {
        if (!mounted || !_active) return;
        final approved = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
          title: const Text('Use one download allowance?'),
          content: const Text('Opening or saving an editable template uses one shared daily allowance.'),
          actions: [TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Continue'))],
        ));
        if (!_active || approved != true) return;
      }
      if (!_active) return;
      if (!await _online()) { _message('Internet connection lost. Please try again.'); return; }
      if (!_active) return;
      final allowance = await DownloadAllowanceService.instance.checkAndConsume();
      consumed = true;
      if (!_active) return;
      final remaining = allowance.hasCounters ? ' ${allowance.remaining} remaining today.' : '';
      if (save) {
        final result = await FlutterFileDialog.saveFile(params: SaveFileDialogParams(sourceFilePath: file.path));
        _message(result == null || result.isEmpty
          ? 'Save cancelled. Your allowance was already used.$remaining'
          : 'Document saved.$remaining');
      } else {
        final result = await OpenFile.open(file.path);
        keepForExternalViewer = result.type == ResultType.done;
        _message(keepForExternalViewer ? 'Document opened.$remaining'
          : 'Could not open. Install a compatible Office app. Your allowance was already used.$remaining');
      }
    } on DownloadLimitException catch (error) {
      _message(error.message);
    } catch (error) {
      debugPrint('Library document delivery failed: ${error.runtimeType}');
      _message(consumed ? 'Could not deliver the document. Your allowance was already used.' : 'Could not prepare the document. Please try again.');
    } finally {
      if (folder != null && !keepForExternalViewer) {
        try { await folder.delete(recursive: true); } catch (_) { /* Best-effort cleanup. */ }
      }
      if (mounted) setState(() => _busy = false);
    }
  }
  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final entry = widget.entry;
    return PopScope(canPop: !_busy, child: Scaffold(
      appBar: const PremiumSectionAppBar(title: 'Document template'),
      backgroundColor: palette.background,
      body: SafeArea(top: false, child: ListView(padding: const EdgeInsets.all(20), children: [
        Icon(AppIcons.descriptionOutlined, size: 48, color: palette.accent),
        const SizedBox(height: 16),
        Text(entry.category, style: AppText.label(color: palette.accent)),
        const SizedBox(height: 8),
        Text(entry.title, style: AppText.headline(size: 23).copyWith(color: palette.text)),
        const SizedBox(height: 8),
        Text('${entry.format} • Editable template', style: AppText.body(color: palette.secondaryText)),
        const SizedBox(height: 20),
        Text('Review and adapt this template for your workplace. Confirm the applicable legal requirements before use.', style: AppText.body(size: 14, color: palette.text)),
        const SizedBox(height: 20),
        Text('Open or Save each uses one shared download allowance. Free users complete an ad; Pro users do not.', style: AppText.body(size: 13, color: palette.secondaryText)),
        const SizedBox(height: 20),
        OutlinedButton.icon(onPressed: _busy ? null : () => _deliver(save: false), icon: const Icon(AppIcons.visibilityOutlined), label: const Text('Open')),
        const SizedBox(height: 10),
        FilledButton.icon(onPressed: _busy ? null : () => _deliver(save: true), icon: const Icon(AppIcons.downloadOutlined), label: const Text('Save to device')),
        if (_busy) ...[const SizedBox(height: 16), const LinearProgressIndicator()],
        if (_status != null) ...[const SizedBox(height: 16), Text(_status!, style: AppText.body(color: palette.text))],
      ])),
    ));
  }
}
