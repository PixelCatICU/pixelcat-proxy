#!/usr/bin/env bash
set -Eeuo pipefail

DOMAIN="${DOMAIN:-}"
USERNAME="${USERNAME:-}"
PASSWORD="${PASSWORD:-}"
DECOY_DOMAIN="${DECOY_DOMAIN:-}"
EMAIL="${EMAIL:-}"
HTTP_PORT="${HTTP_PORT:-}"
HTTPS_PORT="${HTTPS_PORT:-}"
ASSUME_YES="false"
SKIP_START="false"
PASSWORD_FROM_ARG="false"
ACTION="menu"
LINK_TTL=600
PURGE="false"
DUAL_INSTALL_MODE="false"
UI_LANG="${PIXELCAT_LANG:-zh}"
UI_LANG_EXPLICIT="false"
[ -n "${PIXELCAT_LANG:-}" ] && UI_LANG_EXPLICIT="true"

SERVICE_NAME="pixelcat-naiveproxy"
INSTALL_DIR="/etc/pixelcat-naiveproxy"
DATA_DIR="/var/lib/pixelcat-naiveproxy"
CADDY_BIN="/usr/local/bin/pixelcat-naiveproxy-caddy"
SERVICE_FILE="/etc/systemd/system/${SERVICE_NAME}.service"
SERVICE_USER="pixelcat-proxy"
SERVICE_GROUP="pixelcat-proxy"
GO_ROOT="/usr/local/go-pixelcat"
GO_BIN=""
XCADDY_BIN="/usr/local/bin/xcaddy"
RELEASE_BASE_URL="${RELEASE_BASE_URL:-https://github.com/PixelCatICU/pixelcat-proxy/releases/latest/download}"
BUILD_FROM_SOURCE="false"
CADDY_VERSION="${CADDY_VERSION:-v2.11.9}"
XCADDY_VERSION="${XCADDY_VERSION:-v0.4.7}"
CADDY_FORWARDPROXY_REF="${CADDY_FORWARDPROXY_REF:-e747854e78743dba85c039b38ed185fb11d93667}"

HY2_DOMAIN="${HY2_DOMAIN:-}"
HY2_PASSWORD="${HY2_PASSWORD:-}"
HY2_PORT="${HY2_PORT:-}"
HY2_HOP_RANGE="${HY2_HOP_RANGE-__UNSET__}"
HY2_HOP_IFACE="${HY2_HOP_IFACE:-}"
HY2_UP_MBPS="${HY2_UP_MBPS:-}"
HY2_DOWN_MBPS="${HY2_DOWN_MBPS:-}"
HY2_MASQUERADE_URL="${HY2_MASQUERADE_URL:-}"
HY2_PASSWORD_FROM_ARG="false"

HY2_SERVICE_NAME="pixelcat-hysteria2"
HY2_HOP_SERVICE_NAME="pixelcat-hysteria2-hop"
HY2_INSTALL_DIR="/etc/pixelcat-hysteria2"
HY2_DATA_DIR="/var/lib/pixelcat-hysteria2"
HY2_BIN="/usr/local/bin/pixelcat-hysteria2"
HY2_SERVICE_FILE="/etc/systemd/system/${HY2_SERVICE_NAME}.service"
HY2_HOP_SERVICE_FILE="/etc/systemd/system/${HY2_HOP_SERVICE_NAME}.service"
HY2_VERSION="${HY2_VERSION:-app/v2.14.0}"
HY2_RELEASE_BASE_URL="${HY2_RELEASE_BASE_URL:-https://github.com/HyNetworks/hysteria/releases/download/$HY2_VERSION}"
HY2_DEFAULT_HOP_RANGE="20000-50000"
HY2_DEFAULT_MASQUERADE_URL="https://www.bing.com"

INIT_SYSTEM="${INIT_SYSTEM:-}"
OPENRC_DIR="${OPENRC_DIR:-/etc/init.d}"
OPENRC_LOG_DIR="${OPENRC_LOG_DIR:-/var/log}"
OPENRC_RUN_DIR="${OPENRC_RUN_DIR:-/run}"
ONCE_SERVICE_NAME="pixelcat-once"

if [ -z "${NO_COLOR:-}" ] && { [ -t 1 ] || [ -t 2 ]; }; then
  C_RESET=$'\033[0m'
  C_BOLD=$'\033[1m'
  C_DIM=$'\033[2m'
  C_RED=$'\033[31m'
  C_GREEN=$'\033[32m'
  C_YELLOW=$'\033[33m'
  C_BLUE=$'\033[34m'
  C_MAGENTA=$'\033[35m'
  C_CYAN=$'\033[36m'
  C_GRAY=$'\033[90m'
  C_BGREEN=$'\033[92m'
  C_BYELLOW=$'\033[93m'
  C_BMAGENTA=$'\033[95m'
  C_BCYAN=$'\033[96m'
  C_BWHITE=$'\033[97m'
else
  C_RESET=""
  C_BOLD=""
  C_DIM=""
  C_RED=""
  C_GREEN=""
  C_YELLOW=""
  C_BLUE=""
  C_MAGENTA=""
  C_CYAN=""
  C_GRAY=""
  C_BGREEN=""
  C_BYELLOW=""
  C_BMAGENTA=""
  C_BCYAN=""
  C_BWHITE=""
fi

color_prompt() {
  printf '%b%s%b' "${C_BOLD}${C_CYAN}" "$1" "$C_RESET"
}

normalize_ui_lang() {
  case "$1" in
    zh|zh-CN|cn) printf 'zh' ;;
    ru|ru-RU) printf 'ru' ;;
    fa|fa-IR|per|persian) printf 'fa' ;;
    *) return 1 ;;
  esac
}

if ! UI_LANG="$(normalize_ui_lang "$UI_LANG")"; then
  UI_LANG="zh"
fi

msg() {
  local key="$1"
  local arg="${2:-}"
  case "${UI_LANG}:${key}" in
    ru:menu_9) printf 'Одноразовая ссылка sing-box (10 минут)' ;;
    fa:menu_9) printf 'لینک یک‌بارمصرف sing-box (۱۰ دقیقه)' ;;
    *:menu_9) printf '生成一次性 sing-box 配置链接（10 分钟）' ;;
    ru:script_title) printf 'Установщик PixelCat (NaiveProxy + Hysteria2)' ;;
    fa:script_title) printf 'نصب‌کننده پیکسل‌کت (NaiveProxy + Hysteria2)' ;;
    *:script_title) printf 'PixelCat 一键脚本 (NaiveProxy + Hysteria2)' ;;
    ru:blog_intro) printf 'Практические руководства по прокси, диагностике сети, обслуживанию узлов и приватности.' ;;
    fa:blog_intro) printf 'راهنماهای کاربردی پراکسی، عیب‌یابی شبکه، نگهداری سرور و حریم خصوصی.' ;;
    *:blog_intro) printf '中文教程博客，整理代理、网络诊断、节点维护与隐私安全的实用经验。' ;;
    ru:website) printf 'Сайт' ;; fa:website) printf 'وب‌سایت' ;; *:website) printf '官网' ;;
    ru:cat_deploy) printf 'Быстрая установка и развёртывание' ;; fa:cat_deploy) printf 'نصب و راه‌اندازی سریع' ;; *:cat_deploy) printf '部署与安装' ;;
    ru:cat_export) printf 'Конфигурация и выдача' ;; fa:cat_export) printf 'خروجی و اشتراک‌گذاری' ;; *:cat_export) printf '配置导出与分享' ;;
    ru:cat_diag) printf 'Оптимизация и диагностика' ;; fa:cat_diag) printf 'بهینه‌سازی و عیب‌یابی' ;; *:cat_diag) printf '系统优化与节点诊断' ;;
    ru:cat_maint) printf 'Удаление и очистка' ;; fa:cat_maint) printf 'حذف و پاک‌سازی' ;; *:cat_maint) printf '卸载与清理' ;;
    ru:menu_dual_install) printf 'Установить / обновить оба протокола (NaiveProxy + Hysteria2)' ;;
    fa:menu_dual_install) printf 'نصب / به‌روزرسانی هر دو پروتکل (NaiveProxy + Hysteria2)' ;;
    *:menu_dual_install) printf '一键安装 / 更新双协议 (NaiveProxy + Hysteria2)' ;;
    ru:menu_recommended) printf 'Рекомендуется' ;; fa:menu_recommended) printf 'پیشنهادی' ;; *:menu_recommended) printf '推荐' ;;
    ru:menu_1) printf 'Установить / обновить только NaiveProxy' ;; fa:menu_1) printf 'نصب / به‌روزرسانی فقط NaiveProxy' ;; *:menu_1) printf '单独安装 / 更新 NaiveProxy' ;;
    ru:menu_2) printf 'Установить / обновить только Hysteria2' ;; fa:menu_2) printf 'نصب / به‌روزرسانی فقط Hysteria2' ;; *:menu_2) printf '单独安装 / 更新 Hysteria2' ;;
    ru:menu_export) printf 'Экспорт конфигурации клиента / ссылок / QR-кода' ;;
    fa:menu_export) printf 'خروجی پیکربندی کلاینت / لینک اشتراک / QR' ;;
    *:menu_export) printf '导出客户端配置 / 分享链接 / 二维码' ;;
    ru:menu_3) printf 'Удалить NaiveProxy' ;; fa:menu_3) printf 'حذف NaiveProxy' ;; *:menu_3) printf '卸载 NaiveProxy' ;;
    ru:menu_4) printf 'Удалить Hysteria2' ;; fa:menu_4) printf 'حذف Hysteria2' ;; *:menu_4) printf '卸载 Hysteria2' ;;
    ru:menu_dual_uninstall) printf 'Удалить оба протокола (NaiveProxy + Hysteria2)' ;;
    fa:menu_dual_uninstall) printf 'حذف هر دو پروتکل (NaiveProxy + Hysteria2)' ;;
    *:menu_dual_uninstall) printf '一键卸载双协议 (NaiveProxy + Hysteria2)' ;;
    ru:menu_5) printf 'Включить BBR' ;; fa:menu_5) printf 'فعال‌کردن BBR' ;; *:menu_5) printf '一键开启 BBR' ;;
    ru:menu_6) printf 'Проверка качества IP' ;; fa:menu_6) printf 'بررسی کیفیت IP' ;; *:menu_6) printf 'IP 质量检测' ;;
    ru:menu_7) printf 'Проверка разблокировки стриминга' ;; fa:menu_7) printf 'بررسی دسترسی سرویس‌های پخش' ;; *:menu_7) printf '流媒体解锁检测' ;;
    ru:menu_8) printf 'Качество сети / обратный маршрут' ;; fa:menu_8) printf 'کیفیت شبکه / مسیر بازگشت' ;; *:menu_8) printf '网络质量 / 回程检测' ;;
    ru:menu_0) printf 'Выход' ;; fa:menu_0) printf 'خروج' ;; *:menu_0) printf '退出' ;;
    ru:choose_option) printf 'Выберите пункт [0-12]: ' ;; fa:choose_option) printf 'یک گزینه انتخاب کنید [0-12]: ' ;; *:choose_option) printf '请输入选项 [0-12]: ' ;;
    ru:choose_language) printf 'Выберите язык / Select language / انتخاب زبان' ;; fa:choose_language) printf 'انتخاب زبان / Select language / Выберите язык' ;; *:choose_language) printf '请选择语言 / Select language / Выберите язык' ;;
    ru:invalid_option) printf 'Неверный пункт.' ;; fa:invalid_option) printf 'گزینه نامعتبر است.' ;; *:invalid_option) printf '无效选项。' ;;
    ru:exited) printf 'Выход выполнен.' ;; fa:exited) printf 'خارج شد.' ;; *:exited) printf '已退出。' ;;
    ru:cancelled) printf 'Отменено.' ;; fa:cancelled) printf 'لغو شد.' ;; *:cancelled) printf '已取消。' ;;
    ru:confirm_purge_naive) printf 'Также удалить конфигурацию и сертификаты? [y/N]: ' ;; fa:confirm_purge_naive) printf 'پیکربندی و گواهی‌ها نیز حذف شوند؟ [y/N]: ' ;; *:confirm_purge_naive) printf '是否同时删除配置和证书数据?[y/N]: ' ;;
    ru:confirm_purge_hy2) printf 'Также удалить конфигурацию и сертификаты Hysteria2? [y/N]: ' ;; fa:confirm_purge_hy2) printf 'پیکربندی و گواهی‌های Hysteria2 نیز حذف شوند؟ [y/N]: ' ;; *:confirm_purge_hy2) printf '是否同时删除 Hysteria2 配置和证书数据?[y/N]: ' ;;
    ru:confirm_purge_all) printf 'Также удалить конфигурации, сертификаты и .env обоих протоколов? [y/N]: ' ;; fa:confirm_purge_all) printf 'پیکربندی، گواهی‌ها و فایل‌های .env هر دو پروتکل نیز حذف شوند؟ [y/N]: ' ;; *:confirm_purge_all) printf '是否同时删除双协议的配置、证书和 .env 文件?[y/N]: ' ;;
    ru:confirm_uninstall_all) printf 'Подтвердить удаление обоих протоколов (NaiveProxy + Hysteria2)? [y/N]: ' ;; fa:confirm_uninstall_all) printf 'آیا حذف هر دو پروتکل (NaiveProxy + Hysteria2) را تأیید می‌کنید؟ [y/N]: ' ;; *:confirm_uninstall_all) printf '确认一键卸载双协议 (NaiveProxy + Hysteria2)?[y/N]: ' ;;
    ru:dashboard_title) printf 'Состояние узла' ;; fa:dashboard_title) printf 'وضعیت لحظه‌ای سرویس‌ها' ;; *:dashboard_title) printf '实时状态仪表盘' ;;
    ru:status_running) printf 'Работает' ;; fa:status_running) printf 'فعال' ;; *:status_running) printf '运行中' ;;
    ru:status_stopped) printf 'Остановлен' ;; fa:status_stopped) printf 'متوقف' ;; *:status_stopped) printf '已停止' ;;
    ru:status_not_installed) printf 'Не установлен' ;; fa:status_not_installed) printf 'نصب نشده' ;; *:status_not_installed) printf '未安装' ;;
    ru:status_bbr_on) printf 'BBR вкл' ;; fa:status_bbr_on) printf 'BBR روشن' ;; *:status_bbr_on) printf 'BBR 已开启' ;;
    ru:status_bbr_off) printf 'BBR выкл' ;; fa:status_bbr_off) printf 'BBR خاموش' ;; *:status_bbr_off) printf 'BBR 未开启' ;;
    ru:label_system) printf 'Система' ;; fa:label_system) printf 'سیستم' ;; *:label_system) printf '系统环境' ;;
    ru:label_cert) printf 'TLS-сертификат' ;; fa:label_cert) printf 'گواهی TLS' ;; *:label_cert) printf 'TLS 证书' ;;
    ru:label_days_left) printf 'осталось %s дн.' "$arg" ;; fa:label_days_left) printf '%s روز باقی‌مانده' "$arg" ;; *:label_days_left) printf '剩余 %s 天' "$arg" ;;
    ru:step_1_config) printf 'Настройка параметров обоих протоколов' ;; fa:step_1_config) printf 'پیکربندی پارامترهای هر دو پروتکل' ;; *:step_1_config) printf '统一收集双协议配置参数' ;;
    ru:step_2_naive) printf 'Установка и запуск NaiveProxy (Caddy)' ;; fa:step_2_naive) printf 'نصب و راه‌اندازی NaiveProxy (Caddy)' ;; *:step_2_naive) printf '安装并启动 NaiveProxy (Caddy)' ;;
    ru:step_3_cert) printf 'Подготовка / повторное использование сертификата TLS' ;; fa:step_3_cert) printf 'آماده‌سازی / استفاده مجدد از گواهی TLS' ;; *:step_3_cert) printf '签发或复用同域名 TLS 证书' ;;
    ru:step_4_hy2) printf 'Установка и запуск Hysteria2' ;; fa:step_4_hy2) printf 'نصب و راه‌اندازی Hysteria2' ;; *:step_4_hy2) printf '安装并启动 Hysteria2' ;;
    ru:step_5_summary) printf 'Сводка развёртывания и экспорт конфигурации' ;; fa:step_5_summary) printf 'خلاصه استقرار و خروجی پیکربندی' ;; *:step_5_summary) printf '输出双协议部署汇总与客户端配置' ;;
    ru:install_all_done) printf 'Два протокола (NaiveProxy + Hysteria2) успешно развёрнуты.' ;;
    fa:install_all_done) printf 'هر دو پروتکل (NaiveProxy + Hysteria2) با موفقیت مستقر شدند.' ;;
    *:install_all_done) printf '双协议 (NaiveProxy + Hysteria2) 一键部署完成。' ;;
    ru:dual_uninstall_done) printf 'Удаление обоих протоколов завершено.' ;;
    fa:dual_uninstall_done) printf 'حذف هر دو پروتکل کامل شد.' ;;
    *:dual_uninstall_done) printf '双协议卸载完成。' ;;
    ru:export_title) printf 'Экспорт конфигурации клиента и ссылок' ;;
    fa:export_title) printf 'خروجی پیکربندی کلاینت و لینک اشتراک' ;;
    *:export_title) printf '客户端配置与分享链接导出' ;;
    ru:export_no_config) printf 'Не найдены .env или .env.hysteria2. Сначала установите хотя бы один протокол.' ;;
    fa:export_no_config) printf 'فایل .env یا .env.hysteria2 پیدا نشد. ابتدا حداقل یک پروتکل نصب کنید.' ;;
    *:export_no_config) printf '未检测到 .env 或 .env.hysteria2，请先安装至少一个协议。' ;;
    ru:export_uris_title) printf 'Ссылки для импорта (содержат пароль — не публикуйте)' ;;
    fa:export_uris_title) printf 'لینک‌های اشتراک (دارای گذرواژه — منتشر نکنید)' ;;
    *:export_uris_title) printf '分享链接（含明文密码，请勿公开截图或转发）' ;;
    ru:export_qr_prompt) printf 'Показать QR-код в терминале (содержит пароль)? [y/N]: ' ;;
    fa:export_qr_prompt) printf 'نمایش کد QR در ترمینال (شامل گذرواژه)؟ [y/N]: ' ;;
    *:export_qr_prompt) printf '是否在终端显示分享二维码（含密码，注意防窥）?[y/N]: ' ;;
    ru:export_qr_hint) printf 'Установите qrencode для отображения QR-кода в терминале (apt/dnf install qrencode, Alpine: apk add qrencode).' ;;
    fa:export_qr_hint) printf 'برای نمایش کد QR در ترمینال بسته qrencode را نصب کنید (apt/dnf install qrencode یا apk add qrencode).' ;;
    *:export_qr_hint) printf '提示: 安装 qrencode 后可在终端直接显示二维码 (apt/dnf install qrencode 或 apk add qrencode)。' ;;
    ru:export_saved_hint) printf 'Сохраните JSON ниже в config.json для импорта в sing-box.' ;;
    fa:export_saved_hint) printf 'JSON زیر را در config.json ذخیره و در sing-box وارد کنید.' ;;
    *:export_saved_hint) printf '将下方完整 JSON 保存为 config.json 即可导入 sing-box 使用。' ;;
    ru:prompt_domain) printf 'Домен прокси, например proxy.example.com' ;; fa:prompt_domain) printf 'دامنه پراکسی، مانند proxy.example.com' ;; *:prompt_domain) printf '请输入代理域名，例如 proxy.example.com' ;;
    ru:prompt_username) printf 'Имя пользователя прокси' ;; fa:prompt_username) printf 'نام کاربری پراکسی' ;; *:prompt_username) printf '请输入代理用户名' ;;
    ru:prompt_password) printf 'Пароль прокси' ;; fa:prompt_password) printf 'گذرواژه پراکسی' ;; *:prompt_password) printf '请输入代理密码' ;;
    ru:prompt_decoy) printf 'Домен сайта-маскировки, например www.example.com' ;; fa:prompt_decoy) printf 'دامنه سایت پوششی، مانند www.example.com' ;; *:prompt_decoy) printf '请输入伪装网站域名，例如 www.example.com' ;;
    ru:prompt_email) printf 'Email для сертификата' ;; fa:prompt_email) printf 'ایمیل گواهی' ;; *:prompt_email) printf '请输入证书邮箱' ;;
    ru:prompt_http) printf 'HTTP-порт' ;; fa:prompt_http) printf 'پورت HTTP' ;; *:prompt_http) printf '请输入 HTTP 端口' ;;
    ru:prompt_https) printf 'HTTPS-порт' ;; fa:prompt_https) printf 'پورت HTTPS' ;; *:prompt_https) printf '请输入 HTTPS 端口' ;;
    ru:prompt_hy2_domain) printf 'Домен Hysteria2' ;; fa:prompt_hy2_domain) printf 'دامنه Hysteria2' ;; *:prompt_hy2_domain) printf '请输入 Hysteria2 域名' ;;
    ru:prompt_hy2_password) printf 'Пароль Hysteria2' ;; fa:prompt_hy2_password) printf 'گذرواژه Hysteria2' ;; *:prompt_hy2_password) printf '请输入 Hysteria2 密码' ;;
    ru:prompt_hy2_port) printf 'UDP-порт Hysteria2' ;; fa:prompt_hy2_port) printf 'پورت UDP برای Hysteria2' ;; *:prompt_hy2_port) printf '请输入 Hysteria2 监听 UDP 端口' ;;
    ru:prompt_hop) printf 'Диапазон смены портов' ;; fa:prompt_hop) printf 'بازه پرش پورت' ;; *:prompt_hop) printf '请输入端口跳跃范围' ;;
    ru:prompt_up) printf 'Лимит исходящей скорости, Мбит/с; 0 — без лимита' ;; fa:prompt_up) printf 'محدودیت سرعت آپلود Mbps؛ صفر یعنی نامحدود' ;; *:prompt_up) printf '请输入上行限速 Mbps，0 表示不限速' ;;
    ru:prompt_down) printf 'Лимит входящей скорости, Мбит/с; 0 — без лимита' ;; fa:prompt_down) printf 'محدودیت سرعت دانلود Mbps؛ صفر یعنی نامحدود' ;; *:prompt_down) printf '请输入下行限速 Mbps，0 表示不限速' ;;
    ru:prompt_masquerade) printf 'URL маскировки' ;; fa:prompt_masquerade) printf 'نشانی URL پوششی' ;; *:prompt_masquerade) printf '请输入伪装 URL' ;;
    ru:optional_suffix) printf ', можно оставить пустым' ;; fa:optional_suffix) printf '، می‌تواند خالی باشد' ;; *:optional_suffix) printf '，可留空' ;;
    ru:off_suffix) printf ', введите off для отключения' ;; fa:off_suffix) printf '، برای غیرفعال‌سازی off را وارد کنید' ;; *:off_suffix) printf '，输入 off 关闭' ;;
    ru:hy2_reuse_password) printf 'Hysteria2 по умолчанию использует пароль NaiveProxy.' ;; fa:hy2_reuse_password) printf 'Hysteria2 به‌صورت پیش‌فرض از گذرواژه NaiveProxy استفاده می‌کند.' ;; *:hy2_reuse_password) printf 'Hysteria2 密码默认沿用 NaiveProxy 密码。' ;;
    ru:env_written) printf 'Файл конфигурации записан.' ;; fa:env_written) printf 'فایل پیکربندی نوشته شد.' ;; *:env_written) printf '配置文件已写入。' ;;
    *) printf '%s' "$key" ;;
  esac
}

