import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:mnemonika/cloud/cloud_sync_service.dart';
import 'package:mnemonika/cloud/email_verification_screen.dart';
import 'package:mnemonika/app/core/app_online_services_host.dart';
import 'package:mnemonika/duels/duel_invite_overlay.dart';
import 'package:mnemonika/app/core/keyboard/web_scroll_behavior.dart';
import 'package:mnemonika/app/app.dart';

class MemoryArtApp extends StatelessWidget {
  const MemoryArtApp({super.key});

  Color _onAccent(Color accent) {
    return accent.computeLuminance() > 0.35 ? const Color(0xFF15181C) : Colors.white;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: appLanguage,
      builder: (context, _, __) {
        return ValueListenableBuilder<AppPalette>(
          valueListenable: appPalette,
          builder: (context, palette, _) {
            final isLight = palette.background.computeLuminance() > 0.5;
            // Не чистые белый/чёрный: так текст не «режет» глаз на тёмном и светлом фоне.
            final primaryText = isLight ? const Color(0xFF1E2328) : const Color(0xFFE6E8EB);
            final secondaryText = isLight ? const Color(0xFF5F6874) : const Color(0xFF9AA1AB);
            final onAccent = _onAccent(palette.accent);
            final colorScheme = isLight
                ? ColorScheme.light(
                    primary: palette.accent,
                    secondary: palette.accent,
                    surface: palette.surface,
                    onSurface: primaryText,
                    onPrimary: onAccent,
                    onSecondary: onAccent,
                    outline: palette.border,
                    outlineVariant: palette.border,
                    surfaceContainerHighest: palette.card,
                  )
                : ColorScheme.dark(
                    primary: palette.accent,
                    secondary: palette.accent,
                    surface: palette.surface,
                    onSurface: primaryText,
                    onPrimary: onAccent,
                    onSecondary: onAccent,
                    outline: palette.border,
                    outlineVariant: palette.border,
                    surfaceContainerHighest: palette.card,
                  );
            final shape14 = RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
            );
            WidgetsBinding.instance.addPostFrameCallback((_) {
              SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness: isLight ? Brightness.dark : Brightness.light,
                systemNavigationBarColor: palette.background,
                systemNavigationBarIconBrightness: isLight ? Brightness.dark : Brightness.light,
              ));
            });
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              scrollBehavior: const WebDesktopScrollBehavior(),
              builder: (context, child) {
                return PaletteThemeTransition(
                  child: DuelInviteGlobalOverlay(
                    child: webDesktopShell(
                      child: child ?? const SizedBox.shrink(),
                    ),
                  ),
                );
              },
              title: 'Mnemonik',
              theme: ThemeData(
                brightness: isLight ? Brightness.light : Brightness.dark,
                scaffoldBackgroundColor: palette.background,
                primaryColor: palette.accent,
                colorScheme: colorScheme,
                fontFamily: 'Roboto',
                textTheme: TextTheme(
                  displayLarge: TextStyle(color: primaryText),
                  displayMedium: TextStyle(color: primaryText),
                  displaySmall: TextStyle(color: primaryText),
                  headlineLarge: TextStyle(color: primaryText),
                  headlineMedium: TextStyle(color: primaryText),
                  headlineSmall: TextStyle(color: primaryText),
                  titleLarge: TextStyle(color: primaryText),
                  titleMedium: TextStyle(color: primaryText),
                  titleSmall: TextStyle(color: primaryText),
                  bodyLarge: TextStyle(color: primaryText),
                  bodyMedium: TextStyle(color: secondaryText),
                  bodySmall: TextStyle(color: secondaryText),
                  labelLarge: TextStyle(color: primaryText),
                  labelMedium: TextStyle(color: secondaryText),
                  labelSmall: TextStyle(color: secondaryText),
                ),
                dividerTheme: DividerThemeData(color: palette.border, thickness: 1, space: 1),
                appBarTheme: AppBarTheme(
                  backgroundColor: palette.background,
                  surfaceTintColor: Colors.transparent,
                  foregroundColor: primaryText,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  centerTitle: false,
                  titleTextStyle: TextStyle(
                    color: primaryText,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                cardTheme: CardThemeData(
                  color: palette.card,
                  surfaceTintColor: Colors.transparent,
                  elevation: 0,
                  margin: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                  ),
                ),
                dialogTheme: DialogThemeData(
                  backgroundColor: palette.card,
                  surfaceTintColor: Colors.transparent,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.xl),
                  ),
                ),
                bottomSheetTheme: BottomSheetThemeData(
                  backgroundColor: palette.card,
                  surfaceTintColor: Colors.transparent,
                  elevation: 0,
                  showDragHandle: false,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
                  ),
                ),
                filledButtonTheme: FilledButtonThemeData(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    shape: shape14,
                    elevation: 0,
                    textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
                elevatedButtonTheme: ElevatedButtonThemeData(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    shape: shape14,
                    elevation: 0,
                    backgroundColor: palette.accent,
                    foregroundColor: onAccent,
                  ),
                ),
                outlinedButtonTheme: OutlinedButtonThemeData(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    shape: shape14,
                    foregroundColor: primaryText,
                    side: BorderSide(color: palette.border),
                  ),
                ),
                textButtonTheme: TextButtonThemeData(
                  style: TextButton.styleFrom(shape: shape14),
                ),
                inputDecorationTheme: InputDecorationTheme(
                  filled: true,
                  fillColor: palette.surface,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    borderSide: BorderSide(color: palette.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    borderSide: BorderSide(color: palette.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    borderSide: BorderSide(color: palette.accent, width: 1.5),
                  ),
                  hintStyle: TextStyle(color: secondaryText),
                ),
                snackBarTheme: SnackBarThemeData(
                  behavior: SnackBarBehavior.floating,
                  backgroundColor: isLight ? const Color(0xFF2A2F35) : palette.card,
                  contentTextStyle: TextStyle(
                    color: isLight ? Colors.white : primaryText,
                  ),
                  shape: shape14,
                ),
                splashFactory: InkRipple.splashFactory,
              ),
              // Do not key [home] by language — that disposes [AppOnlineServicesHost]
              // and cuts background music. [appLanguage] already rebuilds UI via listeners.
              home: const AuthGate(),
            );
          },
        );
      }
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: CloudSyncService.instance.authScreenRequired,
      builder: (context, required, _) {
        if (required) {
          return const AuthScreen();
        }

        // The memory trainer must stay fully usable offline. Firebase may be
        // initialized while the device has no internet, so requiring an auth user
        // on first launch can trap the app on a sign-in screen where guest sign-in
        // also needs network. Explicit sign-out still returns to AuthScreen.
        return ValueListenableBuilder<User?>(
          valueListenable: CloudSyncService.instance.user,
          builder: (context, user, _) {
            if (user != null &&
                user.email != null &&
                user.email!.isNotEmpty &&
                !user.emailVerified) {
              return EmailVerificationScreen(email: user.email!);
            }
            return const AppOnlineServicesHost(
              child: MainMenuScreen(),
            );
          },
        );
      },
    );
  }
}

