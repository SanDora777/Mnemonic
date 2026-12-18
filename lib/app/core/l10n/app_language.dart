import 'package:flutter/material.dart';

enum AppLanguage { ru, en, de }

final ValueNotifier<AppLanguage> appLanguage = ValueNotifier(AppLanguage.ru);