select_ui_language() {
  local choice
  [ "$UI_LANG_EXPLICIT" = "true" ] && return
  [ -t 0 ] || return
  printf '\n%b%s%b\n' "${C_BOLD}${C_CYAN}" "$(msg choose_language)" "$C_RESET"
  printf '  1) 中文\n  2) Русский\n  3) فارسی\n'
  read -r -p '> ' choice
  case "$choice" in
    2|ru|RU) UI_LANG="ru" ;;
    3|fa|FA) UI_LANG="fa" ;;
    *) UI_LANG="zh" ;;
  esac
}

localize_runtime() {
  local text="$1" tail
  [ "$UI_LANG" = "zh" ] && { printf '%s' "$text"; return; }
  case "${UI_LANG}:${text}" in
    ru:正在安装基础依赖...) printf 'Установка основных зависимостей...' ;;
    fa:正在安装基础依赖...) printf 'در حال نصب وابستگی‌های اصلی...' ;;
    ru:正在启动\ PixelCat\ NaiveProxy\ systemd\ 服务...) printf 'Запуск службы PixelCat NaiveProxy systemd...' ;;
    fa:正在启动\ PixelCat\ NaiveProxy\ systemd\ 服务...) printf 'در حال اجرای سرویس systemd برای PixelCat NaiveProxy...' ;;
    ru:正在启动\ PixelCat\ NaiveProxy\ OpenRC\ 服务...) printf 'Запуск службы PixelCat NaiveProxy OpenRC...' ;;
    fa:正在启动\ PixelCat\ NaiveProxy\ OpenRC\ 服务...) printf 'در حال اجرای سرویس OpenRC برای PixelCat NaiveProxy...' ;;
    ru:正在启动\ Hysteria2\ systemd\ 服务...) printf 'Запуск службы Hysteria2 systemd...' ;;
    fa:正在启动\ Hysteria2\ systemd\ 服务...) printf 'در حال اجرای سرویس systemd برای Hysteria2...' ;;
    ru:正在启动\ Hysteria2\ OpenRC\ 服务...) printf 'Запуск службы Hysteria2 OpenRC...' ;;
    fa:正在启动\ Hysteria2\ OpenRC\ 服务...) printf 'در حال اجرای سرویس OpenRC برای Hysteria2...' ;;
    ru:部署完成。) printf 'Развёртывание завершено.' ;;
    fa:部署完成。) printf 'راه‌اندازی کامل شد.' ;;
    ru:Hysteria2\ 部署完成。) printf 'Развёртывание Hysteria2 завершено.' ;;
    fa:Hysteria2\ 部署完成。) printf 'راه‌اندازی Hysteria2 کامل شد.' ;;
    ru:已生成配置,按要求未启动服务。) printf 'Конфигурация создана; служба не запущена по запросу.' ;;
    fa:已生成配置,按要求未启动服务。) printf 'پیکربندی ساخته شد؛ طبق درخواست سرویس اجرا نشد.' ;;
    ru:已生成\ Hysteria2\ 配置,按要求未启动服务。) printf 'Конфигурация Hysteria2 создана; служба не запущена.' ;;
    fa:已生成\ Hysteria2\ 配置,按要求未启动服务。) printf 'پیکربندی Hysteria2 ساخته شد؛ سرویس اجرا نشد.' ;;
    ru:NaiveProxy\ 卸载完成。) printf 'Удаление NaiveProxy завершено.' ;;
    fa:NaiveProxy\ 卸载完成。) printf 'حذف NaiveProxy کامل شد.' ;;
    ru:Hysteria2\ 卸载完成。) printf 'Удаление Hysteria2 завершено.' ;;
    fa:Hysteria2\ 卸载完成。) printf 'حذف Hysteria2 کامل شد.' ;;
    ru:正在开启\ BBR...) printf 'Включение BBR...' ;;
    fa:正在开启\ BBR...) printf 'در حال فعال‌کردن BBR...' ;;
    ru:BBR\ 已开启。) printf 'BBR включён.' ;;
    fa:BBR\ 已开启。) printf 'BBR فعال شد.' ;;
    ru:已取消。) printf 'Отменено.' ;;
    fa:已取消。) printf 'لغو شد.' ;;
    ru:无效的域名或\ IP,请重新输入。) printf 'Неверный домен или IP. Повторите ввод.' ;;
    fa:无效的域名或\ IP,请重新输入。) printf 'دامنه یا IP نامعتبر است؛ دوباره وارد کنید.' ;;
    ru:邮箱格式无效,请重新输入。) printf 'Неверный формат email. Повторите ввод.' ;;
    fa:邮箱格式无效,请重新输入。) printf 'قالب ایمیل نامعتبر است؛ دوباره وارد کنید.' ;;
    ru:端口必须是\ 1-65535\ 之间的整数,请重新输入。) printf 'Порт должен быть целым числом от 1 до 65535.' ;;
    fa:端口必须是\ 1-65535\ 之间的整数,请重新输入。) printf 'پورت باید عددی بین 1 تا 65535 باشد.' ;;
    ru:密码不能包含换行符、回车或制表符,请重新输入。) printf 'Пароль не должен содержать перевод строки или табуляцию.' ;;
    fa:密码不能包含换行符、回车或制表符,请重新输入。) printf 'گذرواژه نباید شامل خط جدید یا tab باشد.' ;;
    ru:用户名无效:*) printf 'Неверное имя пользователя. Разрешены 1–128 символов A-Z a-z 0-9 . _ ~ -.' ;;
    fa:用户名无效:*) printf 'نام کاربری نامعتبر است. فقط 1 تا 128 نویسه A-Z a-z 0-9 . _ ~ - مجاز است.' ;;
    ru:*不能为空。*) tail="${text%% *}"; printf '%s не может быть пустым.' "$tail" ;;
    fa:*不能为空。*) tail="${text%% *}"; printf '%s نمی‌تواند خالی باشد.' "$tail" ;;
    ru:正在下载预编译\ PixelCat\ Caddy:*) printf 'Загрузка готовой сборки PixelCat Caddy: %s' "${text#*:}" ;;
    fa:正在下载预编译\ PixelCat\ Caddy:*) printf 'در حال دریافت نسخه آماده PixelCat Caddy: %s' "${text#*:}" ;;
    ru:已安装预编译\ PixelCat\ Caddy:*) printf 'Готовая сборка PixelCat Caddy установлена: %s' "${text#*:}" ;;
    fa:已安装预编译\ PixelCat\ Caddy:*) printf 'نسخه آماده PixelCat Caddy نصب شد: %s' "${text#*:}" ;;
    ru:正在安装\ Go:*) printf 'Установка Go: %s' "${text#*:}" ;;
    fa:正在安装\ Go:*) printf 'در حال نصب Go: %s' "${text#*:}" ;;
    ru:正在安装\ xcaddy:*) printf 'Установка xcaddy: %s' "${text#*:}" ;;
    fa:正在安装\ xcaddy:*) printf 'در حال نصب xcaddy: %s' "${text#*:}" ;;
    ru:正在编译\ PixelCat\ Caddy:*) printf 'Сборка PixelCat Caddy: %s' "${text#*:}" ;;
    fa:正在编译\ PixelCat\ Caddy:*) printf 'در حال ساخت PixelCat Caddy: %s' "${text#*:}" ;;
    ru:正在创建系统用户*) printf 'Создание системного пользователя %s' "${text#*用户 }" ;;
    fa:正在创建系统用户*) printf 'در حال ساخت کاربر سیستمی %s' "${text#*用户 }" ;;
    ru:检测到\ PixelCat\ NaiveProxy\ 已存在,*) printf 'Обнаружен существующий PixelCat NaiveProxy; служба и каталог сертификатов будут использованы повторно.' ;;
    fa:检测到\ PixelCat\ NaiveProxy\ 已存在,*) printf 'PixelCat NaiveProxy موجود شناسایی شد؛ سرویس و پوشه گواهی دوباره استفاده می‌شوند.' ;;
    ru:正在下载\ Hysteria2:*) printf 'Загрузка Hysteria2: %s' "${text#*:}" ;;
    fa:正在下载\ Hysteria2:*) printf 'در حال دریافت Hysteria2: %s' "${text#*:}" ;;
    ru:已安装\ Hysteria2:*) printf 'Hysteria2 установлен: %s' "${text#*:}" ;;
    fa:已安装\ Hysteria2:*) printf 'Hysteria2 نصب شد: %s' "${text#*:}" ;;
    ru:正在安装\ nftables...) printf 'Установка nftables...' ;;
    fa:正在安装\ nftables...) printf 'در حال نصب nftables...' ;;
    ru:服务状态:*) printf 'Состояние службы:%s' "${text#*:}" ;;
    fa:服务状态:*) printf 'وضعیت سرویس:%s' "${text#*:}" ;;
    ru:NaiveProxy\ 服务状态:*) printf 'Состояние NaiveProxy:%s' "${text#*:}" ;;
    fa:NaiveProxy\ 服务状态:*) printf 'وضعیت NaiveProxy:%s' "${text#*:}" ;;
    ru:查看日志:*) printf 'Журнал:%s' "${text#*:}" ;;
    fa:查看日志:*) printf 'گزارش‌ها:%s' "${text#*:}" ;;
    ru:端口跳跃:*) printf 'Смена портов:%s' "${text#*:}" ;;
    fa:端口跳跃:*) printf 'پرش پورت:%s' "${text#*:}" ;;
    ru:证书来源:*) printf 'Источник сертификата:%s' "${text#*:}" ;;
    fa:证书来源:*) printf 'منبع گواهی:%s' "${text#*:}" ;;
    ru:正在移除\ NaiveProxy\ 转发配置...) printf 'Удаление конфигурации NaiveProxy...' ;;
    fa:正在移除\ NaiveProxy\ 转发配置...) printf 'در حال حذف پیکربندی NaiveProxy...' ;;
    ru:正在停止并删除\ Hysteria2\ systemd\ 服务...) printf 'Остановка и удаление службы Hysteria2 systemd...' ;;
    fa:正在停止并删除\ Hysteria2\ systemd\ 服务...) printf 'در حال توقف و حذف سرویس systemd مربوط به Hysteria2...' ;;
    ru:正在停止并删除\ Hysteria2\ OpenRC\ 服务...) printf 'Остановка и удаление службы Hysteria2 OpenRC...' ;;
    fa:正在停止并删除\ Hysteria2\ OpenRC\ 服务...) printf 'در حال توقف و حذف سرویس OpenRC مربوط به Hysteria2...' ;;
    ru:检测到\ Alpine\ Linux,尝试通过\ apk\ 安装\ Go...) printf 'Обнаружен Alpine Linux, попытка установки Go через apk...' ;;
    fa:检测到\ Alpine\ Linux,尝试通过\ apk\ 安装\ Go...) printf 'سیستم Alpine Linux شناسایی شد، در حال تلاش برای نصب Go از طریق apk...' ;;
    ru:已生成双协议配置,按要求未启动服务。) printf 'Конфигурации обоих протоколов созданы; службы не запущены по запросу.' ;;
    fa:已生成双协议配置,按要求未启动服务。) printf 'پیکربندی هر دو پروتکل ساخته شد؛ طبق درخواست سرویس‌ها اجرا نشدند.' ;;
    ru:检测到\ .env\ 或\ .env.hysteria2\ 已存在,是否覆盖?[y/N]:*) printf 'Найдены существующие .env / .env.hysteria2. Перезаписать? [y/N]: ' ;;
    fa:检测到\ .env\ 或\ .env.hysteria2\ 已存在,是否覆盖?[y/N]:*) printf 'فایل‌های .env یا .env.hysteria2 از قبل وجود دارند. بازنویسی شوند؟ [y/N]: ' ;;
    ru:Hysteria2\ 将默认沿用\ NaiveProxy\ 域名、密码与伪装站点。) printf 'Hysteria2 по умолчанию использует домен, пароль и сайт маскировки NaiveProxy.' ;;
    fa:Hysteria2\ 将默认沿用\ NaiveProxy\ 域名、密码与伪装站点。) printf 'Hysteria2 به‌طور پیش‌فرض دامنه، گذرواژه و سایت پوششی NaiveProxy را استفاده می‌کند.' ;;
    *) printf '%s' "$text" ;;
  esac
}

info() {
  printf '%b%s%b\n' "$C_BLUE" "$(localize_runtime "$1")" "$C_RESET"
}

success() {
  printf '%b%s%b\n' "$C_BGREEN" "$(localize_runtime "$1")" "$C_RESET"
}

warn() {
  printf '%b%s%b\n' "$C_BYELLOW" "$(localize_runtime "$1")" "$C_RESET" >&2
}

error() {
  printf '%b%s%b\n' "$C_RED" "$(localize_runtime "$1")" "$C_RESET" >&2
}

ui_divider() {
  printf '%b────────────────────────────────────────────────────────────%b\n' "$C_GRAY" "$C_RESET"
}

ui_step_progress() {
  local current="$1" total="$2" title="$3"
  local width=20 filled empty pct bar="" i
  pct=$((current * 100 / total))
  filled=$((current * width / total))
  empty=$((width - filled))
  for ((i = 0; i < filled; i++)); do bar="${bar}█"; done
  for ((i = 0; i < empty; i++)); do bar="${bar}░"; done
  printf '\n%b╭─ [%d/%d] %b%s%b %3d%% %b│ %b%s%b\n' \
    "$C_BCYAN" "$current" "$total" \
    "$C_BGREEN" "$bar" "$C_BCYAN" "$pct" \
    "$C_GRAY" "$C_BWHITE" "$title" "$C_RESET"
}

get_service_state() {
  local svc="$1" unit_file="$2"
  if service_is_active "$svc"; then
    printf 'active'
  elif service_is_installed "$svc" "$unit_file"; then
    printf 'inactive'
  else
    printf 'not-installed'
  fi
}

ui_badge_status() {
  case "$1" in
    active)
      printf '%b● %s%b' "$C_BGREEN" "$(msg status_running)" "$C_RESET"
      ;;
    inactive)
      printf '%b○ %s%b' "$C_BYELLOW" "$(msg status_stopped)" "$C_RESET"
      ;;
    *)
      printf '%b· %s%b' "$C_GRAY" "$(msg status_not_installed)" "$C_RESET"
      ;;
  esac
}

get_bbr_state() {
  local cc=""
  if [ -r /proc/sys/net/ipv4/tcp_congestion_control ]; then
    cc="$(cat /proc/sys/net/ipv4/tcp_congestion_control 2>/dev/null || true)"
  elif command -v sysctl >/dev/null 2>&1; then
    cc="$(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null || true)"
  fi
  if [ "$cc" = "bbr" ]; then
    printf 'on'
  else
    printf 'off'
  fi
}

get_installed_caddy_version() {
  if [ -x "$CADDY_BIN" ]; then
    "$CADDY_BIN" version 2>/dev/null | awk '{print $1}' || true
  fi
}

get_installed_hy2_version() {
  if [ -x "$HY2_BIN" ]; then
    "$HY2_BIN" version 2>/dev/null | awk '/^Version:/ {print $2; exit}' || true
  fi
}

get_cert_days_left() {
  local domain="$1" cert="" enddate="" end_ts now_ts
  [ -n "$domain" ] || return 1
  command -v openssl >/dev/null 2>&1 || return 1
  # Avoid sudo prompts when rendering dashboard as non-root.
  if [ -r "$DATA_DIR/caddy/certificates" ]; then
    cert="$(find "$DATA_DIR/caddy/certificates" -path "*/$domain/${domain}.crt" -type f 2>/dev/null | head -n 1 || true)"
  fi
  if [ -z "$cert" ] && [ -r "$DATA_DIR/.local/share/caddy/certificates" ]; then
    cert="$(find "$DATA_DIR/.local/share/caddy/certificates" -path "*/$domain/${domain}.crt" -type f 2>/dev/null | head -n 1 || true)"
  fi
  if [ -z "$cert" ] && [ -r "$HY2_DATA_DIR/acme" ]; then
    cert="$(find "$HY2_DATA_DIR/acme" -name "*.crt" -type f 2>/dev/null | head -n 1 || true)"
  fi
  [ -n "$cert" ] && [ -r "$cert" ] || return 1
  enddate="$(openssl x509 -enddate -noout -in "$cert" 2>/dev/null | sed 's/^notAfter=//' || true)"
  [ -n "$enddate" ] || return 1
  end_ts="$(date -d "$enddate" +%s 2>/dev/null || true)"
  if [ -z "$end_ts" ] && command -v python3 >/dev/null 2>&1; then
    end_ts="$(python3 -c '
import calendar, datetime, sys
s = sys.argv[1].strip()
for fmt in ("%b %d %H:%M:%S %Y %Z", "%Y-%m-%d %H:%M:%S %Z"):
    try:
        dt = datetime.datetime.strptime(s, fmt)
        print(calendar.timegm(dt.timetuple()))
        break
    except ValueError:
        pass
' "$enddate" 2>/dev/null || true)"
  fi
  now_ts="$(date +%s)"
  if [ -n "$end_ts" ]; then
    printf '%s' "$(((end_ts - now_ts) / 86400))"
    return 0
  fi
  return 1
}

