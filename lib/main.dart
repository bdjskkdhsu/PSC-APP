import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:csv/csv.dart';

const url =
    'https://raw.githubusercontent.com/bdjskkdhsu/PSC-APP/main/content.csv';
typedef Rows = List<List<String>>;

void main() => runApp(MaterialApp(
    title: 'AJK PSC Mentor',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: Colors.green),
    home: const Home()));

Future<Rows> load() async {
  final r = await http.get(Uri.parse(url));
  if (r.statusCode != 200) throw Exception('load failed');
  return const CsvToListConverter(shouldParseNumbers: false, eol: '\n')
      .convert(utf8.decode(r.bodyBytes))
      .skip(1)
      .map((e) => e.map((c) => '$c'.trim()).toList())
      .where((e) => e.length >= 9)
      .toList();
}

void open(BuildContext c, Widget w) =>
    Navigator.push(c, MaterialPageRoute(builder: (_) => w));

Widget menu(String title, Iterable<String> items, void Function(String) tap,
        {Widget? button}) =>
    Scaffold(
        appBar: AppBar(title: Text(title)),
        floatingActionButton: button,
        body: ListView(padding: const EdgeInsets.all(8), children: [
          for (final s in items)
            Card(
                child: ListTile(
                    title: Text(s),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => tap(s)))
        ]));

class Home extends StatelessWidget {
  const Home({super.key});
  @override
  Widget build(BuildContext context) => FutureBuilder<Rows>(
      future: load(),
      builder: (context, s) {
        if (s.hasError) {
          return const Scaffold(
              body: Center(child: Text('Mawad load nahi hua')));
        }
        if (!s.hasData) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        final d = s.data!;
        return menu('AJK PSC Mentor', d.map((r) => r[0]).toSet(), (m) {
          final sub = d.where((r) => r[0] == m).toList();
          open(context, menu(m, sub.map((r) => r[1]).toSet(), (t) {
            open(context, Topic(t, sub.where((r) => r[1] == t).toList()));
          }));
        },
            button: FloatingActionButton.extended(
                onPressed: () => open(context, Maker(d)),
                icon: const Icon(Icons.quiz),
                label: const Text('Quiz Maker')));
      });
}

class Topic extends StatelessWidget {
  final String name;
  final Rows rows;
  const Topic(this.name, this.rows, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: Text(name)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        for (final n in rows.where((r) => r[2] == 'note'))
          Card(
              child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(n[3], style: const TextStyle(fontSize: 18)))),
        FilledButton(
            onPressed: () => open(
                context, Quiz(rows.where((r) => r[2] == 'mcq').toList(), 0)),
            child: const Text('Quiz shuru karein'))
      ]));
}

class Maker extends StatefulWidget {
  final Rows rows;
  const Maker(this.rows, {super.key});
  @override
  State<Maker> createState() => _MakerState();
}

class _MakerState extends State<Maker> {
  String subject = 'Sab';
  int count = 10, minutes = 5;

  Widget pick<T>(String label, T value, List<T> items, void Function(T) set) =>
      ListTile(
          title: Text(label),
          trailing: DropdownButton<T>(
              value: value,
              items: [
                for (final i in items)
                  DropdownMenuItem(value: i, child: Text('$i'))
              ],
              onChanged: (v) => setState(() => set(v as T))));

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Quiz Maker')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        pick('Mazmoon', subject, ['Sab', ...widget.rows.map((r) => r[0]).toSet()],
            (v) => subject = v),
        pick('Sawal', count, [5, 10, 20, 50], (v) => count = v),
        pick('Minutes', minutes, [2, 5, 10, 30], (v) => minutes = v),
        FilledButton(
            onPressed: () {
              final q = widget.rows
                  .where((r) =>
                      r[2] == 'mcq' && (subject == 'Sab' || r[0] == subject))
                  .toList()
                ..shuffle();
              open(context, Quiz(q.take(count).toList(), minutes * 60));
            },
            child: const Text('Start'))
      ]));
}

class Quiz extends StatefulWidget {
  final Rows q;
  final int seconds;
  const Quiz(this.q, this.seconds, {super.key});
  @override
  State<Quiz> createState() => _QuizState();
}

class _QuizState extends State<Quiz> {
  int i = 0, score = 0, left = 0;
  int? picked;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    left = widget.seconds;
    if (left > 0) {
      timer = Timer.periodic(const Duration(seconds: 1), (t) {
        setState(() {
          left--;
          if (left == 0) i = widget.q.length;
          if (i == widget.q.length) t.cancel();
        });
      });
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final done = i >= widget.q.length;
    final r = done ? null : widget.q[i];
    final answer = done ? -1 : 'ABCD'.indexOf(r![8].toUpperCase());
    return Scaffold(
        appBar: AppBar(
            title: Text(widget.seconds > 0 && !done
                ? 'Time: ${left ~/ 60}:${(left % 60).toString().padLeft(2, '0')}'
                : 'Quiz')),
        body: done
            ? Center(
                child: Text('Score: $score / ${widget.q.length}',
                    style: const TextStyle(fontSize: 28)))
            : ListView(padding: const EdgeInsets.all(16), children: [
                Text('${i + 1}. ${r![3]}',
                    style: const TextStyle(fontSize: 20)),
                for (var o = 0; o < 4; o++)
                  Card(
                      color: picked == null
                          ? null
                          : o == answer
                              ? Colors.green.withOpacity(0.4)
                              : o == picked
                                  ? Colors.red.withOpacity(0.4)
                                  : null,
                      child: ListTile(
                          title: Text(r[4 + o]),
                          onTap: picked != null
                              ? null
                              : () => setState(() {
                                    picked = o;
                                    if (o == answer) score++;
                                  }))),
                if (picked != null)
                  FilledButton(
                      onPressed: () => setState(() {
                            i++;
                            picked = null;
                          }),
                      child: const Text('Next'))
              ]));
  }
}
