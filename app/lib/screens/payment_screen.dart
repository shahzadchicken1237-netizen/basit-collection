import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../config.dart';
import '../theme.dart';

/// PayFast / Card ka secure page WebView mein kholta hai.
/// Jab backend /payments/result?status=... par bhejta hai to screen band
/// ho kar true (paid) ya false (fail) wapas karti hai.
class PaymentScreen extends StatefulWidget {
  final String url;

  const PaymentScreen({super.key, required this.url});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  late final WebViewController _controller;
  int _progress = 0;
  bool _done = false;

  /// Local testing: backend "localhost" link deta hai jo phone par nahi chalta,
  /// is liye usay app ke API_URL se badal dete hain.
  String _fixUrl(String url) {
    final u = Uri.parse(url);
    if (u.host == 'localhost' || u.host == '127.0.0.1') {
      final base = Uri.parse(Config.apiUrl);
      return u.replace(scheme: base.scheme, host: base.host, port: base.port).toString();
    }
    return url;
  }

  bool _checkResult(String url) {
    if (_done || !url.contains('/payments/result')) return false;
    _done = true;
    final ok = Uri.parse(url).queryParameters['status'] == 'success';
    Future.delayed(const Duration(milliseconds: 1200), () {
      if (mounted) Navigator.pop(context, ok);
    });
    return true;
  }

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(AppColors.ivory)
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
        onPageStarted: _checkResult,
        onNavigationRequest: (req) {
          _checkResult(req.url);
          return NavigationDecision.navigate;
        },
      ))
      ..loadRequest(Uri.parse(_fixUrl(widget.url)));
  }

  Future<bool> _confirmLeave() async {
    if (_done) return true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Leave payment?'),
        content: const Text('Your order is saved. You can pay later from "Orders".'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Continue payment')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Yes, leave')),
        ],
      ),
    );
    return leave == true;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmLeave() && context.mounted) Navigator.pop(context, false);
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Row(children: [
            Icon(Icons.lock_rounded, size: 18, color: AppColors.success),
            SizedBox(width: 6),
            Text('Secure Payment'),
          ]),
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            onPressed: () async {
              if (await _confirmLeave() && context.mounted) Navigator.pop(context, false);
            },
          ),
          bottom: _progress < 100
              ? PreferredSize(
                  preferredSize: const Size.fromHeight(2),
                  child: LinearProgressIndicator(value: _progress / 100, color: AppColors.coral, minHeight: 2),
                )
              : null,
        ),
        body: WebViewWidget(controller: _controller),
      ),
    );
  }
}
