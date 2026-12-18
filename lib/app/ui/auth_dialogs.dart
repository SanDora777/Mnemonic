import 'package:flutter/material.dart';
import 'dart:async';
import 'package:mnemonika/cloud/cloud_sync_service.dart';
import 'package:mnemonika/cloud/email_auth_policy.dart';
import 'package:mnemonika/app/app.dart';

String authLangCode() => appLanguage.value.name;

Future<void> runCloudAuthAction(
  BuildContext context,
  Future<void> Function() action,
) async {
  final ready = await initializeFirebaseSafely();
  await CloudSyncService.instance.init(firebaseReady: ready);
  if (!ready) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          appLanguage.value == AppLanguage.ru
              ? 'Firebase не готов. Проверь интернет и конфиг проекта'
              : appLanguage.value == AppLanguage.de
                  ? 'Firebase nicht bereit. Internet und Projektkonfiguration prüfen'
                  : 'Firebase is not ready. Check internet and project config',
        ),
      ),
    );
    return;
  }
  CloudSyncService.instance.lastAuthInfo.value = null;
  await action();
  if (!context.mounted) return;
  final info = CloudSyncService.instance.lastAuthInfo.value;
  if (info != null && info.isNotEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(info),
        duration: const Duration(seconds: 6),
      ),
    );
    return;
  }
  final err = CloudSyncService.instance.lastError.value;
  if (err == null) return;
  final details = err.contains('configured') && CloudSyncService.googleSignInEnabled
      ? '\n${AppTexts.get('auth_google_setup_hint')}'
      : '';
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text('${AppTexts.get('auth_signin_failed')}: $err$details'),
    ),
  );
}

Future<void> showForgotPasswordDialog(BuildContext context, {String? initialEmail}) async {
  final lang = authLangCode();
  final onSurface = Theme.of(context).colorScheme.onSurface;
  final palette = appPalette.value;
  final accent = appAccentColor.value;
  final emailCtrl = TextEditingController(text: initialEmail ?? '');

  final sent = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      return AlertDialog(
        backgroundColor: palette.surface,
        title: Text(
          lang == 'en'
              ? 'Reset password'
              : lang == 'de'
                  ? 'Passwort zurücksetzen'
                  : 'Сброс пароля',
          style: TextStyle(color: onSurface, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              lang == 'en'
                  ? 'We will send a reset link to your email.'
                  : lang == 'de'
                      ? 'Wir senden einen Link zum Zurücksetzen an deine E-Mail.'
                      : 'Отправим ссылку для сброса пароля на твою почту.',
              style: TextStyle(color: onSurface.withValues(alpha: 0.75), fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: emailCtrl,
              keyboardType: TextInputType.emailAddress,
              style: TextStyle(color: onSurface),
              decoration: InputDecoration(
                hintText: 'Email',
                filled: true,
                fillColor: palette.background.withValues(alpha: 0.45),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: accent),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(lang == 'en' ? 'Send' : lang == 'de' ? 'Senden' : 'Отправить'),
          ),
        ],
      );
    },
  );
  final email = emailCtrl.text.trim();
  emailCtrl.dispose();
  if (sent != true || !context.mounted || email.isEmpty) return;
  await runCloudAuthAction(
    context,
    () => CloudSyncService.instance.sendPasswordResetEmail(
      email: email,
      lang: lang,
    ),
  );
}