render_status_dashboard() {
  local os_name arch bbr_state bbr_badge
  local naive_state hy2_state naive_ver hy2_ver
  local d_domain d_port h_domain h_port h_hop cert_domain cert_days

  os_name="$(uname -s)"
  if [ -r /etc/os-release ]; then
    # shellcheck disable=SC1091
    os_name="$(. /etc/os-release 2>/dev/null && printf '%s' "${PRETTY_NAME:-$(uname -s)}")"
  fi
  arch="$(uname -m)"
  bbr_state="$(get_bbr_state)"
  if [ "$bbr_state" = "on" ]; then
    bbr_badge="${C_BGREEN}● $(msg status_bbr_on)${C_RESET}"
  else
    bbr_badge="${C_BYELLOW}○ $(msg status_bbr_off)${C_RESET}"
  fi

  naive_state="$(get_service_state "$SERVICE_NAME" "$SERVICE_FILE")"
  hy2_state="$(get_service_state "$HY2_SERVICE_NAME" "$HY2_SERVICE_FILE")"
  naive_ver="$(get_installed_caddy_version)"
  hy2_ver="$(get_installed_hy2_version)"

  d_domain=""
  d_port=""
  if [ -f ".env" ]; then
    d_domain="$(load_env_value ".env" DOMAIN 2>/dev/null || true)"
    d_port="$(load_env_value ".env" HTTPS_PORT 2>/dev/null || true)"
  fi
  h_domain=""
  h_port=""
  h_hop=""
  if [ -f ".env.hysteria2" ]; then
    h_domain="$(load_env_value ".env.hysteria2" HY2_DOMAIN 2>/dev/null || true)"
    h_port="$(load_env_value ".env.hysteria2" HY2_PORT 2>/dev/null || true)"
    h_hop="$(load_env_value ".env.hysteria2" HY2_HOP_RANGE 2>/dev/null || true)"
  fi

  printf '%b╭─ %b%s%b ──────────────────────────────────────────────╮%b\n' \
    "$C_CYAN" "$C_BWHITE" "$(msg dashboard_title)" "$C_CYAN" "$C_RESET"
  printf '%b│%b %-12s %b%s (%s)%b  %s\n' \
    "$C_CYAN" "$C_RESET" "$(msg label_system):" "$C_BWHITE" "$os_name" "$arch" "$C_RESET" "$bbr_badge"
  printf '%b│%b %-12s %s' "$C_CYAN" "$C_RESET" "NaiveProxy:" "$(ui_badge_status "$naive_state")"
  if [ -n "$d_domain" ]; then
    printf '  %b%s:%s%b' "$C_BCYAN" "$d_domain" "${d_port:-443}" "$C_RESET"
  fi
  if [ -n "$naive_ver" ]; then
    printf '  %b(%s)%b' "$C_GRAY" "$naive_ver" "$C_RESET"
  else
    printf '  %b(target %s)%b' "$C_GRAY" "$CADDY_VERSION" "$C_RESET"
  fi
  printf '\n'

  printf '%b│%b %-12s %s' "$C_CYAN" "$C_RESET" "Hysteria2:" "$(ui_badge_status "$hy2_state")"
  if [ -n "$h_domain" ]; then
    printf '  %b%s:%s/udp%b' "$C_BCYAN" "$h_domain" "${h_port:-443}" "$C_RESET"
    if [ -n "$h_hop" ]; then
      printf ' %b[hop:%s]%b' "$C_GRAY" "$h_hop" "$C_RESET"
    fi
  fi
  if [ -n "$hy2_ver" ]; then
    printf '  %b(%s)%b' "$C_GRAY" "$hy2_ver" "$C_RESET"
  else
    printf '  %b(target %s)%b' "$C_GRAY" "$HY2_VERSION" "$C_RESET"
  fi
  printf '\n'

  cert_domain="${d_domain:-$h_domain}"
  if cert_days="$(get_cert_days_left "$cert_domain")"; then
    local cert_color="$C_BGREEN"
    if [ "$cert_days" -lt 15 ]; then
      cert_color="$C_BYELLOW"
    fi
    printf '%b│%b %-12s %b%s (%s)%b\n' \
      "$C_CYAN" "$C_RESET" "$(msg label_cert):" "$cert_color" "$cert_domain" "$(msg label_days_left "$cert_days")" "$C_RESET"
  fi
  printf '%b╰────────────────────────────────────────────────────────────╯%b\n' "$C_CYAN" "$C_RESET"
}

big_title() {
  printf '%b' "${C_BOLD}${C_MAGENTA}"
  cat <<'TITLE'
██████╗ ██╗██╗  ██╗███████╗██╗      ██████╗ █████╗ ████████╗
██╔══██╗██║╚██╗██╔╝██╔════╝██║     ██╔════╝██╔══██╗╚══██╔══╝
██████╔╝██║ ╚███╔╝ █████╗  ██║     ██║     ███████║   ██║
██╔═══╝ ██║ ██╔██╗ ██╔══╝  ██║     ██║     ██╔══██║   ██║
██║     ██║██╔╝ ██╗███████╗███████╗╚██████╗██║  ██║   ██║
╚═╝     ╚═╝╚═╝  ╚═╝╚══════╝╚══════╝ ╚═════╝╚═╝  ╚═╝   ╚═╝
TITLE
  printf '%b' "$C_RESET"
}

section_title() {
  local title="$1"
  printf '%b\n' "${C_BOLD}${C_BCYAN}"
  printf '╭────────────────────────────────────────────────────────────╮\n'
  printf '│  %s\n' "$title"
  printf '╰────────────────────────────────────────────────────────────╯\n'
  printf '%b' "$C_RESET"
}

usage() {
  case "$UI_LANG" in
    ru)
      cat <<'USAGE'
Установщик PixelCat (NaiveProxy + Hysteria2)

Использование:
  ./deploy.sh                          показать интерактивное меню
  ./deploy.sh --lang ru                выбрать язык: zh, ru или fa
  ./deploy.sh --install-all            установить / обновить NaiveProxy + Hysteria2
  ./deploy.sh --install                установить / обновить только NaiveProxy
  ./deploy.sh --install-hysteria2      установить / обновить только Hysteria2
  ./deploy.sh --export-config          экспортировать конфиг sing-box, ссылки и QR
  ./deploy.sh --uninstall              удалить NaiveProxy
  ./deploy.sh --uninstall-hysteria2    удалить Hysteria2
  ./deploy.sh --uninstall-all          удалить оба протокола
  ./deploy.sh --bbr                    включить BBR
  ./deploy.sh --ip-quality             проверить качество IP
  ./deploy.sh --unlock-check           проверить стриминговые сервисы
  ./deploy.sh --net-quality            проверить сеть / обратный маршрут

Общие параметры:
      --lang LANG       язык интерфейса: zh, ru, fa
      --purge           удалить локальную конфигурацию вместе с сервисом
  -y, --yes             подтверждать перезапись автоматически
      --skip-start      создать конфигурацию без запуска сервиса
  -h, --help            показать справку

NaiveProxy:
  -d, --domain          домен прокси, обязательно
  -u, --username        имя пользователя, обязательно
  -p, --password        пароль, обязательно
      --decoy-domain    домен сайта-маскировки, обязательно
  -e, --email           email Let's Encrypt, необязательно
      --http-port       HTTP-порт, по умолчанию 80
      --https-port      HTTPS-порт, по умолчанию 443
      --build-from-source  собрать Caddy локально

Hysteria2:
      --hy2-domain      домен Hysteria2
      --hy2-password    пароль клиента; пусто — создать автоматически
      --hy2-port        UDP-порт, по умолчанию 443
      --hy2-hop-range   диапазон смены портов, например 20000-50000; off отключает
      --hy2-hop-iface   сетевой интерфейс для смены портов
      --hy2-up-mbps     лимит исходящей скорости, 0 — без лимита
      --hy2-down-mbps   лимит входящей скорости, 0 — без лимита
      --hy2-masquerade  URL маскировки, по умолчанию https://www.bing.com
USAGE
      ;;
    fa)
      cat <<'USAGE'
نصب‌کننده پیکسل‌کت (NaiveProxy + Hysteria2)

روش استفاده:
  ./deploy.sh                          نمایش منوی تعاملی
  ./deploy.sh --lang fa                انتخاب زبان: zh، ru یا fa
  ./deploy.sh --install-all            نصب / به‌روزرسانی هر دو پروتکل (NaiveProxy + Hysteria2)
  ./deploy.sh --install                نصب / به‌روزرسانی فقط NaiveProxy
  ./deploy.sh --install-hysteria2      نصب / به‌روزرسانی فقط Hysteria2
  ./deploy.sh --export-config          خروجی پیکربندی sing-box، لینک‌ها و QR
  ./deploy.sh --uninstall              حذف NaiveProxy
  ./deploy.sh --uninstall-hysteria2    حذف Hysteria2
  ./deploy.sh --uninstall-all          حذف هر دو پروتکل
  ./deploy.sh --bbr                    فعال‌کردن BBR
  ./deploy.sh --ip-quality             بررسی کیفیت IP
  ./deploy.sh --unlock-check           بررسی سرویس‌های پخش
  ./deploy.sh --net-quality            بررسی شبکه / مسیر بازگشت

گزینه‌های عمومی:
      --lang LANG       زبان رابط: zh، ru، fa
      --purge           حذف پیکربندی محلی همراه سرویس
  -y, --yes             تأیید خودکار بازنویسی
      --skip-start      فقط ساخت پیکربندی، بدون اجرای سرویس
  -h, --help            نمایش راهنما

NaiveProxy:
  -d, --domain          دامنه پراکسی، الزامی
  -u, --username        نام کاربری، الزامی
  -p, --password        گذرواژه، الزامی
      --decoy-domain    دامنه سایت پوششی، الزامی
  -e, --email           ایمیل Let's Encrypt، اختیاری
      --http-port       پورت HTTP، پیش‌فرض 80
      --https-port      پورت HTTPS، پیش‌فرض 443
      --build-from-source  ساخت محلی Caddy

Hysteria2:
      --hy2-domain      دامنه Hysteria2
      --hy2-password    گذرواژه کلاینت؛ خالی یعنی ساخت خودکار
      --hy2-port        پورت UDP، پیش‌فرض 443
      --hy2-hop-range   بازه پرش پورت مانند 20000-50000؛ off برای غیرفعال‌سازی
      --hy2-hop-iface   رابط شبکه پرش پورت
      --hy2-up-mbps     محدودیت آپلود؛ صفر یعنی نامحدود
      --hy2-down-mbps   محدودیت دانلود؛ صفر یعنی نامحدود
      --hy2-masquerade  URL پوششی، پیش‌فرض https://www.bing.com
USAGE
      ;;
    *)
      cat <<'USAGE'
PixelCat 一键脚本(NaiveProxy + Hysteria2)

用法:
  ./deploy.sh                          显示交互菜单
  ./deploy.sh --lang zh                选择界面语言：zh、ru 或 fa
  ./deploy.sh --install-all            一键安装或更新双协议 (NaiveProxy + Hysteria2)
  ./deploy.sh --install                单独安装或更新 PixelCat NaiveProxy
  ./deploy.sh --install-hysteria2      单独安装或更新 PixelCat Hysteria2
  ./deploy.sh --export-config          导出客户端配置、分享链接与终端二维码
  ./deploy.sh --uninstall              卸载 PixelCat NaiveProxy
  ./deploy.sh --uninstall-hysteria2    卸载 PixelCat Hysteria2
  ./deploy.sh --uninstall-all          一键卸载双协议 (NaiveProxy + Hysteria2)
  ./deploy.sh --bbr                    一键开启 BBR
  ./deploy.sh --ip-quality             运行 IP 质量检测
  ./deploy.sh --unlock-check           运行流媒体解锁检测
  ./deploy.sh --net-quality            运行网络质量 / 回程检测
通用选项:
      --lang LANG       界面语言：zh、ru、fa
      --purge           配合 --uninstall* 一起清理本地 .env;Hysteria2 会额外删除自身配置和证书数据
  -y, --yes             自动确认覆盖配置
      --skip-start      只生成配置,不启动服务
  -h, --help            显示帮助

NaiveProxy 选项:
  -d, --domain          代理域名,必填
  -u, --username        代理用户名,必填
  -p, --password        代理密码,必填
      --decoy-domain    伪装网站域名,必填
  -e, --email           Let's Encrypt 证书邮箱,可选
      --http-port       HTTP 端口,默认 80
      --https-port      HTTPS 端口,默认 443
      --build-from-source
                        跳过预编译下载,本地编译 Caddy

Hysteria2 选项:
      --hy2-domain      Hysteria2 域名,留空沿用 NaiveProxy 域名
      --hy2-password    Hysteria2 客户端密码,留空自动生成
      --hy2-port        监听 UDP 端口,默认 443
      --hy2-hop-range   端口跳跃范围,例如 20000-50000;传 "off" 禁用
      --hy2-hop-iface   端口跳跃使用的网卡,默认自动检测默认路由网卡
      --hy2-up-mbps     上行限速 Mbps,默认 0(无限)
      --hy2-down-mbps   下行限速 Mbps,默认 0(无限)
      --hy2-masquerade  伪装目标 URL,默认 https://www.bing.com
USAGE
      ;;
  esac
}

one_time_help() {
  case "$UI_LANG" in
    ru) printf '\n  --one-time-link       Одноразовая ссылка sing-box\n  --link-ttl SECONDS    Срок действия: 30–3600 с (600 по умолчанию)\n' ;;
    fa) printf '\n  --one-time-link       لینک یک‌بارمصرف sing-box\n  --link-ttl SECONDS    اعتبار: ۳۰ تا ۳۶۰۰ ثانیه (پیش‌فرض ۶۰۰)\n' ;;
    *) printf '\n  --one-time-link       生成一次性 sing-box 配置领取链接\n  --link-ttl SECONDS    有效期 30–3600 秒，默认 600 秒\n' ;;
  esac
}

require_option_value() {
  local option="$1"
  local value="${2:-}"
  if [ -z "$value" ]; then
    error "$option 需要一个值。"
    exit 1
  fi
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --one-time-link)
      ACTION="one-time-link"
      shift
      ;;
    --link-ttl)
      require_option_value "$1" "${2:-}"
      LINK_TTL="$2"
      shift 2
      ;;
    --lang)
      require_option_value "$1" "${2:-}"
      if ! UI_LANG="$(normalize_ui_lang "${2:-}")"; then
        error "Unsupported language: ${2:-}. Use zh, ru, or fa."
        exit 1
      fi
      UI_LANG_EXPLICIT="true"
      export PIXELCAT_LANG="$UI_LANG"
      shift 2
      ;;
    --install-all)
      ACTION="install-all"
      shift
      ;;
    --install)
      ACTION="install"
      shift
      ;;
    --uninstall)
      ACTION="uninstall"
      shift
      ;;
    --install-hysteria2)
      ACTION="install-hysteria2"
      shift
      ;;
    --uninstall-hysteria2)
      ACTION="uninstall-hysteria2"
      shift
      ;;
    --uninstall-all)
      ACTION="uninstall-all"
      shift
      ;;
    --export-config)
      ACTION="export-config"
      shift
      ;;
    --purge)
      PURGE="true"
      shift
      ;;
    --bbr)
      ACTION="bbr"
      shift
      ;;
    --ip-quality)
      ACTION="ip-quality"
      shift
      ;;
    --unlock-check)
      ACTION="unlock-check"
      shift
      ;;
    --net-quality)
      ACTION="net-quality"
      shift
      ;;
    --build-from-source)
      BUILD_FROM_SOURCE="true"
      shift
      ;;
    --hy2-domain)
      require_option_value "$1" "${2:-}"
      HY2_DOMAIN="${2:-}"
      shift 2
      ;;
    --hy2-password)
      require_option_value "$1" "${2:-}"
      HY2_PASSWORD="${2:-}"
      HY2_PASSWORD_FROM_ARG="true"
      shift 2
      ;;
    --hy2-port)
      require_option_value "$1" "${2:-}"
      HY2_PORT="${2:-}"
      shift 2
      ;;
    --hy2-hop-range)
      require_option_value "$1" "${2:-}"
      HY2_HOP_RANGE="${2:-}"
      shift 2
      ;;
    --hy2-hop-iface)
      require_option_value "$1" "${2:-}"
      HY2_HOP_IFACE="${2:-}"
      shift 2
      ;;
    --hy2-up-mbps)
      require_option_value "$1" "${2:-}"
      HY2_UP_MBPS="${2:-}"
      shift 2
      ;;
    --hy2-down-mbps)
      require_option_value "$1" "${2:-}"
      HY2_DOWN_MBPS="${2:-}"
      shift 2
      ;;
    --hy2-masquerade)
      require_option_value "$1" "${2:-}"
      HY2_MASQUERADE_URL="${2:-}"
      shift 2
      ;;
    -d|--domain)
      require_option_value "$1" "${2:-}"
      DOMAIN="${2:-}"
      shift 2
      ;;
    -u|--username)
      require_option_value "$1" "${2:-}"
      USERNAME="${2:-}"
      shift 2
      ;;
    -p|--password)
      require_option_value "$1" "${2:-}"
      PASSWORD="${2:-}"
      PASSWORD_FROM_ARG="true"
      shift 2
      ;;
    --decoy-domain)
      require_option_value "$1" "${2:-}"
      DECOY_DOMAIN="${2:-}"
      shift 2
      ;;
    -e|--email)
      require_option_value "$1" "${2:-}"
      EMAIL="${2:-}"
      shift 2
      ;;
    --http-port)
      require_option_value "$1" "${2:-}"
      HTTP_PORT="${2:-80}"
      shift 2
      ;;
    --https-port)
      require_option_value "$1" "${2:-}"
      HTTPS_PORT="${2:-443}"
      shift 2
      ;;
    -y|--yes)
      ASSUME_YES="true"
      shift
      ;;
    --skip-start)
      SKIP_START="true"
      shift
      ;;
    -h|--help)
      usage
      one_time_help
      exit 0
      ;;
    *)
      error "未知选项: $1"
      usage >&2
      exit 1
      ;;
  esac
done

if [ "$PURGE" = "true" ] && [ "$ACTION" != "uninstall" ] && [ "$ACTION" != "uninstall-hysteria2" ] && [ "$ACTION" != "uninstall-all" ]; then
  error "--purge 只能和 --uninstall / --uninstall-hysteria2 / --uninstall-all 一起使用。"
  exit 1
fi

if [ "$ACTION" = "menu" ]; then
  if [ -n "$HY2_DOMAIN" ] || [ -n "$HY2_PASSWORD" ] || [ -n "$HY2_PORT" ] || [ "$HY2_HOP_RANGE" != "__UNSET__" ] || [ -n "$HY2_HOP_IFACE" ] || [ -n "$HY2_UP_MBPS" ] || [ -n "$HY2_DOWN_MBPS" ] || [ -n "$HY2_MASQUERADE_URL" ]; then
    ACTION="install-hysteria2"
  elif [ -n "$DOMAIN" ] || [ -n "$USERNAME" ] || [ -n "$PASSWORD" ] || [ -n "$DECOY_DOMAIN" ] || [ -n "$EMAIL" ] || [ "$SKIP_START" = "true" ]; then
    ACTION="install"
  fi
fi

run_as_root() {
  if [ "$(id -u)" -eq 0 ]; then
    "$@"
  elif command -v sudo >/dev/null 2>&1; then
    sudo "$@"
  else
    error "需要 root 权限,但系统没有 sudo。请使用 root 运行脚本。"
    exit 1
  fi
}

strip_scheme() {
  local value="$1"
  value="${value#http://}"
  value="${value#https://}"
  value="${value%%/*}"
  printf '%s' "$value"
}

