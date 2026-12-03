-- =====================================================================
-- Практическая работа 21. Ограничения полей (constraints) и представление данных
-- СУБД: SQLite 3.46.1
-- База: прокат инструментов — clients, tools, rentals (в примере — demo_rental.sql)
--
-- Запуск:
--   sqlite3 rental.db < demo_rental.sql     -- база проката (у вас своя — пропустите)
--   sqlite3 rental.db < pr21.sql            -- сама работа
--
-- Сообщения об ошибках ниже — настоящие, из прогона этого скрипта через
-- драйвер Python sqlite3: он печатает класс исключения и текст SQLite, например
--   sqlite3.IntegrityError: NOT NULL constraint failed: payments.amount
-- В консольном sqlite3 тот же текст выводится с пометкой "Runtime error" и кодом в скобках.
-- Дата, которую подставляет DEFAULT (date('now')), — дата реального прогона:
-- в комментариях стоит 2026-12-03, у вас подставится ваша.
-- =====================================================================

PRAGMA foreign_keys = ON;   -- SQLite проверяет внешние ключи только при включённом прагме

-- =====================================================================
-- ЧАСТЬ 1. Задание значений и ограничений: NOT NULL, DEFAULT, UNIQUE, CHECK
-- =====================================================================

DROP TABLE IF EXISTS payments;   -- чтобы скрипт можно было запускать повторно

-- платежи по выдачам: ограничения приписаны полям при создании
CREATE TABLE payments (
  id        INTEGER PRIMARY KEY,

  -- NOT NULL: выдача обязательна; NULL в это поле не пройдёт
  rental_id INTEGER NOT NULL REFERENCES rentals(id),

  -- NOT NULL + CHECK-диапазон: сумма обязательна и строго больше нуля.
  -- Запрещает: отсутствие суммы, NULL, ноль и любую отрицательную сумму
  amount    REAL    NOT NULL CHECK (amount > 0),

  -- NOT NULL + CHECK-список: способ оплаты — только один из трёх.
  -- Запрещает: «бартер», опечатки, пустую строку, любое другое слово
  method    TEXT    NOT NULL CHECK (method IN ('наличные', 'карта', 'перевод')),

  -- UNIQUE: номер чека не повторяется.
  -- Запрещает: второй платёж с тем же номером чека.
  -- NULL разрешён и может повторяться: по стандарту NULL не равен даже другому NULL
  receipt   TEXT    UNIQUE,

  -- NOT NULL + DEFAULT: если paid_at не назван в INSERT, СУБД сама поставит сегодняшнюю дату
  paid_at   TEXT    NOT NULL DEFAULT (date('now'))
);

-- три корректных платежа
INSERT INTO payments (rental_id, amount, method, receipt)
VALUES (1, 500, 'карта', 'ЧК-0001');

-- paid_at не назван — вместо него сработает DEFAULT
INSERT INTO payments (rental_id, amount, method)
VALUES (3, 100, 'наличные');

-- чек не назван — в UNIQUE-поле попадёт NULL
INSERT INTO payments (rental_id, amount, method, receipt)
VALUES (2, 400, 'карта', NULL);

-- проверка: дата подставилась сама, пустых чеков два
SELECT * FROM payments;
/*  id  rental_id  amount  method    receipt   paid_at
    1   1          500.0   карта     ЧК-0001   2026-12-03
    2   3          100.0   наличные  NULL      2026-12-03
    3   2          400.0   карта     NULL      2026-12-03   (3 строк) */

SELECT COUNT(*) AS rows_total,
       COUNT(receipt) AS receipts_filled,
       SUM(receipt IS NULL) AS receipts_null
FROM payments;
/*  rows_total  receipts_filled  receipts_null
    3           1                2              (1 строк) */

-- =====================================================================
-- ЧАСТЬ 2. Проверка введённого значения: попытки нарушения
-- Каждая попытка отклоняется целиком; ни одна строка не добавляется и не меняется
-- =====================================================================

-- 1: сумма не названа — NOT NULL без значения по умолчанию
INSERT INTO payments (rental_id, method) VALUES (2, 'наличные');
-- sqlite3.IntegrityError: NOT NULL constraint failed: payments.amount

-- 2: явный NULL — тот же отказ: NULL это значение, а не «отсутствие»
INSERT INTO payments (rental_id, amount, method) VALUES (2, NULL, 'наличные');
-- sqlite3.IntegrityError: NOT NULL constraint failed: payments.amount

