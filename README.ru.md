<p align="center"><img src="./pixel-cat.svg" alt="PixelCat" width="120" /></p>

# PixelCat Proxy

[中文](README.md) | **Русский** | [فارسی](README.fa.md)

Установка и обслуживание NaiveProxy + Hysteria2 на Linux с развёртыванием обоих протоколов в один клик, панелью состояния, трёхъязычным меню, экспортом ссылок / QR-кодов, диагностикой и одноразовой выдачей конфигурации sing-box.

## Возможности и требования

- Установка обоих протоколов в один клик: общий домен, пароль и сайт маскировки, автоматическое развёртывание NaiveProxy + Hysteria2 с общим TLS-сертификатом.
- NaiveProxy: Caddy + `klzgrad/forwardproxy@naive`, TLS, HTTP/2 CONNECT, аутентификация и маскировка.
- Hysteria2: официальный сервер, смена UDP-портов, повторное использование сертификата Caddy.
- Интерфейс и экспорт: панель состояния в реальном времени (система, BBR, статус сервисов и остаток срока сертификата), объединённый sing-box JSON, ссылки `naive+https://` / `hysteria2://` и опциональный QR-код в терминале (`qrencode`).
- BBR, качество IP, доступность стриминга и обратный маршрут.
- Случайная HTTPS-ссылка с ограниченным сроком и однократной выдачей.

Нужны Linux, systemd или OpenRC (Alpine Linux), root или sudo; amd64 / arm64. Поддерживаются Debian, Ubuntu, RHEL-подобные системы, Fedora с systemd и Alpine Linux с OpenRC. Загрузчик `install.sh` совместим с POSIX `sh` и автоматически устанавливает `bash`, `curl` и `tar` на Alpine. Для ссылок нужны Python 3.7+, файл `one_time_link.py` из полного проекта и работающий PixelCat Caddy HTTPS.

Направьте A/AAAA на сервер и откройте порты в системном и облачном межсетевом экране:

| Назначение | Порт |
| --- | --- |
| HTTP / сертификат | `80/tcp` |
| NaiveProxy / выдача | `443/tcp` |
| Hysteria2 | `443/udp` |
| Смена портов, необязательно | `20000-50000/udp` |

TCP и UDP могут использовать один домен и номер порта. Выдача слушает `127.0.0.1:18765`; этот порт не нужно открывать наружу.

## Быстрый старт

```bash
curl -fsSL https://raw.githubusercontent.com/PixelCatICU/pixelcat-proxy/main/install.sh | bash -s -- --lang ru
```

Alpine Linux (без установленного Bash используйте POSIX `sh`, зависимости `bash`, `curl`, `tar` установятся автоматически):

```sh
wget -qO- https://raw.githubusercontent.com/PixelCatICU/pixelcat-proxy/main/install.sh | sh -s -- --lang ru
```

Проект загружается в `/opt/pixelcat/pixelcat-naiveproxy`; существующие `.env*` сохраняются, затем открывается меню.

```bash
cd /opt/pixelcat/pixelcat-naiveproxy
./deploy.sh --lang ru
./deploy.sh --lang ru --help
```

Языки: `zh`, `ru`, `fa`; также доступно `PIXELCAT_LANG=ru ./deploy.sh`.

## Меню

В верхней части меню отображается панель состояния (система, BBR, статус обоих сервисов и остаток срока сертификата):

| Пункт | Действие |
| --- | --- |
| 1 | Установить / обновить оба протокола (NaiveProxy + Hysteria2, рекомендуется) |
| 2 / 3 | Отдельная установка или обновление NaiveProxy / Hysteria2 |
| 4 | Экспорт конфигурации клиента (общий sing-box JSON, ссылки и QR-код) |
| 5 | Одноразовая ссылка sing-box |
| 6 | BBR |
| 7 | Качество IP |
| 8 | Доступность стриминга |
| 9 | Сеть / обратный маршрут |
| 10 / 11 | Удаление NaiveProxy / Hysteria2 |
| 12 | Удаление обоих протоколов |
| 0 | Выход |

## Установка узлов

Вводите пароли интерактивно, чтобы не сохранять их в истории shell или аргументах процесса.

```bash
./deploy.sh --lang ru --install-all
./deploy.sh --lang ru --install
./deploy.sh --lang ru --install-hysteria2
./deploy.sh --lang ru --export-config
```

