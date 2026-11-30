import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const FrgApp());

const tr = {
  'en': {
    'app': 'FRG Fruits Supplier', 'receipt': 'Receipt', 'vendors': 'Vendors',
    'report': 'Report', 'name': 'Name', 'phone': 'WhatsApp number (optional)',
    'add': 'Add vendor', 'save': 'Save', 'cancel': 'Cancel',
    'pickVendor': 'Select vendor', 'delivered': 'Crates delivered',
    'returned': 'Crates returned', 'photo': 'Take photo', 'retake': 'Retake photo',
    'send': 'Send on WhatsApp', 'photoReq': 'Photo is required',
    'enterCrates': 'Enter crate count', 'today': "Today's report",
    'balance': 'Balance', 'total': 'Total delivered today',
    'shareReport': 'Share report', 'noVendors': 'Add vendors first',
  },
  'mr': {
    'app': 'FRG फ्रूट्स सप्लायर', 'receipt': 'पावती', 'vendors': 'विक्रेते',
    'report': 'अहवाल', 'name': 'नाव', 'phone': 'व्हॉट्सअ‍ॅप नंबर (ऐच्छिक)',
    'add': 'विक्रेता जोडा', 'save': 'जतन करा', 'cancel': 'रद्द करा',
    'pickVendor': 'विक्रेता निवडा', 'delivered': 'दिलेले क्रेट',
    'returned': 'परत घेतलेले क्रेट', 'photo': 'फोटो काढा', 'retake': 'पुन्हा फोटो काढा',
    'send': 'व्हॉट्सअ‍ॅपवर पाठवा', 'photoReq': 'फोटो आवश्यक आहे',
    'enterCrates': 'क्रेट संख्या टाका', 'today': 'आजचा अहवाल',
    'balance': 'शिल्लक', 'total': 'आज एकूण दिलेले क्रेट',
    'shareReport': 'अहवाल पाठवा', 'noVendors': 'आधी विक्रेता जोडा',
  },
};

class FrgApp extends StatelessWidget {
  const FrgApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'FRG Fruits Supplier',
        theme: ThemeData(colorSchemeSeed: Colors.green, useMaterial3: true),
        home: const Root(),
      );
}