Future<void> showEmailAuthBottomSheet(BuildContext context) async {
  final lang = authLangCode();
  final onSurface = Theme.of(context).colorScheme.onSurface;
  final palette = appPalette.value;
  final accent = appAccentColor.value;
  final nameCtrl = TextEditingController();
  final emailCtrl = TextEditingController();
  final passCtrl = TextEditingController();
  final confirmPassCtrl = TextEditingController();
  bool isRegister = false;
  bool obscurePass = true;
  bool obscureConfirm = true;

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setLocal) {
          return Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              12,
              16,
              MediaQuery.of(ctx).viewInsets.bottom + 16,
            ),
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: palette.border.withValues(alpha: 0.35)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: onSurface.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isRegister ? 'Регистрация по Email' : 'Вход по Email',
                    style: TextStyle(color: onSurface, fontWeight: FontWeight.w700, fontSize: 17),
                  ),
                  const SizedBox(height: 14),
                  if (isRegister) ...[
                    TextField(
                      controller: nameCtrl,
                      style: TextStyle(color: onSurface),
                      decoration: InputDecoration(
                        hintText: 'Имя аккаунта',
                        hintStyle: TextStyle(color: onSurface.withValues(alpha: 0.4)),
                        filled: true,
                        fillColor: palette.background.withValues(alpha: 0.45),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: palette.border.withValues(alpha: 0.3)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: palette.border.withValues(alpha: 0.3)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    style: TextStyle(color: onSurface),
                    decoration: InputDecoration(
                      hintText: 'Email',
                      hintStyle: TextStyle(color: onSurface.withValues(alpha: 0.4)),
                      filled: true,
                      fillColor: palette.background.withValues(alpha: 0.45),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: palette.border.withValues(alpha: 0.3)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: palette.border.withValues(alpha: 0.3)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: passCtrl,
                    obscureText: obscurePass,
                    style: TextStyle(color: onSurface),
                    decoration: InputDecoration(
                      hintText: lang == 'en'
                          ? 'Password'
                          : lang == 'de'
                              ? 'Passwort'
                              : 'Пароль',
                      hintStyle: TextStyle(color: onSurface.withValues(alpha: 0.4)),
                      filled: true,
                      fillColor: palette.background.withValues(alpha: 0.45),
                      suffixIcon: IconButton(
                        icon: Icon(
                          obscurePass ? Icons.visibility_off : Icons.visibility,
                          color: onSurface.withValues(alpha: 0.45),
                          size: 20,
                        ),
                        onPressed: () => setLocal(() => obscurePass = !obscurePass),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: palette.border.withValues(alpha: 0.3)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: palette.border.withValues(alpha: 0.3)),
                      ),
                    ),
                  ),
                  if (isRegister) ...[
                    const SizedBox(height: 6),
                    Text(
                      EmailAuthPolicy.passwordRequirementsHint(lang),
                      style: TextStyle(color: onSurface.withValues(alpha: 0.45), fontSize: 11.5),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: confirmPassCtrl,
                      obscureText: obscureConfirm,
                      style: TextStyle(color: onSurface),
                      decoration: InputDecoration(
                        hintText: lang == 'en'
                            ? 'Confirm password'
                            : lang == 'de'
                                ? 'Passwort bestätigen'
                                : 'Повтор пароля',
                        hintStyle: TextStyle(color: onSurface.withValues(alpha: 0.4)),
                        filled: true,
                        fillColor: palette.background.withValues(alpha: 0.45),
                        suffixIcon: IconButton(
                          icon: Icon(
                            obscureConfirm ? Icons.visibility_off : Icons.visibility,
                            color: onSurface.withValues(alpha: 0.45),
                            size: 20,
                          ),
                          onPressed: () => setLocal(() => obscureConfirm = !obscureConfirm),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: palette.border.withValues(alpha: 0.3)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: palette.border.withValues(alpha: 0.3)),
                        ),
                      ),
                    ),
                  ],
                  if (!isRegister) ...[
                    const SizedBox(height: 4),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          showForgotPasswordDialog(context, initialEmail: emailCtrl.text);
                        },
                        child: Text(
                          lang == 'en'
                              ? 'Forgot password?'
                              : lang == 'de'
                                  ? 'Passwort vergessen?'
                                  : 'Забыл пароль?',
                          style: TextStyle(color: accent, fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: () => setLocal(() => isRegister = !isRegister),
                    child: Text(
                      isRegister
                          ? 'Уже есть аккаунт? Войти'
                          : 'Нет аккаунта? Зарегистрироваться',
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Отмена'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                          ),
                          onPressed: () async {
                            final name = nameCtrl.text.trim();
                            final email = emailCtrl.text.trim();
                            final pass = passCtrl.text;
                            final confirm = confirmPassCtrl.text;

                            final emailErr = EmailAuthPolicy.validateEmail(email, lang);
                            if (emailErr != null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(emailErr)),
                              );
                              return;
                            }
                            final passErr = EmailAuthPolicy.validatePassword(pass, lang);
                            if (passErr != null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(passErr)),
                              );
                              return;
                            }
                            if (isRegister) {
                              final nameErr = EmailAuthPolicy.validateDisplayName(
                                name,
                                lang,
                                required: true,
                              );
                              if (nameErr != null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(nameErr)),
                                );
                                return;
                              }
                              final confirmErr = EmailAuthPolicy.validatePasswordConfirm(
                                pass,
                                confirm,
                                lang,
                              );
                              if (confirmErr != null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(confirmErr)),
                                );
                                return;
                              }
                            }

                            Navigator.pop(ctx);
                            if (isRegister) {
                              await runCloudAuthAction(
                                context,
                                () => CloudSyncService.instance.registerWithEmail(
                                  email: email,
                                  password: pass,
                                  displayName: name,
                                  lang: lang,
                                ),
                              );
                            } else {
                              await runCloudAuthAction(
                                context,
                                () => CloudSyncService.instance.signInWithEmail(
                                  email: email,
                                  password: pass,
                                  lang: lang,
                                ),
                              );
                            }
                          },
                          child: Text(isRegister ? 'Создать' : 'Войти'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
  nameCtrl.dispose();
  emailCtrl.dispose();
  passCtrl.dispose();
  confirmPassCtrl.dispose();
}

(String, String, String, String) guestWarningCopy() {
  switch (appLanguage.value) {
    case AppLanguage.en:
      return (
        'Guest mode notice',
        'If you uninstall the app, guest data may be permanently lost. Use Email sign-in to keep your progress safe.',
        'Cancel',
        'Continue',
      );
    case AppLanguage.de:
      return (
        'Hinweis zum Gastmodus',
        'Wenn du die App löschst, können Gastdaten dauerhaft verloren gehen. Melde dich mit E-Mail an, um den Fortschritt zu sichern.',
        'Abbrechen',
        'Fortfahren',
      );
    case AppLanguage.ru:
      return (
        'Внимание: гостевой режим',
        'Если удалить приложение, данные гостевого аккаунта могут быть утеряны безвозвратно. Чтобы сохранить прогресс, войди по Email.',
        'Отмена',
        'Продолжить',
      );
  }
}

Future<void> confirmAnonymousSignIn(BuildContext context) async {
  final onSurface = Theme.of(context).colorScheme.onSurface;
  final palette = appPalette.value;
  final accent = appAccentColor.value;
  final copy = guestWarningCopy();
  final accepted = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: accent.withValues(alpha: 0.45)),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: 0.18),
                blurRadius: 26,
                spreadRadius: 1,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.info_outline_rounded, color: accent, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      copy.$1,
                      style: TextStyle(
                        color: onSurface,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                copy.$2,
                style: TextStyle(
                  color: onSurface.withValues(alpha: 0.78),
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: Text(copy.$3),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: accent),
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: Text(copy.$4),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
  if (accepted == true) {
    await runCloudAuthAction(context, () => CloudSyncService.instance.signInAnonymously());
  }
}