is_valid_host() {
  local value="$1"
  [ ${#value} -ge 1 ] && [ ${#value} -le 253 ] || return 1
  if printf '%s' "$value" | grep -Eq '^([A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?\.)+[A-Za-z]{2,63}$'; then
    return 0
  fi
  if printf '%s' "$value" | grep -Eq '^([0-9]{1,3}\.){3}[0-9]{1,3}$'; then
    local o1 o2 o3 o4
    IFS=. read -r o1 o2 o3 o4 <<EOF
$value
EOF
    [ "$o1" -le 255 ] && [ "$o2" -le 255 ] && [ "$o3" -le 255 ] && [ "$o4" -le 255 ]
    return
  fi
  return 1
}

is_valid_username() {
  printf '%s' "$1" | grep -Eq '^[A-Za-z0-9._~-]{1,128}$'
}

is_valid_port() {
  local value="$1"
  printf '%s' "$value" | grep -Eq '^[1-9][0-9]{0,4}$' || return 1
  [ "$value" -ge 1 ] && [ "$value" -le 65535 ]
}

is_valid_email() {
  printf '%s' "$1" | grep -Eq '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$'
}

is_safe_env_value() {
  local value="$1"
  case "$value" in
    *$'\n'*|*$'\r'*|*$'\t'*)
      return 1
      ;;
  esac
  return 0
}

write_env_line() {
  local key="$1"
  local value="$2"
  local escaped
  escaped="$(printf '%s' "$value" | sed 's/\\/\\\\/g; s/"/\\"/g; s/\$/\\$/g; s/`/\\`/g')"
  printf '%s="%s"\n' "$key" "$escaped"
}

load_env_value() {
  local file="$1"
  local key="$2"
  (
    set +u
    # shellcheck disable=SC1090
    . "$file"
    eval "printf '%s' \"\${$key:-}\""
  )
}

load_naive_env_defaults() {
  local key value
  [ -f ".env" ] || return 0

  for key in DOMAIN USERNAME PASSWORD DECOY_DOMAIN EMAIL HTTP_PORT HTTPS_PORT; do
    value="$(load_env_value ".env" "$key")"
    if [ -n "$value" ] && [ -z "$(eval "printf '%s' \"\${$key}\"")" ]; then
      printf -v "$key" '%s' "$value"
    fi
  done
}

load_hy2_env_defaults() {
  local key value
  [ -f ".env.hysteria2" ] || return 0

  for key in HY2_DOMAIN HY2_PASSWORD HY2_PORT HY2_HOP_IFACE HY2_UP_MBPS HY2_DOWN_MBPS HY2_MASQUERADE_URL; do
    value="$(load_env_value ".env.hysteria2" "$key")"
    if [ -n "$value" ] && [ -z "$(eval "printf '%s' \"\${$key}\"")" ]; then
      printf -v "$key" '%s' "$value"
    fi
  done

  if [ "$HY2_HOP_RANGE" = "__UNSET__" ] && grep -Eq '^HY2_HOP_RANGE=' .env.hysteria2; then
    value="$(load_env_value ".env.hysteria2" "HY2_HOP_RANGE")"
    if [ -n "$value" ]; then
      HY2_HOP_RANGE="$value"
    else
      HY2_HOP_RANGE="off"
    fi
  fi
}

url_encode() {
  local input="$1"
  if command -v python3 >/dev/null 2>&1; then
    python3 -c 'import sys, urllib.parse; print(urllib.parse.quote(sys.argv[1], safe=""), end="")' "$input"
  else
    LC_ALL=C awk -v str="$input" '
      BEGIN {
        for (i = 1; i < 256; i++) ord[sprintf("%c", i)] = i
        len = length(str)
        for (i = 1; i <= len; i++) {
          c = substr(str, i, 1)
          if (c ~ /[A-Za-z0-9._~-]/) printf "%s", c
          else printf "%%%02X", ord[c]
        }
      }
    '
  fi
}

build_naive_uri() {
  local enc_user enc_pass port="${HTTPS_PORT:-443}"
  enc_user="$(url_encode "$USERNAME")"
  enc_pass="$(url_encode "$PASSWORD")"
  printf 'naive+https://%s:%s@%s:%s?padding=true#PixelCat-NaiveProxy' \
    "$enc_user" "$enc_pass" "$DOMAIN" "$port"
}

build_hy2_uri() {
  local enc_pass port="${HY2_PORT:-443}" hop="${HY2_HOP_RANGE:-}"
  enc_pass="$(url_encode "$HY2_PASSWORD")"
  if [ "$hop" = "__UNSET__" ] || [ "$hop" = "off" ] || [ "$hop" = "OFF" ]; then
    hop=""
  fi
  if [ -n "$hop" ]; then
    printf 'hysteria2://%s@%s:%s/?sni=%s&mport=%s#PixelCat-Hysteria2' \
      "$enc_pass" "$HY2_DOMAIN" "$port" "$HY2_DOMAIN" "$hop"
  else
    printf 'hysteria2://%s@%s:%s/?sni=%s#PixelCat-Hysteria2' \
      "$enc_pass" "$HY2_DOMAIN" "$port" "$HY2_DOMAIN"
  fi
}

render_qr_code() {
  local uri="$1"
  if command -v qrencode >/dev/null 2>&1; then
    qrencode -t ANSIUTF8 -m 2 "$uri"
  fi
}

json_escape() {
  printf '%s' "$1" | awk '
    BEGIN { ORS = "" }
    {
      n = length($0)
      for (i = 1; i <= n; i++) {
        c = substr($0, i, 1)
        if      (c == "\\") printf "\\\\"
        else if (c == "\"") printf "\\\""
        else if (c == "\b") printf "\\b"
        else if (c == "\f") printf "\\f"
        else if (c == "\n") printf "\\n"
        else if (c == "\r") printf "\\r"
        else if (c == "\t") printf "\\t"
        else                printf "%s", c
      }
    }
  '
}

caddy_escape() {
  printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'
}

caddy_bin_matches_version() {
  local bin="$1" version
  [ -x "$bin" ] || return 1
  version="$("$bin" version 2>/dev/null | awk '{print $1}')" || return 1
  [ "$version" = "$CADDY_VERSION" ]
}

caddy_bin_has_forwardproxy() {
  local bin="$1"
  [ -x "$bin" ] || return 1
  "$bin" list-modules 2>/dev/null | grep -q 'forward_proxy'
}

need_linux() {
  if [ "$(uname -s)" != "Linux" ]; then
    echo "直装模式只支持 Linux。" >&2
    exit 1
  fi
}

detect_init_system() {
  case "${INIT_SYSTEM:-}" in
    systemd|openrc)
      printf '%s' "$INIT_SYSTEM"
      return 0
      ;;
  esac
  if command -v systemctl >/dev/null 2>&1 && [ -d /run/systemd/system ]; then
    printf 'systemd'
    return 0
  fi
  if command -v rc-service >/dev/null 2>&1 && command -v rc-update >/dev/null 2>&1; then
    printf 'openrc'
    return 0
  fi
  if command -v systemctl >/dev/null 2>&1; then
    printf 'systemd'
    return 0
  fi
  return 1
}

is_openrc() {
  [ "$(detect_init_system 2>/dev/null || true)" = "openrc" ]
}

need_init_system() {
  local detected
  detected="$(detect_init_system 2>/dev/null || true)"
  if [ -z "$detected" ]; then
    echo "直装模式需要 systemd 或 OpenRC (Alpine Linux),但当前系统均未检测到。" >&2
    exit 1
  fi
  INIT_SYSTEM="$detected"
}

need_systemd() {
  need_init_system
}

service_file_for() {
  local svc="$1" systemd_file="$2"
  if is_openrc; then
    printf '%s/%s' "$OPENRC_DIR" "$svc"
  else
    printf '%s' "$systemd_file"
  fi
}

service_is_active() {
  local svc="$1"
  if is_openrc; then
    command -v rc-service >/dev/null 2>&1 && rc-service "$svc" status >/dev/null 2>&1
  else
    command -v systemctl >/dev/null 2>&1 && systemctl is-active --quiet "$svc" 2>/dev/null
  fi
}

service_is_installed() {
  local svc="$1" systemd_file="$2"
  if is_openrc; then
    [ -f "$OPENRC_DIR/$svc" ]
  else
    [ -f "$systemd_file" ]
  fi
}

enable_and_restart_service() {
  local svc="$1"
  if is_openrc; then
    run_as_root rc-update add "$svc" default >/dev/null 2>&1 || true
    if service_is_active "$svc"; then
      run_as_root rc-service "$svc" restart
    else
      run_as_root rc-service "$svc" start
    fi
  else
    run_as_root systemctl daemon-reload
    run_as_root systemctl enable "$svc" >/dev/null
    if systemctl is-active --quiet "$svc"; then
      run_as_root systemctl restart "$svc"
    else
      run_as_root systemctl start "$svc"
    fi
  fi
}

restart_service() {
  local svc="$1"
  if is_openrc; then
    run_as_root rc-service "$svc" restart
  else
    run_as_root systemctl restart "$svc"
  fi
}

stop_service() {
  local svc="$1"
  if is_openrc; then
    run_as_root rc-service "$svc" stop >/dev/null 2>&1 || true
  else
    run_as_root systemctl stop "$svc" >/dev/null 2>&1 || true
  fi
}

disable_and_remove_service() {
  local svc="$1" systemd_file="$2"
  if is_openrc; then
    run_as_root rc-service "$svc" stop >/dev/null 2>&1 || true
    run_as_root rc-update del "$svc" default >/dev/null 2>&1 || true
    run_as_root rm -f "$OPENRC_DIR/$svc" "$OPENRC_RUN_DIR/${svc}.pid"
  else
    run_as_root systemctl disable --now "$svc" >/dev/null 2>&1 || true
    run_as_root rm -f "$systemd_file"
  fi
}

service_status_hint() {
  local svc="$1"
  if is_openrc; then
    printf 'rc-service %s status' "$svc"
  else
    printf 'systemctl status %s --no-pager' "$svc"
  fi
}

service_log_hint() {
  local svc="$1"
  if is_openrc; then
    printf 'tail -f %s/%s.log' "$OPENRC_LOG_DIR" "$svc"
  else
    printf 'journalctl -u %s -f' "$svc"
  fi
}

grant_net_bind_cap() {
  local bin_path="$1"
  is_openrc || return 0
  if ! command -v setcap >/dev/null 2>&1 && command -v apk >/dev/null 2>&1; then
    run_as_root apk add --no-cache libcap
  fi
  if ! command -v setcap >/dev/null 2>&1; then
    warn "未找到 setcap (libcap),非 root 服务可能无法绑定 80/443 等特权端口。"
    return 1
  fi
  if ! run_as_root setcap 'cap_net_bind_service=+ep' "$bin_path"; then
    warn "为 $bin_path 设置 cap_net_bind_service 失败,非 root 服务可能无法绑定特权端口。"
    return 1
  fi
}

apply_sysctl_file() {
  local conf="$1"
  if sysctl --help 2>&1 | grep -Fq -- '--system'; then
    run_as_root sysctl --system >/dev/null
  else
    run_as_root sysctl -p "$conf" >/dev/null
  fi
}

prompt_host() {
  local var_name="$1"
  local label="$2"
  local current_value="$3"
  local input value

  if [ -n "$current_value" ]; then
    value="$(strip_scheme "$current_value")"
    if ! is_valid_host "$value"; then
      error "$var_name 无效: $current_value"
      exit 1
    fi
    printf '%s' "$value"
    return
  fi

  if [ "$ASSUME_YES" = "true" ] || [ ! -t 0 ]; then
    error "$var_name 不能为空。请通过参数或 .env 提供。"
    exit 1
  fi

  while true; do
    read -r -p "$(color_prompt "$label: ")" input
    if [ -z "$input" ]; then
      error "$var_name 不能为空。"
      continue
    fi
    value="$(strip_scheme "$input")"
    if ! is_valid_host "$value"; then
      error "无效的域名或 IP,请重新输入。"
      continue
    fi
    printf '%s' "$value"
    return
  done
}

prompt_username() {
  local var_name="$1"
  local label="$2"
  local current_value="$3"
  local input

  if [ -n "$current_value" ]; then
    if ! is_valid_username "$current_value"; then
      error "$var_name 无效:只能使用 1-128 位 A-Z a-z 0-9 . _ ~ -"
      exit 1
    fi
    printf '%s' "$current_value"
    return
  fi

  if [ "$ASSUME_YES" = "true" ] || [ ! -t 0 ]; then
    error "$var_name 不能为空。请通过参数或 .env 提供。"
    exit 1
  fi

  while true; do
    read -r -p "$(color_prompt "$label: ")" input
    if [ -z "$input" ]; then
      error "$var_name 不能为空。"
      continue
    fi
    if ! is_valid_username "$input"; then
      error "用户名无效:只能使用 1-128 位 A-Z a-z 0-9 . _ ~ -,请重新输入。"
      continue
    fi
    printf '%s' "$input"
    return
  done
}

prompt_password() {
  local var_name="$1"
  local label="$2"
  local current_value="$3"
  local input

  if [ -n "$current_value" ]; then
    if ! is_safe_env_value "$current_value"; then
      error "$var_name 不能包含换行符、回车或制表符。"
      exit 1
    fi
    printf '%s' "$current_value"
    return
  fi

  if [ "$ASSUME_YES" = "true" ] || [ ! -t 0 ]; then
    error "$var_name 不能为空。请通过参数或 .env 提供。"
    exit 1
  fi

  while true; do
    read -r -s -p "$(color_prompt "$label: ")" input
    printf '\n' >&2
    if [ -z "$input" ]; then
      error "$var_name 不能为空。"
      continue
    fi
    if ! is_safe_env_value "$input"; then
      error "密码不能包含换行符、回车或制表符,请重新输入。"
      continue
    fi
    printf '%s' "$input"
    return
  done
}

prompt_optional_email() {
  local var_name="$1"
  local label="$2"
  local current_value="$3"
  local input

  if [ -n "$current_value" ]; then
    if ! is_valid_email "$current_value"; then
      error "$var_name 无效: $current_value"
      exit 1
    fi
    printf '%s' "$current_value"
    return
  fi

  if [ "$ASSUME_YES" = "true" ]; then
    printf '%s' ""
    return
  fi

  while true; do
    read -r -p "$(color_prompt "${label}$(msg optional_suffix): ")" input
    if [ -z "$input" ]; then
      printf '%s' ""
      return
    fi
    if ! is_valid_email "$input"; then
      error "邮箱格式无效,请重新输入。"
      continue
    fi
    printf '%s' "$input"
    return
  done
}

prompt_optional_port() {
  local var_name="$1"
  local label="$2"
  local current_value="$3"
  local default_value="$4"
  local input

  if [ -n "$current_value" ]; then
    if ! is_valid_port "$current_value"; then
      error "$var_name 无效: $current_value"
      exit 1
    fi
    printf '%s' "$current_value"
    return
  fi

  if [ "$ASSUME_YES" = "true" ]; then
    printf '%s' "$default_value"
    return
  fi

  while true; do
    read -r -p "$(color_prompt "$label [$default_value]: ")" input
    input="${input:-$default_value}"
    if ! is_valid_port "$input"; then
      error "端口必须是 1-65535 之间的整数,请重新输入。"
      continue
    fi
    printf '%s' "$input"
    return
  done
}

install_base_packages() {
  if [ -f /etc/os-release ]; then
    # shellcheck disable=SC1091
    . /etc/os-release
  else
    error "无法识别 Linux 发行版:缺少 /etc/os-release。"
    exit 1
  fi

  echo
  info "正在安装基础依赖..."

  case "${ID:-} ${ID_LIKE:-}" in
    *ubuntu*|*debian*)
      run_as_root apt-get update
      run_as_root apt-get install -y ca-certificates curl tar gzip
      ;;
    *centos*|*rhel*|*rocky*|*almalinux*|*fedora*)
      if command -v dnf >/dev/null 2>&1; then
        run_as_root dnf install -y ca-certificates curl tar gzip
      elif command -v yum >/dev/null 2>&1; then
        run_as_root yum install -y ca-certificates curl tar gzip
      else
        error "未找到 dnf 或 yum。"
        exit 1
      fi
      ;;
    *alpine*)
      run_as_root apk add --no-cache ca-certificates curl tar gzip shadow libcap openssl
      ;;
    *)
      error "暂不支持自动安装依赖的系统:${PRETTY_NAME:-unknown}"
      error "请先手动安装 ca-certificates curl tar gzip 后重试。"
      exit 1
      ;;
  esac
}

linux_arch() {
  local arch
  arch="$(uname -m)"
  case "$arch" in
    x86_64|amd64)
      printf '%s' "amd64"
      ;;
    aarch64|arm64)
      printf '%s' "arm64"
      ;;
    *)
      error "暂不支持的架构:$arch"
      return 1
      ;;
  esac
}

download_prebuilt_caddy() {
  local arch asset asset_url checksum_url tmp_dir archive checksum_file tmp_bin

  if [ "$BUILD_FROM_SOURCE" = "true" ]; then
    return 1
  fi

  if ! command -v sha256sum >/dev/null 2>&1; then
    warn "缺少 sha256sum,无法校验预编译 PixelCat Caddy,改用本地编译。"
    return 1
  fi

  arch="$(linux_arch)" || return 1
  asset="pixelcat-naiveproxy-caddy-linux-${arch}.tar.gz"
  asset_url="${RELEASE_BASE_URL}/${asset}"
  checksum_url="${asset_url}.sha256"
  tmp_dir="$(mktemp -d)"
  archive="$tmp_dir/$asset"
  checksum_file="$tmp_dir/$asset.sha256"
  tmp_bin="$tmp_dir/pixelcat-naiveproxy-caddy"

  echo
  info "正在下载预编译 PixelCat Caddy:$asset"
  if ! curl -fL "$asset_url" -o "$archive"; then
    warn "预编译 PixelCat Caddy 下载失败,改用本地编译。"
    rm -rf "$tmp_dir"
    return 1
  fi

  if ! curl -fsSL "$checksum_url" -o "$checksum_file"; then
    warn "预编译 PixelCat Caddy 校验和文件下载失败,拒绝使用未经校验的二进制,改用本地编译。"
    rm -rf "$tmp_dir"
    return 1
  fi

  if ! (cd "$tmp_dir" && sha256sum -c "$(basename "$checksum_file")" >/dev/null 2>&1); then
    warn "预编译 PixelCat Caddy 校验和不匹配,改用本地编译。"
    rm -rf "$tmp_dir"
    return 1
  fi

  if ! tar -C "$tmp_dir" -xzf "$archive"; then
    warn "预编译 PixelCat Caddy 解压失败,改用本地编译。"
    rm -rf "$tmp_dir"
    return 1
  fi

  if [ ! -x "$tmp_bin" ]; then
    warn "预编译 PixelCat Caddy 包格式不正确,改用本地编译。"
    rm -rf "$tmp_dir"
    return 1
  fi

  if ! caddy_bin_has_forwardproxy "$tmp_bin"; then
    warn "预编译 PixelCat Caddy 未包含 klzgrad/forwardproxy 模块,改用本地编译。"
    rm -rf "$tmp_dir"
    return 1
  fi

  if ! caddy_bin_matches_version "$tmp_bin"; then
    warn "预编译 PixelCat Caddy 版本与 $CADDY_VERSION 不一致,改用本地编译。"
    rm -rf "$tmp_dir"
    return 1
  fi

  run_as_root install -m 0755 "$tmp_bin" "$CADDY_BIN"
  rm -rf "$tmp_dir"
  success "已安装预编译 PixelCat Caddy:$CADDY_BIN"
  return 0
}

go_version_ok() {
  local go_cmd="$1"
  local version major minor
  version="$("$go_cmd" version 2>/dev/null | awk '{print $3}' | sed 's/^go//; s/[^0-9.].*$//')"
  major="${version%%.*}"
  minor="${version#*.}"
  minor="${minor%%.*}"
  [ -n "$major" ] && [ -n "$minor" ] || return 1
  [ "$major" -gt 1 ] || { [ "$major" -eq 1 ] && [ "$minor" -ge 26 ]; }
}

select_or_install_go() {
  if command -v go >/dev/null 2>&1 && go_version_ok "$(command -v go)"; then
    GO_BIN="$(command -v go)"
    return
  fi

  if [ -x "$GO_ROOT/bin/go" ] && go_version_ok "$GO_ROOT/bin/go"; then
    GO_BIN="$GO_ROOT/bin/go"
    return
  fi

  if [ -f /etc/alpine-release ] && command -v apk >/dev/null 2>&1; then
    echo
    info "检测到 Alpine Linux,尝试通过 apk 安装 Go..."
    run_as_root apk add --no-cache go
    if command -v go >/dev/null 2>&1 && go_version_ok "$(command -v go)"; then
      GO_BIN="$(command -v go)"
      return
    fi
    error "Alpine 软件源中的 Go 版本低于 1.26,且官方 glibc 二进制无法直接在 Alpine musl 上运行。"
    error "请使用预编译的 PixelCat Caddy(默认模式),或在更新的 Alpine 源中安装 Go 1.26+。"
    exit 1
  fi

  local go_arch go_version url tmp_dir tarball extract_dir
  go_arch="$(linux_arch)"

  go_version="$(curl -fsSL 'https://go.dev/VERSION?m=text' | sed -n '1p')"
  if ! printf '%s' "$go_version" | grep -Eq '^go1\.[0-9]+(\.[0-9]+)?$'; then
    error "获取到的 Go 版本号格式异常: $go_version"
    exit 1
  fi

  url="https://go.dev/dl/${go_version}.linux-${go_arch}.tar.gz"
  tmp_dir="$(mktemp -d)"
  tarball="$tmp_dir/go.tar.gz"
  extract_dir="$tmp_dir/extract"

  echo
  info "正在安装 Go:$go_version"
  curl -fL "$url" -o "$tarball"
  run_as_root rm -rf "$GO_ROOT"
  mkdir -p "$extract_dir"
  tar -C "$extract_dir" -xzf "$tarball"
  run_as_root mv "$extract_dir/go" "$GO_ROOT"
  rm -rf "$tmp_dir"

  GO_BIN="$GO_ROOT/bin/go"
  if [ ! -x "$GO_BIN" ]; then
    error "Go 安装失败:$GO_BIN 不存在。"
    exit 1
  fi
}

