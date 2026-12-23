"""Серверная валидация пользовательских данных (регистрация и не только)."""

from __future__ import annotations

import re
from typing import Any, Dict, List, Optional, Tuple

LOGIN_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9_.-]{2,49}$")
EMAIL_RE = re.compile(r"^[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+$")
NAME_RE = re.compile(r"^[А-Яа-яЁёA-Za-z][А-Яа-яЁёA-Za-z .'\-]*$")
INN_RE = re.compile(r"^(?:\d{10}|\d{12})$")
PHONE_ALLOWED_RE = re.compile(r"^[\d\s()+\-.]+$")


def validate_full_name(raw: str) -> Tuple[Optional[str], Optional[str]]:
    value = " ".join((raw or "").split())
    if not value:
        return None, "Укажите ФИО."
    if len(value) < 2:
        return None, "ФИО слишком короткое."
    if len(value) > 150:
        return None, "ФИО не должно превышать 150 символов."
    if not NAME_RE.fullmatch(value):
        return None, "ФИО может содержать только буквы, пробелы, дефис, точку и апостроф."
    words = re.findall(r"[А-Яа-яЁёA-Za-z]+", value)
    if len(words) < 2:
        return None, "Укажите фамилию и имя (минимум два слова)."
    return value, None


def validate_login(raw: str) -> Tuple[Optional[str], Optional[str]]:
    value = (raw or "").strip()
    if not value:
        return None, "Укажите логин."
    if not LOGIN_RE.fullmatch(value):
        return None, (
            "Логин: от 3 до 50 символов, только латинские буквы, цифры и знаки _ . -; "
            "начинаться должен с буквы или цифры."
        )
    return value.lower(), None


def validate_email(raw: str) -> Tuple[Optional[str], Optional[str]]:
    value = (raw or "").strip().lower()
    if not value:
        return None, "Укажите email."
    if len(value) > 100:
        return None, "Email не должен превышать 100 символов."
    if (
        not EMAIL_RE.fullmatch(value)
        or ".." in value
        or value.startswith(".")
        or "@." in value
    ):
        return None, "Некорректный email. Пример: client@example.ru."
    return value, None


def validate_phone(raw: str) -> Tuple[Optional[str], Optional[str]]:
    value = (raw or "").strip()
    if not value:
        return None, "Укажите телефон."
    if len(value) > 30:
        return None, "Слишком длинный номер телефона."
    if not PHONE_ALLOWED_RE.fullmatch(value):
        return None, "Телефон может содержать только цифры, пробелы, скобки, дефис и знак +."

    digits = re.sub(r"\D", "", value)
    if len(digits) == 11 and digits[0] == "8":
        digits = "7" + digits[1:]
    elif len(digits) == 10:
        digits = "7" + digits

    if len(digits) != 11 or digits[0] != "7" or digits[1] == "0":
        return None, "Некорректный формат телефона. Пример: +7 (900) 123-45-67."

    formatted = f"+7 ({digits[1:4]}) {digits[4:7]}-{digits[7:9]}-{digits[9:11]}"
    return formatted, None


def validate_inn(raw: str) -> Tuple[Optional[str], Optional[str]]:
    value = (raw or "").strip()
    if not value:
        return None, None
    if not INN_RE.fullmatch(value):
        return None, "ИНН должен состоять из 10 или 12 цифр."
    return value, None


def validate_password(
    password: str,
    password_confirm: str,
    login: str = "",
) -> List[str]:
    errors: List[str] = []
    if not password:
        return ["Укажите пароль."]
    if password != password_confirm:
        errors.append("Пароли не совпадают.")
    if len(password) < 8 or len(password) > 128:
        errors.append("Пароль должен быть от 8 до 128 символов.")
    if not (
        any(ch.islower() for ch in password)
        and any(ch.isupper() for ch in password)
        and any(ch.isdigit() for ch in password)
    ):
        errors.append(
            "Пароль должен содержать заглавную и строчную буквы, а также цифру."
        )
    if login and login.lower() in password.lower():
        errors.append("Пароль не должен содержать логин.")
    return errors


def validate_registration(
    *,
    login: str,
    password: str,
    password_confirm: str,
    full_name: str,
    phone: str,
    email: str,
    inn: str = "",
) -> Tuple[Optional[Dict[str, Any]], List[str]]:
    """Проверяет все поля регистрации и возвращает очищенные данные или ошибки."""
    errors: List[str] = []

    clean_name, err = validate_full_name(full_name)
    if err:
        errors.append(err)

    clean_login, err = validate_login(login)
    if err:
        errors.append(err)

    errors.extend(validate_password(password, password_confirm, clean_login or ""))

    clean_phone, err = validate_phone(phone)
    if err:
        errors.append(err)

    clean_email, err = validate_email(email)
    if err:
        errors.append(err)

    clean_inn, err = validate_inn(inn)
    if err:
        errors.append(err)

    if errors:
        return None, errors

    return {
        "login": clean_login,
        "password": password,
        "full_name": clean_name,
        "phone": clean_phone,
        "email": clean_email,
        "inn": clean_inn,
    }, []
