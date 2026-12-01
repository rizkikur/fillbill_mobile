import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';

class SnapWebviewScreen extends StatefulWidget {
  final String paymentUrl;

  const SnapWebviewScreen({super.key, required this.paymentUrl});

  @override
  State<SnapWebviewScreen> createState() => _SnapWebviewScreenState();
}

class _SnapWebviewScreenState extends State<SnapWebviewScreen> {
  late final WebViewController _controller;
  bool _isLoading = true;
  bool _closing = false;

  void _close() {
    if (!mounted || _closing) return;
    _closing = true;
    Navigator.of(context).pop();
  }

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (!mounted) return;
            setState(() {
              _isLoading = true;
            });
          },
          onPageFinished: (_) {
            if (!mounted) return;
            setState(() {
              _isLoading = false;
            });
          },
          onNavigationRequest: (request) {
            if (!mounted || !request.isMainFrame) return NavigationDecision.navigate;
            final uri = Uri.tryParse(request.url);
            if (uri == null) return NavigationDecision.prevent;
            final path = uri.pathSegments.lastOrNull?.toLowerCase();
            final code = uri.queryParameters['status_code'];
            if (path == 'finish' || path == 'error' || code == '200' || code == '202') {
              _close();
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.paymentUrl));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        title: const Text('Pembayaran Deposit'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: _close,
        ),
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isLoading)
            Container(
              color: AppColors.bgLight,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(AppColors.accentEmeraldDark),
                    ),
                    const SizedBox(height: 16),
                    Text('Menghubungkan ke Gateway...', style: AppTypography.bodySmall),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

