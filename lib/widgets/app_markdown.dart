import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';

/// Builds the shared Markdown typography used throughout the app.
MarkdownStyleSheet appMarkdownStyleSheet(BuildContext context) {
  final textTheme = Theme.of(context).textTheme;
  final colorScheme = Theme.of(context).colorScheme;
  final body = textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface);
  final supporting = textTheme.bodyMedium?.copyWith(
    color: colorScheme.onSurfaceVariant,
  );

  return MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
    p: body,
    h1: textTheme.headlineSmall?.copyWith(color: colorScheme.onSurface),
    h2: textTheme.titleLarge?.copyWith(color: colorScheme.onSurface),
    h3: textTheme.titleMedium?.copyWith(color: colorScheme.onSurface),
    strong: body?.copyWith(fontWeight: FontWeight.w700),
    em: body?.copyWith(fontStyle: FontStyle.italic),
    listBullet: supporting,
    a: textTheme.bodyMedium?.copyWith(color: colorScheme.primary),
  );
}
