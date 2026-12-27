import 'package:flutter/material.dart';
import '../../core/widgets.dart';
import '../../models/app_message.dart';
import 'all_notifications_screen.dart';

class HistoryScreen extends StatelessWidget {
  final String userName;
  final String avatarUrl;
  final NotificationContextData? contextData;
  final int maxVisibleNotifications;

  const HistoryScreen({
    super.key,
    required this.userName,
    required this.avatarUrl,
    this.contextData,
    this.maxVisibleNotifications = 4,
  });

  String _formatRelativeTime(DateTime? timestamp) {
    if (timestamp == null) return 'щойно';
    final diff = DateTime.now().difference(timestamp);
    if (diff.inMinutes < 1) return 'щойно';
    if (diff.inMinutes < 60) return '${diff.inMinutes} хв';
    if (diff.inHours < 24) return '${diff.inHours} год';
    if (diff.inDays < 7) return '${diff.inDays} дн';
    final weeks = (diff.inDays / 7).floor();
    return '$weeks тиж';
  }

  List<_HistoryEntry> _buildRecentEntries(DateTime now) {
    final data = contextData;
    final entries = <_HistoryEntry>[
      _HistoryEntry(
        header: 'Нещодавні',
        message: AppMessage(
          emoji: '🐣',
          text: 'Привіт! Вітаю в Engleasysh — будемо вивчати мову разом.',
          time: _formatRelativeTime(data?.firstSeenAt ?? now),
        ),
      ),
    ];

    if (data != null) {
      if (data.completedSessionsCount >= 1) {
        entries.add(
          _HistoryEntry(
            message: AppMessage(
              emoji: '🎙️',
              text: 'Перший контакт: ти вже провела першу голосову сесію!',
              time: _formatRelativeTime(data.lastSessionAt),
            ),
          ),
        );
      }

      if (data.wordsDueForReview >= 5) {
        entries.add(
          _HistoryEntry(
            header: 'Раніше',
            message: AppMessage(
              emoji: '📚',
              text: 'Час повторити ${data.wordsDueForReview} слів зі словника, щоб не забути!',
              time: _formatRelativeTime(data.lastSessionAt),
            ),
          ),
        );
      }

      if (data.streakDays >= 2) {
        entries.add(
          _HistoryEntry(
            message: AppMessage(
              emoji: '🔥',
              text: 'Вогонь! Ти вже ${data.streakDays} дн. поспіль практикуєш англійську.',
              time: _formatRelativeTime(data.lastSessionAt),
            ),
          ),
        );
      }

      if (data.dictionaryWordsCount >= 1) {
        entries.add(
          _HistoryEntry(
            message: AppMessage(
              emoji: '📖',
              text: 'У словнику вже ${data.dictionaryWordsCount} слів — так тримати.',
              time: _formatRelativeTime(data.lastSessionAt),
            ),
          ),
        );
      }

      if (data.lastSessionAt != null &&
          now.difference(data.lastSessionAt!) >= const Duration(days: 3)) {
        entries.add(
          _HistoryEntry(
            message: AppMessage(
              emoji: '🌙',
              text: 'Давно тебе не було. Повернися до навчання!',
              time: _formatRelativeTime(data.lastSessionAt),
            ),
          ),
        );
      }
    }

    final limited = entries.take(maxVisibleNotifications).toList();
    // Прибираємо дубль заголовка "Раніше", якщо він стоїть на першому елементі
    if (limited.isNotEmpty && limited.first.header == 'Раніше') {
      limited[0] = _HistoryEntry(header: 'Нещодавні', message: limited.first.message);
    }
    return limited;
  }

  @override
  Widget build(BuildContext context) {
    final entries = _buildRecentEntries(DateTime.now());
    final shownHeaders = <String>{};

    return Container(
      color: bgColor,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: 22,
                vertical: 14,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 28,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    HeaderRight(
                      userName: userName,
                      avatarUrl: avatarUrl,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Center(
                            child: Text(
                              "Let's have a look!",
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                color: fontColor,
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          ...entries.map((entry) {
                            final header = entry.header;
                            final showHeader = header != null && shownHeaders.add(header);
                            final msg = entry.message;

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (showHeader)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: Align(
                                      alignment: Alignment.centerRight,
                                      child: Text(
                                        header,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: Color(0xff73879C),
                                        ),
                                      ),
                                    ),
                                  ),
                                Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 13,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(22),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(.05),
                                        blurRadius: 16,
                                        offset: const Offset(0, 6),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${msg.emoji ?? ''} ${msg.text ?? ''}'.trim(),
                                          style: const TextStyle(
                                            fontSize: 14.5,
                                            height: 1.35,
                                            color: fontColor,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        msg.time ?? '',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Color(0xff8E9BAB),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          }),
                          const SizedBox(height: 4),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 6,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => AllNotificationsScreen(
                                      contextData: contextData,
                                    ),
                                  ),
                                );
                              },
                              child: const Text(
                                'Переглянути всі сповіщення',
                                style: TextStyle(
                                  color: fontColor,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _HistoryEntry {
  final String? header;
  final AppMessage message;

  const _HistoryEntry({
    this.header,
    required this.message,
  });
}