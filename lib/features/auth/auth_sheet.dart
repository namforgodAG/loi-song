import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../data/models/user_profile.dart';
import '../../data/state/community_store.dart';

/// Bảng đăng nhập đơn giản: Google / Apple / Email.
/// Bản MVP chạy cục bộ để trải nghiệm ngay; kết nối OAuth Supabase ở bước triển khai.
class AuthSheet extends StatefulWidget {
  const AuthSheet({super.key, required this.store});

  final CommunityStore store;

  @override
  State<AuthSheet> createState() => _AuthSheetState();
}

class _AuthSheetState extends State<AuthSheet> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  bool _showEmailForm = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  void _handleSignIn(AuthProviderType provider) {
    widget.store.signIn(
      provider: provider,
      displayName: _nameController.text,
      email: _emailController.text,
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.md,
          AppSpacing.xl,
          MediaQuery.viewInsetsOf(context).bottom + AppSpacing.xl,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppSpacing.md),
                  decoration: BoxDecoration(
                    color: palette.border,
                    borderRadius: AppSpacing.pillRadius,
                  ),
                ),
              ),
              Text(
                'Đăng nhập Hội thánh',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                'Đồng bộ nhóm nhỏ, thảo luận và lời cầu thay an toàn theo từng nhóm.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.lg),

              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  side: BorderSide(color: palette.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                ),
                onPressed: () => _handleSignIn(AuthProviderType.google),
                icon: const Icon(Icons.g_mobiledata_rounded, size: 24),
                label: const Text('Tiếp tục với Google'),
              ),
              const SizedBox(height: AppSpacing.sm),

              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: palette.textPrimary,
                  foregroundColor: palette.background,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                ),
                onPressed: () => _handleSignIn(AuthProviderType.apple),
                icon: const Icon(Icons.apple_rounded, size: 20),
                label: const Text('Tiếp tục với Apple'),
              ),
              const SizedBox(height: AppSpacing.sm),

              if (!_showEmailForm)
                TextButton.icon(
                  onPressed: () => setState(() => _showEmailForm = true),
                  icon: const Icon(Icons.email_outlined, size: 18),
                  label: const Text('Đăng nhập bằng Email'),
                )
              else ...[
                const Divider(height: 24),
                TextField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: 'Tên hiển thị',
                    hintText: 'Ví dụ: Nguyễn Minh An',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: 'Email',
                    hintText: 'tenban@hoithanh.vn',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.accent,
                    foregroundColor: palette.accentOnColor,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  onPressed: () => _handleSignIn(AuthProviderType.email),
                  child: const Text('Đăng nhập'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
