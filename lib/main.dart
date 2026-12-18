import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';

const topic = 'jamal-family-chat-739201';
final notifications = FlutterLocalNotificationsPlugin();
bool appInFront = true;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await notifications.initialize(settings: 
    const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    ),
  );
  runApp(const ChatApp());
}

class ChatApp extends StatelessWidget {
  const ChatApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'جمال هلا الوحدة',
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      home: const ChatPage(),
    );
  }
}

class Msg {
  String id, name, text, type, url, sender;
  int time;
  bool seen = false;
  Msg(this.id, this.name, this.text, this.type, this.url, this.sender, this.time);
  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'text': text, 'type': type,
        'url': url, 'sender': sender, 'time': time, 'seen': seen
      };
  factory Msg.fromJson(Map<String, dynamic> j) => Msg(
        j['id'] ?? '', j['name'] ?? '', j['text'] ?? '',
        j['type'] ?? 'text', j['url'] ?? '', j['sender'] ?? '',
        j['time'] ?? 0)..seen = j['seen'] == true;
}

class ChatPage extends StatefulWidget {
  const ChatPage({super.key});
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> with WidgetsBindingObserver {
  final List<Msg> msgs = [];
  final input = TextEditingController();
  final scroll = ScrollController();
  final recorder = AudioRecorder();
  final player = AudioPlayer();
  String myName = '';
  String myId = '';
  bool recording = false;
  String? playingId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    appInFront = s == AppLifecycleState.resumed;
  }

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    myName = p.getString('name') ?? '';
    myId = p.getString('myId') ?? '';
    if (myId.isEmpty) {
      myId = DateTime.now().millisecondsSinceEpoch.toString();
      await p.setString('myId', myId);
    }
    final saved = p.getStringList('msgs') ?? [];
    setState(() {
      msgs.addAll(saved.map((e) => Msg.fromJson(jsonDecode(e))));
    });
    await Permission.notification.request();
    if (myName.isEmpty) askName();
    listen();
    jump();
  }

  void askName() {
    final c = TextEditingController();
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text('وش اسمك؟'),
        content: TextField(controller: c, autofocus: true),
        actions: [
          TextButton(
            onPressed: () async {
              if (c.text.trim().isEmpty) return;
              myName = c.text.trim();
              final p = await SharedPreferences.getInstance();
              await p.setString('name', myName);
              if (mounted) Navigator.pop(context);
              setState(() {});
            },
            child: const Text('دخول'),
          )
        ],
      ),
    );
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    final list = msgs.length > 500 ? msgs.sublist(msgs.length - 500) : msgs;
    await p.setStringList(
        'msgs', list.map((m) => jsonEncode(m.toJson())).toList());
  }

  void jump() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) {
        scroll.jumpTo(scroll.position.maxScrollExtent);
      }
    });
  }

  void addMsg(Msg m, {bool notify = false}) {
    final old = msgs.where((e) => e.id == m.id); if (old.isNotEmpty) { if (old.first.url.isEmpty && m.url.isNotEmpty) { setState(() => old.first.url = m.url); save(); } return; }
    setState(() => msgs.add(m));
    save();
    jump();
    if (notify && m.sender != myId && !appInFront) {
      notifications.show(
      id :  m.time ~/ 1000,
    title :     m.name,
  body :       m.type == 'image'
            ? 'أرسل صورة'
            : m.type == 'audio'
                ? 'أرسل رسالة صوتية'
                : m.text,
    notificationDetails :     const NotificationDetails(
          android: AndroidNotificationDetails(
            'chat', 'المحادثة',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
    }
  }

  Future<void> listen() async {
    while (mounted) {
      try {
        final req = http.Request('GET', Uri.parse('https://ntfy.sh/$topic/json'));
        final res = await http.Client().send(req);
        await for (final line in res.stream
            .transform(utf8.decoder)
            .transform(const LineSplitter())) {
          if (line.trim().isEmpty) continue;
          final j = jsonDecode(line);
          if (j['event'] != 'message') continue;
          final body = (j['message'] ?? '').toString();
          if (!body.startsWith('HALA1|')) continue;
          final raw = body.substring(6); final m = Msg.fromJson(jsonDecode(raw.startsWith('{') ? raw : utf8.decode(base64Decode(raw))));
          final att = j['attachment'];
          if (att != null && att['url'] != null) m.url = att['url'];
          if (m.type == 'receipt') {
  for (final x in msgs) {
    if (x.id == m.text) x.seen = true;
  }
  if (mounted) setState(() {});
  save();
  continue;
}
final isNew = !msgs.any((x) => x.id == m.id); 
        if (isNew && m.sender != myId) {
  final r = makeMsg(m.id, 'receipt');
  http.post(Uri.parse('https://ntfy.sh/$topic'),
      body: 'HALA1|${jsonEncode(r.toJson())}');
        }   addMsg(m, notify: true);
        }
      } catch (_) {}
      await Future.delayed(const Duration(seconds: 3));
    }
  }

  Msg makeMsg(String text, String type, [String url = '']) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return Msg('$myId-$now', myName, text, type, url, myId, now);
  }

  Future<void> sendText() async {
    final t = input.text.trim();
    if (t.isEmpty || myName.isEmpty) return;
    input.clear();
    final m = makeMsg(t, 'text');
    addMsg(m);
    await http.post(Uri.parse('https://ntfy.sh/$topic'),
        body: 'HALA1|${jsonEncode(m.toJson())}');
  }

  Future<void> sendFile(File f, String type, String filename) async {
    final m = makeMsg('', type);
    addMsg(m);
    final res = await http.put(
      Uri.parse('https://ntfy.sh/$topic'),
      headers: {
        'Filename': filename,
        'Message': 'HALA1|${base64Encode(utf8.encode(jsonEncode(m.toJson())))}',
      },
      body: await f.readAsBytes(),
    );
    try {
      final j = jsonDecode(res.body);
      if (j['attachment']?['url'] != null) {
        setState(() => m.url = j['attachment']['url']);
        save();
      }
    } catch (_) {}
  }

  Future<void> pickImage(ImageSource src) async {
    final x = await ImagePicker().pickImage(source: src, maxWidth: 1280, imageQuality: 70);
    if (x == null) return;
    await sendFile(File(x.path), 'image', 'photo.jpg');
  }

  void imageMenu() {
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.camera_alt),
            title: const Text('الكاميرا'),
            onTap: () {
              Navigator.pop(context);
              pickImage(ImageSource.camera);
            },
          ),
          ListTile(
            leading: const Icon(Icons.photo),
            title: const Text('المعرض'),
            onTap: () {
              Navigator.pop(context);
              pickImage(ImageSource.gallery);
            },
          ),
        ]),
      ),
    );
  }

  Future<void> toggleRecord() async {
    if (recording) {
      final path = await recorder.stop();
      setState(() => recording = false);
      if (path != null) await sendFile(File(path), 'audio', 'voice.m4a');
    } else {
      if (!await recorder.hasPermission()) return;
      final dir = await getTemporaryDirectory();
      final path =
          '${dir.path}/voice-${DateTime.now().millisecondsSinceEpoch}.m4a';
      await recorder.start(
          const RecordConfig(encoder: AudioEncoder.aacLc), path: path);
      setState(() => recording = true);
    }
  }

  Future<void> playAudio(Msg m) async {
    if (playingId == m.id) {
      await player.stop();
      setState(() => playingId = null);
    } else {
      await player.play(UrlSource(m.url));
      setState(() => playingId = m.id);
      player.onPlayerComplete.listen((_) {
        if (mounted) setState(() => playingId = null);
      });
    }
  }

  String clock(int t) {
    final d = DateTime.fromMillisecondsSinceEpoch(t);
    final h = d.hour > 12 ? d.hour - 12 : (d.hour == 0 ? 12 : d.hour);
    final min = d.minute.toString().padLeft(2, '0');
    return '$h:$min ${d.hour >= 12 ? 'م' : 'ص'}';
  }

  Widget bubble(Msg m) {
    final mine = m.sender == myId;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        padding: const EdgeInsets.all(10),
        constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.75),
        decoration: BoxDecoration(
          color: mine ? const Color(0xFFD9FDD3) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 2)],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(m.name,
                style: const TextStyle(
                    color: Colors.teal, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            if (m.type == 'image')
              m.url.isEmpty
                  ? const Text('جاري إرسال الصورة...')
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(m.url),
                    )
            else if (m.type == 'audio')
              InkWell(
                onTap: m.url.isEmpty ? null : () => playAudio(m),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(playingId == m.id ? Icons.stop : Icons.play_arrow,
                      color: Colors.teal, size: 34),
                  const Text('رسالة صوتية'),
                ]),
              )
            else
              Text(m.text, style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 4),
            Text(clock(m.time),
                style: const TextStyle(fontSize: 11, color: Colors.grey)),
            if (mine) Text(m.seen ? '✓✓' : '✓', style: TextStyle(fontSize: 12, color: m.seen ? Colors.blue : Colors.grey)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFECE5DD),
        appBar: AppBar(
          backgroundColor: Colors.teal,
          foregroundColor: Colors.white,
          title: const Text('جمال هلا الوحدة'),
        ),
        body: Column(children: [
          Expanded(
  child: Stack(children: [
    Positioned.fill(
      child: Column(children: [
        Expanded(child: Container(color: const Color(0x33CE1126))),
        Expanded(
          child: Container(
            color: const Color(0x33FFFFFF),
            child: const Center(
              child: Text('الفرقة الرابعة طوارئ',
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Color(0x66000000))),
            ),
          ),
        ),
        Expanded(child: Container(color: const Color(0x33000000))),
      ]),
    ),
    ListView.builder(
      controller: scroll,
      itemCount: msgs.length,
      itemBuilder: (_, i) => bubble(msgs[i]),
    ),
  ]),
),
    
          if (recording)
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text('جاري التسجيل... اضغط المايك مرة ثانية للإرسال',
                  style: TextStyle(color: Colors.red)),
            ),
          SafeArea(
            child: Row(children: [
              IconButton(
                  onPressed: imageMenu,
                  icon: const Icon(Icons.camera_alt, color: Colors.teal)),
              IconButton(
                onPressed: toggleRecord,
                icon: Icon(recording ? Icons.stop_circle : Icons.mic,
                    color: recording ? Colors.red : Colors.teal),
              ),
              Expanded(
                child: TextField(
                  controller: input,
                  decoration: const InputDecoration(
                    hintText: 'اكتب رسالة...',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.all(Radius.circular(24)),
                        borderSide: BorderSide.none),
                  ),
                  onSubmitted: (_) => sendText(),
                ),
              ),
              IconButton(
                  onPressed: sendText,
                  icon: const Icon(Icons.send, color: Colors.teal)),
            ]),
          ),
        ]),
      ),
    );
  }
}