-- 3: отрицательная сумма — CHECK-диапазон
INSERT INTO payments (rental_id, amount, method, receipt)
VALUES (4, -400, 'наличные', 'ЧК-0004');
-- sqlite3.IntegrityError: CHECK constraint failed: amount > 0

-- 4: способ не из списка — CHECK-список
INSERT INTO payments (rental_id, amount, method) VALUES (4, 300, 'бартер');
-- sqlite3.IntegrityError: CHECK constraint failed: method IN ('наличные', 'карта', 'перевод')

-- 5: чек уже был — UNIQUE
INSERT INTO payments (rental_id, amount, method, receipt)
VALUES (4, 300, 'перевод', 'ЧК-0001');
-- sqlite3.IntegrityError: UNIQUE constraint failed: payments.receipt

-- 6: UPDATE проходит ту же проверку
UPDATE payments SET method = 'бартер' WHERE id = 1;
-- sqlite3.IntegrityError: CHECK constraint failed: method IN ('наличные', 'карта', 'перевод')

-- задание 3: обнулить сумму существующей строки — CHECK срабатывает и на обновлении
UPDATE payments SET amount = 0 WHERE id = 1;
-- sqlite3.IntegrityError: CHECK constraint failed: amount > 0

-- проверка: строк столько же, сколько корректных INSERT'ов, данные те же
SELECT COUNT(*) AS rows_after_attempts FROM payments;
/*  rows_after_attempts
    3                   (1 строк) */

SELECT * FROM payments;
/*  id  rental_id  amount  method    receipt   paid_at
    1   1          500.0   карта     ЧК-0001   2026-12-03
    2   3          100.0   наличные  NULL      2026-12-03
    3   2          400.0   карта     NULL      2026-12-03   (3 строк) */

-- =====================================================================
-- ЧАСТЬ 3. Добавить и снять ограничение: ALTER TABLE
-- =====================================================================

-- 3.1. Новая колонка вместе с ограничениями (SQLite умеет это через ADD COLUMN)
ALTER TABLE payments
  ADD COLUMN tip REAL NOT NULL DEFAULT 0 CHECK (tip >= 0);

-- колонка появилась у всех строк сразу и заполнилась значением по умолчанию
SELECT id, amount, tip FROM payments;
/*  id  amount  tip
    1   500.0   0.0
    2   100.0   0.0
    3   400.0   0.0   (3 строк) */

-- колонку-черновик снимаем обратно (DROP COLUMN поддерживается с SQLite 3.35)
ALTER TABLE payments DROP COLUMN tip;

-- 3.2. Чужой способ: ADD CONSTRAINT к существующей колонке — SQLite так не умеет
ALTER TABLE payments ADD CONSTRAINT chk_amount CHECK (amount <= 100000);
-- sqlite3.OperationalError: near "CONSTRAINT": syntax error

-- Родной способ SQLite (документация, «Making Other Kinds Of Table Schema Changes»):
-- ограничение к существующей колонке добавляется только пересозданием таблицы.
-- Делаем это в транзакции: CREATE новой таблицы → INSERT … SELECT → DROP старой → RENAME.
-- Имя нового ограничения — chk_amount_max.
BEGIN;

CREATE TABLE payments_new (
  id        INTEGER PRIMARY KEY,
  rental_id INTEGER NOT NULL REFERENCES rentals(id),
  amount    REAL    NOT NULL CHECK (amount > 0),
  method    TEXT    NOT NULL CHECK (method IN ('наличные', 'карта', 'перевод')),
  receipt   TEXT    UNIQUE,
  paid_at   TEXT    NOT NULL DEFAULT (date('now')),
  CONSTRAINT chk_amount_max CHECK (amount <= 100000)   -- новое именованное ограничение
);

INSERT INTO payments_new (id, rental_id, amount, method, receipt, paid_at)
SELECT id, rental_id, amount, method, receipt, paid_at FROM payments;

DROP TABLE payments;
ALTER TABLE payments_new RENAME TO payments;

COMMIT;

-- новое ограничение работает: сумма 200000 отклонена, причём сообщение называет имя ограничения
UPDATE payments SET amount = 200000 WHERE id = 1;
-- sqlite3.IntegrityError: CHECK constraint failed: chk_amount_max

SELECT COUNT(*) AS rows_after_add_constraint FROM payments;
/*  rows_after_add_constraint
    3                         (1 строк) */