NaiveProxy требует домен, пользователя, пароль и домен маскировки; email необязателен. Домен маскировки вводится без протокола и должен отличаться от домена прокси.

HTTP-запросы, в том числе по IP сервера, перенаправляются с кодом 308 на HTTPS настроенного домена прокси с сохранением пути, параметров и нестандартного HTTPS-порта. Для прямого HTTPS по IP по-прежнему нужен соответствующий сертификат. Для обновления существующей установки скачайте новый скрипт и повторите `./deploy.sh --install`: Caddyfile будет перезаписан, а сервис перезапущен.

Hysteria2 использует домен и пароль из NaiveProxy `.env`, если они есть; иначе запрашивает домен и генерирует пароль. По умолчанию UDP 443, диапазон 20000-50000, скорость 0 (без ограничения), маскировка из NaiveProxy либо https://www.bing.com.

```bash
./deploy.sh --install-hysteria2 --hy2-hop-range off
./deploy.sh --install --build-from-source
./deploy.sh --install --skip-start
```

- `--hy2-hop-range off` отключает смену портов; `--hy2-hop-iface` задаёт интерфейс.
- `--hy2-port`, `--hy2-up-mbps`, `--hy2-down-mbps`, `--hy2-masquerade` меняют значения по умолчанию.
- `--build-from-source` принудительно собирает Caddy через Go + xcaddy. Готовые архивы проверяются по SHA-256 и наличию forward_proxy; при ошибке выполняется локальная сборка.
- `--skip-start` создаёт конфигурацию без запуска; доступен также для `--install-all` и Hysteria2.

Сначала ищется сертификат Caddy для того же домена, затем выполняется попытка выпуска. Резервный ACME Hysteria2 требует доступного TCP 443. Работающий Caddy без подходящего сертификата может потребовать ручной проверки. Смена портов использует nftables с резервным iptables.

## Клиент

После установки (или при запуске `./deploy.sh --export-config`) выводятся полный sing-box JSON и ссылки для импорта:

- При использовании `--install-all` или наличии обоих узлов экспортируется **объединённый конфиг** с `selector`-выходом `proxy` (по умолчанию `naive-out`, можно переключить на `hysteria-out`).
- Дополнительно выводятся ссылки `naive+https://` и `hysteria2://`; при наличии `qrencode` и подтверждении в терминале отображаются QR-коды.
- Сохраните объект целиком в `config.json` и импортируйте локально.

**Вход — mixed на `127.0.0.1:2080` (HTTP/SOCKS), без TUN/DNS для системного VPN телефона. Это не подписка Shadowrocket.** Установка сервиса не подтверждает клиентское соединение. JSON содержит пароли: не публикуйте его.

## Одноразовая выдача

В каталоге с `.env` / `.env.hysteria2` выберите пункт 5 или выполните:

```bash
cd /opt/pixelcat/pixelcat-naiveproxy
./deploy.sh --lang ru --one-time-link
./deploy.sh --lang ru --one-time-link --link-ttl 300
```

Формат: `https://proxy.example.com:443/pixelcat-once/<random-key>`.

- Срок 600 секунд, допустимо 30–3600.
- Первый подходящий GET расходует ссылку даже при обрыве загрузки. HEAD и неверный ключ не расходуют её.
- Новая ссылка отменяет старую. Не запускайте генерацию одновременно.
- Сохраните результат локально. Не открывайте ссылку для предпросмотра: повторные запросы и обновления подписки не работают.
- Объединяются узлы с существующими файлами окружения и сервисов; NaiveProxy имеет приоритет. Формат остаётся mixed JSON.
- Отмена: `sudo systemctl stop pixelcat-once.service` (systemd) или `start-stop-daemon --stop --pidfile /run/pixelcat-once.pid` (Alpine/OpenRC).

### Поведение сервиса

Ключ случайный, 256 бит. Файл подготовки имеет права 0600 и удаляется после чтения; данные остаются в памяти. Временный сервис завершается по сроку. Пути запросов не записываются, кеширование запрещается заголовками. Проверьте также журналы и кеш внешнего CDN/прокси.

Caddyfile проверяется и резервируется, затем Caddy перезапускается; соединения могут прерваться. При ошибке скрипт пытается восстановить файл и сервис. Пользовательские журналы или неподдерживаемые маршруты блокируют автоматическое изменение. Переустановка/удаление NaiveProxy переписывает Caddyfile; при необходимости создайте ссылку заново.

