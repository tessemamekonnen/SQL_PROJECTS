/* =====================================================================
   CAPSTONE PROJECT — DVD RENTAL DATABASE
   Written for the standard PostgreSQL "dvdrental" sample database
   (tables: customer, address, city, staff, film, inventory,
            rental, payment, language, store)

   NOTE ON ASSUMPTIONS:
   - customer.active is smallint/boolean depending on your dump; adjust
     TRUE/1 as needed.
   - address_id values used below are placeholders — replace with real
     ids from your address table, or insert a new address row first.
   - Wrap each scenario in a transaction if you want to test/rollback
     safely: BEGIN; ... ROLLBACK; / COMMIT;
   ===================================================================== */


/* =====================================================================
   SECTION 1: DDL AND DML (SCENARIO-BASED)
   ===================================================================== */

/* ---------------------------------------------------------------------
   SCENARIO 1: New customer walks in and rents a movie
   --------------------------------------------------------------------- */

-- 1. DDL: temporary staging table for the new customer
DROP TABLE IF EXISTS new_customer;
CREATE TEMP TABLE new_customer (
    customer_id   INT,                  -- left NULL here; real table auto-generates it
    store_id      SMALLINT     NOT NULL,
    first_name    VARCHAR(45)  NOT NULL,
    last_name     VARCHAR(45)  NOT NULL,
    email         VARCHAR(50),
    address_id    SMALLINT     NOT NULL,
    active        BOOLEAN      NOT NULL DEFAULT TRUE,
    create_date   DATE         NOT NULL DEFAULT CURRENT_DATE
);

-- 2. Insert a record for the new customer into new_customer
INSERT INTO new_customer (store_id, first_name, last_name, email, address_id, active, create_date)
VALUES (1, 'Jordan', 'Ellis', 'jordan.ellis@example.com', 5, TRUE, CURRENT_DATE);

-- 3. Insert the customer into the main customer table based on new_customer
INSERT INTO customer (store_id, first_name, last_name, email, address_id, activebool, create_date, active)
SELECT store_id, first_name, last_name, email, address_id, active, create_date, 1
FROM new_customer;

-- 4. Simulate a new rental for this customer
--    (grabs the customer_id we just created, assumes inventory_id 100 is available)
INSERT INTO rental (rental_date, inventory_id, customer_id, staff_id, last_update)
SELECT
    CURRENT_TIMESTAMP,
    100,                                  -- assumed available inventory item
    c.customer_id,
    1,                                     -- staff_id handling the rental
    CURRENT_TIMESTAMP
FROM customer c
WHERE c.email = 'jordan.ellis@example.com'
ORDER BY c.customer_id DESC
LIMIT 1;

-- 5. Insert the corresponding payment record for this rental
INSERT INTO payment (customer_id, staff_id, rental_id, amount, payment_date)
SELECT
    r.customer_id,
    r.staff_id,
    r.rental_id,
    4.99,                                  -- rental amount charged
    CURRENT_TIMESTAMP
FROM rental r
JOIN customer c ON c.customer_id = r.customer_id
WHERE c.email = 'jordan.ellis@example.com'
ORDER BY r.rental_id DESC
LIMIT 1;


/* ---------------------------------------------------------------------
   SCENARIO 2: A new film is released and added to the system
   --------------------------------------------------------------------- */

-- 6. DDL: temporary staging table for the new film
DROP TABLE IF EXISTS new_film;
CREATE TEMP TABLE new_film (
    title             VARCHAR(255)  NOT NULL,
    description       TEXT,
    release_year      INT,
    language_id       SMALLINT      NOT NULL,
    rental_duration   SMALLINT      NOT NULL DEFAULT 3,
    rental_rate       NUMERIC(4,2)  NOT NULL DEFAULT 4.99,
    length            SMALLINT,
    replacement_cost  NUMERIC(5,2)  NOT NULL DEFAULT 19.99,
    rating            VARCHAR(10)   DEFAULT 'PG'
);

-- 7. Insert a record for the new film into new_film
INSERT INTO new_film (title, description, release_year, language_id, rental_duration, rental_rate, length, replacement_cost, rating)
VALUES (
    'Galaxy Horizon',
    'A crew of explorers races to save a dying star system.',
    2026,
    1,                     -- language_id (e.g., English)
    5,
    3.99,
    128,
    22.99,
    'PG-13'
);

-- 8. Insert the new film into the main film table using data from new_film
INSERT INTO film (title, description, release_year, language_id, rental_duration, rental_rate, length, replacement_cost, rating, last_update)
SELECT title, description, release_year, language_id, rental_duration, rental_rate, length, replacement_cost, rating, CURRENT_TIMESTAMP
FROM new_film;

