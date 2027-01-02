import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../controllers/auth_controller.dart';
import '../core/network/api_client.dart';
import '../core/storage/auth_store.dart';
import 'estimate_create_screen.dart';
import '../services/print_preference_service.dart';
import '../core/database/local_db.dart';

class EstimatesScreen extends StatefulWidget {
  const EstimatesScreen({super.key, this.settings = false});
  final bool settings;

  static Future<void> open(BuildContext context, {bool settings = false}) =>
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => EstimatesScreen(settings: settings)),
      );

  @override
  State<EstimatesScreen> createState() => _EstimatesScreenState();
}

class _EstimatesScreenState extends State<EstimatesScreen> {
  WebViewController? controller;
  String css = '', company = '', user = '';
  String? error;
  @override
  void initState() {
    super.initState();
    initialize();
  }

  Future<void> initialize() async {
    try {
      final session =
          AuthController.instance.session ??
          await AuthStore.instance.getValidSession();
      company = ApiClient.instance.activeCompanyId;
      user = (session?.user?['id'] ?? session?.user?['_id'] ?? '').toString();
      if (company.isEmpty || user.isEmpty) {
        throw StateError('Sign in and select a company.');
      }
      final html = await rootBundle.loadString('assets/estimates/index.html');
      css = await rootBundle.loadString('assets/estimates/estimate.css');
      final screenCss = await rootBundle.loadString('assets/estimates/screen.css');
      final js = await rootBundle.loadString('assets/estimates/estimate.js');
      if (!mounted) return;
      final web = WebViewController();
      await web.setJavaScriptMode(JavaScriptMode.unrestricted);
      await web.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (r) =>
              r.url == 'about:blank' || r.url.startsWith('data:text/html')
              ? NavigationDecision.navigate
              : NavigationDecision.prevent,
        ),
      );
      await web.addJavaScriptChannel(
        'EstimateChannel',
        onMessageReceived: (m) => handle(web, m.message),
      );
      await web.loadHtmlString(
        html
            .replaceFirst(
              '<link rel="stylesheet" href="estimate.css">',
              '<style>$css</style>',
            )
            .replaceFirst(
              '<link rel="stylesheet" href="screen.css" media="screen">',
              '<style media="screen">$screenCss</style>',
            )
            .replaceFirst(
              '<script src="estimate.js"></script>',
              '<script>$js</script>',
            ),
      );
      if (mounted) setState(() => controller = web);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Future<void> handle(WebViewController web, String message) async {
    final call = jsonDecode(message) as Map;
    final id = call['id'];
    if (id is! int || !mounted) return;
    Map<String, dynamic> reply;
    try {
      final args = Map<String, dynamic>.from(call['args'] as Map);
      final session =
          AuthController.instance.session ??
          await AuthStore.instance.getValidSession();
      final uid = session?.user?['id'] ?? session?.user?['_id'];
      if (session == null ||
          company != ApiClient.instance.activeCompanyId ||
          uid?.toString() != user) {
        throw StateError('Reopen Estimates for the active company.');
      }
      final action = call['action'];
      dynamic data;
      final key = 'estimate-layout.$company.$user';
      switch (action) {
        case 'init':
          final prefs = await SharedPreferences.getInstance();
          data = {
            'settingsPage': widget.settings,
            'settings': (await LocalDb.instance.getPosSettings())['estimateLayout'] ?? jsonDecode(prefs.getString(key) ?? '{}'),
          };
        case 'saveSettings':
          await PrintPreferenceService.instance.documents(session.accessToken,field:'estimateLayout',value:args);
          final prefs = await SharedPreferences.getInstance();
          if (!await prefs.setString(key, jsonEncode(args))) {
            throw StateError('Could not save settings.');
          }
        case 'logo':
          final file = await ImagePicker().pickImage(
            source: ImageSource.gallery,
            maxWidth: 600,
            maxHeight: 600,
            imageQuality: 85,
          );
          if (file != null) {
            final bytes = await file.readAsBytes();
            final mime = bytes.length > 8 && bytes[0] == 137
                ? 'image/png'
                : 'image/jpeg';
            data = 'data:$mime;base64,${base64Encode(bytes)}';
          }
        case 'print':
          final html =
              '<html><head><style>$css</style></head><body>${args['html']}</body></html>';
          await Printing.layoutPdf(
            name: 'Estimate',
            onLayout: (format) =>
                Printing.convertHtml(format: format, html: html),
          );
        case 'newEstimate':
          if (!mounted) break;
          data = await Navigator.of(context).push<Map<String, dynamic>>(
            MaterialPageRoute(builder: (_) => const EstimateCreateScreen()),
          );
        default:
          if (action == 'delete') {
            final confirmed = await showDialog<bool>(
              context: context,
              builder: (dialog) => AlertDialog(
                title: const Text('Delete estimate?'),
                content: Text('Delete ${args['number']}?'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancel')),
                  TextButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Delete')),
                ],
              ),
            );
            if (confirmed != true) { data = false; break; }
          }
          const base = '/api/pos/estimates';
          final path = switch (action) {
            'config' => '$base/config',
            'list' =>
              Uri(path:base,queryParameters:{'status':args['status'] ?? 'all',if(args['before']!=null)'before':'${args['before']}'}).toString(),
            'create' => base,
            'detail' || 'delete' => '$base/${Uri.encodeComponent(args['id'])}',
            'convert' => '$base/${Uri.encodeComponent(args['id'])}/convert',
            'catalog' =>
              '$base/catalog?${Uri(queryParameters: {'kind': args['kind'], 'q': args['q'] ?? ''}).query}',
            _ => throw StateError('Unknown estimate action.'),
          };
          final post = action == 'create' || action == 'convert';
          final response = await ApiClient.instance.authRequest(
            session.accessToken,
            action == 'delete' ? 'DELETE' : post ? 'POST' : 'GET',
            path,
            body: post ? args : null,
            companyIdOverride: company,
          );
          if (!response.success ||
              company != ApiClient.instance.activeCompanyId) {
            throw StateError(response.message);
          }
          data = response.data;
      }
      reply = {'success': true, 'data': data};
    } catch (e) {
      reply = {'success': false, 'message': e.toString()};
    }
    if (mounted) {
      await web.runJavaScript('window.estimateReply($id,${jsonEncode(reply)})');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      foregroundColor: const Color(0xff393c50),
      titleSpacing: 0,
      centerTitle: false,
      title: Text(widget.settings ? 'Estimate layout' : 'Estimates',
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
    ),
    body: SafeArea(
      child: error != null
          ? Center(child: Text(error!))
          : controller == null
          ? const Center(child: CircularProgressIndicator())
          : WebViewWidget(controller: controller!),
    ),
  );
}
