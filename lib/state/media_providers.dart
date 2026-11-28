// ─────────────────────────────────────────────────────────────────────────
// media_providers.dart — провайдеры инфраструктуры медиа
//
// mediaCacheProvider — синглтон дискового кэша (открывается лениво).
// aliasPathResolverProvider — разрешение «алиас[/подпапка]» →
//   абсолютный путь поверх ExternalTree (кэш путей + splitExternalFolder
//   уже там; здесь только тонкая обёртка, чтобы UI-слою не тащить
//   весь ExternalTree).
//
// Оба провайдера можно переопределить в тестах экранов — перекрыть
// фейком (in-memory cache, статичный resolver).
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/media/media_cache.dart';
import '../core/media/media_custom_previews.dart'
    show configureMediaCustomPreviews;
import '../core/media/media_thumb_source.dart' show AliasPathResolver;
import 'app_state.dart' show externalTreeProvider;
import 'media_settings.dart' show mediaSettingsProvider;

/// Один кэш на приложение. Открывается лениво — первый, кто попросит.
/// В тестах — подменяется MediaCache.inDirectory(Directory.systemTemp...).
///
/// Реализация — FutureProvider, потому что open() асинхронный
/// (path_provider). Потребители — ref.watch(mediaCacheProvider.future)
/// или ref.read(mediaCacheProvider).requireValue, если уверены, что
/// уже загружен.
///
/// Лимит размера — из настроек медиа (media.cacheLimitMb, по умолчанию
/// 1 ГБ). Настройки здесь же и читаются: до первого тумбнейла их никто
/// не грузит, а лимит нужен уже при открытии кэша. Нет базы — работаем
/// на дефолтах.
final mediaCacheProvider = FutureProvider<MediaCache>((ref) async {
  try {
    await ref.read(mediaSettingsProvider.notifier).load();
  } catch (_) {
    // Настройки не прочитались (база не готова) — дефолты из кода.
  }
  final limit = ref.read(mediaSettingsProvider).cacheLimitBytes;
  final cache = await MediaCache.open(maxBytes: limit);
  // Хранилище обложек видео: папку задаём здесь, при подъёме медиа-
  // инфраструктуры, — до первого тумбнейла и без платформенных вызовов в
  // очереди генерации (media_custom_previews.dart).
  await configureMediaCustomPreviews();
  return cache;
});

/// Разрешение «алиас[/подпапка]» → абсолютный путь. Тонкая обёртка
/// над ExternalTree.resolveRoot: он уже умеет split по '/', кэш путей
/// алиасов и «алиас не найден». Дополнительно один раз подгружает
/// пути алиасов (ensureAliases).
///
/// В тестах — переопределяется простой функцией (alias) async => absPath.
final aliasPathResolverProvider = Provider<AliasPathResolver>((ref) {
  final tree = ref.watch(externalTreeProvider.notifier);
  return (aliasOrRef) async {
    await tree.ensureAliases();
    return tree.resolveRoot(aliasOrRef);
  };
});