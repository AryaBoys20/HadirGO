import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Notifikasi global di bagian atas layar dengan animasi slide + fade.
/// Tetap memakai nama AppSnackbar agar pemanggil lama tidak perlu diubah semua.
class AppSnackbar {
  static void success(BuildContext context, String message,
      {String title = 'Berhasil'}) {
    showTop(context, title: title, message: message, type: NoticeType.success);
  }

  static void error(BuildContext context, String message,
      {String title = 'Terjadi Kesalahan'}) {
    showTop(context, title: title, message: message, type: NoticeType.error);
  }

  static void info(BuildContext context, String message,
      {String title = 'Informasi'}) {
    showTop(context, title: title, message: message, type: NoticeType.info);
  }

  static void showTop(
    BuildContext context, {
    required String title,
    required String message,
    NoticeType type = NoticeType.success,
    Duration duration = const Duration(seconds: 3),
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _TopNotice(
        title: title,
        message: message,
        type: type,
        duration: duration,
        onDismiss: () {
          if (entry.mounted) entry.remove();
        },
      ),
    );
    overlay.insert(entry);
  }
}

enum NoticeType { success, error, info }

class _TopNotice extends StatefulWidget {
  final String title;
  final String message;
  final NoticeType type;
  final Duration duration;
  final VoidCallback onDismiss;

  const _TopNotice(
      {required this.title,
      required this.message,
      required this.type,
      required this.duration,
      required this.onDismiss});

  @override
  State<_TopNotice> createState() => _TopNoticeState();
}

class _TopNoticeState extends State<_TopNotice>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slide;
  Timer? _timer;

  Color get _color => switch (widget.type) {
        NoticeType.success => const Color(0xFF16834A),
        NoticeType.error => const Color(0xFFCF3F3F),
        NoticeType.info => const Color(0xFF2869B2),
      };
  IconData get _icon => switch (widget.type) {
        NoticeType.success => Icons.check_circle_rounded,
        NoticeType.error => Icons.error_rounded,
        NoticeType.info => Icons.info_rounded,
      };

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 420));
    _slide = Tween<Offset>(begin: const Offset(0, -1.2), end: Offset.zero)
        .animate(
            CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));
    _controller.forward();
    _timer = Timer(widget.duration, _close);
  }

  void _close() async {
    if (!mounted) return;
    await _controller.reverse();
    if (mounted) widget.onDismiss();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: MediaQuery.paddingOf(context).top + 12,
      right: 12,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: (MediaQuery.sizeOf(context).width - 24)
              .clamp(220.0, 340.0)
              .toDouble(),
        ),
        child: Padding(
          padding: const EdgeInsets.only(left: 4),
          child: SlideTransition(
            position: _slide,
            child: FadeTransition(
              opacity: _controller,
              child: Material(
                color: Colors.transparent,
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: _color.withValues(alpha: .16)),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withValues(alpha: .16),
                          blurRadius: 28,
                          offset: const Offset(0, 10))
                    ],
                  ),
                  child: Row(children: [
                    Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                            color: _color.withValues(alpha: .10),
                            borderRadius: BorderRadius.circular(13)),
                        child: Icon(_icon, color: _color, size: 25)),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(widget.title,
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: _color)),
                        const SizedBox(height: 2),
                        Text(widget.message,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 12,
                                height: 1.35,
                                color: AppColors.darkText)),
                      ],
                    )),
                    IconButton(
                        onPressed: _close,
                        icon: const Icon(Icons.close_rounded, size: 19),
                        color: AppColors.secondaryText,
                        visualDensity: VisualDensity.compact),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
