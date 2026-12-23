# АИС риэлторского агентства — ИП Голубина О.Г.

admin / D3jJtYcEYSwlyJHW — админ
golubina / kzQQ8OJyiwQoLL9d — риэлтор
assistant / lUlShho3eQAtBVi4 — помощник
client_ivanov / JYx1JiBf1jc_Ublc — клиент

Веб-приложение для автоматизации работы риэлторского агентства: публичная витрина (о себе, каталог объектов, отзывы, запись на консультацию), личные кабинеты клиентов и сотрудников, CRM (клиенты, обращения, показы, сделки), шаблоны договоров `.docx` и генерация документов.

## Стек

- Python 3.12, FastAPI, Uvicorn
- Jinja2-шаблоны, чистый CSS (без сборщиков фронтенда)
- SQLAlchemy 2 + PostgreSQL 16
- JWT-аутентификация в HttpOnly-cookie (`PyJWT`)
- python-docx для работы с договорами
- Docker / Docker Compose

## Запуск через Docker

1. Создайте `.env` на основе `.env.example` и задайте свои значения:
   - `POSTGRES_PASSWORD` и `DATABASE_URL` (пароль должен совпадать)
   - `SECRET_KEY` — случайная строка, например: `python -c "import secrets; print(secrets.token_urlsafe(48))"`
   - `ADMIN_PASSWORD`, `REALTOR_PASSWORD`, `ASSISTANT_PASSWORD`, `CLIENT_PASSWORD` — начальные пароли создаваемых учётных записей (используются только при первом создании пользователя; если оставить пустыми, пароль будет сгенерирован и выведен в лог)
   - `COOKIE_SECURE=true`, если приложение работает через HTTPS
2. Запустите:

```bash
docker compose up -d --build
```

3. Откройте http://localhost:8000 (порт `8000` привязан только к `127.0.0.1`).
4. Проверка состояния: http://localhost:8000/health

Остановить: `docker compose down` (данные БД хранятся в томе `postgres_data`, загруженные файлы — в `./storage`).

## Учётные записи

При первом запуске автоматически создаются справочники, демо-объекты, отзывы и пользователи:

| Логин | Роль | Пароль |
|---|---|---|
| `admin` | Администратор | `ADMIN_PASSWORD` из `.env` |
| `golubina` | Риэлтор | `REALTOR_PASSWORD` из `.env` |
| `assistant` | Помощник риэлтора | `ASSISTANT_PASSWORD` из `.env` |
| `client_ivanov`, `client_petrova`, `client_sidorov` | Клиент | `CLIENT_PASSWORD` из `.env` |

## Публикация в интернет (временная HTTPS-ссылка)

Приложение слушает только `127.0.0.1:8000`, поэтому для доступа из интернета нужен туннель.

### Вариант 1: Cloudflare Tunnel

```powershell
winget install --id Cloudflare.cloudflared -e
cloudflared tunnel --url http://localhost:8000
```

Команда выведет адрес вида `https://<случайное-имя>.trycloudflare.com`.
Если в системе включён VPN с перехватом DNS или сеть блокирует порт 7844, туннель Cloudflare может не подключиться.

### Вариант 2: Tunnelmole (если Cloudflare недоступен)

```powershell
npx -y tunnelmole 8000
```

Команда выведет адрес вида `https://<имя>.tunnelmole.net` (поддерживается HTTPS, cookie с `Secure` работают).

В обоих случаях ссылка действует, пока запущены Docker и процесс туннеля; после перезапуска туннеля адрес меняется, а компьютер должен оставаться включённым.
