import 'package:flutter/material.dart';
import '../../core/widgets.dart';
import 'all_notifications_screen.dart';

class HistoryScreen extends StatelessWidget {
  final String userName;
  final String avatarUrl;

  const HistoryScreen({
    super.key,
    required this.userName,
    required this.avatarUrl,
  });

  @override
  Widget build(BuildContext context) {
  
final notifications = [
      {
        "title": "Нещодавні",
        "text": "🐣 Я сьогодні навчився новому слову. А ти?",
        "time": "35 min",
      },
      {
        "title": "Раніше",
        "text": "🌆 Розкажи, як сьогодні пройшов твій день?",
        "time": "5h",
      },
      {
        "title": "",
        "text": "📚 Час повторити 5 слів зі словника, щоб не забути!",
        "time": "1d",
      },
      {
        "title": "",
        "text": "🔥 Ти вже 6 днів поспіль практикуєш англійську!",
        "time": "2d",
      },
    ];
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
                          ...notifications.map((item) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (item["title"]!.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: Align(
                                      alignment: Alignment.centerRight,
                                      child: Text(
                                        item["title"]!,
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
                                          item["text"]!,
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
                                        item["time"]!,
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
                                    builder: (context) =>
                                        const AllNotificationsScreen(),
                                  ),
                                );
                              },
                              child: const Text(
                                "Переглянути всі сповіщення",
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