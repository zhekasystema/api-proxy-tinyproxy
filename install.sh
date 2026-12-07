#!/bin/bash
# Прокси для ботов и серверов, которым из своей страны не открываются нужные API (Telegram, OpenAI, Google и др.).
# Ставит tinyproxy на зарубежный VPS (Debian/Ubuntu): вход только с ваших IP и по паролю, только порты 80/443.
#
# Запуск на зарубежном сервере под root:
#   ALLOW_IP="203.0.113.10" bash install.sh
#   ALLOW_IP="203.0.113.10 198.51.100.7" PROXY_PORT=3128 PROXY_USER=bot PROXY_PASS='длинный-пароль' bash install.sh
#
# ALLOW_IP   — обязательно: IP серверов, которым разрешено ходить через прокси (через пробел).
# PROXY_USER — логин (по умолчанию proxy); PROXY_PASS — пароль (если не задан, сгенерируется и будет показан один раз).
# PROXY_PORT — порт (по умолчанию 3128).
# Откат: bash install.sh rollback  (вернёт прежний конфиг из резервной копии или остановит tinyproxy, если копии нет).
set -euo pipefail

CONF="${TINYPROXY_CONF:-/etc/tinyproxy/tinyproxy.conf}"
PORT="${PROXY_PORT:-3128}"

if [ "${1:-}" = "rollback" ]; then
	last=$(ls -1t "$CONF".bak-* 2>/dev/null | head -1 || true)
	if [ -n "$last" ]; then
		cp -p "$last" "$CONF"; systemctl restart tinyproxy; echo "Восстановлен $last"
	else
		systemctl disable --now tinyproxy || true; echo "Резервной копии нет — tinyproxy остановлен"
	fi
	exit 0
fi

[ "$(id -u)" -eq 0 ] || { echo "Запустите под root"; exit 1; }
[ -n "${ALLOW_IP:-}" ] || { echo "Укажите ALLOW_IP — IP сервера, которому разрешён доступ"; exit 1; }
case "$PORT" in ''|*[!0-9]*) echo "PROXY_PORT должен быть числом"; exit 1;; esac

USER_NAME="${PROXY_USER:-proxy}"
PASS="${PROXY_PASS:-}"
GENERATED=0
if [ -z "$PASS" ]; then
	PASS=$(head -c 32 /dev/urandom | base64 | tr -d '/+=\n' | head -c 24)
	GENERATED=1
fi
case "$USER_NAME$PASS" in *[[:space:]]*|*\"*) echo "Логин и пароль — без пробелов и кавычек"; exit 1;; esac

export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq tinyproxy

if [ -f "$CONF" ]; then cp -p "$CONF" "$CONF.bak-$(date +%Y%m%d-%H%M%S)"; fi

{
	echo "User tinyproxy"
	echo "Group tinyproxy"
	echo "Port $PORT"
	echo "Listen 0.0.0.0"
	echo "Timeout 600"
	echo "MaxClients 100"
	for ip in $ALLOW_IP; do echo "Allow $ip"; done
	echo "BasicAuth $USER_NAME $PASS"
	echo "ConnectPort 443"
	echo "ConnectPort 80"
	echo 'LogFile "/var/log/tinyproxy/tinyproxy.log"'
	echo "LogLevel Warning"
	echo 'PidFile "/run/tinyproxy/tinyproxy.pid"'
	echo "DisableViaHeader Yes"
} > "$CONF"
chown root:tinyproxy "$CONF" 2>/dev/null || true
chmod 640 "$CONF"

# Файрвол: если ufw включён, открываем порт только для разрешённых адресов.
if command -v ufw >/dev/null && ufw status | grep -q "Status: active"; then
	for ip in $ALLOW_IP; do ufw allow from "$ip" to any port "$PORT" proto tcp >/dev/null; done
	echo "ufw: порт $PORT открыт для $ALLOW_IP"
fi

systemctl enable tinyproxy >/dev/null 2>&1 || true
systemctl restart tinyproxy
sleep 2
if ss -ltn | grep -q ":$PORT "; then
	echo "tinyproxy слушает порт $PORT"
else
	echo "tinyproxy не запустился, смотрите: journalctl -u tinyproxy"; exit 1
fi

IP=$(curl -s -4 --max-time 5 https://ifconfig.me 2>/dev/null || hostname -I | awk '{print $1}')
echo
echo "Готово. Адрес прокси: http://$USER_NAME:<пароль>@$IP:$PORT"
if [ "$GENERATED" -eq 1 ]; then echo "Сгенерированный пароль (сохраните, больше не покажется): $PASS"; fi
echo "Проверка с разрешённого сервера:"
echo "  curl -x http://$USER_NAME:<пароль>@$IP:$PORT -I https://api.telegram.org"