install_xcaddy() {
  if [ -x "$XCADDY_BIN" ] &&
    [ "$("$XCADDY_BIN" version 2>/dev/null | awk '{print $1}')" = "$XCADDY_VERSION" ]; then
    return
  fi

  echo
  info "正在安装 xcaddy:$XCADDY_VERSION"
  run_as_root env GOBIN=/usr/local/bin "$GO_BIN" install "github.com/caddyserver/xcaddy/cmd/xcaddy@$XCADDY_VERSION"

  if [ ! -x "$XCADDY_BIN" ]; then
    error "xcaddy 安装失败:$XCADDY_BIN 不存在。"
    exit 1
  fi
}

build_caddy() {
  local tmp_bin
  tmp_bin="$(mktemp)"
  rm -f "$tmp_bin"

  echo
  info "正在编译 PixelCat Caddy:$CADDY_VERSION"
  env CGO_ENABLED=0 XCADDY_WHICH_GO="$GO_BIN" "$XCADDY_BIN" build \
    "$CADDY_VERSION" \
    --output "$tmp_bin" \
    --with "github.com/caddyserver/forwardproxy=github.com/klzgrad/forwardproxy@$CADDY_FORWARDPROXY_REF"
  run_as_root install -m 0755 "$tmp_bin" "$CADDY_BIN"
  rm -f "$tmp_bin"
}

ensure_service_user() {
  if getent passwd "$SERVICE_USER" >/dev/null 2>&1; then
    return
  fi

  echo
  info "正在创建系统用户 $SERVICE_USER..."
  if command -v useradd >/dev/null 2>&1; then
    run_as_root useradd \
      --system \
      --no-create-home \
      --home-dir "$DATA_DIR" \
      --shell /usr/sbin/nologin \
      --user-group \
      "$SERVICE_USER"
  elif command -v adduser >/dev/null 2>&1; then
    run_as_root addgroup -S "$SERVICE_GROUP" 2>/dev/null || true
    run_as_root adduser -S -D -H \
      -h "$DATA_DIR" \
      -s /sbin/nologin \
      -G "$SERVICE_GROUP" \
      "$SERVICE_USER"
  else
    error "无法创建系统用户:系统缺少 useradd / adduser。"
    exit 1
  fi
}

caddy_service_exists() {
  if is_openrc; then
    [ -f "$OPENRC_DIR/$SERVICE_NAME" ]
  else
    systemctl list-unit-files "${SERVICE_NAME}.service" >/dev/null 2>&1 || [ -f "$SERVICE_FILE" ]
  fi
}

ensure_caddy_runtime() {
  install_base_packages
  ensure_service_user

  if [ "$BUILD_FROM_SOURCE" != "true" ] && caddy_bin_matches_version "$CADDY_BIN" &&
    caddy_service_exists && caddy_bin_has_forwardproxy "$CADDY_BIN"; then
    info "检测到 PixelCat NaiveProxy 已存在,将复用现有服务和证书目录。"
  else
    if ! download_prebuilt_caddy; then
      select_or_install_go
      install_xcaddy
      build_caddy
    fi
  fi

  write_service
}

start_caddy_service() {
  echo
  if is_openrc; then
    info "正在启动 PixelCat NaiveProxy OpenRC 服务..."
  else
    info "正在启动 PixelCat NaiveProxy systemd 服务..."
  fi
  enable_and_restart_service "$SERVICE_NAME"
}

stop_caddy_service() {
  stop_service "$SERVICE_NAME"
}

caddyfile_mentions_domain() {
  run_as_root test -f "$INSTALL_DIR/Caddyfile" || return 1
  run_as_root grep -Fq "$DOMAIN" "$INSTALL_DIR/Caddyfile"
}

wait_for_hy2_caddy_certificate() {
  local attempts="${1:-12}" delay="${2:-5}" i
  for ((i = 1; i <= attempts; i++)); do
    resolve_hy2_cert_paths
    if [ "$HY2_USE_ACME" = "false" ]; then
      return 0
    fi
    sleep "$delay"
  done
  return 1
}

ensure_caddy_for_certificates() {
  local caddy_domain="$1" masquerade_url="$2" caddy_decoy was_active="false" wrote_helper="false"
  DOMAIN="$caddy_domain"
  HTTP_PORT="${HTTP_PORT:-80}"
  HTTPS_PORT="${HTTPS_PORT:-443}"
  caddy_decoy="$(strip_scheme "$masquerade_url")"
  caddy_decoy="${caddy_decoy:-www.bing.com}"
  DECOY_DOMAIN="${DECOY_DOMAIN:-$caddy_decoy}"

  ensure_caddy_runtime

  resolve_hy2_cert_paths
  if [ "$HY2_USE_ACME" = "false" ]; then
    info "检测到可复用的 Caddy 证书:$HY2_CERT_FILE"
    return 0
  fi

  if service_is_active "$SERVICE_NAME"; then
    was_active="true"
  fi

  if ! run_as_root test -f "$INSTALL_DIR/Caddyfile"; then
    write_caddyfile false
    wrote_helper="true"
  elif ! caddyfile_mentions_domain; then
    warn "现有 Caddyfile 未包含 $HY2_DOMAIN,脚本不会自动覆盖已有 NaiveProxy 配置。"
  fi

  if [ "$SKIP_START" != "true" ]; then
    start_caddy_service
    if wait_for_hy2_caddy_certificate 12 5; then
      info "已从 Caddy 证书目录找到 $HY2_DOMAIN 证书。"
      return 0
    fi

    if [ "$was_active" = "false" ]; then
      stop_caddy_service
      warn "Caddy 未能在等待时间内签出 $HY2_DOMAIN 证书,已停止临时 Caddy 服务,Hysteria2 将尝试自行申请 ACME 证书。"
    else
      error "没有找到 $HY2_DOMAIN 的 Caddy 证书,且 Caddy 服务原本已在运行。"
      error "为避免打断现有服务,脚本不会停止 Caddy 释放 443/tcp。请先确认 Caddy 已签出该域名证书,或手动停用占用 443/tcp 的服务后重试。"
      info "查看日志: $(service_log_hint "$SERVICE_NAME")"
      exit 1
    fi
  elif [ "$wrote_helper" = "true" ]; then
    warn "已生成仅用于证书/伪装站点的 Caddyfile,但 --skip-start 不会启动 Caddy 签证书。"
  fi
}

write_caddyfile() {
  local enable_proxy="${1:-true}" caddy_user caddy_pass tmp https_authority
  caddy_user="$(caddy_escape "$USERNAME")"
  caddy_pass="$(caddy_escape "$PASSWORD")"
  https_authority="$DOMAIN"
  if [ "$HTTPS_PORT" != "443" ]; then
    https_authority="$DOMAIN:$HTTPS_PORT"
  fi

  run_as_root mkdir -p "$INSTALL_DIR" "$DATA_DIR"
  run_as_root chown root:"$SERVICE_GROUP" "$INSTALL_DIR"
  run_as_root chmod 0750 "$INSTALL_DIR"
  run_as_root chown -R "$SERVICE_USER":"$SERVICE_GROUP" "$DATA_DIR"
  run_as_root chmod 0700 "$DATA_DIR"

  tmp="$(mktemp)"
  {
    echo "{"
    echo "	admin off"
    # Replace Host-based automatic redirects; IP requests have no TLS certificate.
    # Certificate automation (including HTTP-01 challenges) remains enabled.
    echo "	auto_https disable_redirects"
    echo "	order forward_proxy before reverse_proxy"
    echo "	http_port $HTTP_PORT"
    echo "	https_port $HTTPS_PORT"
    echo "	servers {"
    echo "		protocols h1 h2"
    echo "	}"
    # Stable Caddy lacks the per-CONNECT timeout override used by newer plugins.
    # Keep quiet Naive tunnels alive instead of the new 1-minute body idle limit.
    echo "	servers :$HTTPS_PORT {"
    echo "		protocols h1 h2"
    echo "		timeouts {"
    echo "			read_body_idle 24h"
    echo "		}"
    echo "	}"
    if [ -n "$EMAIL" ]; then
      echo "	email $EMAIL"
    fi
    echo "}"
    echo
    echo "http://:$HTTP_PORT {"
    echo "	redir https://$https_authority{uri} 308"
    echo "}"
    echo
    echo ":$HTTPS_PORT, $DOMAIN {"
    echo "	tls {"
    echo "		protocols tls1.2 tls1.3"
    echo "	}"
    echo
    echo "	route {"
    if [ "$enable_proxy" = "true" ] && [ -n "$USERNAME" ] && [ -n "$PASSWORD" ]; then
      echo "		forward_proxy {"
      echo "			basic_auth \"$caddy_user\" \"$caddy_pass\""
      echo "			hide_ip"
      echo "			hide_via"
      echo "			probe_resistance"
      echo "		}"
      echo
    fi
    echo "		reverse_proxy https://$DECOY_DOMAIN {"
    echo "			header_up Host $DECOY_DOMAIN"
    echo "			header_up X-Forwarded-Host $DOMAIN"
    echo "			header_up X-Forwarded-Proto https"
    echo "		}"
    echo "	}"
    echo "}"
  } > "$tmp"

  run_as_root cp "$tmp" "$INSTALL_DIR/Caddyfile"
  run_as_root chown root:"$SERVICE_GROUP" "$INSTALL_DIR/Caddyfile"
  run_as_root chmod 0640 "$INSTALL_DIR/Caddyfile"
  rm -f "$tmp"
}

write_service() {
  if is_openrc; then
    local openrc_file="$OPENRC_DIR/$SERVICE_NAME"
    grant_net_bind_cap "$CADDY_BIN"
    cat <<EOF | run_as_root tee "$openrc_file" >/dev/null
#!/sbin/openrc-run
description="PixelCat NaiveProxy"

supervisor="supervise-daemon"
command="$CADDY_BIN"
command_args="run --config $INSTALL_DIR/Caddyfile --adapter caddyfile"
command_user="$SERVICE_USER:$SERVICE_GROUP"
supervise_daemon_args="-e HOME=$DATA_DIR -e XDG_DATA_HOME=$DATA_DIR -e XDG_CONFIG_HOME=$DATA_DIR"
pidfile="$OPENRC_RUN_DIR/${SERVICE_NAME}.pid"
output_log="$OPENRC_LOG_DIR/${SERVICE_NAME}.log"
error_log="$OPENRC_LOG_DIR/${SERVICE_NAME}.log"
respawn_delay=5
respawn_max=0
extra_started_commands="reload"

export HOME="$DATA_DIR"
export XDG_DATA_HOME="$DATA_DIR"
export XDG_CONFIG_HOME="$DATA_DIR"

depend() {
  need net
  after firewall
  }

start_pre() {
  checkpath --directory --owner "$SERVICE_USER:$SERVICE_GROUP" --mode 0700 "$DATA_DIR"
  checkpath --file --owner "$SERVICE_USER:$SERVICE_GROUP" --mode 0640 "\$output_log"
  ulimit -n 1048576 2>/dev/null || true
  }

reload() {
  ebegin "Reloading PixelCat NaiveProxy"
  "$CADDY_BIN" reload --config "$INSTALL_DIR/Caddyfile" --adapter caddyfile --force
  eend \$?
  }
EOF
    run_as_root chmod 0755 "$openrc_file"
    return
  fi

  cat <<EOF | run_as_root tee "$SERVICE_FILE" >/dev/null
[Unit]
Description=PixelCat NaiveProxy
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=$SERVICE_USER
Group=$SERVICE_GROUP
Environment=HOME=$DATA_DIR
Environment=XDG_DATA_HOME=$DATA_DIR
Environment=XDG_CONFIG_HOME=$DATA_DIR
ExecStart=$CADDY_BIN run --config $INSTALL_DIR/Caddyfile --adapter caddyfile
ExecReload=$CADDY_BIN reload --config $INSTALL_DIR/Caddyfile --adapter caddyfile --force
Restart=on-failure
RestartSec=5s
TimeoutStartSec=60
TimeoutStopSec=20
LimitNOFILE=1048576
AmbientCapabilities=CAP_NET_BIND_SERVICE
CapabilityBoundingSet=CAP_NET_BIND_SERVICE
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=true
PrivateTmp=true
ProtectKernelTunables=true
ProtectControlGroups=true
RestrictAddressFamilies=AF_INET AF_INET6 AF_UNIX AF_NETLINK
RestrictNamespaces=true
LockPersonality=true
ReadWritePaths=$DATA_DIR

[Install]
WantedBy=multi-user.target
EOF
}

print_sing_box_config() {
  local json_domain json_username json_password
  json_domain="$(json_escape "$DOMAIN")"
  json_username="$(json_escape "$USERNAME")"
  json_password="$(json_escape "$PASSWORD")"

  cat <<EOF

sing-box 客户端配置:

{
  "log": {
    "level": "info",
    "timestamp": true
  },
  "inbounds": [
    {
      "type": "mixed",
      "tag": "mixed-in",
      "listen": "127.0.0.1",
      "listen_port": 2080
    }
  ],
  "outbounds": [
    {
      "type": "naive",
      "tag": "naive-out",
      "server": "$json_domain",
      "server_port": $HTTPS_PORT,
      "username": "$json_username",
      "password": "$json_password",
      "tls": {
        "enabled": true,
        "server_name": "$json_domain"
      }
    },
    {
      "type": "direct",
      "tag": "direct"
    }
  ],
  "route": {
    "final": "naive-out",
    "auto_detect_interface": true
  }
}

本地 mixed 代理: 127.0.0.1:2080
注意:上面输出包含明文密码,请避免在公开场合显示或截图。
EOF
}

install_stack() {
  need_linux
  need_init_system
  ensure_caddy_runtime
  write_caddyfile true

  if [ "$SKIP_START" = "true" ]; then
    success "已生成配置,按要求未启动服务。"
    if [ "$DUAL_INSTALL_MODE" = "true" ]; then
      return 0
    fi
    exit 0
  fi

  start_caddy_service

  echo
  success "部署完成。"
  info "NaiveProxy 服务状态: $(service_status_hint "$SERVICE_NAME")"
  info "代理地址: https://$USERNAME:******@$DOMAIN"
  if [ "$DUAL_INSTALL_MODE" != "true" ]; then
    print_sing_box_config
  fi
  info "查看日志: $(service_log_hint "$SERVICE_NAME")"
}

uninstall_stack() {
  need_linux
  need_init_system

  if [ "$ASSUME_YES" != "true" ]; then
    if [ "$PURGE" = "true" ]; then
      read -r -p "$(color_prompt "确认移除 NaiveProxy 转发配置,并删除本地 .env?[y/N]: ")" uninstall_confirm
    else
      read -r -p "$(color_prompt "确认移除 NaiveProxy 转发配置?Caddy 服务、配置和证书数据会保留。[y/N]: ")" uninstall_confirm
    fi
    case "$uninstall_confirm" in
      y|Y|yes|YES)
        ;;
      *)
        warn "已取消。"
        exit 0
        ;;
    esac
  fi

  echo
  info "正在移除 NaiveProxy 转发配置..."
  if [ -n "$DOMAIN" ] && [ -n "$DECOY_DOMAIN" ]; then
    write_caddyfile false
    if [ "$SKIP_START" != "true" ]; then
      start_caddy_service
    fi
  fi

  if [ "$PURGE" = "true" ]; then
    if [ -f ".env" ]; then
      rm -f .env
    fi
    if ! service_is_installed "$SERVICE_NAME" "$SERVICE_FILE" &&
      ! service_is_installed "$HY2_SERVICE_NAME" "$HY2_SERVICE_FILE" &&
      getent passwd "$SERVICE_USER" >/dev/null 2>&1; then
      if command -v userdel >/dev/null 2>&1; then
        run_as_root userdel "$SERVICE_USER" >/dev/null 2>&1 || true
      elif command -v deluser >/dev/null 2>&1; then
        run_as_root deluser "$SERVICE_USER" >/dev/null 2>&1 || true
      fi
    fi
    success "已删除 NaiveProxy .env。证书目录会保留,避免影响 Hysteria2。"
  fi

  success "NaiveProxy 卸载完成。"
}

enable_bbr() {
  need_linux

  echo
  info "正在开启 BBR..."
  cat <<'EOF' | run_as_root tee /etc/sysctl.d/99-pixelcat-bbr.conf >/dev/null
net.core.default_qdisc=fq
net.ipv4.tcp_congestion_control=bbr
EOF

  apply_sysctl_file /etc/sysctl.d/99-pixelcat-bbr.conf

  echo "当前拥塞控制算法: $(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null || true)"
  echo "当前队列算法: $(sysctl -n net.core.default_qdisc 2>/dev/null || true)"

  if [ "$(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null || true)" = "bbr" ]; then
    success "BBR 已开启。"
  else
    error "BBR 未成功开启,可能是内核不支持。请检查内核版本。"
    exit 1
  fi
}

# ===== 节点诊断工具 =====

DIAGNOSTIC_DEPS_PREPPED="false"

ensure_curl_available() {
  if ! command -v curl >/dev/null 2>&1; then
    info "未检测到 curl,正在安装基础依赖..."
    install_base_packages
  fi
}

ensure_diagnostic_deps() {
  if [ "$DIAGNOSTIC_DEPS_PREPPED" = "true" ]; then
    return 0
  fi

  need_linux
  ensure_curl_available

  if [ ! -f /etc/os-release ]; then
    echo "无法识别发行版,跳过诊断依赖预装(可能影响检测脚本运行)。" >&2
    DIAGNOSTIC_DEPS_PREPPED="true"
    return 0
  fi

  # shellcheck disable=SC1091
  . /etc/os-release

  local missing=""
  local cmd
  for cmd in jq dig mtr iperf3 bc convert; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
      missing="${missing}${cmd} "
    fi
  done

  if [ -n "$missing" ]; then
    info "正在安装诊断脚本依赖: ${missing}"
    case "${ID:-} ${ID_LIKE:-}" in
      *ubuntu*|*debian*)
        run_as_root apt-get update
        run_as_root apt-get install -y jq dnsutils mtr-tiny iperf3 bc imagemagick
        ;;
      *ol*|*oracle*|*centos*|*rhel*|*rocky*|*almalinux*|*fedora*)
        if command -v dnf >/dev/null 2>&1; then
          run_as_root dnf install -y jq bind-utils mtr iperf3 bc
          run_as_root dnf install -y epel-release 2>/dev/null || true
          run_as_root dnf install -y ImageMagick 2>/dev/null || \
            warn "ImageMagick 未能自动安装,IP 质量报告图片可能不可用。"
        elif command -v yum >/dev/null 2>&1; then
          run_as_root yum install -y jq bind-utils mtr iperf3 bc
          run_as_root yum install -y epel-release 2>/dev/null || true
          run_as_root yum install -y ImageMagick 2>/dev/null || \
            warn "ImageMagick 未能自动安装,IP 质量报告图片可能不可用。"
        else
          warn "未找到 dnf 或 yum,无法预装诊断依赖。"
        fi
        ;;
      *alpine*)
        run_as_root apk add --no-cache jq bind-tools mtr iperf3 bc imagemagick
        ;;
      *)
        warn "暂不支持自动预装诊断依赖的系统: ${PRETTY_NAME:-unknown}"
        warn "请先手动安装 jq dig mtr iperf3 bc imagemagick,然后重试。"
        ;;
    esac
  fi

  if ! command -v nexttrace >/dev/null 2>&1; then
    info "正在安装 nexttrace(回程路由检测依赖)..."
    local nt_script
    if nt_script="$(mktemp -t pixelcat-nt.XXXXXX)"; then
      if curl -fsSL https://nxtrace.org/nt -o "$nt_script" && [ -s "$nt_script" ]; then
        if confirm_remote_script_execution "nexttrace 安装脚本" "https://nxtrace.org/nt" "$nt_script"; then
          bash "$nt_script" || warn "nexttrace 安装脚本返回失败,回程路由检测可能不可用。"
        else
          warn "已跳过 nexttrace 安装,回程路由检测可能不可用。"
        fi
      else
        warn "下载 nexttrace 安装脚本失败,回程路由检测可能不可用。"
      fi
      rm -f "$nt_script"
    else
      warn "无法创建临时文件,跳过 nexttrace 安装。"
    fi
  fi

  DIAGNOSTIC_DEPS_PREPPED="true"
}

