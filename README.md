<div align="center">

# API Proxy (tinyproxy)

**Свой прокси для ботов и серверов, которым не открываются нужные API: Telegram, OpenAI, Google и другие. Одна команда на зарубежном VPS.**<br>
**Your own proxy for bots and servers that can't reach the APIs they need (Telegram, OpenAI, Google…). One command on a VPS abroad.**

![Debian / Ubuntu](https://img.shields.io/badge/Debian%20%2F%20Ubuntu-supported-a81d33?logo=debian)
![tinyproxy](https://img.shields.io/badge/tinyproxy-HTTP%20CONNECT-blue)
![Bash](https://img.shields.io/badge/Bash-script-4eaa25?logo=gnubash)
![License: MIT](https://img.shields.io/badge/license-MIT-lightgrey)

[Русский](#русский) · [English](#english)

</div>

---

## Русский

Типичная ситуация: бот или n8n стоит на сервере в России, а `api.telegram.org`, `api.openai.com` или другой нужный API оттуда не открывается. Поднимать VPN на весь сервер не нужно: достаточно HTTP-прокси на недорогом зарубежном VPS, через который пойдут только запросы к API.

Это не VPN для людей, а узкий прокси для своих серверов.

### Что делает скрипт

- Ставит `tinyproxy` на Debian или Ubuntu.
- Пускает **только с указанных IP** и **только по логину и паролю**. Чужие адреса получают отказ, даже если знают пароль.
- Разрешает подключения только к портам 443 и 80: через прокси нельзя ходить на почтовые и прочие порты.
- Если включён `ufw`, открывает порт прокси только для ваших адресов.
- Делает резервную копию прежнего конфига, есть откат одной командой.
- Не добавляет заголовок `Via`, не трогает остальные службы сервера.

### Установка

На зарубежном VPS под root:

```bash
curl -fsSLO https://raw.githubusercontent.com/zhekasystema/api-proxy-tinyproxy/main/install.sh
ALLOW_IP="203.0.113.10" bash install.sh
```

`ALLOW_IP` — внешний IP сервера, где работает бот (несколько — через пробел). Пароль сгенерируется и будет показан один раз. Свои логин, пароль и порт:

```bash
ALLOW_IP="203.0.113.10 198.51.100.7" PROXY_USER=bot PROXY_PASS='длинный-случайный-пароль' PROXY_PORT=3128 bash install.sh
```

Проверка с сервера бота (ожидается ответ `302`):

```bash
curl -x http://bot:ПАРОЛЬ@IP_ПРОКСИ:3128 -I https://api.telegram.org
```

Откат: `bash install.sh rollback`.

### Как подключить

**Переменные окружения** (curl, Python requests, многие SDK понимают их сами):
```bash
export HTTPS_PROXY=http://bot:ПАРОЛЬ@IP_ПРОКСИ:3128
```

**Python, requests:**
```python
proxies = {"https": "http://bot:ПАРОЛЬ@IP_ПРОКСИ:3128"}
requests.get("https://api.telegram.org/bot<TOKEN>/getMe", proxies=proxies, timeout=30)
```

**aiogram 3:**
```python
from aiogram.client.session.aiohttp import AiohttpSession
session = AiohttpSession(proxy="http://bot:ПАРОЛЬ@IP_ПРОКСИ:3128")
bot = Bot(token=TOKEN, session=session)
```

**OpenAI Python SDK:**
```python
import httpx
from openai import OpenAI
client = OpenAI(http_client=httpx.Client(proxy="http://bot:ПАРОЛЬ@IP_ПРОКСИ:3128"))
```

**Node.js (undici / fetch):**
```js
import { ProxyAgent, setGlobalDispatcher } from "undici";
setGlobalDispatcher(new ProxyAgent("http://bot:ПАРОЛЬ@IP_ПРОКСИ:3128"));
```

**n8n:** в Docker задайте контейнеру `HTTPS_PROXY` и `HTTP_PROXY`. Чтобы внутренние адреса не шли через прокси, добавьте `NO_PROXY=localhost,127.0.0.1`. Узел HTTP Request умеет и собственный прокси в настройках узла.

### Безопасность

- Пароль в tinyproxy передаётся в Basic Auth. Сам трафик к API идёт внутри HTTPS (CONNECT), но логин и пароль прокси ходят открыто. Поэтому доступ ограничен по IP: без вашего адреса пароль бесполезен.
- Используйте длинный случайный пароль и не публикуйте адрес прокси.
- Конфиг `/etc/tinyproxy/tinyproxy.conf` с паролем доступен только root и tinyproxy.
- Журнал: `/var/log/tinyproxy/tinyproxy.log` (только предупреждения и ошибки).

### Лицензия

[MIT](LICENSE) © 2026 Evgeny Fed

---

## English

A common case: a bot or n8n runs on a server in a country where `api.telegram.org`, `api.openai.com` or another API is blocked. You don't need a full VPN on that server, just an HTTP proxy on a cheap VPS abroad that only your servers can use.

### What the script does

- Installs `tinyproxy` on Debian/Ubuntu.
- Accepts connections **only from the listed IPs** and **only with a login and password**.
- Allows CONNECT only to ports 443 and 80.
- If `ufw` is active, opens the proxy port only for your IPs.
- Backs up the previous config; `bash install.sh rollback` restores it.

### Installation

On the VPS abroad, as root:

```bash
curl -fsSLO https://raw.githubusercontent.com/zhekasystema/api-proxy-tinyproxy/main/install.sh
ALLOW_IP="203.0.113.10" bash install.sh
```

`ALLOW_IP` is the public IP of your bot's server (space-separated for several). A password is generated and shown once; set your own with `PROXY_USER`, `PROXY_PASS`, `PROXY_PORT`. Test from the bot's server: `curl -x http://user:PASS@PROXY_IP:3128 -I https://api.telegram.org` (expect `302`).

Then point your client at `http://user:PASS@PROXY_IP:3128`: `HTTPS_PROXY` env var, `proxies=` in requests, `AiohttpSession(proxy=…)` in aiogram, `httpx.Client(proxy=…)` for the OpenAI SDK, `ProxyAgent` in Node.js, or `HTTPS_PROXY` for an n8n container.

Proxy credentials travel in Basic Auth (API traffic itself stays inside HTTPS), which is why access is also restricted by IP. Script messages are in Russian.

### License

[MIT](LICENSE) © 2026 Evgeny Fed
