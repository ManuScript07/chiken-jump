# Сборка APK

Профиль `Android` хранится в `export_presets.cfg`. Основной результат — `builds/kuratenn.apk` (Release). Папка `builds/` исключена из Git.

Пакет: `org.chikenjump.game`, название: «куратень», версия: `0.3.0`, код 7. В APK включены ARM64, ARMv7 и x86-64. Минимальная версия Android задаётся официальным шаблоном Godot: API 24 (Android 7.0); текущая целевая версия — API 36. Основная сборка использует релизный шаблон движка и отдельный локальный релизный ключ. Debugger и проверки debug-режима отключены; `project.godot` отключает stdout, stderr и файловое логирование для признака `release`.

## Установленные инструменты

- Godot 4.8 stable и соответствующие Android-шаблоны экспорта в `%APPDATA%/Godot/export_templates/4.8.stable/`.
- Java из Android Studio: `D:/Programs/Android Studio/jbr` (JDK 21).
- Android SDK: `D:/Android/Sdk`, Build Tools 37.0.0.

Пути Java и Android SDK сохранены в настройках редактора Godot: **Редактор → Настройки редактора → Export → Android**. Профиль использует Gradle, чтобы задать системный розовый фон Android и показать логотип только при запуске Godot. При первой сборке Gradle может загрузить зависимости.

## Повторная сборка

Из папки проекта в PowerShell:

```powershell
$godot = 'D:/Programs/Godot/4.8/Godot_v4.8-stable_win64_console.exe'
& $godot --headless --import
./tools/build_android.ps1 -Configuration Release -GodotConsole $godot -JavaHome 'D:/Programs/Android Studio/jbr' -AndroidSdk 'D:/Android/Sdk'
```

Для сборки 0.3.0 используйте редактор и шаблоны одной версии. Если в `android/.build_version` остался номер 4.7.2 или RC, сохраните старый каталог Android вне дерева импорта перед установкой нового шаблона. Сверьте изменения в нативных файлах, если они были.

Скрипт находит Java через `JAVA_HOME` или установленную Android Studio, при первой сборке устанавливает официальный Android Build Template из шаблонов экспорта Godot, собирает APK, проверяет подпись и сохраняет SHA-256 рядом с результатом. При необходимости пути передаются через `-GodotConsole`, `-JavaHome` и `-AndroidSdk`. Для отладочной сборки используется `-Configuration Debug`, результат — `builds/kuratenn-debug.apk`.

Релизный ключ находится в `%APPDATA%/Godot/keystores/kuratenn-release.keystore`, его пароль защищён Windows DPAPI в соседнем `kuratenn-release.password.xml`. Эти файлы не находятся в проекте и не попадают в Git. Для последующих обновлений необходимо сохранить тот же ключ; файл пароля открывается под текущей учётной записью Windows. При переносе на другой компьютер пароль также нужно перенести отдельно.

Релиз и debug подписаны разными ключами. Если debug уже установлен на телефоне, перед установкой релиза его нужно удалить. При последующих релизных сборках ключ остаётся прежним.

В `project.godot` включён импорт ETC2/ASTC для Android. Профиль исключает тесты, документацию и инструменты MCP; экспортный плагин также убирает служебный autoload. Тактильный отклик использует системные эффекты Android через `View.performHapticFeedback`. Игра не запрашивает разрешение `VIBRATE` и доступ к интернету.

## Резервная копия сохранений

В профиле включено `user_data_backup/allow`. Android примерно раз в сутки копирует папку `user://` в Google-аккаунт игрока и возвращает её при установке игры. Лимит — 25 МБ. Если папка больше, копия не создаётся.

Godot хранит в `user://` и кэш шейдеров, он занимает больше десяти мегабайт. Плагин `addons/android_backup` исключает из копии `shader_cache`, `logs` и журнал попыток `journal.cfg`. Правила лежат в `library/res/xml`: `backup_rules.xml` для Android 11 и более ранних версий, `data_extraction_rules.xml` для Android 12 и более поздних. Новые файлы сохранений попадают в копию сами. Большие временные файлы пишите в эти же папки или в `OS.get_cache_dir()`.

Проверка на телефоне с включённым резервным копированием. Удаление игры стирает прогресс на телефоне, поэтому продолжайте, только если `backupnow` ответил `Success`:

```powershell
adb shell bmgr backupnow org.chikenjump.game
adb uninstall org.chikenjump.game
adb install builds/kuratenn.apk
```

После установки звёзды, рекорд и настройки должны быть на месте.

## Настройки игры

- `scripts/run_session.gd`: `DURATION = 20.0`, `STAR_BONUS = 1.5`.
- `scripts/arcade_director.gd`: скорости, реверсы и интервал смены режима.
- `scripts/shadow_field.gd`: угловое ускорение.
- `scripts/game_feedback.gd`: звуковые эффекты и тактильный отклик.
- `scripts/mobile_layout.gd`: размеры и безопасные отступы интерфейса.

Чувствительность вибрации, производительность и энергопотребление дополнительно проверяются на физических телефонах; эмулятор не заменяет такую проверку.
