import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class SavedPdfs extends StatefulWidget {
  const SavedPdfs({super.key});
  @override
  State<SavedPdfs> createState() => _SavedPdfsState();
}

class _SavedPdfsState extends State<SavedPdfs> {
  static const channel = MethodChannel('mycvcode/downloads');
  List<Map<dynamic, dynamic>> files = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    try {
      final result = await channel.invokeListMethod<dynamic>('list');
      if (!mounted) return;
      setState(() {
        files = (result ?? []).cast<Map<dynamic, dynamic>>();
        loading = false;
        error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          error = 'Could not load saved PDFs. Check storage access and retry.';
        });
      }
    }
  }

  Future<void> act(String action, Map<dynamic, dynamic> file) async {
    String? name;
    if (action == 'rename') {
      var editedName = file['name'] as String;
      name = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Rename PDF'),
          content: TextFormField(
            initialValue: editedName,
            autofocus: true,
            onChanged: (value) => editedName = value,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, editedName.trim()),
              child: const Text('Rename'),
            ),
          ],
        ),
      );
      if (name == null || name.isEmpty) return;
      if (!name.toLowerCase().endsWith('.pdf')) name = '$name.pdf';
    }
    if (!mounted) return;
    if (action == 'delete') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Delete PDF?'),
          content: Text(
            'Permanently delete ${file['name']}? This cannot be undone.',
          ),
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
      if (confirmed != true) return;
    }
    try {
      await channel.invokeMethod<void>(action, {
        'id': file['id'],
        'name': name,
      });
      if (!mounted) return;
      if (action == 'delete') {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PDF permanently deleted.')),
        );
      }
      if (action != 'open') await refresh();
    } on PlatformException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message ?? 'Could not update PDF.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Saved PDFs'),
      actions: [
        IconButton(onPressed: refresh, icon: const Icon(Icons.refresh)),
      ],
    ),
    body: loading
        ? const Center(child: CircularProgressIndicator())
        : Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text('Downloads/MyCvCode · Newest modified first'),
              ),
              Expanded(
                child: error != null
                    ? Center(child: Text(error!))
                    : files.isEmpty
                    ? const Center(child: Text('No saved PDFs yet.'))
                    : ListView.builder(
                        itemCount: files.length,
                        itemBuilder: (context, index) {
                          final file = files[index];
                          final date = DateTime.fromMillisecondsSinceEpoch(
                            file['modified'] as int,
                          );
                          return ListTile(
                            leading: const Icon(Icons.picture_as_pdf_outlined),
                            title: Text(file['name'] as String),
                            subtitle: Text(
                              '${MaterialLocalizations.of(context).formatMediumDate(date)} ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(date))}',
                            ),
                            onTap: () => act('open', file),
                            trailing: PopupMenuButton<String>(
                              onSelected: (action) => act(action, file),
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'open',
                                  child: Text('Open'),
                                ),
                                PopupMenuItem(
                                  value: 'rename',
                                  child: Text('Rename'),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Delete'),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
  );
}