confirm_remote_script_execution() {
  local title="$1" fetch_url="$2" script_path="$3" digest=""

  if command -v sha256sum >/dev/null 2>&1; then
    digest="$(sha256sum "$script_path" | awk '{print $1}')"
  fi

  warn "即将执行第三方远程脚本:$title"
  warn "下载地址:$fetch_url"
  if [ -n "$digest" ]; then
    warn "本次下载 SHA256:$digest"
  fi

  if [ "$ASSUME_YES" = "true" ] || [ ! -t 0 ]; then
    return 0
  fi

  local ans
  read -r -p "$(color_prompt "确认执行该远程脚本?[y/N]: ")" ans
  case "$ans" in
    y|Y|yes|YES) ;;
    *) warn "已取消执行远程脚本。"; return 1 ;;
  esac
}

run_remote_diagnostic() {
  local title="$1"
  local source_url="$2"
  local fetch_url="$3"
  shift 3

  need_linux
  ensure_curl_available

  echo
  section_title "$title"
  info "来源: ${source_url}"
  if [ "$(id -u)" -ne 0 ]; then
    warn "提示: 当前非 root 用户,部分子项(如 mtr / 路由探测)可能无法运行,可考虑使用 sudo 重新运行。"
  fi
  echo "----------------------------------------"

  local tmp_script
  if ! tmp_script="$(mktemp -t pixelcat-diag.XXXXXX)"; then
    error "无法创建临时文件,无法继续。"
    return 1
  fi
  trap 'rm -f "$tmp_script"' EXIT

  if ! curl -fsSL "$fetch_url" -o "$tmp_script"; then
    echo "----------------------------------------"
    error "下载远程脚本失败: ${fetch_url}"
    error "请检查网络连通性后重试。"
    rm -f "$tmp_script"
    trap - EXIT
    return 1
  fi

  if [ ! -s "$tmp_script" ]; then
    echo "----------------------------------------"
    error "远程脚本下载结果为空: ${fetch_url}"
    rm -f "$tmp_script"
    trap - EXIT
    return 1
  fi

  if ! confirm_remote_script_execution "$title" "$fetch_url" "$tmp_script"; then
    rm -f "$tmp_script"
    trap - EXIT
    return 1
  fi

  local rc=0
  bash "$tmp_script" "$@" || rc=$?

  rm -f "$tmp_script"
  trap - EXIT

  echo "----------------------------------------"
  if [ "$rc" -ne 0 ]; then
    error "${title} 执行返回码 ${rc},如系网络问题请稍后重试。"
    return "$rc"
  fi
  success "${title} 完成。"
}

run_ip_quality() {
  ensure_diagnostic_deps
  run_remote_diagnostic \
    "IP 质量检测 (xykt/IPQuality)" \
    "https://github.com/xykt/IPQuality" \
    "https://IP.Check.Place" \
    -n -l cn
}

run_unlock_check() {
  run_remote_diagnostic \
    "流媒体解锁检测 (lmc999/RegionRestrictionCheck)" \
    "https://github.com/lmc999/RegionRestrictionCheck" \
    "https://raw.githubusercontent.com/lmc999/RegionRestrictionCheck/main/check.sh" \
    -E zh
}

run_net_quality() {
  ensure_diagnostic_deps
  run_remote_diagnostic \
    "网络质量 / 回程检测 (xykt/NetQuality)" \
    "https://github.com/xykt/NetQuality" \
    "https://Net.Check.Place" \
    -n -l cn
}

# ===== Hysteria2 =====

is_valid_hop_range() {
  local value="$1" start end
  printf '%s' "$value" | grep -Eq '^[1-9][0-9]{0,4}-[1-9][0-9]{0,4}$' || return 1
  start="${value%%-*}"
  end="${value##*-}"
  [ "$start" -ge 1 ] && [ "$start" -le 65535 ] || return 1
  [ "$end" -ge 1 ] && [ "$end" -le 65535 ] || return 1
  [ "$start" -le "$end" ] || return 1
  return 0
}

is_valid_mbps() {
  printf '%s' "$1" | grep -Eq '^(0|[1-9][0-9]{0,4})$'
}

is_valid_url() {
  printf '%s' "$1" | grep -Eq '^https?://[^[:space:]]+$'
}

generate_password() {
  if command -v openssl >/dev/null 2>&1; then
    openssl rand -base64 24 | tr -d '\n' | tr -d '+/=' | cut -c1-32
  else
    head -c 32 /dev/urandom | base64 | tr -d '\n+/=' | cut -c1-32
  fi
}

detect_default_iface() {
  ip route show default 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="dev") {print $(i+1); exit}}'
}

is_valid_iface() {
  printf '%s' "$1" | grep -Eq '^[A-Za-z0-9_.:@-]{1,64}$'
}

prompt_optional_mbps() {
  local var_name="$1" label="$2" current_value="$3" default_value="$4" input

  if [ -n "$current_value" ]; then
    if ! is_valid_mbps "$current_value"; then
      error "$var_name 无效:必须是 0-99999 的整数。"
      exit 1
    fi
    printf '%s' "$current_value"
    return
  fi

  if [ "$ASSUME_YES" = "true" ]; then
    printf '%s' "$default_value"
    return
  fi

  while true; do
    read -r -p "$(color_prompt "$label [$default_value]: ")" input
    input="${input:-$default_value}"
    if ! is_valid_mbps "$input"; then
      error "请输入 0-99999 的整数(0 表示不限速)。"
      continue
    fi
    printf '%s' "$input"
    return
  done
}

prompt_optional_hop_range() {
  local var_name="$1" label="$2" current_value="$3" default_value="$4" input

  if [ "$current_value" != "__UNSET__" ]; then
    if [ -z "$current_value" ] || [ "$current_value" = "off" ] || [ "$current_value" = "OFF" ]; then
      printf '%s' ""
      return
    fi
    if ! is_valid_hop_range "$current_value"; then
      error "$var_name 无效:应为 start-end 格式,例如 20000-50000。"
      exit 1
    fi
    printf '%s' "$current_value"
    return
  fi

  if [ "$ASSUME_YES" = "true" ]; then
    printf '%s' "$default_value"
    return
  fi

  while true; do
    read -r -p "$(color_prompt "$label [$default_value$(msg off_suffix)]: ")" input
    input="${input:-$default_value}"
    if [ "$input" = "off" ] || [ "$input" = "OFF" ]; then
      printf '%s' ""
      return
    fi
    if ! is_valid_hop_range "$input"; then
      error "请输入 start-end 格式,例如 20000-50000。"
      continue
    fi
    printf '%s' "$input"
    return
  done
}

prompt_optional_url() {
  local var_name="$1" label="$2" current_value="$3" default_value="$4" input

  if [ -n "$current_value" ]; then
    if ! is_valid_url "$current_value"; then
      error "$var_name 无效:必须以 http:// 或 https:// 开头。"
      exit 1
    fi
    printf '%s' "$current_value"
    return
  fi

  if [ "$ASSUME_YES" = "true" ]; then
    printf '%s' "$default_value"
    return
  fi

  while true; do
    read -r -p "$(color_prompt "$label [$default_value]: ")" input
    input="${input:-$default_value}"
    if ! is_valid_url "$input"; then
      error "URL 无效,必须以 http:// 或 https:// 开头。"
      continue
    fi
    printf '%s' "$input"
    return
  done
}

install_hop_packages() {
  if [ -z "$HY2_HOP_RANGE" ]; then
    return
  fi
  if command -v nft >/dev/null 2>&1 || command -v iptables >/dev/null 2>&1; then
    return
  fi

  echo
  info "正在安装 nftables..."
  if command -v apt-get >/dev/null 2>&1; then
    run_as_root apt-get install -y nftables
  elif command -v dnf >/dev/null 2>&1; then
    run_as_root dnf install -y nftables
  elif command -v yum >/dev/null 2>&1; then
    run_as_root yum install -y nftables
  elif command -v apk >/dev/null 2>&1; then
    run_as_root apk add --no-cache nftables
  fi

  if ! command -v nft >/dev/null 2>&1 && ! command -v iptables >/dev/null 2>&1; then
    error "未能安装 nftables/iptables,无法启用端口跳跃。"
    return 1
  fi
}

download_hysteria2() {
  local arch asset asset_url hashes_url tmp_dir bin_file hashes_file expected actual

  if ! command -v sha256sum >/dev/null 2>&1; then
    error "缺少 sha256sum,无法校验 Hysteria2 二进制。"
    return 1
  fi

  arch="$(linux_arch)" || return 1
  asset="hysteria-linux-${arch}"
  asset_url="${HY2_RELEASE_BASE_URL}/${asset}"
  hashes_url="${HY2_RELEASE_BASE_URL}/hashes.txt"
  tmp_dir="$(mktemp -d)"
  bin_file="$tmp_dir/hysteria"
  hashes_file="$tmp_dir/hashes.txt"

  echo
  info "正在下载 Hysteria2:$asset"
  if ! curl -fL "$asset_url" -o "$bin_file"; then
    error "Hysteria2 下载失败。"
    rm -rf "$tmp_dir"
    return 1
  fi

  if ! curl -fsSL "$hashes_url" -o "$hashes_file"; then
    error "Hysteria2 hashes.txt 下载失败,拒绝安装未经校验的二进制。"
    rm -rf "$tmp_dir"
    return 1
  fi

  # hashes.txt 行格式:<sha256>  build/<asset>
  expected="$(awk -v t="build/$asset" '$2 == t {print $1; exit}' "$hashes_file")"
  if [ -z "$expected" ]; then
    error "Hysteria2 hashes.txt 中没有 $asset 的校验和。"
    rm -rf "$tmp_dir"
    return 1
  fi

  actual="$(sha256sum "$bin_file" | awk '{print $1}')"
  if [ "$expected" != "$actual" ]; then
    error "Hysteria2 校验和不匹配(expected $expected, got $actual)。"
    rm -rf "$tmp_dir"
    return 1
  fi

  chmod +x "$bin_file"
  run_as_root install -m 0755 "$bin_file" "$HY2_BIN"
  rm -rf "$tmp_dir"
  success "已安装 Hysteria2:$HY2_BIN"
}

HY2_USE_ACME="true"
HY2_CERT_FILE=""
HY2_KEY_FILE=""

resolve_hy2_cert_paths() {
  local cert key
  cert="$(run_as_root find "$DATA_DIR/caddy/certificates" \
    -path "*/$HY2_DOMAIN/${HY2_DOMAIN}.crt" \
    -type f 2>/dev/null | head -n 1 || true)"
  if [ -z "$cert" ]; then
    cert="$(run_as_root find "$DATA_DIR/.local/share/caddy/certificates" \
      -path "*/$HY2_DOMAIN/${HY2_DOMAIN}.crt" \
      -type f 2>/dev/null | head -n 1 || true)"
  fi
  key="${cert%.crt}.key"

  if [ -n "$cert" ] && run_as_root test -f "$key"; then
    HY2_CERT_FILE="$cert"
    HY2_KEY_FILE="$key"
    HY2_USE_ACME="false"
  else
    HY2_CERT_FILE=""
    HY2_KEY_FILE=""
    HY2_USE_ACME="true"
  fi
}

yaml_quote() {
  local value="$1" escaped
  escaped="$(printf '%s' "$value" | sed 's/\\/\\\\/g; s/"/\\"/g')"
  printf '"%s"' "$escaped"
}

write_hy2_config() {
  local tmp
  tmp="$(mktemp)"

  run_as_root mkdir -p "$HY2_INSTALL_DIR" "$HY2_DATA_DIR"
  run_as_root chown root:"$SERVICE_GROUP" "$HY2_INSTALL_DIR"
  run_as_root chmod 0750 "$HY2_INSTALL_DIR"
  run_as_root chown -R "$SERVICE_USER":"$SERVICE_GROUP" "$HY2_DATA_DIR"
  run_as_root chmod 0700 "$HY2_DATA_DIR"

  resolve_hy2_cert_paths

  {
    echo "# PixelCat Hysteria2 server config"
    echo "listen: :$HY2_PORT"
    echo
    if [ "$HY2_USE_ACME" = "true" ]; then
      echo "acme:"
      echo "  domains:"
      echo "    - $(yaml_quote "$HY2_DOMAIN")"
      if [ -n "$EMAIL" ]; then
        echo "  email: $(yaml_quote "$EMAIL")"
      fi
      echo "  ca: letsencrypt"
      echo "  dir: $HY2_DATA_DIR/acme"
    else
      echo "tls:"
      echo "  cert: $(yaml_quote "$HY2_CERT_FILE")"
      echo "  key: $(yaml_quote "$HY2_KEY_FILE")"
    fi
    echo
    echo "auth:"
    echo "  type: password"
    echo "  password: $(yaml_quote "$HY2_PASSWORD")"
    echo
    echo "masquerade:"
    echo "  type: proxy"
    echo "  proxy:"
    echo "    url: $(yaml_quote "$HY2_MASQUERADE_URL")"
    echo "    rewriteHost: true"
    if [ "$HY2_UP_MBPS" != "0" ] || [ "$HY2_DOWN_MBPS" != "0" ]; then
      echo
      echo "bandwidth:"
      if [ "$HY2_UP_MBPS" != "0" ]; then
        echo "  up: $HY2_UP_MBPS mbps"
      fi
      if [ "$HY2_DOWN_MBPS" != "0" ]; then
        echo "  down: $HY2_DOWN_MBPS mbps"
      fi
    fi
  } > "$tmp"

  run_as_root cp "$tmp" "$HY2_INSTALL_DIR/config.yaml"
  run_as_root chown root:"$SERVICE_GROUP" "$HY2_INSTALL_DIR/config.yaml"
  run_as_root chmod 0640 "$HY2_INSTALL_DIR/config.yaml"
  rm -f "$tmp"
}

write_hop_scripts() {
  local iface="$HY2_HOP_IFACE" hop_start hop_end up_script down_script
  hop_start="${HY2_HOP_RANGE%%-*}"
  hop_end="${HY2_HOP_RANGE##*-}"

  up_script="$(mktemp)"
  down_script="$(mktemp)"

  if command -v nft >/dev/null 2>&1; then
    cat > "$up_script" <<EOF
#!/bin/sh
set -e
nft delete table inet pixelcat-hy 2>/dev/null || true
nft -f - <<NFT
table inet pixelcat-hy {
    chain prerouting {
        type nat hook prerouting priority dstnat;
        iifname "$iface" udp dport $hop_start-$hop_end redirect to :$HY2_PORT
    }
}
NFT
EOF
    cat > "$down_script" <<'EOF'
#!/bin/sh
nft delete table inet pixelcat-hy 2>/dev/null || true
EOF
  else
    cat > "$up_script" <<EOF
#!/bin/sh
set -e
iptables -t nat -C PREROUTING -i $iface -p udp --dport $hop_start:$hop_end -j REDIRECT --to-ports $HY2_PORT 2>/dev/null || \\
  iptables -t nat -A PREROUTING -i $iface -p udp --dport $hop_start:$hop_end -j REDIRECT --to-ports $HY2_PORT
EOF
    cat > "$down_script" <<EOF
#!/bin/sh
iptables -t nat -D PREROUTING -i $iface -p udp --dport $hop_start:$hop_end -j REDIRECT --to-ports $HY2_PORT 2>/dev/null || true
EOF
  fi

  run_as_root install -m 0755 "$up_script" "$HY2_INSTALL_DIR/hop-up.sh"
  run_as_root install -m 0755 "$down_script" "$HY2_INSTALL_DIR/hop-down.sh"
  rm -f "$up_script" "$down_script"
}

write_hop_service() {
  if is_openrc; then
    local openrc_file="$OPENRC_DIR/$HY2_HOP_SERVICE_NAME"
    cat <<EOF | run_as_root tee "$openrc_file" >/dev/null
#!/sbin/openrc-run
description="PixelCat Hysteria2 Port Hopping"

depend() {
  need net
  after firewall
  }

start() {
  ebegin "Starting PixelCat Hysteria2 port hopping"
  "$HY2_INSTALL_DIR/hop-up.sh"
  eend \$?
  }

stop() {
  ebegin "Stopping PixelCat Hysteria2 port hopping"
  "$HY2_INSTALL_DIR/hop-down.sh"
  eend \$?
  }
EOF
    run_as_root chmod 0755 "$openrc_file"
    return
  fi

  cat <<EOF | run_as_root tee "$HY2_HOP_SERVICE_FILE" >/dev/null
[Unit]
Description=PixelCat Hysteria2 Port Hopping
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
RemainAfterExit=true
ExecStart=$HY2_INSTALL_DIR/hop-up.sh
ExecStop=$HY2_INSTALL_DIR/hop-down.sh

[Install]
WantedBy=multi-user.target
EOF
}

write_hy2_service() {
  if is_openrc; then
    local openrc_file="$OPENRC_DIR/$HY2_SERVICE_NAME"
    grant_net_bind_cap "$HY2_BIN"
    {
      echo "#!/sbin/openrc-run"
      echo "description=\"PixelCat Hysteria2\""
      echo
      echo "supervisor=\"supervise-daemon\""
      echo "command=\"$HY2_BIN\""
      echo "command_args=\"server --config $HY2_INSTALL_DIR/config.yaml\""
      echo "command_user=\"$SERVICE_USER:$SERVICE_GROUP\""
      echo "directory=\"$HY2_DATA_DIR\""
      echo "pidfile=\"$OPENRC_RUN_DIR/${HY2_SERVICE_NAME}.pid\""
      echo "output_log=\"$OPENRC_LOG_DIR/${HY2_SERVICE_NAME}.log\""
      echo "error_log=\"$OPENRC_LOG_DIR/${HY2_SERVICE_NAME}.log\""
      echo "respawn_delay=5"
      echo "respawn_max=0"
      echo
      echo "depend() {"
      echo "  need net"
      echo "  after firewall"
      if [ -n "$HY2_HOP_RANGE" ]; then
        echo "  need $HY2_HOP_SERVICE_NAME"
      fi
      echo "  }"
      echo
      echo "start_pre() {"
      echo "  checkpath --directory --owner \"$SERVICE_USER:$SERVICE_GROUP\" --mode 0700 \"$HY2_DATA_DIR\""
      echo "  checkpath --file --owner \"$SERVICE_USER:$SERVICE_GROUP\" --mode 0640 \"\$output_log\""
      echo "  ulimit -n 1048576 2>/dev/null || true"
      echo "  }"
    } | run_as_root tee "$openrc_file" >/dev/null
    run_as_root chmod 0755 "$openrc_file"
    return
  fi

  {
    echo "[Unit]"
    echo "Description=PixelCat Hysteria2"
    echo "After=network-online.target"
    echo "Wants=network-online.target"
    if [ -n "$HY2_HOP_RANGE" ]; then
      echo "Requires=$HY2_HOP_SERVICE_NAME.service"
      echo "After=$HY2_HOP_SERVICE_NAME.service"
    fi
    echo
    echo "[Service]"
    echo "Type=simple"
    echo "User=$SERVICE_USER"
    echo "Group=$SERVICE_GROUP"
    echo "WorkingDirectory=$HY2_DATA_DIR"
    echo "ExecStart=$HY2_BIN server --config $HY2_INSTALL_DIR/config.yaml"
    echo "Restart=on-failure"
    echo "RestartSec=5s"
    echo "TimeoutStartSec=60"
    echo "TimeoutStopSec=20"
    echo "LimitNOFILE=1048576"
    echo "AmbientCapabilities=CAP_NET_BIND_SERVICE"
    echo "CapabilityBoundingSet=CAP_NET_BIND_SERVICE"
    echo "NoNewPrivileges=true"
    echo "ProtectSystem=strict"
    echo "ProtectHome=true"
    echo "PrivateTmp=true"
    echo "ProtectKernelTunables=true"
    echo "ProtectControlGroups=true"
    echo "RestrictAddressFamilies=AF_INET AF_INET6 AF_UNIX AF_NETLINK"
    echo "RestrictNamespaces=true"
    echo "LockPersonality=true"
    if [ "$HY2_USE_ACME" = "true" ]; then
      echo "ReadWritePaths=$HY2_DATA_DIR"
    else
      echo "ReadOnlyPaths=$DATA_DIR"
      echo "ReadWritePaths=$HY2_DATA_DIR"
    fi
    echo
    echo "[Install]"
    echo "WantedBy=multi-user.target"
  } | run_as_root tee "$HY2_SERVICE_FILE" >/dev/null
}

