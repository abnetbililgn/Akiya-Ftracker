// ማዘጋጀት፦ flutter create birr && cd birr && flutter pub add sqflite path
// ከዚያ lib/main.dart ን በዚህ ፋይል ይተኩ።
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

// ---------- ዳታቤዝ ----------
class Db {
  static Database? _db;

  static Future<Database> get db async => _db ??= await openDatabase(
        p.join(await getDatabasesPath(), 'birr.db'),
        version: 1,
        // amount በሳንቲም (integer) ይቀመጣል፤ የስሌት ስህተት እንዳይኖር
        onCreate: (d, v) => d.execute('''
          CREATE TABLE tx(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            amount INTEGER NOT NULL CHECK(amount > 0),
            is_income INTEGER NOT NULL,
            category TEXT NOT NULL,
            date TEXT NOT NULL
          )'''),
      );

  // የዚህ ወር መዝገቦች ብቻ
  static Future<List<Map<String, Object?>>> thisMonth() async {
    final month = DateTime.now().toIso8601String().substring(0, 7);
    return (await db).query('tx',
        where: 'date LIKE ?', whereArgs: ['$month%'], orderBy: 'date DESC');
  }

  static Future<void> add(int amount, bool income, String category) async {
    await (await db).insert('tx', {
      'amount': amount,
      'is_income': income ? 1 : 0,
      'category': category,
      'date': DateTime.now().toIso8601String(),
    });
  }

  static Future<void> delete(int id) async {
    await (await db).delete('tx', where: 'id = ?', whereArgs: [id]);
  }
}

// ---------- መተግበሪያ ----------
void main() => runApp(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF0F6B4F)),
      home: const Home(),
    ));

String birr(int cents) => '${(cents / 100).toStringAsFixed(2)} ብር';

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  List<Map<String, Object?>> rows = [];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final r = await Db.thisMonth();
    if (mounted) setState(() => rows = r);
  }

  int total(int income) => rows
      .where((r) => r['is_income'] == income)
      .fold(0, (sum, r) => sum + (r['amount'] as int));

  Future<void> addDialog() async {
    final amount = TextEditingController();
    var income = false;
    var category = 'ምግብ';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('አዲስ መዝገብ'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: amount,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'መጠን (ብር)'),
              ),
              SwitchListTile(
                title: const Text('ገቢ ነው'),
                value: income,
                onChanged: (v) => set(() => income = v),
              ),
              DropdownButton<String>(
                value: category,
                isExpanded: true,
                items: ['ምግብ', 'ትራንስፖርት', 'ኪራይ', 'ደመወዝ', 'ዕቁብ', 'ሌላ']
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) => set(() => category = v!),
              ),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('ተው')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('አስቀምጥ')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final value = double.tryParse(amount.text.trim());
    if (value == null || !value.isFinite || (value * 100).round() <= 0) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('ትክክለኛ መጠን ያስገቡ')));
      }
      return;
    }
    await Db.add((value * 100).round(), income, category);
    await load();
  }

  @override
  Widget build(BuildContext context) {
    final inc = total(1), exp = total(0);
    return Scaffold(
      appBar: AppBar(title: const Text('የብር መከታተያ')),
      floatingActionButton: FloatingActionButton(
          onPressed: addDialog, child: const Icon(Icons.add)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            const Text('የዚህ ወር ቀሪ'),
            Text(birr(inc - exp),
                style: Theme.of(context).textTheme.headlineLarge),
            Text('ገቢ ${birr(inc)}   ወጪ ${birr(exp)}'),
          ]),
        ),
        const Divider(height: 1),
        Expanded(
          child: rows.isEmpty
              ? const Center(child: Text('ለመጀመር + ን ይጫኑ'))
              : ListView(
                  children: rows.map((r) {
                    final isInc = r['is_income'] == 1;
                    return Dismissible(
                      key: ValueKey(r['id']),
                      background: Container(color: Colors.red.shade200),
                      onDismissed: (_) {
                        final id = r['id'] as int;
                        setState(() => rows =
                            rows.where((x) => x['id'] != id).toList());
                        Db.delete(id);
                      },
                      child: ListTile(
                        title: Text(r['category'] as String),
                        subtitle: Text((r['date'] as String).substring(0, 10)),
                        trailing: Text(
                            '${isInc ? '+' : '-'}${birr(r['amount'] as int)}'),
                      ),
                    );
                  }).toList(),
                ),
        ),
      ]),
    );
  }
}
