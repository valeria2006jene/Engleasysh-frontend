import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../main.dart';
import '../../services/auth_api.dart';
import '../../services/profile_storage.dart';

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key});

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isChecked = false;
  bool _obscurePassword = true;
  bool _isLogin = false;
  bool _isLoading = false;

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Введіть e-mail';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Введіть коректний e-mail';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) return 'Введіть пароль';
    if (value.length < 8) return 'Пароль має містити щонайменше 8 символів';
    return null;
  }

  void _showPrivacyPolicy() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Політика конфіденційності',
            style: TextStyle(color: fontColor, fontWeight: FontWeight.bold)),
        content: const SingleChildScrollView(
          child: Text(
            'Останнє оновлення: 21 вересня 2026 р.\n\n'
            '1. Збір даних\nМи збираємо e-mail, нікнейм та дані прогресу, необхідні для роботи застосунку.\n\n'
            '2. Використання даних\nДані використовуються для авторизації, персоналізації навчання та збереження результатів.\n\n'
            '3. Безпека\nПаролі зберігаються на сервері у вигляді криптографічного хешу.\n\n'
            'Продовжуючи, ви погоджуєтесь з умовами використання.',
            style: TextStyle(fontSize: 14, color: fontColor),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Зрозуміло'),
          ),
        ],
      ),
    );
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate() || !_isChecked || _isLoading) return;
    setState(() => _isLoading = true);
    try {
      final email = _emailController.text.trim();
      if (_isLogin) {
        await AuthApi.login(email: email, password: _passwordController.text);
      } else {
        await AuthApi.register(
          email: email,
          password: _passwordController.text,
          nickname: email.split('@').first,
        );
      }
      // Просимо диспетчер паролів зберегти/оновити введені дані
      TextInput.finishAutofillContext();

      // Зберігаємо реальний email і підтягуємо локально збережений профіль
      await ProfileStorage.saveCurrentEmail(email);
      final saved = await ProfileStorage.loadProfile(email);

      globalUserEmail = email;
      if (saved != null) {
        globalUserName = saved['name']!.isNotEmpty
            ? saved['name']!
            : email.split('@').first;
        globalUserStatus = saved['status']!;
        globalUserPhone = saved['phone']!.isNotEmpty ? saved['phone']! : '+380';
        if (saved['avatar']!.isNotEmpty) {
          globalUserAvatar = saved['avatar']!;
        }
      } else {
        globalUserName = email.split('@').first;
      }

      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
            builder: (context) => const MainNavigator(initialIndex: 0)),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _buildInputCard({required Widget child}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: Form(
              key: _formKey,
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _isLogin ? 'Вхід в акаунт' : 'Створити акаунт',
                      style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: fontColor),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 36),
                    _buildInputCard(
                      child: TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        decoration: const InputDecoration(
                          labelText: 'E-mail',
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.fromLTRB(20, 12, 20, 8),
                        ),
                        validator: _validateEmail,
                      ),
                    ),
                    _buildInputCard(
                      child: TextFormField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        textInputAction: TextInputAction.done,
                        autofillHints: _isLogin
                            ? const [AutofillHints.password]
                            : const [AutofillHints.newPassword],
                        onFieldSubmitted: (_) => _submitForm(),
                        decoration: InputDecoration(
                          labelText: 'Пароль',
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding:
                              const EdgeInsets.fromLTRB(20, 12, 20, 8),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                              color: Colors.grey,
                            ),
                            onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword),
                          ),
                        ),
                        validator: _validatePassword,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Checkbox(
                          value: _isChecked,
                          activeColor: fontColor,
                          onChanged: (value) =>
                              setState(() => _isChecked = value ?? false),
                        ),
                        Expanded(
                          child: RichText(
                            text: TextSpan(
                              style: const TextStyle(
                                  fontSize: 14, color: Colors.grey),
                              children: [
                                const TextSpan(text: 'Я погоджуюсь з '),
                                TextSpan(
                                  text: 'Політикою конфіденційності',
                                  style: const TextStyle(
                                      color: Colors.blue,
                                      decoration: TextDecoration.underline),
                                  recognizer: TapGestureRecognizer()
                                    ..onTap = _showPrivacyPolicy,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: _isChecked && !_isLoading ? _submitForm : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: fontColor,
                        disabledBackgroundColor: Colors.grey.shade400,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : Text(
                              _isLogin ? 'Увійти' : 'Зареєструватися',
                              style: const TextStyle(
                                  fontSize: 16,
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold),
                            ),
                    ),
                    TextButton(
                      onPressed: _isLoading
                          ? null
                          : () => setState(() => _isLogin = !_isLogin),
                      child: Text(
                        _isLogin
                            ? 'Ще немає акаунта? Зареєструватися'
                            : 'Вже маєте акаунт? Увійти',
                        style: const TextStyle(color: fontColor),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Вхід через Google поки не підключений.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: lightTextColor, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}