apply_hysteria2_sysctl() {
  cat <<'EOF' | run_as_root tee /etc/sysctl.d/99-pixelcat-hysteria2.conf >/dev/null
net.core.rmem_max=16777216
net.core.wmem_max=16777216
EOF
  apply_sysctl_file /etc/sysctl.d/99-pixelcat-hysteria2.conf
}

print_hysteria2_client_config() {
  local json_domain json_password hop_line=""
  json_domain="$(json_escape "$HY2_DOMAIN")"
  json_password="$(json_escape "$HY2_PASSWORD")"

  if [ -n "$HY2_HOP_RANGE" ]; then
    local hop_colon
    hop_colon="${HY2_HOP_RANGE/-/:}"
    hop_line="      \"server_ports\": [\"$hop_colon\"],"
  fi

  cat <<EOF

sing-box 客户端配置(Hysteria2):

{
  "log": {
    "level": "info",
    "timestamp": true
  },
  "inbounds": [
    {
      "type": "mixed",
      "tag": "mixed-in",
      "listen": "127.0.0.1",
      "listen_port": 2080
    }
  ],
  "outbounds": [
    {
      "type": "hysteria2",
      "tag": "hysteria-out",
      "server": "$json_domain",
      "server_port": $HY2_PORT,
EOF

  if [ -n "$hop_line" ]; then
    echo "$hop_line"
  fi

  cat <<EOF
      "password": "$json_password",
      "tls": {
        "enabled": true,
        "server_name": "$json_domain"
      },
      "up_mbps": $HY2_UP_MBPS,
      "down_mbps": $HY2_DOWN_MBPS
    },
    {
      "type": "direct",
      "tag": "direct"
    }
  ],
  "route": {
    "final": "hysteria-out",
    "auto_detect_interface": true
  }
}

注意:上面输出包含明文密码,请避免在公开场合显示或截图。
EOF
}

install_hysteria2() {
  need_linux
  need_init_system
  install_base_packages
  install_hop_packages
  ensure_service_user

  if ! download_hysteria2; then
    error "Hysteria2 安装失败。"
    exit 1
  fi

  write_hy2_config

  if [ -n "$HY2_HOP_RANGE" ]; then
    write_hop_scripts
    write_hop_service
  else
    if service_is_installed "$HY2_HOP_SERVICE_NAME" "$HY2_HOP_SERVICE_FILE"; then
      disable_and_remove_service "$HY2_HOP_SERVICE_NAME" "$HY2_HOP_SERVICE_FILE"
      run_as_root rm -f "$HY2_INSTALL_DIR/hop-up.sh" "$HY2_INSTALL_DIR/hop-down.sh"
    fi
  fi

  write_hy2_service
  apply_hysteria2_sysctl

  if [ "$SKIP_START" = "true" ]; then
    success "已生成 Hysteria2 配置,按要求未启动服务。"
    if [ "$DUAL_INSTALL_MODE" = "true" ]; then
      return 0
    fi
    exit 0
  fi

  echo
  if is_openrc; then
    info "正在启动 Hysteria2 OpenRC 服务..."
  else
    info "正在启动 Hysteria2 systemd 服务..."
  fi
  if [ -n "$HY2_HOP_RANGE" ]; then
    enable_and_restart_service "$HY2_HOP_SERVICE_NAME"
  fi
  enable_and_restart_service "$HY2_SERVICE_NAME"

  echo
  success "Hysteria2 部署完成。"
  info "服务状态: $(service_status_hint "$HY2_SERVICE_NAME")"
  info "查看日志: $(service_log_hint "$HY2_SERVICE_NAME")"
  if [ -n "$HY2_HOP_RANGE" ]; then
    info "端口跳跃: $HY2_HOP_RANGE/udp → :$HY2_PORT/udp(网卡:$HY2_HOP_IFACE)"
  fi
  if [ "$HY2_USE_ACME" = "true" ]; then
    info "证书来源: Hysteria2 自申请 (ACME),数据保存在 $HY2_DATA_DIR/acme"
    warn "提示:Hysteria2 ACME 默认会用 443/tcp 完成 ALPN-01 校验,请确认该端口未被占用。"
  else
    info "证书来源: 复用 Caddy 已签发的 $HY2_DOMAIN 证书"
  fi
  if [ "$DUAL_INSTALL_MODE" != "true" ]; then
    print_hysteria2_client_config
  fi
}

uninstall_hysteria2() {
  need_linux
  need_init_system

  if [ "$ASSUME_YES" != "true" ]; then
    if [ "$PURGE" = "true" ]; then
      read -r -p "$(color_prompt "确认卸载 Hysteria2,并删除配置、证书数据和系统用户?[y/N]: ")" ans
    else
      read -r -p "$(color_prompt "确认卸载 Hysteria2 服务?配置和证书数据会保留。[y/N]: ")" ans
    fi
    case "$ans" in
      y|Y|yes|YES) ;;
      *) warn "已取消。"; exit 0 ;;
    esac
  fi

  echo
  if is_openrc; then
    info "正在停止并删除 Hysteria2 OpenRC 服务..."
  else
    info "正在停止并删除 Hysteria2 systemd 服务..."
  fi
  disable_and_remove_service "$HY2_SERVICE_NAME" "$HY2_SERVICE_FILE"
  disable_and_remove_service "$HY2_HOP_SERVICE_NAME" "$HY2_HOP_SERVICE_FILE"
  if ! is_openrc; then
    run_as_root systemctl daemon-reload
  fi
  run_as_root rm -f "$HY2_BIN"
  run_as_root rm -f /etc/sysctl.d/99-pixelcat-hysteria2.conf

  if [ "$PURGE" = "true" ]; then
    run_as_root rm -rf "$HY2_INSTALL_DIR" "$HY2_DATA_DIR"
    if [ -f ".env.hysteria2" ]; then
      rm -f .env.hysteria2
    fi
    if ! service_is_installed "$SERVICE_NAME" "$SERVICE_FILE" && getent passwd "$SERVICE_USER" >/dev/null 2>&1; then
      if command -v userdel >/dev/null 2>&1; then
        run_as_root userdel "$SERVICE_USER" >/dev/null 2>&1 || true
      elif command -v deluser >/dev/null 2>&1; then
        run_as_root deluser "$SERVICE_USER" >/dev/null 2>&1 || true
      fi
    fi
    success "已删除 Hysteria2 配置、证书和 .env.hysteria2。"
  fi

  success "Hysteria2 卸载完成。"
}

do_install_hysteria2() {
  local fp_domain="" fp_password="" fp_decoy_domain=""
  if [ -f ".env" ]; then
    fp_domain="$(load_env_value ".env" DOMAIN)"
    fp_password="$(load_env_value ".env" PASSWORD)"
    fp_decoy_domain="$(load_env_value ".env" DECOY_DOMAIN)"
  fi

  if [ -z "$DOMAIN" ] && [ -n "$fp_domain" ]; then
    DOMAIN="$fp_domain"
  fi
  if [ -z "$PASSWORD" ] && [ -n "$fp_password" ]; then
    PASSWORD="$fp_password"
  fi
  if [ -z "$DECOY_DOMAIN" ] && [ -n "$fp_decoy_domain" ]; then
    DECOY_DOMAIN="$fp_decoy_domain"
  fi

  if [ -z "$HY2_DOMAIN" ] && [ -n "$DOMAIN" ]; then
    HY2_DOMAIN="$DOMAIN"
  fi
  HY2_DOMAIN="$(prompt_host HY2_DOMAIN "$(msg prompt_hy2_domain)" "$HY2_DOMAIN")"

  if [ -z "$HY2_PASSWORD" ]; then
    if [ -n "$PASSWORD" ]; then
      HY2_PASSWORD="$PASSWORD"
      info "$(msg hy2_reuse_password)"
    else
      local generated keep
      generated="$(generate_password)"
      if [ "$ASSUME_YES" = "true" ] || [ ! -r /dev/tty ]; then
        HY2_PASSWORD="$generated"
        success "已自动生成 Hysteria2 密码:$HY2_PASSWORD"
      else
        read -r -p "$(color_prompt "请输入 Hysteria2 密码 [回车使用随机密码 $generated]: ")" keep
        HY2_PASSWORD="${keep:-$generated}"
      fi
    fi
  else
    HY2_PASSWORD="$(prompt_password HY2_PASSWORD "$(msg prompt_hy2_password)" "$HY2_PASSWORD")"
  fi

  HY2_PORT="$(prompt_optional_port HY2_PORT "$(msg prompt_hy2_port)" "$HY2_PORT" "443")"
  HY2_HOP_RANGE="$(prompt_optional_hop_range HY2_HOP_RANGE "$(msg prompt_hop)" "$HY2_HOP_RANGE" "$HY2_DEFAULT_HOP_RANGE")"

  if [ -n "$HY2_HOP_RANGE" ]; then
    if [ -z "$HY2_HOP_IFACE" ]; then
      HY2_HOP_IFACE="$(detect_default_iface)"
      if [ -z "$HY2_HOP_IFACE" ]; then
        error "无法自动检测默认网卡,请用 --hy2-hop-iface 指定,或输入 off 关闭端口跳跃。"
        exit 1
      fi
      info "默认网卡:$HY2_HOP_IFACE"
    fi
    if ! is_valid_iface "$HY2_HOP_IFACE"; then
      error "HY2_HOP_IFACE 无效:只能使用 1-64 位 A-Z a-z 0-9 _ . : @ -"
      exit 1
    fi
  fi

  HY2_UP_MBPS="$(prompt_optional_mbps HY2_UP_MBPS "$(msg prompt_up)" "$HY2_UP_MBPS" "0")"
  HY2_DOWN_MBPS="$(prompt_optional_mbps HY2_DOWN_MBPS "$(msg prompt_down)" "$HY2_DOWN_MBPS" "0")"
  if [ -z "$HY2_MASQUERADE_URL" ] && [ -n "$DECOY_DOMAIN" ]; then
    HY2_MASQUERADE_URL="https://$DECOY_DOMAIN"
  fi
  HY2_MASQUERADE_URL="$(prompt_optional_url HY2_MASQUERADE_URL "$(msg prompt_masquerade)" "$HY2_MASQUERADE_URL" "$HY2_DEFAULT_MASQUERADE_URL")"

  if [ "$HY2_PASSWORD_FROM_ARG" = "true" ]; then
    warn "警告:通过 --hy2-password 传入密码可能会被 shell 历史或进程列表记录。"
  fi

  for value_name in HY2_DOMAIN HY2_PASSWORD HY2_PORT HY2_HOP_RANGE HY2_HOP_IFACE HY2_UP_MBPS HY2_DOWN_MBPS HY2_MASQUERADE_URL; do
    value="$(eval "printf '%s' \"\${$value_name}\"")"
    if ! is_safe_env_value "$value"; then
      error "$value_name 不能包含换行符、回车或制表符。"
      exit 1
    fi
  done

  if [ -f ".env.hysteria2" ] && [ "$ASSUME_YES" != "true" ]; then
    read -r -p "$(color_prompt ".env.hysteria2 已存在,是否覆盖?[y/N]: ")" overwrite
    case "$overwrite" in
      y|Y|yes|YES) ;;
      *) warn "已取消。"; exit 0 ;;
    esac
  fi

  {
    write_env_line HY2_DOMAIN "$HY2_DOMAIN"
    write_env_line HY2_PASSWORD "$HY2_PASSWORD"
    write_env_line HY2_PORT "$HY2_PORT"
    write_env_line HY2_HOP_RANGE "$HY2_HOP_RANGE"
    write_env_line HY2_HOP_IFACE "$HY2_HOP_IFACE"
    write_env_line HY2_UP_MBPS "$HY2_UP_MBPS"
    write_env_line HY2_DOWN_MBPS "$HY2_DOWN_MBPS"
    write_env_line HY2_MASQUERADE_URL "$HY2_MASQUERADE_URL"
  } > .env.hysteria2

  chmod 600 .env.hysteria2
  echo
success ".env.hysteria2 — $(msg env_written)"

  ensure_caddy_for_certificates "$HY2_DOMAIN" "$HY2_MASQUERADE_URL"
  install_hysteria2
}

show_menu() {
  local choice purge_confirm

  select_ui_language

  while true; do
    printf '\n%b' "$C_CYAN"
    cat <<'MENU'
     ██        ██
    ██████████████
    ██  ██  ██  ██
    ██  ██  ██  ██
    ██          ██
    ██   ●●     ██
    ██  ██████  ██
     ████████████
MENU
    printf '%b\n' "$C_RESET"
    big_title
    printf '%b%s%b  %b│%b  %bPixelCat ICU%b\n' \
      "${C_BOLD}${C_MAGENTA}" "$(msg script_title)" "$C_RESET" \
      "$C_GRAY" "$C_RESET" \
      "${C_BOLD}${C_BGREEN}" "$C_RESET"
    printf '%b%s%b\n' "$C_DIM" "$(msg blog_intro)" "$C_RESET"
    printf '%b%s:%b %s  %b•%b  %bGitHub:%b %s\n' \
      "$C_YELLOW" "$(msg website)" "$C_RESET" "https://pixelcat.icu" \
      "$C_GRAY" "$C_RESET" \
      "$C_YELLOW" "$C_RESET" "https://github.com/PixelCatICU"
    printf '%bYouTube:%b %s  %b•%b  %bX:%b %s\n\n' \
      "$C_YELLOW" "$C_RESET" "https://www.youtube.com/@PixelCatICU" \
      "$C_GRAY" "$C_RESET" \
      "$C_YELLOW" "$C_RESET" "https://x.com/PixelCatICU"

    render_status_dashboard
    printf '\n'

    printf '%b▸ %s%b\n' "${C_BOLD}${C_BCYAN}" "$(msg cat_deploy)" "$C_RESET"
    printf '  %b1)%b %b%s%b %b[%s]%b\n' "$C_BGREEN" "$C_RESET" "$C_BOLD" "$(msg menu_dual_install)" "$C_RESET" "$C_BYELLOW" "$(msg menu_recommended)" "$C_RESET"
    printf '  %b2)%b %s\n' "$C_GREEN" "$C_RESET" "$(msg menu_1)"
    printf '  %b3)%b %s\n\n' "$C_GREEN" "$C_RESET" "$(msg menu_2)"

    printf '%b▸ %s%b\n' "${C_BOLD}${C_BCYAN}" "$(msg cat_export)" "$C_RESET"
    printf '  %b4)%b %s\n' "$C_BGREEN" "$C_RESET" "$(msg menu_export)"
    printf '  %b5)%b %s\n\n' "$C_GREEN" "$C_RESET" "$(msg menu_9)"

    printf '%b▸ %s%b\n' "${C_BOLD}${C_BCYAN}" "$(msg cat_diag)" "$C_RESET"
    printf '  %b6)%b %s\n' "$C_BLUE" "$C_RESET" "$(msg menu_5)"
    printf '  %b7)%b %s %b(xykt/IPQuality)%b\n' "$C_BLUE" "$C_RESET" "$(msg menu_6)" "$C_DIM" "$C_RESET"
    printf '  %b8)%b %s %b(lmc999/RegionRestrictionCheck)%b\n' "$C_BLUE" "$C_RESET" "$(msg menu_7)" "$C_DIM" "$C_RESET"
    printf '  %b9)%b %s %b(xykt/NetQuality)%b\n\n' "$C_BLUE" "$C_RESET" "$(msg menu_8)" "$C_DIM" "$C_RESET"

    printf '%b▸ %s%b\n' "${C_BOLD}${C_RED}" "$(msg cat_maint)" "$C_RESET"
    printf ' %b10)%b %s\n' "$C_RED" "$C_RESET" "$(msg menu_3)"
    printf ' %b11)%b %s\n' "$C_RED" "$C_RESET" "$(msg menu_4)"
    printf ' %b12)%b %s\n\n' "$C_RED" "$C_RESET" "$(msg menu_dual_uninstall)"

    printf '  %b0)%b %s\n\n' "$C_DIM" "$C_RESET" "$(msg menu_0)"
    read -r -p "$(color_prompt "$(msg choose_option)")" choice
    case "$choice" in
      1)
        ACTION="install-all"
        return
        ;;
      2)
        ACTION="install"
        return
        ;;
      3)
        ACTION="install-hysteria2"
        return
        ;;
      4)
        ACTION="export-config"
        return
        ;;
      5)
        ACTION="one-time-link"
        return
        ;;
      6)
        ACTION="bbr"
        return
        ;;
      7)
        ACTION="ip-quality"
        return
        ;;
      8)
        ACTION="unlock-check"
        return
        ;;
      9)
        ACTION="net-quality"
        return
        ;;
      10)
        ACTION="uninstall"
        if [ "$ASSUME_YES" != "true" ]; then
          read -r -p "$(color_prompt "$(msg confirm_purge_naive)")" purge_confirm
          case "$purge_confirm" in
            y|Y|yes|YES)
              PURGE="true"
              ;;
          esac
        fi
        return
        ;;
      11)
        ACTION="uninstall-hysteria2"
        if [ "$ASSUME_YES" != "true" ]; then
          read -r -p "$(color_prompt "$(msg confirm_purge_hy2)")" purge_confirm
          case "$purge_confirm" in
            y|Y|yes|YES)
              PURGE="true"
              ;;
          esac
        fi
        return
        ;;
      12)
        ACTION="uninstall-all"
        if [ "$ASSUME_YES" != "true" ]; then
          read -r -p "$(color_prompt "$(msg confirm_purge_all)")" purge_confirm
          case "$purge_confirm" in
            y|Y|yes|YES)
              PURGE="true"
              ;;
          esac
        fi
        return
        ;;
      0)
        success "$(msg exited)"
        exit 0
        ;;
      *)
        error "$(msg invalid_option)"
        ;;
    esac
  done
}

stop_once_service() {
  if is_openrc; then
    run_as_root start-stop-daemon --stop --quiet --retry=TERM/5/KILL/2 \
      --pidfile "$OPENRC_RUN_DIR/${ONCE_SERVICE_NAME}.pid" >/dev/null 2>&1 || true
    run_as_root rm -f "$OPENRC_RUN_DIR/${ONCE_SERVICE_NAME}.pid"
  else
    run_as_root systemctl stop pixelcat-once.service 2>/dev/null || true
    run_as_root systemctl reset-failed pixelcat-once.service 2>/dev/null || true
  fi
}

start_once_service() {
  local state="$1"
  if is_openrc; then
    run_as_root mkdir -p "$OPENRC_RUN_DIR"
    run_as_root start-stop-daemon --start --background --make-pidfile \
      --pidfile "$OPENRC_RUN_DIR/${ONCE_SERVICE_NAME}.pid" \
      --user "$SERVICE_USER:$SERVICE_GROUP" \
      --exec /usr/bin/env -- python3 /usr/local/bin/pixelcat-one-time-link.py serve "$state"
  else
    run_as_root systemd-run --quiet --collect --unit=pixelcat-once \
      --property="User=$SERVICE_USER" --property="Group=$SERVICE_GROUP" \
      --property="RuntimeMaxSec=$LINK_TTL" --property=NoNewPrivileges=yes \
      --property=ProtectSystem=strict --property=ProtectHome=yes \
      --property="ReadWritePaths=$DATA_DIR" \
      --property="ExecStopPost=/usr/bin/rm -f $state" \
      /usr/bin/env python3 /usr/local/bin/pixelcat-one-time-link.py serve "$state"
  fi
}

is_once_service_active() {
  if is_openrc; then
    local pidfile="$OPENRC_RUN_DIR/${ONCE_SERVICE_NAME}.pid" pid=""
    pid="$(run_as_root cat "$pidfile" 2>/dev/null || true)"
    [ -n "$pid" ] && run_as_root kill -0 "$pid" 2>/dev/null
  else
    run_as_root systemctl is-active --quiet pixelcat-once.service
  fi
}

