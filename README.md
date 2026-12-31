# Куратень · Chiken Jump

[Играть в браузере](https://manuscript07.github.io/chiken-jump/) · [Скачать APK для Android](https://github.com/ManuScript07/chiken-jump/releases/download/v0.3.0/kuratenn-0.3.0.apk) · [Релиз 0.3.0 и веб-архив](https://github.com/ManuScript07/chiken-jump/releases/tag/v0.3.0)

На столе вращаются фигурки. Кубик прыгает по их теням на стене. Когда диск поворачивается, ступенька под ногами может стать горкой или исчезнуть совсем.

A portrait arcade platformer built with Godot 4.8. Jump across the moving shadows cast by a rotating toy stage. [Play in a browser](https://manuscript07.github.io/chiken-jump/) or [download the Android release](https://github.com/ManuScript07/chiken-jump/releases/tag/v0.3.0). The game supports Russian and English.

<p align="center">
  <img src="docs/screenshots/menu.png" alt="Главное меню" width="30%">
  <img src="docs/screenshots/timed.png" alt="Режим на время на Samsung" width="30%">
  <img src="docs/screenshots/first-light.png" alt="Первый этап главы «под лампой»" width="30%">
</p>

## Как начать

Откройте [игру](https://manuscript07.github.io/chiken-jump/) в браузере с WebGL 2 или установите APK на Android 7.0 и новее. Держите телефон вертикально. При первом запуске браузер загружает движок и готовит графику. Дождитесь заставки и коснитесь экрана или нажмите пробел.

В меню стрелки листают пункты, круглая кнопка подтверждает выбор. Выберите **«начать игру»**, затем **«на время»** или **«под лампой»**.

| Действие | Телефон | Клавиатура |
| --- | --- | --- |
| Движение и выбор пункта | Левая и правая кнопки | A и D, ← и → |
| Прыжок и подтверждение | Круглая кнопка | Пробел, W или ↑ |
| Второй прыжок | Ещё раз в воздухе | Повторите прыжок в воздухе |
| Пауза и возврат | Пауза справа вверху, пункт «назад» | Esc |

## Режимы

- **На время.** В начале есть 20 секунд. Каждая звезда добавляет 1,5 секунды. Расстановки, освещение и темп меняются по ходу забега. Когда таймер доходит до нуля, начинается хард с новыми фигурами и падающими бомбами. Рекорд определяется числом звёзд. В одной из расстановок приходит прилив: рябь предупреждает о воде, а звёзды сами уплывают к сухим теням.
- **Призрак.** Та же аркада, но герой время от времени исчезает на две секунды. Силуэт проступает при каждом приземлении и сборе звезды. У режима свой рекорд.
- **Под лампой.** Пять уровней по три этапа. Попробуйте двойной прыжок, сбор звёзд по порядку, смену направления вращения и цели, которые на время становятся прозрачными. При поражении попытка начинается с первого этапа выбранного уровня.
- **Мастерская.** После 50 накопленных звёзд открываются пять уровней с машинами: скаты, катушки, поршни, шестерни и конвейер. Поршни и зубцы поднимают героя, лента везёт, под прессом лучше не задерживаться. На одном из этапов вместо звёзд зажигают лампы на время. Звёзды при открытии главы остаются у игрока.
- **Бумажный порт.** Открывается за 120 звёзд. Пять уровней с приливом: рябь предупреждает о воде, её нужно переждать на сухой тени. На «маяке» звёзды дают за время в движущемся луче.

В режиме на время собранные звёзды идут в общий зачёт, в том числе при выходе через паузу. В главах засчитываются звёзды за полностью пройденный уровень, включая повторы. Звезда в цепочке отмечает уже пройденный уровень. За прохождение разных уровней открываются цвета кубика.

Рекорды, настройки и прогресс хранятся локально. Веб-версия использует хранилище сайта в текущем профиле браузера. Очистка данных сайта или выход из приватного режима могут удалить сохранения. У APK отдельный профиль. Обновляйте приложение поверх предыдущей версии с той же подписью.

## Для разработки

1. Откройте `project.godot` в Godot **4.8 stable**. Для запуска в редакторе нажмите **F5**.
2. Установите соответствующие шаблоны экспорта для целевых платформ.
3. Для Android используйте [инструкцию по сборке и подписи](docs/ANDROID_BUILD.md). Для браузера используйте [инструкцию по веб-экспорту](docs/WEB_BUILD.md).

| Задача | Где искать |
| --- | --- |
| Главы, пороги открытия и порядок уровней | [Каталог](assets/campaign.tres), [руководство](docs/LEVEL_AUTHORING.md) |
| Волны, расстановки и хард | [Профиль аркады](assets/modes/arcade.tres), [управление забегом](scripts/arcade_director.gd) |
| Время и условия завершения | [Игровая сессия](scripts/run_session.gd) |
| Цвета интерфейса и переводы | [Палитра](assets/interface_palette.tres), [фон](assets/menu_backdrop.tres), [RU и EN](localization/strings.csv) |
| Проверки, сохранения и планы | [Разработка и тесты](docs/DEVELOPMENT.md), [прогресс](docs/PROGRESSION.md), [дорожная карта](docs/ROADMAP.md) |


## License

The original game software is available under the [PolyForm Noncommercial License 1.0.0](LICENSE). It permits noncommercial use and modification, and allows distribution under its terms. Commercial uses outside those permissions require separate permission from the applicable rights holders.

Rights in the original 3D models, level designs, artwork, sound effects, and YAP and Kuratenn branding are reserved. [NOTICE](NOTICE) describes what is permitted for playing and testing the game and identifies third-party materials, including the music.

## Inspiration

The shadow mechanic was inspired by [this video](https://imginn.com/p/DeB5R7DhJjC/).
