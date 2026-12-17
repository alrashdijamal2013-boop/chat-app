import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';

void main() => runApp(const ChatApp());

const topic = 'jamal-family-chat-739201';

class ChatApp extends StatelessWidget {
  const ChatApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      home: const ChatPage(),
    );
  }
}

class Msg {
  final String name;
  final String text;
  final bool mine;
  Msg(this.name, this.text, this.mine);
}

class ChatPage extends StatefulWidget {
  const ChatPage({super.key});
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final messages = <Msg>[];
  final input = TextEditingController();
  final nameInput = TextEditingController(text: 'جمال');
  String myName = 'جمال';
  bool connected = false;

  @override
  void initState() {
    super.initState();
    listen();
  }

  Future<void> listen() async {
    try {
      final client = HttpClient();
      final req = await client.getUrl(
        Uri.parse('https://ntfy.sh/$topic/json'),
      );
      var res = await req.close();
      setState(() => connected = true);
      res.transform(utf8.decoder).transform(const LineSplitter()).listen((line) {
        if (line.trim().isEmpty) return;
        final data = jsonDecode(line);
        if (data['event'] != 'message') return;
        var name = (data['title'] ?? 'بدون اسم').toString();
        name = Uri.decodeComponent(name);
        final text = (data['message'] ?? '').toString();
        setState(() => messages.add(Msg(name, text, name == myName)));
      });
    } catch (_) {
      setState(() => connected = false);
    }
  }

  Future<void> send() async {
    final text = input.text.trim();
    if (text.isEmpty) return;
    input.clear();
    try {
      final client = HttpClient();
      final req = await client.postUrl(Uri.parse('https://ntfy.sh/$topic'));
      req.headers.set('Title', Uri.encodeComponent(myName));
      req.headers.contentType = ContentType.text;
      req.write(text);
      await req.close();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ما وصلت الرسالة، تأكد من النت')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('مجموعة جمال'),
            Text(
              connected ? 'متصل بالنت' : 'جاري الاتصال...',
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.person),
            onPressed: () async {
              nameInput.text = myName;
              final ok = await showDialog<bool>(
                context: context,
                builder: (_) => AlertDialog(
                  title: const Text('اسمك في المجموعة'),
                  content: TextField(controller: nameInput),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('حفظ'),
                    ),
                  ],
                ),
              );
              if (ok == true && nameInput.text.trim().isNotEmpty) {
                setState(() => myName = nameInput.text.trim());
              }
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: messages.isEmpty
                ? const Center(child: Text('اكتب أول رسالة للمجموعة'))
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: messages.length,
                    itemBuilder: (_, i) {
                      final m = messages[i];
                      return Align(
                        alignment: m.mine
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: m.mine
                                ? Colors.teal.shade100
                                : Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.teal,
                                ),
                              ),
                              Text(m.text, style: const TextStyle(fontSize: 17)),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: input,
                    decoration: const InputDecoration(
                      hintText: 'اكتب رسالة...',
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => send(),
                  ),
                ),
                const SizedBox(width: 8),
                FloatingActionButton(
                  onPressed: send,
                  child: const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