generate_one_time_link() {
  need_linux
  need_init_system
  local helper state staged backup token key value link_host
  helper="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/one_time_link.py"
  if ! command -v python3 >/dev/null || [ ! -f "$helper" ]; then
    error 'Requires python3 and one_time_link.py from the full PixelCat release.'
    return 1
  fi
  if ! [[ "$LINK_TTL" =~ ^[0-9]{2,4}$ ]] || (( 10#$LINK_TTL < 30 || 10#$LINK_TTL > 3600 )); then
    error '--link-ttl: 30–3600 seconds'
    return 1
  fi
  LINK_TTL=$((10#$LINK_TTL))
  load_naive_env_defaults
  if [ -f .env.hysteria2 ]; then
    for key in HY2_DOMAIN HY2_PASSWORD HY2_PORT HY2_HOP_RANGE HY2_UP_MBPS HY2_DOWN_MBPS; do
      value="$(load_env_value .env.hysteria2 "$key")"
      printf -v "$key" '%s' "$value"
    done
  fi
  link_host="${DOMAIN:-$HY2_DOMAIN}"
  if [ -z "$link_host" ] || ! run_as_root test -f "$INSTALL_DIR/Caddyfile"; then
    error 'Install PixelCat HTTPS first; run this command in the directory containing .env / .env.hysteria2.'
    return 1
  fi
  if ! run_as_root grep -Fq "$link_host" "$INSTALL_DIR/Caddyfile"; then
    error 'Configuration domain does not match the installed Caddyfile.'
    return 1
  fi
  state="$DATA_DIR/one-time-state.json"
  staged="$INSTALL_DIR/Caddyfile.once-new"
  backup="$INSTALL_DIR/Caddyfile.once-backup"
  # Validate before stopping an existing claim or changing the live service.
  run_as_root sh -c 'umask 077; python3 "$1" patch "$2" > "$3"' sh "$helper" "$INSTALL_DIR/Caddyfile" "$staged"
  if ! run_as_root "$CADDY_BIN" validate --config "$staged" --adapter caddyfile >/dev/null; then
    run_as_root rm -f "$staged"
    return 1
  fi
  stop_once_service
  run_as_root python3 -c 'import socket; s=socket.socket(); s.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1); s.bind(("127.0.0.1",18765)); s.close()'
  run_as_root rm -f "$state"
  token="$(
    {
      if [ -n "$DOMAIN" ] && [ -n "$USERNAME" ] && [ -n "$PASSWORD" ] && service_is_installed "$SERVICE_NAME" "$SERVICE_FILE"; then
        HTTPS_PORT="${HTTPS_PORT:-443}" print_sing_box_config
      fi
      if [ -n "$HY2_DOMAIN" ] && [ -n "$HY2_PASSWORD" ] && service_is_installed "$HY2_SERVICE_NAME" "$HY2_SERVICE_FILE"; then
        HY2_PORT="${HY2_PORT:-443}" HY2_UP_MBPS="${HY2_UP_MBPS:-0}" HY2_DOWN_MBPS="${HY2_DOWN_MBPS:-0}" print_hysteria2_client_config
      fi
    } | run_as_root python3 "$helper" prepare "$state" --ttl "$LINK_TTL"
  )"
  run_as_root chown "$SERVICE_USER:$SERVICE_GROUP" "$state"
  run_as_root install -m 0755 "$helper" /usr/local/bin/pixelcat-one-time-link.py
  start_once_service "$state"
  # Wait for binding without requesting (and consuming) the actual link.
  if ! run_as_root python3 -c 'import socket,time
for i in range(30):
 try:
  s=socket.create_connection(("127.0.0.1",18765),.2); s.close(); break
 except OSError: time.sleep(.1)
else: raise SystemExit("One-time service did not start")'; then
    stop_once_service
    run_as_root rm -f "$state"
    return 1
  fi
  if ! is_once_service_active; then
    stop_once_service
    run_as_root rm -f "$state"
    error 'One-time delivery service failed to start.'
    return 1
  fi
  run_as_root cp -p "$INSTALL_DIR/Caddyfile" "$backup"
  run_as_root install -o root -g "$SERVICE_GROUP" -m 0640 "$staged" "$INSTALL_DIR/Caddyfile"
  if ! restart_service "$SERVICE_NAME"; then
    run_as_root cp -p "$backup" "$INSTALL_DIR/Caddyfile"
    restart_service "$SERVICE_NAME" || true
    stop_once_service
    run_as_root rm -f "$state"
    return 1
  fi
  run_as_root rm -f "$staged" "$backup"
  case "$UI_LANG" in
    ru) printf '\nОдноразовая ссылка (%s с). Первый GET расходует ссылку; повторите генерацию при ошибке. Это mixed JSON, не TUN/VPN и не Shadowrocket.\n' "$LINK_TTL" ;;
    fa) printf '\nلینک یک‌بارمصرف (%s ثانیه). اولین GET لینک را مصرف می‌کند؛ در خطا دوباره بسازید. پیکربندی mixed است، نه TUN/VPN یا Shadowrocket.\n' "$LINK_TTL" ;;
    *) printf '\n一次性领取链接（%s 秒有效）：首次 GET 即作废，下载中断需重新生成。\n这是现有 mixed 配置，不是手机 TUN/VPN 配置，也不是小火箭订阅。不要预先打开链接或生成公开二维码。\n' "$LINK_TTL" ;;
  esac
  printf 'https://%s:%s/pixelcat-once/%s\n' "$link_host" "${HTTPS_PORT:-443}" "$token"
}

print_combined_sing_box_config() {
  local json_domain json_username json_password json_hy2_domain json_hy2_password hop_line=""
  local https_port="${HTTPS_PORT:-443}" hy2_port="${HY2_PORT:-443}"
  local hy2_up="${HY2_UP_MBPS:-0}" hy2_down="${HY2_DOWN_MBPS:-0}"
  local hop="${HY2_HOP_RANGE:-}"

  json_domain="$(json_escape "$DOMAIN")"
  json_username="$(json_escape "$USERNAME")"
  json_password="$(json_escape "$PASSWORD")"
  json_hy2_domain="$(json_escape "$HY2_DOMAIN")"
  json_hy2_password="$(json_escape "$HY2_PASSWORD")"

  if [ "$hop" = "__UNSET__" ] || [ "$hop" = "off" ] || [ "$hop" = "OFF" ]; then
    hop=""
  fi
  if [ -n "$hop" ]; then
    hop_line="      \"server_ports\": [\"${hop/-/:}\"],"
  fi

  cat <<EOF

sing-box 客户端配置 (NaiveProxy + Hysteria2 双协议):

{
  "log": {
    "level": "info",
    "timestamp": true
  },
  "inbounds": [
    {
      "type": "mixed",
      "tag": "mixed-in",
      "listen": "127.0.0.1",
      "listen_port": 2080
    }
  ],
  "outbounds": [
    {
      "type": "selector",
      "tag": "proxy",
      "outbounds": [
        "naive-out",
        "hysteria-out"
      ],
      "default": "naive-out"
    },
    {
      "type": "naive",
      "tag": "naive-out",
      "server": "$json_domain",
      "server_port": $https_port,
      "username": "$json_username",
      "password": "$json_password",
      "tls": {
        "enabled": true,
        "server_name": "$json_domain"
      }
    },
    {
      "type": "hysteria2",
      "tag": "hysteria-out",
      "server": "$json_hy2_domain",
      "server_port": $hy2_port,
EOF

  if [ -n "$hop_line" ]; then
    echo "$hop_line"
  fi

  cat <<EOF
      "password": "$json_hy2_password",
      "tls": {
        "enabled": true,
        "server_name": "$json_hy2_domain"
      },
      "up_mbps": $hy2_up,
      "down_mbps": $hy2_down
    },
    {
      "type": "direct",
      "tag": "direct"
    }
  ],
  "route": {
    "final": "proxy",
    "auto_detect_interface": true
  }
}

本地 mixed 代理: 127.0.0.1:2080 (默认使用 naive-out，可在面板切换 hysteria-out)
注意: 上面输出包含明文密码, 请避免在公开场合显示或截图。
EOF
}

export_client_configs() {
  local has_naive="false" has_hy2="false" naive_uri="" hy2_uri="" show_qr="false" ans=""

  load_naive_env_defaults
  load_hy2_env_defaults

  if [ -n "$DOMAIN" ] && [ -n "$USERNAME" ] && [ -n "$PASSWORD" ]; then
    has_naive="true"
    HTTPS_PORT="${HTTPS_PORT:-443}"
    naive_uri="$(build_naive_uri)"
  fi

  if [ -n "$HY2_DOMAIN" ] && [ -n "$HY2_PASSWORD" ]; then
    has_hy2="true"
    HY2_PORT="${HY2_PORT:-443}"
    HY2_UP_MBPS="${HY2_UP_MBPS:-0}"
    HY2_DOWN_MBPS="${HY2_DOWN_MBPS:-0}"
    hy2_uri="$(build_hy2_uri)"
  fi

  if [ "$has_naive" != "true" ] && [ "$has_hy2" != "true" ]; then
    warn "$(msg export_no_config)"
    return 1
  fi

  echo
  section_title "$(msg export_title)"
  render_status_dashboard
  echo
  warn "$(msg export_uris_title)"
  ui_divider
  if [ "$has_naive" = "true" ]; then
    printf '%bNaiveProxy:%b %s\n' "${C_BOLD}${C_BGREEN}" "$C_RESET" "$naive_uri"
  fi
  if [ "$has_hy2" = "true" ]; then
    printf '%bHysteria2 :%b %s\n' "${C_BOLD}${C_BCYAN}" "$C_RESET" "$hy2_uri"
  fi
  ui_divider

  if command -v qrencode >/dev/null 2>&1; then
    if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
      if [ "$ASSUME_YES" = "true" ]; then
        show_qr="true"
      elif [ -t 0 ]; then
        read -r -p "$(color_prompt "$(msg export_qr_prompt)")" ans
        case "$ans" in
          y|Y|yes|YES) show_qr="true" ;;
        esac
      fi
    fi
  elif [ -t 1 ]; then
    info "$(msg export_qr_hint)"
  fi

  if [ "$show_qr" = "true" ]; then
    if [ "$has_naive" = "true" ]; then
      printf '\n%b[NaiveProxy QR]%b\n' "$C_BGREEN" "$C_RESET"
      render_qr_code "$naive_uri"
    fi
    if [ "$has_hy2" = "true" ]; then
      printf '\n%b[Hysteria2 QR]%b\n' "$C_BCYAN" "$C_RESET"
      render_qr_code "$hy2_uri"
    fi
  fi

  echo
  info "$(msg export_saved_hint)"
  if [ "$has_naive" = "true" ] && [ "$has_hy2" = "true" ]; then
    print_combined_sing_box_config
  elif [ "$has_naive" = "true" ]; then
    print_sing_box_config
  else
    print_hysteria2_client_config
  fi
}

do_install_naive() {
  if [ "$ACTION" = "install" ]; then
    load_naive_env_defaults
  fi

  DOMAIN="$(prompt_host DOMAIN "$(msg prompt_domain)" "$DOMAIN")"
  USERNAME="$(prompt_username USERNAME "$(msg prompt_username)" "$USERNAME")"
  PASSWORD="$(prompt_password PASSWORD "$(msg prompt_password)" "$PASSWORD")"
  DECOY_DOMAIN="$(prompt_host DECOY_DOMAIN "$(msg prompt_decoy)" "$DECOY_DOMAIN")"
  EMAIL="$(prompt_optional_email EMAIL "$(msg prompt_email)" "$EMAIL")"
  HTTP_PORT="$(prompt_optional_port HTTP_PORT "$(msg prompt_http)" "$HTTP_PORT" "80")"
  HTTPS_PORT="$(prompt_optional_port HTTPS_PORT "$(msg prompt_https)" "$HTTPS_PORT" "443")"

  if [ "$PASSWORD_FROM_ARG" = "true" ]; then
    warn "警告:通过 --password 传入密码可能会被 shell 历史或进程列表记录。"
    warn "生产环境更推荐运行 ./deploy.sh 后交互式输入密码。"
  fi

  if [ "$DOMAIN" = "$DECOY_DOMAIN" ]; then
    error "代理域名和伪装网站域名不能相同。"
    exit 1
  fi

  for value_name in DOMAIN USERNAME PASSWORD DECOY_DOMAIN EMAIL HTTP_PORT HTTPS_PORT; do
    value="$(eval "printf '%s' \"\${$value_name}\"")"
    if ! is_safe_env_value "$value"; then
      error "$value_name 不能包含换行符、回车或制表符。"
      exit 1
    fi
  done

  if [ -f ".env" ] && [ "$ASSUME_YES" != "true" ]; then
    read -r -p "$(color_prompt ".env 已存在,是否覆盖?[y/N]: ")" overwrite
    case "$overwrite" in
      y|Y|yes|YES)
        ;;
      *)
        warn "已取消。"
        exit 0
        ;;
    esac
  fi

  {
    write_env_line DOMAIN "$DOMAIN"
    write_env_line USERNAME "$USERNAME"
    write_env_line PASSWORD "$PASSWORD"
    write_env_line DECOY_DOMAIN "$DECOY_DOMAIN"
    write_env_line EMAIL "$EMAIL"
    write_env_line HTTP_PORT "$HTTP_PORT"
    write_env_line HTTPS_PORT "$HTTPS_PORT"
  } > .env

  chmod 600 .env

  echo
  success ".env — $(msg env_written)"

  install_stack
}

do_install_all() {
  local value_name value overwrite

  DUAL_INSTALL_MODE="true"
  ui_step_progress 1 5 "$(msg step_1_config)"

  load_naive_env_defaults
  load_hy2_env_defaults

  DOMAIN="$(prompt_host DOMAIN "$(msg prompt_domain)" "$DOMAIN")"
  USERNAME="$(prompt_username USERNAME "$(msg prompt_username)" "$USERNAME")"
  PASSWORD="$(prompt_password PASSWORD "$(msg prompt_password)" "$PASSWORD")"
  DECOY_DOMAIN="$(prompt_host DECOY_DOMAIN "$(msg prompt_decoy)" "$DECOY_DOMAIN")"
  EMAIL="$(prompt_optional_email EMAIL "$(msg prompt_email)" "$EMAIL")"
  HTTP_PORT="$(prompt_optional_port HTTP_PORT "$(msg prompt_http)" "$HTTP_PORT" "80")"
  HTTPS_PORT="$(prompt_optional_port HTTPS_PORT "$(msg prompt_https)" "$HTTPS_PORT" "443")"

  if [ "$PASSWORD_FROM_ARG" = "true" ] || [ "$HY2_PASSWORD_FROM_ARG" = "true" ]; then
    warn "警告:通过 --password 传入密码可能会被 shell 历史或进程列表记录。"
    warn "生产环境更推荐运行 ./deploy.sh 后交互式输入密码。"
  fi

  if [ "$DOMAIN" = "$DECOY_DOMAIN" ]; then
    error "代理域名和伪装网站域名不能相同。"
    exit 1
  fi

  HY2_DOMAIN="${HY2_DOMAIN:-$DOMAIN}"
  HY2_PASSWORD="${HY2_PASSWORD:-$PASSWORD}"
  HY2_MASQUERADE_URL="${HY2_MASQUERADE_URL:-https://$DECOY_DOMAIN}"
  info "Hysteria2 将默认沿用 NaiveProxy 域名、密码与伪装站点。"

  HY2_PORT="$(prompt_optional_port HY2_PORT "$(msg prompt_hy2_port)" "$HY2_PORT" "443")"
  HY2_HOP_RANGE="$(prompt_optional_hop_range HY2_HOP_RANGE "$(msg prompt_hop)" "$HY2_HOP_RANGE" "$HY2_DEFAULT_HOP_RANGE")"

  if [ -n "$HY2_HOP_RANGE" ]; then
    if [ -z "$HY2_HOP_IFACE" ]; then
      HY2_HOP_IFACE="$(detect_default_iface)"
      if [ -z "$HY2_HOP_IFACE" ]; then
        error "无法自动检测默认网卡,请用 --hy2-hop-iface 指定,或输入 off 关闭端口跳跃。"
        exit 1
      fi
      info "默认网卡:$HY2_HOP_IFACE"
    fi
    if ! is_valid_iface "$HY2_HOP_IFACE"; then
      error "HY2_HOP_IFACE 无效:只能使用 1-64 位 A-Z a-z 0-9 _ . : @ -"
      exit 1
    fi
  fi

  HY2_UP_MBPS="$(prompt_optional_mbps HY2_UP_MBPS "$(msg prompt_up)" "$HY2_UP_MBPS" "0")"
  HY2_DOWN_MBPS="$(prompt_optional_mbps HY2_DOWN_MBPS "$(msg prompt_down)" "$HY2_DOWN_MBPS" "0")"

  for value_name in DOMAIN USERNAME PASSWORD DECOY_DOMAIN EMAIL HTTP_PORT HTTPS_PORT \
    HY2_DOMAIN HY2_PASSWORD HY2_PORT HY2_HOP_RANGE HY2_HOP_IFACE HY2_UP_MBPS HY2_DOWN_MBPS HY2_MASQUERADE_URL; do
    value="$(eval "printf '%s' \"\${$value_name}\"")"
    if ! is_safe_env_value "$value"; then
      error "$value_name 不能包含换行符、回车或制表符。"
      exit 1
    fi
  done

  if { [ -f ".env" ] || [ -f ".env.hysteria2" ]; } && [ "$ASSUME_YES" != "true" ]; then
    read -r -p "$(color_prompt "检测到 .env 或 .env.hysteria2 已存在,是否覆盖?[y/N]: ")" overwrite
    case "$overwrite" in
      y|Y|yes|YES) ;;
      *) warn "已取消。"; exit 0 ;;
    esac
  fi

  {
    write_env_line DOMAIN "$DOMAIN"
    write_env_line USERNAME "$USERNAME"
    write_env_line PASSWORD "$PASSWORD"
    write_env_line DECOY_DOMAIN "$DECOY_DOMAIN"
    write_env_line EMAIL "$EMAIL"
    write_env_line HTTP_PORT "$HTTP_PORT"
    write_env_line HTTPS_PORT "$HTTPS_PORT"
  } > .env
  chmod 600 .env
  success ".env — $(msg env_written)"

  {
    write_env_line HY2_DOMAIN "$HY2_DOMAIN"
    write_env_line HY2_PASSWORD "$HY2_PASSWORD"
    write_env_line HY2_PORT "$HY2_PORT"
    write_env_line HY2_HOP_RANGE "$HY2_HOP_RANGE"
    write_env_line HY2_HOP_IFACE "$HY2_HOP_IFACE"
    write_env_line HY2_UP_MBPS "$HY2_UP_MBPS"
    write_env_line HY2_DOWN_MBPS "$HY2_DOWN_MBPS"
    write_env_line HY2_MASQUERADE_URL "$HY2_MASQUERADE_URL"
  } > .env.hysteria2
  chmod 600 .env.hysteria2
  success ".env.hysteria2 — $(msg env_written)"

  ui_step_progress 2 5 "$(msg step_2_naive)"
  install_stack

  ui_step_progress 3 5 "$(msg step_3_cert)"
  ensure_caddy_for_certificates "$HY2_DOMAIN" "$HY2_MASQUERADE_URL"

  ui_step_progress 4 5 "$(msg step_4_hy2)"
  install_hysteria2

  ui_step_progress 5 5 "$(msg step_5_summary)"
  if [ "$SKIP_START" = "true" ]; then
    success "已生成双协议配置,按要求未启动服务。"
  else
    success "$(msg install_all_done)"
  fi
  export_client_configs
  DUAL_INSTALL_MODE="false"
}

do_uninstall_all() {
  local ans prev_yes="$ASSUME_YES"
  need_linux
  need_init_system

  if [ "$ASSUME_YES" != "true" ]; then
    read -r -p "$(color_prompt "$(msg confirm_uninstall_all)")" ans
    case "$ans" in
      y|Y|yes|YES) ;;
      *) warn "已取消。"; exit 0 ;;
    esac
  fi

  ASSUME_YES="true"
  load_naive_env_defaults
  uninstall_stack
  uninstall_hysteria2
  ASSUME_YES="$prev_yes"
  echo
  success "$(msg dual_uninstall_done)"
}

if [ "$ACTION" = "menu" ]; then
  show_menu
fi

if [ "$ACTION" = "export-config" ]; then
  export_client_configs
  exit 0
fi

if [ "$ACTION" = "one-time-link" ]; then
  generate_one_time_link
  exit 0
fi

if [ "$ACTION" = "uninstall" ]; then
  load_naive_env_defaults
  uninstall_stack
  exit 0
fi

if [ "$ACTION" = "uninstall-hysteria2" ]; then
  uninstall_hysteria2
  exit 0
fi

if [ "$ACTION" = "uninstall-all" ]; then
  do_uninstall_all
  exit 0
fi

if [ "$ACTION" = "bbr" ]; then
  enable_bbr
  exit 0
fi

if [ "$ACTION" = "ip-quality" ]; then
  run_ip_quality
  exit 0
fi

if [ "$ACTION" = "unlock-check" ]; then
  run_unlock_check
  exit 0
fi

if [ "$ACTION" = "net-quality" ]; then
  run_net_quality
  exit 0
fi

if [ "$ACTION" = "install-all" ]; then
  do_install_all
  exit 0
fi

if [ "$ACTION" = "install-hysteria2" ]; then
  do_install_hysteria2
  exit 0
fi

do_install_naive
