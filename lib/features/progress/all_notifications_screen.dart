import 'package:flutter/material.dart';
import '../../core/widgets.dart';
import '../../main.dart' show MainNavigator;
import '../../models/app_message.dart';

class NotificationContextData {
  final int dictionaryWordsCount;
  final int wordsDueForReview;
  final int completedSessionsCount;
  final int streakDays;
  final DateTime? lastSessionAt;
  final DateTime firstSeenAt;

  const NotificationContextData({
    required this.dictionaryWordsCount,
    required this.wordsDueForReview,
    required this.completedSessionsCount,
    required this.streakDays,
    required this.lastSessionAt,
    required this.firstSeenAt,
  });
}

class AllNotificationsScreen extends StatelessWidget {
  final NotificationContextData? contextData;

  const AllNotificationsScreen({
    super.key,
    this.contextData,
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

  List<AppMessage> _buildRealNotifications(DateTime now) {
    final data = contextData;
    final recent = <AppMessage>[
      AppMessage(
        emoji: '🐣',
        text: 'Привіт! Вітаю в Engleasysh — будемо вивчати мову разом.',
        time: _formatRelativeTime(data?.firstSeenAt ?? now),
      ),
    ];
    final earlier = <AppMessage>[];

    if (data != null) {
      if (data.completedSessionsCount >= 1) {
        recent.add(
          AppMessage(
            emoji: '🎙️',
            text: 'Перший контакт: ти вже провела першу голосову сесію!',
            time: _formatRelativeTime(data.lastSessionAt),
          ),
        );
      }

      if (data.wordsDueForReview >= 5) {
        earlier.add(
          AppMessage(
            emoji: '📚',
            text: 'Час повторити ${data.wordsDueForReview} слів зі словника, щоб не забути!',
            time: _formatRelativeTime(data.lastSessionAt),
          ),
        );
      }

      if (data.streakDays >= 2) {
        earlier.add(
          AppMessage(
            emoji: '🔥',
            text: 'Вогонь! Ти вже ${data.streakDays} дн. поспіль практикуєш англійську.',
            time: _formatRelativeTime(data.lastSessionAt),
          ),
        );
      }

      if (data.dictionaryWordsCount >= 1) {
        earlier.add(
          AppMessage(
            emoji: '📖',
            text: 'У словнику вже ${data.dictionaryWordsCount} слів — так тримати.',
            time: _formatRelativeTime(data.lastSessionAt),
          ),
        );
      }

      if (data.lastSessionAt != null &&
          now.difference(data.lastSessionAt!) >= const Duration(days: 3)) {
        earlier.add(
          AppMessage(
            emoji: '🌙',
            text: 'Давно тебе не було. Повернися до навчання!',
            time: _formatRelativeTime(data.lastSessionAt),
          ),
        );
      }
    }

    final result = <AppMessage>[
      const AppMessage(header: 'Нещодавні'),
      ...recent,
    ];

    if (earlier.isNotEmpty) {
      result.add(const AppMessage(header: 'Раніше'));
      result.addAll(earlier);
    }

    return result;
  }

  Widget _buildStaticNavItem(BuildContext context, String asset, int targetIndex) {
    return GestureDetector(
      onTap: () {
        Navigator.pushAndRemoveUntil(
          context,
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) =>
                MainNavigator(initialIndex: targetIndex),
            transitionsBuilder: (context, animation, secondaryAnimation, child) {
              return FadeTransition(
                opacity: animation,
                child: child,
              );
            },
            transitionDuration: const Duration(milliseconds: 400),
          ),
          (route) => false,
        );
      },
      child: Image.asset(
        asset,
        width: 32,
        height: 32,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _buildRealNotifications(DateTime.now());

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        centerTitle: false,
        title: const Text(
          'All notifications',
          style: TextStyle(
            color: fontColor,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        leading: IconButton(
          icon: Image.asset(
            'assets/arrow.png',
            width: 24,
            height: 24,
            color: fontColor,
            errorBuilder: (c, e, s) => const Icon(Icons.arrow_back_ios_new, color: fontColor),
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];

            if (item.isHeader) {
              return Padding(
                padding: const EdgeInsets.only(top: 16, bottom: 8, right: 8),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    item.header ?? '',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Colors.grey,
                    ),
                  ),
                ),
              );
            }

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.emoji ?? '',
                    style: const TextStyle(fontSize: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        item.text ?? '',
                        style: const TextStyle(
                          fontSize: 14,
                          color: fontColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    item.time ?? '',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.grey,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: SizedBox(
        height: 90,
        child: Container(
          color: bgColor,
          padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 18),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildStaticNavItem(context, 'assets/home.png', 0),
              const SizedBox(width: 56),
              _buildStaticNavItem(context, 'assets/chat.png', 1),
              const SizedBox(width: 56),
              _buildStaticNavItem(context, 'assets/book.png', 2),
            ],
          ),
        ),
      ),
    );
  }
}