-- =====================================================================
-- Демо-база проката инструментов для практической работы 21.
-- В реальной работе используется своя база из предыдущих практических;
-- этот файл нужен только чтобы прогнать pr21.sql с нуля.
-- СУБД: SQLite. Запуск: sqlite3 rental.db < demo_rental.sql
-- =====================================================================

PRAGMA foreign_keys = ON;

DROP TABLE IF EXISTS rentals;
DROP TABLE IF EXISTS tools;
DROP TABLE IF EXISTS clients;

-- клиенты
CREATE TABLE clients (
  id    INTEGER PRIMARY KEY,
  name  TEXT NOT NULL,
  phone TEXT NOT NULL UNIQUE
);

-- инструменты
CREATE TABLE tools (
  id       INTEGER PRIMARY KEY,
  name     TEXT NOT NULL,
  category TEXT NOT NULL,
  deposit  REAL NOT NULL CHECK (deposit >= 0)
);

-- выдачи: даты хранятся в базовом формате ГГГГ-ММ-ДД
CREATE TABLE rentals (
  id          INTEGER PRIMARY KEY,
  client_id   INTEGER NOT NULL REFERENCES clients(id),
  tool_id     INTEGER NOT NULL REFERENCES tools(id),
  rent_date   TEXT    NOT NULL,
  return_date TEXT
);

INSERT INTO clients (id, name, phone) VALUES
  (1, 'Анна Смирнова',  '+7 900 111-22-33'),
  (2, 'Борис Ковалёв',  '+7 900 222-33-44'),
  (3, 'Вера Орлова',    '+7 900 333-44-55');

INSERT INTO tools (id, name, category, deposit) VALUES
  (1, 'Перфоратор Bosch',            'электроинструмент', 3000),
  (2, 'Шуруповёрт Makita',           'электроинструмент', 2000),
  (3, 'Болгарка DeWalt',             'электроинструмент', 2500),
  (4, 'Лестница 5 м',                'лестницы',          1000),
  (5, 'Мойка высокого давления Karcher', 'клининг',        4000);

INSERT INTO rentals (id, client_id, tool_id, rent_date, return_date) VALUES
  (1, 1, 1, '2026-11-02', '2026-11-05'),
  (2, 2, 2, '2026-11-03', NULL),
  (3, 1, 3, '2026-11-04', '2026-11-06'),
  (4, 3, 4, '2026-11-06', NULL),
  (5, 2, 5, '2026-11-07', '2026-11-09');

-- проверка
SELECT * FROM clients;
SELECT * FROM tools;
SELECT * FROM rentals;
