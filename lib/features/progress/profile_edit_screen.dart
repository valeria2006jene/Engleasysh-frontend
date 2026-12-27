import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../main.dart';
import '../../core/widgets.dart' show SafeAvatar;
import '../../services/profile_storage.dart';
import '../../services/auth_api.dart';

class ProfileEditScreen extends StatefulWidget {
  final String? initialName;
  final String? initialAvatar;

  const ProfileEditScreen({super.key, this.initialName, this.initialAvatar});

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  late TextEditingController _nameController;
  late TextEditingController _statusController;
  late TextEditingController _phoneController;
  late TextEditingController _emailController;

  String? _selectedAvatarDataUrl;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: globalUserName);
    _statusController = TextEditingController(text: globalUserStatus);
    _phoneController = TextEditingController(text: globalUserPhone);
    _emailController = TextEditingController(text: globalUserEmail);
    _loadSavedData();
  }

  Future<void> _loadSavedData() async {
    final email =
        globalUserEmail.isNotEmpty && globalUserEmail != 'user@email.com'
            ? globalUserEmail
            : (await ProfileStorage.getCurrentEmail() ?? '');
    if (email.isEmpty) return;

    final saved = await ProfileStorage.loadProfile(email);
    if (!mounted) return;

    setState(() {
      _emailController.text = email;
      globalUserEmail = email;

      if (saved != null) {
        if (saved['name']!.isNotEmpty) {
          _nameController.text = saved['name']!;
          globalUserName = saved['name']!;
        }
        if (saved['status']!.isNotEmpty) {
          _statusController.text = saved['status']!;
          globalUserStatus = saved['status']!;
        }
        if (saved['phone']!.isNotEmpty) {
          _phoneController.text = saved['phone']!;
          globalUserPhone = saved['phone']!;
        }
        if (saved['avatar']!.isNotEmpty) {
          globalUserAvatar = saved['avatar']!;
        }
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _statusController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 80,
    );

    if (pickedFile != null) {
      final bytes = await pickedFile.readAsBytes();
      final mime = pickedFile.mimeType ?? 'image/jpeg';
      final dataUrl = 'data:$mime;base64,${base64Encode(bytes)}';

      setState(() {
        _selectedAvatarDataUrl = dataUrl;
      });
    }
  }

  Future<void> _saveChanges() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);

    final email = _emailController.text.trim();
    final name = _nameController.text.trim();
    final status = _statusController.text.trim();
    final phone = _phoneController.text.trim();
    final avatar = _selectedAvatarDataUrl ?? globalUserAvatar;

    globalUserName = name;
    globalUserAvatar = avatar;
    globalUserStatus = status;
    globalUserPhone = phone;
    globalUserEmail = email;

    await ProfileStorage.saveCurrentEmail(email);
    await ProfileStorage.saveProfile(
      email: email,
      name: name,
      status: status,
      phone: phone,
      avatar: avatar,
    );

    if (!mounted) return;
    setState(() => _isSaving = false);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Дані успішно оновлено!')),
    );

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (context) => const MainNavigator(initialIndex: 0),
      ),
      (route) => false,
    );
  }

  void _showPasswordChangeDialog() {
    final oldPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    bool obscureOld = true;
    bool obscureNew = true;
    bool isLoading = false;
    String? errorText;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              backgroundColor: Colors.white,
              title: const Text(
                "Зміна пароля",
                style: TextStyle(color: fontColor, fontWeight: FontWeight.bold),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: oldPasswordController,
                    obscureText: obscureOld,
                    decoration: InputDecoration(
                      labelText: "Старий пароль",
                      suffixIcon: IconButton(
                        icon: Icon(
                          obscureOld ? Icons.visibility_off : Icons.visibility,
                          color: Colors.grey,
                        ),
                        onPressed: () =>
                            setModalState(() => obscureOld = !obscureOld),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: newPasswordController,
                    obscureText: obscureNew,
                    decoration: InputDecoration(
                      labelText: "Новий пароль",
                      suffixIcon: IconButton(
                        icon: Icon(
                          obscureNew ? Icons.visibility_off : Icons.visibility,
                          color: Colors.grey,
                        ),
                        onPressed: () =>
                            setModalState(() => obscureNew = !obscureNew),
                      ),
                    ),
                  ),
                  if (errorText != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      errorText!,
                      style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isLoading
                      ? null
                      : () {
                          oldPasswordController.dispose();
                          newPasswordController.dispose();
                          Navigator.pop(dialogContext);
                        },
                  child: const Text("Скасувати",
                      style: TextStyle(color: Colors.grey)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: fontColor,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: isLoading
                      ? null
                      : () async {
                          final oldPass = oldPasswordController.text;
                          final newPass = newPasswordController.text;

                          if (oldPass.isEmpty || newPass.isEmpty) {
                            setModalState(() => errorText = 'Заповніть обидва поля');
                            return;
                          }
                          if (newPass.length < 8) {
                            setModalState(() =>
                                errorText = 'Новий пароль має бути від 8 символів');
                            return;
                          }

                          setModalState(() {
                            isLoading = true;
                            errorText = null;
                          });

                          try {
                            await AuthApi.changePassword(
                              oldPassword: oldPass,
                              newPassword: newPass,
                            );
                            if (!mounted) return;
                            oldPasswordController.dispose();
                            newPasswordController.dispose();
                            Navigator.pop(dialogContext);
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                  content: Text('Пароль успішно змінено!')),
                            );
                          } catch (e) {
                            setModalState(() {
                              isLoading = false;
                              errorText = e
                                  .toString()
                                  .replaceFirst('Exception: ', '');
                            });
                          }
                        },
                  child: isLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Text("Зберегти",
                          style: TextStyle(color: Colors.white)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildCard({required Widget child}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentAvatar = _selectedAvatarDataUrl ?? globalUserAvatar;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          "Редагування",
          style: TextStyle(color: fontColor, fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: fontColor),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: Column(
          children: [
            Center(
              child: Stack(
                alignment: Alignment.bottomRight,
                children: [
                  SafeAvatar(url: currentAvatar, radius: 50),
                  GestureDetector(
                    onTap: _pickImage,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: fontColor,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: const Icon(Icons.camera_alt,
                          color: Colors.white, size: 20),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),
            _buildCard(
              child: TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Нікнейм',
                  border: InputBorder.none,
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                ),
              ),
            ),
            _buildCard(
              child: TextFormField(
                controller: _statusController,
                decoration: const InputDecoration(
                  labelText: 'Статус',
                  border: InputBorder.none,
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                "Контакти",
                style: TextStyle(
                    color: fontColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 16),
              ),
            ),
            const SizedBox(height: 10),
            _buildCard(
              child: TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Номер телефону',
                  border: InputBorder.none,
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                ),
              ),
            ),
            _buildCard(
              child: TextFormField(
                controller: _emailController,
                readOnly: true,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  border: InputBorder.none,
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                "Безпека",
                style: TextStyle(
                    color: fontColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 16),
              ),
            ),
            const SizedBox(height: 10),
            _buildCard(
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                title: const Text(
                  "Змінити пароль",
                  style:
                      TextStyle(color: fontColor, fontWeight: FontWeight.w500),
                ),
                trailing: const Icon(Icons.arrow_forward_ios,
                    size: 16, color: Colors.grey),
                onTap: _showPasswordChangeDialog,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _isSaving ? null : _saveChanges,
              style: ElevatedButton.styleFrom(
                backgroundColor: fontColor,
                minimumSize: const Size(double.infinity, 56),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
              child: _isSaving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2),
                    )
                  : const Text(
                      "Зберегти",
                      style: TextStyle(
                          fontSize: 16,
                          color: Colors.white,
                          fontWeight: FontWeight.bold),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}