-- 3.3. Снятие ограничения — тоже пересозданием: новая таблица без CHECK (amount > 0).
-- Делаем в транзакции и в конце откатываем (ROLLBACK), чтобы для частей 4–5
-- таблица осталась с тремя корректными строками и с прежними ограничениями.
BEGIN;

CREATE TABLE payments_nocheck (
  id        INTEGER PRIMARY KEY,
  rental_id INTEGER NOT NULL REFERENCES rentals(id),
  amount    REAL    NOT NULL,              -- CHECK (amount > 0) убран
  method    TEXT    NOT NULL CHECK (method IN ('наличные', 'карта', 'перевод')),
  receipt   TEXT    UNIQUE,
  paid_at   TEXT    NOT NULL DEFAULT (date('now')),
  CONSTRAINT chk_amount_max CHECK (amount <= 100000)
);

INSERT INTO payments_nocheck (id, rental_id, amount, method, receipt, paid_at)
SELECT id, rental_id, amount, method, receipt, paid_at FROM payments;

DROP TABLE payments;
ALTER TABLE payments_nocheck RENAME TO payments;

-- проверка: сумма −50, отклонённая попыткой 3 части 2, теперь проходит
INSERT INTO payments (rental_id, amount, method) VALUES (4, -50, 'наличные');
-- OK (изменено строк: 1)

SELECT id, rental_id, amount, method FROM payments ORDER BY id;
/*  id  rental_id  amount  method
    1   1          500.0   карта
    2   3          100.0   наличные
    3   2          400.0   карта
    4   4          -50.0   наличные   (4 строк) */

ROLLBACK;   -- откатываем пересоздание и вставку: таблица снова с проверкой amount > 0

-- та же сумма −50 снова отклоняется — ограничение вернулось вместе с откатом
INSERT INTO payments (rental_id, amount, method) VALUES (4, -50, 'наличные');
-- sqlite3.IntegrityError: CHECK constraint failed: amount > 0

SELECT COUNT(*) AS rows_after_rollback FROM payments;
/*  rows_after_rollback
    3                   (1 строк) */

-- =====================================================================
-- ЧАСТЬ 4. Отображение чисел: деление, ROUND, CAST
-- =====================================================================

-- 4.1. Деление: два целых дают целое, дробный операнд даёт дробь
SELECT 10 / 3 AS int_division;
/*  int_division
    3             (1 строк) */

SELECT 10.0 / 3 AS real_division;
/*  real_division
    3.3333333333333335   (1 строк) */

SELECT CAST(10 AS REAL) / 3 AS cast_division;
/*  cast_division
    3.3333333333333335   (1 строк) */

-- 4.2. Агрегаты «сырые» и в ROUND(..., 2)
SELECT AVG(amount) AS avg_raw FROM payments;
/*  avg_raw
    333.3333333333333   (1 строк) */

SELECT ROUND(AVG(amount), 2) AS avg_round FROM payments;
/*  avg_round
    333.33      (1 строк) */

SELECT SUM(amount) AS sum_raw FROM payments;
/*  sum_raw
    1000.0   (1 строк) */

SELECT ROUND(SUM(amount), 2) AS sum_round FROM payments;
/*  sum_round
    1000.0     (1 строк) */

-- 4.3. ROUND округляет значение; CAST к целому дробную часть отбрасывает
SELECT ROUND(400.456, 2) AS round_400_456;
/*  round_400_456
    400.46          (1 строк) */

SELECT CAST(400.9 AS INTEGER) AS cast_400_9;
/*  cast_400_9
    400          (1 строк) */

SELECT CAST(AVG(amount) AS INTEGER) AS cast_avg FROM payments;
/*  cast_avg
    333       (1 строк) */

-- «Деньги» на выводе: ROUND не добавляет нулей (500.0, а не 500.00) — это делает printf
SELECT id, amount, ROUND(amount, 2) AS rounded, printf('%.2f', amount) AS money
FROM payments ORDER BY id;
/*  id  amount  rounded  money
    1   500.0   500.0    500.00
    2   100.0   100.0    100.00
    3   400.0   400.0    400.00   (3 строк) */

-- =====================================================================
-- ЧАСТЬ 5. Отображение дат: формат и арифметика
-- =====================================================================

-- 5.1. Дата «для человека»: strftime('%d.%m.%Y', …) — только вывод, само значение в базе не меняется
SELECT id, rent_date, strftime('%d.%m.%Y', rent_date) AS rent_date_ru
FROM rentals ORDER BY id;
/*  id  rent_date   rent_date_ru
    1   2026-11-02  02.11.2026
    2   2026-11-03  03.11.2026
    3   2026-11-04  04.11.2026
    4   2026-11-06  06.11.2026
    5   2026-11-07  07.11.2026   (5 строк) */