-- 9. Add inventory: 3 copies of the new film across different stores
INSERT INTO inventory (film_id, store_id, last_update)
SELECT f.film_id, s.store_id, CURRENT_TIMESTAMP
FROM film f
CROSS JOIN (VALUES (1), (2), (1)) AS s(store_id)   -- 3 copies: store 1, store 2, store 1
WHERE f.title = 'Galaxy Horizon'
LIMIT 3;


/* =====================================================================
   SECTION 2: DQL — GENERAL ANALYSIS
   ===================================================================== */

-- 8. Top 10 longest movies (title + length)
SELECT title, length
FROM film
ORDER BY length DESC NULLS LAST
LIMIT 10;

-- 9. Customers who have rented more than 10 movies
SELECT
    c.customer_id,
    c.first_name,
    c.last_name,
    COUNT(r.rental_id) AS total_rentals
FROM customer c
JOIN rental r ON r.customer_id = c.customer_id
GROUP BY c.customer_id, c.first_name, c.last_name
HAVING COUNT(r.rental_id) > 10
ORDER BY total_rentals DESC;

-- 10. Average rental rate per movie rating
SELECT
    rating,
    ROUND(AVG(rental_rate), 2) AS avg_rental_rate
FROM film
GROUP BY rating
ORDER BY rating;

-- 11. Top 5 cities with the most customers
SELECT
    ci.city,
    COUNT(c.customer_id) AS customer_count
FROM customer c
JOIN address a ON a.address_id = c.address_id
JOIN city ci ON ci.city_id = a.city_id
GROUP BY ci.city
ORDER BY customer_count DESC
LIMIT 5;

-- 12. Total revenue collected by each staff member
SELECT
    s.staff_id,
    s.first_name,
    s.last_name,
    SUM(p.amount) AS total_revenue
FROM staff s
JOIN payment p ON p.staff_id = s.staff_id
GROUP BY s.staff_id, s.first_name, s.last_name
ORDER BY total_revenue DESC;

-- 13. 10 most rented films with rental counts
SELECT
    f.title,
    COUNT(r.rental_id) AS times_rented
FROM film f
JOIN inventory i ON i.film_id = f.film_id
JOIN rental r ON r.inventory_id = i.inventory_id
GROUP BY f.film_id, f.title
ORDER BY times_rented DESC
LIMIT 10;

-- 14. Customer who has spent the most in total payments
SELECT
    c.customer_id,
    c.first_name,
    c.last_name,
    SUM(p.amount) AS total_spent
FROM customer c
JOIN payment p ON p.customer_id = c.customer_id
GROUP BY c.customer_id, c.first_name, c.last_name
ORDER BY total_spent DESC
LIMIT 1;

-- 15. Movies that have never been rented
SELECT f.title
FROM film f
LEFT JOIN inventory i ON i.film_id = f.film_id
LEFT JOIN rental r ON r.inventory_id = i.inventory_id
WHERE r.rental_id IS NULL
ORDER BY f.title;


/* =====================================================================
   SECTION 2: DQL CASE STUDIES
   ===================================================================== */

-- ---------------------------------------------------------------------
-- Case Study 1: Customer Behavior Analysis (loyal customers)
-- Customers who rented more than 20 movies AND spent more than $100
-- ---------------------------------------------------------------------
SELECT
    c.customer_id,
    c.first_name || ' ' || c.last_name AS full_name,
    c.email,
    COUNT(DISTINCT r.rental_id)        AS total_rentals,
    SUM(p.amount)                      AS total_spent
FROM customer c
JOIN rental r  ON r.customer_id = c.customer_id
JOIN payment p ON p.customer_id = c.customer_id
GROUP BY c.customer_id, c.first_name, c.last_name, c.email
HAVING COUNT(DISTINCT r.rental_id) > 20
   AND SUM(p.amount) > 100
ORDER BY total_spent DESC;


-- ---------------------------------------------------------------------
-- Case Study 2: Film Performance Review (underperforming films)
-- Films rented fewer than 5 times, with rental count and avg rental rate
-- ---------------------------------------------------------------------
SELECT
    f.title,
    COUNT(r.rental_id)        AS rental_count,
    ROUND(AVG(f.rental_rate), 2) AS avg_rental_rate
FROM film f
LEFT JOIN inventory i ON i.film_id = f.film_id
LEFT JOIN rental r    ON r.inventory_id = i.inventory_id
GROUP BY f.film_id, f.title
HAVING COUNT(r.rental_id) < 5
ORDER BY rental_count ASC
LIMIT 20;