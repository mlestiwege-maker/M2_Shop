import 'package:flutter/material.dart';
import 'dart:async';

import '../services/api_service.dart';

class BackendStatusBanner extends StatefulWidget {
  const BackendStatusBanner({super.key});

  @override
  State<BackendStatusBanner> createState() => _BackendStatusBannerState();
}

class _BackendStatusBannerState extends State<BackendStatusBanner> {
  bool _showRecovered = false;
  Timer? _recoveredTimer;

  @override
  void initState() {
    super.initState();
    ApiService.backendRecoveryPulse.addListener(_onRecoveredPulse);
  }

  @override
  void dispose() {
    ApiService.backendRecoveryPulse.removeListener(_onRecoveredPulse);
    _recoveredTimer?.cancel();
    super.dispose();
  }

  void _onRecoveredPulse() {
    if (!mounted) return;
    _recoveredTimer?.cancel();
    setState(() => _showRecovered = true);
    _recoveredTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      setState(() => _showRecovered = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: ApiService.backendOffline,
      builder: (context, offline, _) {
        if (!offline && !_showRecovered) return const SizedBox.shrink();

        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          child: offline
              ? ValueListenableBuilder<String>(
                  key: const ValueKey('offline-banner'),
                  valueListenable: ApiService.backendStatusMessage,
                  builder: (context, message, __) {
                    return _StatusBannerFrame(
                      icon: Icons.wifi_off,
                      text: message.isEmpty ? 'Offline mode active' : message,
                      backgroundColor: Colors.orange.withValues(alpha: 0.95),
                      foregroundColor: Theme.of(context).canvasColor,
                    );
                  },
                )
              : _StatusBannerFrame(
                  key: const ValueKey('online-banner'),
                  icon: Icons.wifi,
                  text: 'Back online — live backend data restored.',
                  backgroundColor: Colors.green.withValues(alpha: 0.95),
                  foregroundColor: Colors.white,
                ),
        );
      },
    );
  }
}

class _StatusBannerFrame extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color backgroundColor;
  final Color foregroundColor;

  const _StatusBannerFrame({
    super.key,
    required this.icon,
    required this.text,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(10, 8, 10, 0),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 8,
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(icon, color: foregroundColor, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: foregroundColor,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
