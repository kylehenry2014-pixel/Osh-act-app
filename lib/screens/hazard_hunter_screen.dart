import 'dart:convert';

import '../data/ad_service.dart';
import '../data/game_progress_service.dart';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

class HazardHunterScreen extends StatefulWidget {
  const HazardHunterScreen({super.key});

  @override
  State<HazardHunterScreen> createState() =>
      _HazardHunterScreenState();
}

class _HazardHunterScreenState
    extends State<HazardHunterScreen> {
  static const _host = 'ohs-hazard-hunter.web.app';

  late final WebViewController _controller;

  bool _loading = true;
  bool _failed = false;
  int _progress = 0;

  bool _trusted(Uri? uri) =>
      uri != null &&
      uri.scheme == 'https' &&
      uri.host == _host &&
      uri.port == 443 &&
      uri.userInfo.isEmpty &&
      !uri.hasQuery &&
      (uri.path == '/' || uri.path == '/index.html');

  @override
  void initState() {
    super.initState();
    _controller = WebViewController();
    _configure();
  }

  Future<void> _configure() async {
    try {
      await _controller.setJavaScriptMode(
        JavaScriptMode.unrestricted,
      );

      await _controller.setBackgroundColor(
        const Color(0xFF101820),
      );

      await _controller.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            return _trusted(Uri.tryParse(request.url))
                ? NavigationDecision.navigate
                : NavigationDecision.prevent;
          },
          onProgress: (value) {
            if (!mounted) return;
            setState(() => _progress = value);
          },
          onPageStarted: (_) {
            if (!mounted) return;
            setState(() {
              _loading = true;
              _failed = false;
              _progress = 0;
            });
          },
          onPageFinished: (_) {
            if (!mounted) return;
            setState(() => _loading = false);
          },
          onWebResourceError: (error) {
            if (!mounted ||
                error.isForMainFrame == false) {
              return;
            }
            setState(() {
              _loading = false;
              _failed = true;
            });
          },
        ),
      );

      await _controller.addJavaScriptChannel(
        'HazardHunterNative',
        onMessageReceived: _onGameMessage,
      );

      await _controller.addJavaScriptChannel(
        'HazardHunterProgress',
        onMessageReceived: _onProgressMessage,
      );

      await _loadGame();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _loadGame() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
      _failed = false;
      _progress = 0;
    });

    try {
      await _controller.loadRequest(
        Uri.https(_host, '/'),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  final _gameProgress = GameProgressService();

  Future<void> _onProgressMessage(
    JavaScriptMessage message,
  ) async {
    try {
      if (!mounted || message.message.length > 70000) {
        return;
      }

      final url = await _controller.currentUrl();

      if (!mounted ||
          !_trusted(Uri.tryParse(url ?? ''))) {
        return;
      }

      final request = jsonDecode(message.message);

      if (request is! Map<String, dynamic>) return;

      final id = request['id'];

      if (id is! String ||
          id.isEmpty ||
          id.length > 100) {
        return;
      }

      final result = await _gameProgress.handle(request);

      if (!mounted) return;

      final activeUrl = await _controller.currentUrl();

      if (!mounted ||
          !_trusted(Uri.tryParse(activeUrl ?? ''))) {
        return;
      }

      await _controller.runJavaScript(
        'window.hhProgressResult?.('
        '${jsonEncode(id)},${jsonEncode(result)});',
      );
    } catch (_) {
      debugPrint('Hazard Hunter progress bridge unavailable.');
    }
  }

  Future<void> _onGameMessage(
    JavaScriptMessage message,
  ) async {
    try {
      if (message.message.length > 512) return;

      final currentUrl =
          await _controller.currentUrl();

      if (!mounted ||
          !_trusted(Uri.tryParse(currentUrl ?? ''))) {
        return;
      }

      final data = jsonDecode(message.message);

      if (data is! Map<String, dynamic>) return;

      final id = data['id'];
      final mission = data['mission'];

      if (data['type'] != 'stage_ad' ||
          id is! String ||
          id.isEmpty ||
          id.length > 100 ||
          mission is! int ||
          mission < 1 ||
          mission > 6) {
        return;
      }

      final dismissed =
          await AdService.instance.showGameInterstitial(
        canPresent: () =>
            mounted &&
            !_loading &&
            !_failed &&
            ModalRoute.of(context)?.isCurrent == true,
      );

      if (!mounted) return;

      final activeUrl = await _controller.currentUrl();

      if (!mounted ||
          !_trusted(Uri.tryParse(activeUrl ?? ''))) {
        return;
      }

      final status =
          dismissed ? 'dismissed' : 'unavailable';

      await _controller.runJavaScript(
        'window.hhAdResult(${jsonEncode(id)},'
        '${jsonEncode(status)});',
      );

    } catch (_) {
      debugPrint('Hazard Hunter bridge request failed.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF101820),
      appBar: AppBar(
        title: const Text('Hazard Hunter'),
        actions: [
          IconButton(
            tooltip: 'Reload game',
            onPressed: _loading ? null : _loadGame,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Stack(
          children: [
            Positioned.fill(
              child: WebViewWidget(
                controller: _controller,
              ),
            ),
            if (_loading)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: LinearProgressIndicator(
                  value: _progress / 100,
                  color: const Color(0xFFF2BD41),
                ),
              ),
            if (_failed)
              Positioned.fill(
                child: ColoredBox(
                  color: const Color(0xFF101820),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.wifi_off,
                            color: Colors.white,
                            size: 48,
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Internet connection required',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Reconnect to continue playing.',
                            style: TextStyle(
                              color: Colors.white70,
                            ),
                          ),
                          const SizedBox(height: 20),
                          FilledButton(
                            onPressed: _loadGame,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}