import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/api.dart';

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// Writes a number with Persian digits, e.g. 12 -> ۱۲.
String faNumber(int number) => number.toString().replaceAllMapped(
  RegExp('[0-9]'),
  (match) => '۰۱۲۳۴۵۶۷۸۹'[int.parse(match[0]!)],
);

String clock(Duration duration) {
  final seconds = duration.inSeconds % 60;
  return '${duration.inMinutes}:${seconds.toString().padLeft(2, '0')}';
}

class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 76});
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.primaryContainer,
        shape: BoxShape.circle,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final height in [.17, .29, .46, .26, .14])
            Container(
              width: size * .059,
              height: size * height,
              margin: EdgeInsets.symmetric(horizontal: size * .022),
              decoration: BoxDecoration(
                color: color.onPrimaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
        ],
      ),
    );
  }
}

class PageHeading extends StatelessWidget {
  const PageHeading(this.title, {super.key, this.action});
  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 13, 18, 9),
    child: Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.headlineMedium),
        ),
        ?action,
      ],
    ),
  );
}

class Cover extends StatelessWidget {
  const Cover(
    this.url, {
    super.key,
    this.size = 56,
    this.placeholderIcon = Icons.music_note,
  });
  final String? url;
  final double size;
  final IconData placeholderIcon;

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Center(child: Icon(placeholderIcon, size: size * .35)),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(size > 100 ? 24 : 10),
      child: SizedBox.square(
        dimension: size,
        child: url == null || url!.isEmpty
            ? placeholder
            : Image.network(
                url!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => placeholder,
                frameBuilder: (_, child, frame, loaded) =>
                    loaded || frame != null ? child : placeholder,
              ),
      ),
    );
  }
}

class StatusPane extends StatelessWidget {
  const StatusPane(
    this.message, {
    super.key,
    this.icon = Icons.music_note_outlined,
    this.action,
  });
  final String message;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      primary: false,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 34, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 10),
            Text(message, textAlign: TextAlign.center),
            if (action != null) ...[const SizedBox(height: 8), action!],
          ],
        ),
      ),
    ),
  );
}

class AsyncPane<T> extends StatelessWidget {
  const AsyncPane({
    super.key,
    required this.value,
    required this.onRetry,
    required this.data,
  });
  final AsyncValue<T> value;
  final VoidCallback onRetry;
  final Widget Function(T) data;

  @override
  Widget build(BuildContext context) => value.when(
    data: data,
    loading: () => const Center(
      child: Padding(
        padding: EdgeInsets.all(20),
        child: CircularProgressIndicator(),
      ),
    ),
    error: (error, _) => StatusPane(
      errorText(error),
      icon: Icons.cloud_off_outlined,
      action: OutlinedButton(
        onPressed: onRetry,
        child: const Text('تلاش مجدد'),
      ),
    ),
  );
}
