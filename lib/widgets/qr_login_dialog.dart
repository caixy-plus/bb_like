import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../models/bili_models.dart';
import '../services/app_controller.dart';
import '../theme/app_theme.dart';

/// Shows a minimalist Bilibili QR code login modal and polls until confirmed.
Future<bool> showQrLoginDialog(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (_) => const _QrLoginDialog(),
  );
  return result ?? false;
}

class _QrLoginDialog extends StatefulWidget {
  const _QrLoginDialog();

  @override
  State<_QrLoginDialog> createState() => _QrLoginDialogState();
}

class _QrLoginDialogState extends State<_QrLoginDialog> {
  QrCodeSession? _session;
  String _statusText = '正在生成登录二维码...';
  bool _expired = false;
  bool _scanned = false;
  bool _loading = true;
  String? _error;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initQr());
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _initQr() async {
    _pollTimer?.cancel();
    setState(() {
      _loading = true;
      _expired = false;
      _scanned = false;
      _error = null;
      _statusText = '正在生成登录二维码...';
    });

    try {
      final controller = AppScope.of(context);
      final session = await controller.api.generateQrCode();
      if (!mounted) return;
      setState(() {
        _session = session;
        _loading = false;
        _statusText = '请使用哔哩哔哩手机端扫码';
      });
      _pollTimer = Timer.periodic(
        const Duration(seconds: 2),
        (_) => _poll(),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '二维码加载失败，请检查网络连接';
      });
    }
  }

  Future<void> _poll() async {
    final session = _session;
    if (session == null || !mounted) return;
    try {
      final controller = AppScope.of(context);
      final res = await controller.api.pollQrCode(session.qrcodeKey);
      if (!mounted) return;

      if (res.code == 0) {
        _pollTimer?.cancel();
        if (res.cookieHeader.isNotEmpty) {
          await controller.loginWithCookies(res.cookieHeader);
        }
        if (mounted) {
          Navigator.of(context).pop(true);
        }
      } else if (res.code == 86090) {
        setState(() {
          _scanned = true;
          _statusText = '已扫码，请在手机上点击确认';
        });
      } else if (res.code == 86038) {
        _pollTimer?.cancel();
        setState(() {
          _expired = true;
          _statusText = '二维码已过期，点击刷新';
        });
      }
    } catch (_) {
      // Transient poll errors are retried on the next 2s tick.
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(Icons.qr_code_2_rounded, color: p.accent, size: 22),
                  const SizedBox(width: 8),
                  Text(
                    '扫码登录哔哩哔哩',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: p.textSecondary),
                    onPressed: () => Navigator.of(context).pop(false),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                width: 212,
                height: 212,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: p.border),
                ),
                child: _buildQrBody(p),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: _scanned
                      ? const Color(0x1A10B981)
                      : _expired
                          ? p.accentSoft
                          : p.surfaceElevated,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  _error ?? _statusText,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: _scanned
                        ? const Color(0xFF10B981)
                        : _expired || _error != null
                            ? p.accent
                            : p.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '登录后可解锁 1080P 高画质与完整评论区',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11.5, color: p.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQrBody(AppPalette p) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
    }
    if (_error != null || _session == null) {
      return Center(
        child: TextButton.icon(
          onPressed: _initQr,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('重试'),
        ),
      );
    }

    return Stack(
      alignment: Alignment.center,
      children: [
        QrImageView(
          data: _session!.url,
          version: QrVersions.auto,
          size: 184,
          backgroundColor: Colors.white,
          eyeStyle: const QrEyeStyle(
            eyeShape: QrEyeShape.square,
            color: Color(0xFF111827),
          ),
          dataModuleStyle: const QrDataModuleStyle(
            dataModuleShape: QrDataModuleShape.square,
            color: Color(0xFF111827),
          ),
        ),
        if (_expired)
          GestureDetector(
            onTap: _initQr,
            child: Container(
              width: 184,
              height: 184,
              color: Colors.white.withValues(alpha: 0.9),
              alignment: Alignment.center,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.refresh_rounded, size: 32, color: p.accent),
                  const SizedBox(height: 6),
                  const Text(
                    '点击刷新二维码',
                    style: TextStyle(
                      color: Color(0xFF111827),
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