-- 5.2. Срок проката в днях для возвращённых выдач: разность julianday.
-- Сырое значение дробное (3.0); целое получаем CAST'ом из части 4
SELECT id, rent_date, return_date,
       julianday(return_date) - julianday(rent_date) AS days_raw,
       CAST(julianday(return_date) - julianday(rent_date) AS INTEGER) AS days
FROM rentals WHERE return_date IS NOT NULL ORDER BY id;
/*  id  rent_date   return_date  days_raw  days
    1   2026-11-02  2026-11-05   3.0       3
    3   2026-11-04  2026-11-06   2.0       2
    5   2026-11-07  2026-11-09   2.0       2   (3 строк) */

-- дата «+14 дней» — предельный срок возврата
SELECT id, rent_date, date(rent_date, '+14 days') AS due
FROM rentals ORDER BY id;
/*  id  rent_date   due
    1   2026-11-02  2026-11-16
    2   2026-11-03  2026-11-17
    3   2026-11-04  2026-11-18
    4   2026-11-06  2026-11-20
    5   2026-11-07  2026-11-21   (5 строк) */

-- 5.3. Сравнение дат: в условии — только базовый формат ГГГГ-ММ-ДД
SELECT COUNT(*) AS basic_format FROM rentals WHERE rent_date >= '2026-11-05';
/*  basic_format
    2             (1 строк) */

SELECT COUNT(*) AS russian_text FROM rentals WHERE rent_date >= '05.11.2026';
/*  russian_text
    5            (1 строк) */

-- Почему пять? Даты в SQLite хранятся текстом и сравниваются посимвольно:
-- любая строка '2026…' начинается с '2', а '05.11…' — с '0', поэтому любая дата
-- ГГГГ-ММ-ДД «больше» русского текста. Синтаксической ошибки нет — условие честно отобрало всё подряд.
-- Формат условия = формат хранения.

-- та же ловушка в сортировке: «человеческий» формат ставит декабрь раньше ноября
SELECT '01.12.2026' < '05.11.2026' AS december_before_november;
/*  december_before_november
    1                         (1 строк) */

-- =====================================================================
-- ЧАСТЬ 6. Сборка: ограничения на своей базе
-- Таблица repairs — заявки на ремонт инструментов. Шесть полей, на каждое — своё ограничение,
-- все пять видов в одной таблице: NOT NULL, DEFAULT, UNIQUE, CHECK-диапазон, CHECK-список
-- =====================================================================

DROP TABLE IF EXISTS repairs;

CREATE TABLE repairs (
  -- PRIMARY KEY: идентификатор заявки уникален и не пуст
  id         INTEGER PRIMARY KEY,

  -- NOT NULL: инструмент обязателен; заявка без инструмента не сохранится
  tool_id    INTEGER NOT NULL REFERENCES tools(id),

  -- NOT NULL + DEFAULT + CHECK-диапазон: стоимость по умолчанию 0 и не отрицательна.
  -- Запрещает: NULL, отрицательную стоимость
  cost       REAL    NOT NULL DEFAULT 0 CHECK (cost >= 0),

  -- NOT NULL + DEFAULT + CHECK-список: статус — только один из трёх.
  -- Запрещает: «выброшена», опечатки, пустую строку
  status     TEXT    NOT NULL DEFAULT 'принята'
                     CHECK (status IN ('принята', 'в работе', 'готова')),

  -- UNIQUE: номер наряда не повторяется; NULL допускается (заявка ещё не заведена в журнал)
  ticket     TEXT    UNIQUE,

  -- NOT NULL + DEFAULT: дата заявки; если не названа, СУБД поставит сегодняшнюю
  created_at TEXT    NOT NULL DEFAULT (date('now'))
);

-- четыре корректные заявки
-- created_at не назван → сработает DEFAULT
INSERT INTO repairs (tool_id, cost, status, ticket)
VALUES (2, 1500, 'готова', 'РМ-0001');

INSERT INTO repairs (tool_id, cost, status, ticket, created_at)
VALUES (3, 800, 'в работе', 'РМ-0002', '2026-11-25');

-- cost не назван → DEFAULT 0; ticket = NULL → UNIQUE-поле пустое
INSERT INTO repairs (tool_id, status, ticket, created_at)
VALUES (4, 'принята', NULL, '2026-11-28');