class Root extends StatefulWidget {
  const Root({super.key});
  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> {
  String lang = 'mr';
  int tab = 0;
  bool ready = false;
  late SharedPreferences prefs;
  List<Map<String, dynamic>> vendors = [], receipts = [];
  int? vendor;
  String? photo;
  final dc = TextEditingController(), rc = TextEditingController();

  String t(String k) => tr[lang]![k]!;
  String _2(int n) => n.toString().padLeft(2, '0');

  @override
  void initState() {
    super.initState();
    _load();
  }

  List<Map<String, dynamic>> _dec(String? s) => s == null
      ? []
      : (jsonDecode(s) as List).map((e) => Map<String, dynamic>.from(e)).toList();

  Future<void> _load() async {
    prefs = await SharedPreferences.getInstance();
    lang = prefs.getString('lang') ?? 'mr';
    vendors = _dec(prefs.getString('vendors'));
    receipts = _dec(prefs.getString('receipts'));
    setState(() => ready = true);
  }

  Future<void> _save() async {
    await prefs.setString('vendors', jsonEncode(vendors));
    await prefs.setString('receipts', jsonEncode(receipts));
    await prefs.setString('lang', lang);
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  int _balance(String name) => receipts
      .where((r) => r['vendor'] == name)
      .fold(0, (a, r) => a + (r['delivered'] as int) - (r['returned'] as int));

  bool _isToday(String iso) {
    final d = DateTime.parse(iso), n = DateTime.now();
    return d.year == n.year && d.month == n.month && d.day == n.day;
  }

  Future<void> _snap() async {
    final x = await ImagePicker().pickImage(
        source: ImageSource.camera, imageQuality: 70, maxWidth: 1600);
    if (x == null) return;
    final dir = await getApplicationDocumentsDirectory();
    final path = p.join(dir.path, '${DateTime.now().millisecondsSinceEpoch}.jpg');
    await File(x.path).copy(path);
    setState(() => photo = path);
  }

  Future<void> _send() async {
    if (vendor == null) return _snack(t('pickVendor'));
    final d = int.tryParse(dc.text) ?? 0, r = int.tryParse(rc.text) ?? 0;
    if (d == 0 && r == 0) return _snack(t('enterCrates'));
    if (photo == null) return _snack(t('photoReq'));
    final v = vendors[vendor!];
    final now = DateTime.now();
    final path = photo!;
    receipts.add({
      'vendor': v['name'], 'delivered': d, 'returned': r,
      'photo': path, 'time': now.toIso8601String(),
    });
    await _save();
    final dt = '${_2(now.day)}-${_2(now.month)}-${now.year} ${_2(now.hour)}:${_2(now.minute)}';
    final text = 'FRG Fruits Supplier\nपुरवठा पावती / Supply Receipt\n\n'
        'विक्रेता / Vendor: ${v['name']}\nतारीख / Date: $dt\n'
        'दिलेले क्रेट / Crates delivered: $d\n'
        'परत घेतलेले / Returned: $r\n'
        'तुमच्याकडे एकूण क्रेट / Crates balance with you: ${_balance(v['name'])}';
    setState(() {
      dc.clear();
      rc.clear();
      photo = null;
      vendor = null;
    });
    await Share.shareXFiles([XFile(path)], text: text);
  }

  Widget _receiptTab() {
    if (vendors.isEmpty) return Center(child: Text(t('noVendors')));
    return ListView(padding: const EdgeInsets.all(16), children: [
      DropdownButtonFormField<int>(
        value: vendor,
        decoration: InputDecoration(labelText: t('pickVendor'), border: const OutlineInputBorder()),
        items: [for (var i = 0; i < vendors.length; i++) DropdownMenuItem(value: i, child: Text(vendors[i]['name']))],
        onChanged: (v) => setState(() => vendor = v),
      ),
      const SizedBox(height: 12),
      TextField(controller: dc, keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: t('delivered'), border: const OutlineInputBorder())),
      const SizedBox(height: 12),
      TextField(controller: rc, keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: t('returned'), border: const OutlineInputBorder())),
      const SizedBox(height: 12),
      if (photo != null) ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.file(File(photo!), height: 200, fit: BoxFit.cover)),
      OutlinedButton.icon(onPressed: _snap, icon: const Icon(Icons.camera_alt),
          label: Text(photo == null ? t('photo') : t('retake'))),
      const SizedBox(height: 12),
      FilledButton.icon(onPressed: _send, icon: const Icon(Icons.send), label: Text(t('send'))),
    ]);
  }

  Future<void> _addVendor() async {
    final n = TextEditingController(), ph = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t('add')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: n, decoration: InputDecoration(labelText: t('name'))),
          TextField(controller: ph, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: t('phone'))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(t('save'))),
        ],
      ),
    );
    if (ok == true && n.text.trim().isNotEmpty) {
      vendors.add({'name': n.text.trim(), 'phone': ph.text.trim()});
      await _save();
      setState(() {});
    }
  }

  Widget _vendorsTab() => Scaffold(
        floatingActionButton: FloatingActionButton(onPressed: _addVendor, child: const Icon(Icons.add)),
        body: ListView(children: [
          for (var i = 0; i < vendors.length; i++)
            ListTile(
              title: Text(vendors[i]['name']),
              subtitle: Text('${vendors[i]['phone']}  |  ${t('balance')}: ${_balance(vendors[i]['name'])}'),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  vendors.removeAt(i);
                  await _save();
                  setState(() {});
                },
              ),
            ),
        ]),
      );

  String _reportText() {
    final today = receipts.where((r) => _isToday(r['time']));
    final b = StringBuffer('FRG Fruits Supplier - ${t('today')}\n');
    var total = 0;
    for (final v in vendors) {
      final rs = today.where((r) => r['vendor'] == v['name']);
      if (rs.isEmpty) continue;
      final d = rs.fold<int>(0, (a, r) => a + (r['delivered'] as int));
      final r2 = rs.fold<int>(0, (a, r) => a + (r['returned'] as int));
      total += d;
      b.writeln('${v['name']}: $d / $r2  (${t('balance')}: ${_balance(v['name'])})');
    }
    b.writeln('${t('total')}: $total');
    return b.toString();
  }

  Widget _reportTab() => ListView(padding: const EdgeInsets.all(16), children: [
        Text(t('today'), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(_reportText()),
        const SizedBox(height: 12),
        FilledButton.icon(
            onPressed: () => Share.share(_reportText()),
            icon: const Icon(Icons.share), label: Text(t('shareReport'))),
      ]);

  @override
  Widget build(BuildContext context) {
    if (!ready) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final pages = [_receiptTab(), _vendorsTab(), _reportTab()];
    return Scaffold(
      appBar: AppBar(title: Text(t('app')), actions: [
        TextButton(
          onPressed: () async {
            setState(() => lang = lang == 'en' ? 'mr' : 'en');
            await _save();
          },
          child: Text(lang == 'en' ? 'मराठी' : 'English'),
        ),
      ]),
      body: pages[tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.receipt_long), label: t('receipt')),
          NavigationDestination(icon: const Icon(Icons.store), label: t('vendors')),
          NavigationDestination(icon: const Icon(Icons.bar_chart), label: t('report')),
        ],
      ),
    );
  }
}
