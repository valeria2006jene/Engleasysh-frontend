import 'package:flutter/material.dart';
import '../../main.dart' show globalUserStatus;
import '../../core/widgets.dart';
import 'achievements_screen.dart';
import 'profile_edit_screen.dart';
import '../settings/settings_screen.dart';

class ProfileScreen extends StatelessWidget {
  final String userName;
  final String avatarUrl;

  const ProfileScreen({
    super.key,
    required this.userName,
    required this.avatarUrl,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final bool isMobile = screenWidth < 600;
    final double horizontalScreenPadding = isMobile ? 16 : 50;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        toolbarHeight: isMobile ? 42 : kToolbarHeight,
        leading: IconButton(
          icon: Image.asset(
            'assets/arrow.png',
            width: 24,
            height: 24,
            color: fontColor,
            errorBuilder: (c, e, s) =>
                const Icon(Icons.arrow_back, color: fontColor),
          ),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: Image.asset(
              'assets/options.png',
              width: 24,
              height: 24,
              color: fontColor,
              errorBuilder: (c, e, s) =>
                  const Icon(Icons.settings_outlined, color: fontColor),
            ),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const SettingsScreen()),
              );
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            horizontalScreenPadding,
            0,
            horizontalScreenPadding,
            isMobile ? 8 : 20,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Верхній блок профілю (аватарка + ім'я + кнопка)
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SafeAvatar(url: avatarUrl, radius: isMobile ? 28 : 35),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          userName,
                          style: TextStyle(
                            fontSize: isMobile ? 20 : 22,
                            fontWeight: FontWeight.bold,
                            color: fontColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          globalUserStatus,
                          style: const TextStyle(
                            fontSize: 13,
                            color: lightTextColor,
                          ),
                        ),
                        SizedBox(height: isMobile ? 6 : 12),
                        GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => ProfileEditScreen(
                                  initialName: userName,
                                  initialAvatar: avatarUrl,
                                ),
                              ),
                            );
                          },
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: isMobile ? 5 : 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              "Редагувати профіль",
                              style: TextStyle(
                                color: fontColor,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              SizedBox(height: isMobile ? 12 : 28),

              // Секція Statistics (адаптується по висоті)
              const Text(
                "Statistics",
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: fontColor,
                ),
              ),
              SizedBox(height: isMobile ? 8 : 14),
              Expanded(
                flex: 11,
                child: Column(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            child: _buildStatCard(
                              "8.5",
                              "Бали",
                              "assets/Trend.png",
                              isMobile,
                            ),
                          ),
                          SizedBox(width: isMobile ? 12 : 20),
                          Expanded(
                            child: _buildStatCard(
                              "21",
                              "Вивчені слова",
                              "assets/wbook.png",
                              isMobile,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: isMobile ? 10 : 20),
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            child: _buildStatCard(
                              "6",
                              "Кількість днів поспіль",
                              "assets/day.png",
                              isMobile,
                            ),
                          ),
                          SizedBox(width: isMobile ? 12 : 20),
                          Expanded(
                            child: _buildStatCard(
                              "8h 30m",
                              "Час у розмовах",
                              "assets/timespeak.png",
                              isMobile,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: isMobile ? 12 : 28),

              // Секція Achievements (ширші і довші картки + більший відступ між ними)
              const Text(
                "Achievements",
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: fontColor,
                ),
              ),
              SizedBox(height: isMobile ? 8 : 14),
              Expanded(
                flex: 7,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildAchievementPreview(
                      context,
                      "В ударі",
                      "6/7",
                      "assets/vydari.png",
                      false,
                      "Тримайте активність 7 днів поспіль.",
                      isMobile,
                    ),
                    SizedBox(width: isMobile ? 14 : 18),
                    _buildAchievementPreview(
                      context,
                      "Словопліт",
                      "21/35",
                      "assets/slovoplit.png",
                      false,
                      "Вивчіть 35 слів.",
                      isMobile,
                    ),
                    SizedBox(width: isMobile ? 14 : 18),
                    _buildAchievementPreview(
                      context,
                      "Рання пташка",
                      "2/5",
                      "assets/rannyaptashka.png",
                      false,
                      "Провести 5 ранкових занять (до 09:00).",
                      isMobile,
                    ),
                  ],
                ),
              ),
              SizedBox(height: isMobile ? 8 : 18),

              // Нижня кнопка завжди видна одразу без скролу
              Center(
                child: TextButton(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const AchievementsScreen(),
                    ),
                  ),
                  child: const Text(
                    "Переглянути всі досягнення",
                    style: TextStyle(
                      color: fontColor,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatCard(
    String value,
    String label,
    String imagePath,
    bool isMobile,
  ) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: 14,
        vertical: isMobile ? 6 : 12,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Image.asset(
            imagePath,
            width: isMobile ? 28 : 41,
            height: isMobile ? 28 : 41,
            errorBuilder: (c, e, s) => Icon(
              Icons.analytics_outlined,
              color: fontColor,
              size: isMobile ? 28 : 41,
            ),
          ),
          SizedBox(height: isMobile ? 4 : 8),
          Text(
            value,
            style: TextStyle(
              fontSize: isMobile ? 21 : 28,
              fontWeight: FontWeight.w700,
              color: fontColor,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(fontSize: 10, color: lightTextColor),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildAchievementPreview(
    BuildContext context,
    String title,
    String progress,
    String imagePath,
    bool isCompleted,
    String condition,
    bool isMobile,
  ) {
    return Expanded(
      child: GestureDetector(
        onTap: () => _showAchievementDialog(
          context,
          title,
          progress,
          imagePath,
          condition,
          isCompleted,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(
            color: isCompleted ? const Color(0xFFACBCD0) : Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Image.asset(
                imagePath,
                width: isMobile ? 42 : 58,
                height: isMobile ? 42 : 58,
                errorBuilder: (c, e, s) => Icon(
                  Icons.emoji_events,
                  color: fontColor,
                  size: isMobile ? 42 : 58,
                ),
              ),
              SizedBox(height: isMobile ? 6 : 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: fontColor,
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                softWrap: false,
              ),
              const SizedBox(height: 2),
              Text(
                progress,
                style: const TextStyle(fontSize: 11, color: lightTextColor),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAchievementDialog(
    BuildContext context,
    String title,
    String progress,
    String imagePath,
    String condition,
    bool isCompleted,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: Colors.white,
        contentPadding: const EdgeInsets.all(24),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              imagePath,
              width: 80,
              height: 80,
              errorBuilder: (c, e, s) =>
                  const Icon(Icons.emoji_events, color: fontColor, size: 80),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: fontColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              condition,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: fontColor),
            ),
            const SizedBox(height: 16),
            Text(
              "Прогрес: $progress",
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: lightTextColor,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      isCompleted ? const Color(0xFFACBCD0) : bgColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  "Зрозуміло",
                  style: TextStyle(
                    color: fontColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}