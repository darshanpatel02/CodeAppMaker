import 'dart:convert';
import 'dart:io';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';

const native = MethodChannel('shortcut');
late Directory dir;
List<Map<String, dynamic>> apps = [];
File get db => File('${dir.path}/apps.json');
Future<void> save() => db.writeAsString(jsonEncode(apps));

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  dir = await getApplicationDocumentsDirectory();
  if (await db.exists()) {
    apps = List<Map<String, dynamic>>.from(jsonDecode(await db.readAsString()));
  }
  final id = await native.invokeMethod<String>('launchId');
  final start = apps.where((a) => a['id'] == id).firstOrNull;
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: Colors.indigo),
    home: start == null ? const Home() : Play(start),
  ));
}

Widget photo(String? p, double s) => SizedBox(
    width: s,
    height: s,
    child: p != null && File(p).existsSync()
        ? Image.file(File(p), fit: BoxFit.contain)
        : Icon(Icons.apps, size: s * .7));

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _Home();
}

class _Home extends State<Home> {
  String q = '';

  Future<void> edit([Map<String, dynamic>? a]) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => Edit(a)));
    setState(() {});
  }

  Future<void> action(String v, Map<String, dynamic> a) async {
    if (v == 'edit') await edit(a);
    if (v == 'pin') {
      final ok = await native.invokeMethod<bool>('pin', a);
      if (ok != true && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('This phone does not allow shortcuts')));
      }
    }
    if (v == 'share') {
      final f = File('${(await getTemporaryDirectory()).path}/game_${a['id']}.html');
      await f.writeAsString(a['code']);
      await SharePlus.instance.share(ShareParams(files: [XFile(f.path)]));
    }
    if (v == 'delete' && mounted) {
      final yes = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(title: Text('Delete ${a['name']}?'), actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
              ]));
      if (yes == true) {
        apps.remove(a);
        await save();
        setState(() {});
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = apps.where((a) => a['name'].toLowerCase().contains(q)).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('My Apps')),
      floatingActionButton: FloatingActionButton(onPressed: edit, child: const Icon(Icons.add)),
      body: Column(children: [
        Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search'),
                onChanged: (v) => setState(() => q = v.toLowerCase()))),
        Expanded(
            child: ListView(children: [
          for (final a in list)
            ListTile(
              leading: photo(a['photo'], 56),
              title: Text(a['name']),
              subtitle: Text(a['desc']),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => Play(a))),
              trailing: PopupMenuButton<String>(
                  onSelected: (v) => action(v, a),
                  itemBuilder: (_) => const [
                        PopupMenuItem(value: 'pin', child: Text('Add to home screen')),
                        PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(value: 'share', child: Text('Share code file')),
                        PopupMenuItem(value: 'delete', child: Text('Delete')),
                      ]),
            )
        ])),
      ]),
    );
  }
}

class Edit extends StatefulWidget {
  final Map<String, dynamic>? app;
  const Edit(this.app, {super.key});
  @override
  State<Edit> createState() => _Edit();
}

class _Edit extends State<Edit> {
  late final name = TextEditingController(text: widget.app?['name']);
  late final desc = TextEditingController(text: widget.app?['desc']);
  late final code = TextEditingController(text: widget.app?['code']);
  late String? img = widget.app?['photo'];

  Future<void> pickPhoto() async {
    final x = await openFile(acceptedTypeGroups: const [
      XTypeGroup(label: 'Photo', mimeTypes: ['image/*'])
    ]);
    if (x == null) return;
    final to = '${dir.path}/img_${DateTime.now().millisecondsSinceEpoch}';
    await File(to).writeAsBytes(await x.readAsBytes());
    setState(() => img = to);
  }

  Future<void> pickCode() async {
    final x = await openFile();
    if (x == null) return;
    try {
      code.text = utf8.decode(await x.readAsBytes());
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Choose an HTML or text file')));
      }
    }
  }

  Future<void> done() async {
    final a = widget.app ?? {'id': '${DateTime.now().millisecondsSinceEpoch}'};
    a['name'] = name.text.trim().isEmpty ? 'Untitled' : name.text.trim();
    a['desc'] = desc.text;
    a['code'] = code.text;
    a['photo'] = img;
    if (widget.app == null) apps.add(a);
    await save();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Edit app'), actions: [
          IconButton(onPressed: done, icon: const Icon(Icons.check))
        ]),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Center(child: GestureDetector(onTap: pickPhoto, child: photo(img, 160))),
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
          TextField(controller: desc, decoration: const InputDecoration(labelText: 'Description')),
          const SizedBox(height: 12),
          FilledButton.icon(onPressed: pickCode, icon: const Icon(Icons.upload_file), label: const Text('Upload code file')),
          TextField(controller: code, maxLines: 12, decoration: const InputDecoration(labelText: 'HTML / CSS / JavaScript')),
        ]),
      );
}

class Play extends StatefulWidget {
  final Map<String, dynamic> app;
  const Play(this.app, {super.key});
  @override
  State<Play> createState() => _Play();
}

class _Play extends State<Play> {
  late final web = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted)
    ..loadHtmlString(widget.app['code'], baseUrl: 'https://g${widget.app['id']}.local/');
  @override
  Widget build(BuildContext context) =>
      Scaffold(body: SafeArea(child: WebViewWidget(controller: web)));
}