Одноразовость не защищает от получения ссылки другим человеком раньше вас и не отзывает скачанные пароли. При утечке смените пароль узла.

## Обслуживание и удаление

Для systemd:

```bash
systemctl status pixelcat-naiveproxy --no-pager
systemctl status pixelcat-hysteria2 --no-pager
systemctl status pixelcat-hysteria2-hop --no-pager
journalctl -u pixelcat-naiveproxy -f
journalctl -u pixelcat-hysteria2 -f
systemctl restart pixelcat-naiveproxy
systemctl restart pixelcat-hysteria2
```

Для Alpine Linux (OpenRC):

```sh
rc-service pixelcat-naiveproxy status
rc-service pixelcat-hysteria2 status
rc-service pixelcat-hysteria2-hop status
tail -f /var/log/pixelcat-naiveproxy.log
tail -f /var/log/pixelcat-hysteria2.log
rc-service pixelcat-naiveproxy restart
rc-service pixelcat-hysteria2 restart
```

| Данные | Путь |
| --- | --- |
| Переменные | `.env`, `.env.hysteria2` в проекте |
| Caddy | `/etc/pixelcat-naiveproxy/Caddyfile`, `/var/lib/pixelcat-naiveproxy` |
| Hysteria2 | `/etc/pixelcat-hysteria2/config.yaml`, `/var/lib/pixelcat-hysteria2` |
| Выдача | `/usr/local/bin/pixelcat-one-time-link.py` |

Повторный запуск установщика обновляет скрипты; затем выберите установку нужного сервиса.

```bash
./deploy.sh --lang ru --uninstall
./deploy.sh --lang ru --uninstall-hysteria2
./deploy.sh --lang ru --uninstall-all
```

Удаление NaiveProxy сохраняет Caddy, сертификаты и маскировку; `--purge` удаляет локальный `.env`. Hysteria2 сохраняет конфигурацию и сертификаты; `--purge` удаляет их вместе с `.env.hysteria2`. `--uninstall-all --purge` очищает конфигурации и локальные `.env*` обоих протоколов. Выдачу ссылки останавливайте отдельно.

## Диагностика и разработка

```bash
./deploy.sh --bbr
./deploy.sh --ip-quality
./deploy.sh --unlock-check
./deploy.sh --net-quality
bash tests/i18n-smoke.sh
python3 -m unittest discover -s tests -p 'test_*.py'
```

Источники: [IPQuality](https://github.com/xykt/IPQuality), [RegionRestrictionCheck](https://github.com/lmc999/RegionRestrictionCheck), [NetQuality](https://github.com/xykt/NetQuality). Перед запуском показываются URL и SHA-256; интерактивно требуется подтверждение, `-y` и неинтерактивный режим продолжают автоматически.

Тесты проверяют конкурентность, неверные ключи, срок, HEAD/GET, объединение JSON, изменение текста Caddy, а также объединённый конфиг двух протоколов, кодирование URI и отрисовку интерфейса (`test_dual_install_and_ui.py`). Они не заменяют проверку systemd, сертификатов и клиентской сети на Linux.

Сборка: Caddy `v2.11.9`, xcaddy `v0.4.7`, forwardproxy `e747854e78743dba85c039b38ed185fb11d93667`; переменные `CADDY_VERSION`, `XCADDY_VERSION`, `CADDY_FORWARDPROXY_REF`. Release или ручной Actions `Build PixelCat Caddy` создаёт amd64/arm64 архивы и контрольные суммы.

Hysteria2 по умолчанию закреплён на `app/v2.14.0`; доступны `HY2_VERSION` и `HY2_RELEASE_BASE_URL`. CI использует Go `1.27.4`; локальная сборка требует Go 1.26 или новее и обновляет старый инструментарий. При повторной установке Caddy и xcaddy обновляются при несовпадении версий; устаревший готовый Caddy заменяется сборкой из исходников. `--build-from-source` принудительно пересобирает Caddy.

## Ссылки

[Сайт](https://pixelcat.icu) · [YouTube](https://www.youtube.com/@PixelCatICU) · [GitHub](https://github.com/PixelCatICU) · [X](https://x.com/PixelCatICU)

Лицензия: [GNU GPL v3.0](LICENSE).
