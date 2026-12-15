# BM-Tools

Единая точка первоначальной установки InterceptorTGUI — хоста и менеджера сервисов GPS Tracker, ArcadeScienceBM и AutoChemMaster. Windows x64, .NET SDK не нужен.

## Быстрый старт

Скачайте архив этого репозитория, распакуйте в отдельную папку, запустите **Install.cmd**. Выберите номера явно разрешённых оператором сервера интерфейсов в интерактивном меню. Подтвердите доступ и отдельно выберите право на действия (по умолчанию выключено). Пустой ввод при выборе отменяет установку без ошибки. После установки откроется локальный dashboard. В **Services** введите отдельный AdminKey из локального InterceptorTGUI/keys.txt и нажмите **Install / update all stopped services**. Клиенты устанавливаются из собственных GitHub Releases.

Для разрешённых интеграций запускайте нужный сервис; флаг Allow action access по умолчанию выключен. Запуск приложения не запускает игровые операции. Никаких ключей в BM-Tools не хранится: InterceptorTGUI передаёт ограниченные credentials дочернему процессу. Данные и конфигурация сохраняются между обновлениями в InterceptorTGUI/app/data.

## Команды

| Файл | Назначение |
|---|---|
| Install.cmd | Установить/обновить хост и открыть dashboard |
| Update.cmd | Обновить остановленный хост, сохранив настройки и DPAPI-ключи |
| Start.cmd | Запустить хост и открыть dashboard |
| Check.cmd | Проверить текущую и доступную версию хоста |

Сервисы обновляются из dashboard. Перед обновлением InterceptorTGUI остановите его и закройте tray. Хост устанавливается в подпапку InterceptorTGUI рядом со скриптом, другой путь можно указать через -Root.

Пример первого запуска с явно авторизованным GPS:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\BM-Tools.ps1 -Interfaces Gps -Start
```

Действия включаются отдельным параметром -EnableActions только при наличии соответствующего разрешения. AutoChemMaster использует prerelease; остальные инструменты — stable. Требуются новые клиентские релизы с контрактом BM-Tools v1. Старые ZIP не поддерживают управляемый запуск. SHA-256 защищает от повреждения, а не независимо подтверждает автора релиза; код и релизы должны быть доверенными.

## Репозитории

- [InterceptorTGUI](https://github.com/Dominig12/InterceptorTGUI)
- [GpsTrackerUltimateV1](https://github.com/Dominig12/GpsTrackerUltimateV1)
- [ArcadeScienceBM](https://github.com/Dominig12/ArcadeScienceBM)
- [AutoChemMaster](https://github.com/Dominig12/AutoChemMaster)
