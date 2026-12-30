import 'package:flutter_riverpod/flutter_riverpod.dart';
// Note: On Flutter <3.47, replace package:material_ui/material_ui.dart with package:flutter/material.dart.
import 'package:material_ui/material_ui.dart';

import '../../../../core/i18n/app_strings.dart';
import '../../../../core/theme/manim_theme.dart';
import '../../../learn/presentation/providers/learn_notifier.dart';

/// User profile screen: streak, XP, offline pack downloads, and i18n language selector.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _offlineLessonsDownloaded = true;
  bool _wifiOnlyRenders = false;

  @override
  Widget build(BuildContext context) {
    final learnState = ref.watch(learnProvider);
    final activeLocale = ref.watch(localeProvider);
    final strings = AppStrings.of(activeLocale);
    final completedCount = learnState.completedLessonIds.length;
    final totalCount = learnState.lessons.length;

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.profileTitle),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: ManimPalette.border),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
        children: [
          // Stats header card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: ManimPalette.bgCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: ManimPalette.border),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: ManimPalette.cyan.withValues(alpha: 0.18),
                  child: const Icon(
                    Icons.auto_graph_rounded,
                    color: ManimPalette.cyan,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ManimPocket Creator',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Пройдено уроков: $completedCount / $totalCount',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: ManimPalette.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: _StatCard(
                  icon: Icons.local_fire_department_rounded,
                  color: ManimPalette.gold,
                  value: '${learnState.streakDays} дн.',
                  label: 'Серия (Streak)',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatCard(
                  icon: Icons.bolt_rounded,
                  color: ManimPalette.emerald,
                  value: '${learnState.totalXp} XP',
                  label: 'Опыт',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Offline mode card
          Material(
            color: ManimPalette.bgCard,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: ManimPalette.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.offlineSectionTitle,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Скачать все уроки и аудио-версии',
                      style: TextStyle(fontSize: 13),
                    ),
                    subtitle: const Text(
                      'Теория и голос доступны без интернета (~18 МБ)',
                      style: TextStyle(fontSize: 11, color: ManimPalette.textMuted),
                    ),
                    value: _offlineLessonsDownloaded,
                    activeThumbColor: ManimPalette.emerald,
                    onChanged: (val) =>
                        setState(() => _offlineLessonsDownloaded = val),
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Рендер 1080p только по Wi-Fi',
                      style: TextStyle(fontSize: 13),
                    ),
                    value: _wifiOnlyRenders,
                    activeThumbColor: ManimPalette.cyan,
                    onChanged: (val) => setState(() => _wifiOnlyRenders = val),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Language / i18n card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: ManimPalette.bgCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: ManimPalette.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.languageSectionTitle,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final locale in AppLocale.values)
                      ChoiceChip(
                        selected: activeLocale == locale,
                        label: Text(locale.nativeLabel),
                        selectedColor: ManimPalette.cyan.withValues(alpha: 0.2),
                        onSelected: (_) => ref
                            .read(localeProvider.notifier)
                            .setLocale(locale),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ManimPalette.bgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ManimPalette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          Text(
            label,
            style: const TextStyle(fontSize: 11.5, color: ManimPalette.textMuted),
          ),
        ],
      ),
    );
  }
}