-- второй NULL в UNIQUE-поле: UNIQUE пропускает несколько NULL
INSERT INTO repairs (tool_id, cost, status, ticket, created_at)
VALUES (5, 2300, 'принята', NULL, '2026-12-01');

SELECT * FROM repairs ORDER BY id;
/*  id  tool_id  cost   status     ticket   created_at
    1   2        1500.0  готова     РМ-0001  2026-12-03
    2   3        800.0   в работе   РМ-0002  2026-11-25
    3   4        0.0     принята    NULL     2026-11-28
    4   5        2300.0  принята    NULL     2026-12-01   (4 строк) */

-- ---- попытки нарушения: по одной на каждое ограничение ----

-- NOT NULL: инструмент не назван
INSERT INTO repairs (cost, status) VALUES (500, 'принята');
-- sqlite3.IntegrityError: NOT NULL constraint failed: repairs.tool_id

-- DEFAULT: явный NULL в created_at. DEFAULT срабатывает только когда поле не названо,
-- а NULL — это значение, поэтому он отклонён по NOT NULL
INSERT INTO repairs (tool_id, cost, status, ticket, created_at)
VALUES (1, 500, 'принята', NULL, NULL);
-- sqlite3.IntegrityError: NOT NULL constraint failed: repairs.created_at

-- UNIQUE: наряд РМ-0001 уже есть
INSERT INTO repairs (tool_id, cost, status, ticket)
VALUES (1, 500, 'принята', 'РМ-0001');
-- sqlite3.IntegrityError: UNIQUE constraint failed: repairs.ticket

-- CHECK-диапазон: отрицательная стоимость
INSERT INTO repairs (tool_id, cost, status) VALUES (1, -500, 'принята');
-- sqlite3.IntegrityError: CHECK constraint failed: cost >= 0

-- CHECK-список: статуса «выброшена» нет в списке
INSERT INTO repairs (tool_id, cost, status) VALUES (1, 500, 'выброшена');
-- sqlite3.IntegrityError: CHECK constraint failed: status IN ('принята', 'в работе', 'готова')

-- дополнительно: внешний ключ (инструмента 99 в tools нет) — работает при PRAGMA foreign_keys = ON
INSERT INTO repairs (tool_id, cost, status) VALUES (99, 500, 'принята');
-- sqlite3.IntegrityError: FOREIGN KEY constraint failed

-- дополнительно: CHECK срабатывает и на обновлении
UPDATE repairs SET cost = -1 WHERE id = 1;
-- sqlite3.IntegrityError: CHECK constraint failed: cost >= 0

-- проверка: строк столько же, сколько корректных INSERT'ов, данные те же
SELECT COUNT(*) AS rows_after_attempts FROM repairs;
/*  rows_after_attempts
    4                   (1 строк) */

SELECT * FROM repairs ORDER BY id;
/*  id  tool_id  cost   status     ticket   created_at
    1   2        1500.0  готова     РМ-0001  2026-12-03
    2   3        800.0   в работе   РМ-0002  2026-11-25
    3   4        0.0     принята    NULL     2026-11-28
    4   5        2300.0  принята    NULL     2026-12-01   (4 строк) */

-- ---- секция вывода: число с ROUND и дата в ДД.ММ.ГГГГ ----

SELECT id, ticket,
       ROUND(cost, 2) AS cost_round,
       printf('%.2f', cost) AS cost_text,
       strftime('%d.%m.%Y', created_at) AS created_ru
FROM repairs ORDER BY id;
/*  id  ticket   cost_round  cost_text  created_ru
    1   РМ-0001  1500.0      1500.00    03.12.2026
    2   РМ-0002  800.0       800.00     25.11.2026
    3   NULL     0.0         0.00       28.11.2026
    4   NULL     2300.0      2300.00    01.12.2026   (4 строк) */

SELECT ROUND(AVG(cost), 2) AS avg_cost, ROUND(SUM(cost), 2) AS sum_cost FROM repairs;
/*  avg_cost  sum_cost
    1150.0    4600.0   (1 строк) */

-- =====================================================================
-- Итог: что осталось в базе после прогона
-- =====================================================================

SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name;
/*  name
    clients
    payments
    rentals
    repairs
    tools      (5 строк) */

SELECT (SELECT COUNT(*) FROM payments) AS payments_rows,
       (SELECT COUNT(*) FROM repairs)  AS repairs_rows;
/*  payments_rows  repairs_rows
    3              4             (1 строк) */
