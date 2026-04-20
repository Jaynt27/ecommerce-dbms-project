DROP DATABASE IF EXISTS ecommerce_db;
CREATE DATABASE ecommerce_db;
USE ecommerce_db;

-- USERS
CREATE TABLE users (
    user_id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    email VARCHAR(100) UNIQUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- CATEGORIES
CREATE TABLE categories (
    category_id INT AUTO_INCREMENT PRIMARY KEY,
    category_name VARCHAR(100) NOT NULL
);

-- PRODUCTS
CREATE TABLE products (
    product_id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100),
    price DECIMAL(10,2),
    stock INT CHECK (stock >= 0),
    category_id INT,
    FOREIGN KEY (category_id) REFERENCES categories(category_id)
);

-- ORDERS
CREATE TABLE orders (
    order_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT,
    order_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    status VARCHAR(50),
    FOREIGN KEY (user_id) REFERENCES users(user_id)
);

-- ORDER ITEMS
CREATE TABLE order_items (
    id INT AUTO_INCREMENT PRIMARY KEY,
    order_id INT,
    product_id INT,
    quantity INT,
    price DECIMAL(10,2),
    FOREIGN KEY (order_id) REFERENCES orders(order_id),
    FOREIGN KEY (product_id) REFERENCES products(product_id)
);
INSERT INTO users (name, email) VALUES
('Jayant Singh','jayant@gmail.com'),
('Aman Verma','aman@gmail.com'),
('Rohit Sharma','rohit@gmail.com');

INSERT INTO categories (category_name) VALUES
('Electronics'), ('Clothing'), ('Books');

INSERT INTO products (name, price, stock, category_id) VALUES
('Laptop', 70000, 10, 1),
('Phone', 30000, 20, 1),
('Headphones', 2000, 30, 1),
('T-shirt', 500, 50, 2),
('Novel', 300, 100, 3);
CREATE INDEX idx_orders_user ON orders(user_id);
CREATE INDEX idx_orders_date ON orders(order_date);
CREATE INDEX idx_orderitems_product ON order_items(product_id);
DELIMITER $$

CREATE FUNCTION get_total_amount(o_id INT)
RETURNS DECIMAL(10,2)
DETERMINISTIC
BEGIN
    DECLARE total DECIMAL(10,2);

    SELECT SUM(quantity * price)
    INTO total
    FROM order_items
    WHERE order_id = o_id;

    RETURN IFNULL(total, 0);
END$$

DELIMITER ;
DELIMITER $$

CREATE PROCEDURE place_order(
    IN p_user_id INT,
    IN p_product_id INT,
    IN p_quantity INT
)
BEGIN
    DECLARE v_stock INT;
    DECLARE v_price DECIMAL(10,2);
    DECLARE v_order_id INT;

    START TRANSACTION;

    -- Get stock + price
    SELECT stock, price INTO v_stock, v_price
    FROM products
    WHERE product_id = p_product_id;

    IF v_stock < p_quantity THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Insufficient stock';
    END IF;

    -- Create order
    INSERT INTO orders(user_id, status)
    VALUES(p_user_id, 'PLACED');

    SET v_order_id = LAST_INSERT_ID();

    -- Insert order item
    INSERT INTO order_items(order_id, product_id, quantity, price)
    VALUES(v_order_id, p_product_id, p_quantity, v_price);

    -- Update stock
    UPDATE products
    SET stock = stock - p_quantity
    WHERE product_id = p_product_id;

    COMMIT;
END$$

DELIMITER ;
DELIMITER $$

CREATE TRIGGER trg_prevent_negative_stock
BEFORE UPDATE ON products
FOR EACH ROW
BEGIN
    IF NEW.stock < 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Stock cannot be negative';
    END IF;
END$$

DELIMITER ;
DELIMITER $$

CREATE TRIGGER trg_after_order_insert
AFTER INSERT ON order_items
FOR EACH ROW
BEGIN
    UPDATE orders
    SET status = 'CONFIRMED'
    WHERE order_id = NEW.order_id;
END$$

DELIMITER ;
CREATE VIEW vw_top_products AS
SELECT p.product_id, p.name, SUM(oi.quantity) AS total_sold
FROM order_items oi
JOIN products p ON oi.product_id = p.product_id
GROUP BY p.product_id
ORDER BY total_sold DESC;
CREATE VIEW vw_customer_summary AS
SELECT u.user_id, u.name,
       COUNT(o.order_id) AS total_orders,
       SUM(oi.quantity * oi.price) AS total_spent
FROM users u
LEFT JOIN orders o ON u.user_id = o.user_id
LEFT JOIN order_items oi ON o.order_id = oi.order_id
GROUP BY u.user_id;
CALL place_order(1, 1, 2);
CALL place_order(2, 2, 1);
CALL place_order(1, 3, 5);
-- Top Products
SELECT * FROM vw_top_products;

-- Customer Spending
SELECT * FROM vw_customer_summary;

-- Monthly Revenue
SELECT 
    MONTH(order_date) AS month,
    SUM(oi.quantity * oi.price) AS revenue
FROM orders o
JOIN order_items oi ON o.order_id = oi.order_id
GROUP BY MONTH(order_date);
DELIMITER $$

CREATE PROCEDURE generate_users_1000()
BEGIN
    DECLARE i INT DEFAULT 1;

    WHILE i <= 1000 DO
        INSERT INTO users(name, email)
        VALUES (
            CONCAT(
                ELT(1 + FLOOR(RAND()*5), 'Aman','Rohit','Sneha','Priya','Rahul'),
                ' ',
                ELT(1 + FLOOR(RAND()*5), 'Sharma','Verma','Gupta','Singh','Mehta')
            ),
            CONCAT('user', i, '@gmail.com')
        );

        SET i = i + 1;
    END WHILE;
END$$

DELIMITER ;

CALL generate_users_1000();
DELIMITER $$

CREATE PROCEDURE generate_orders_1000()
BEGIN
    DECLARE i INT DEFAULT 1;

    WHILE i <= 1000 DO
        INSERT INTO orders(user_id, status)
        VALUES (
            FLOOR(1 + RAND()*500),
            ELT(1 + FLOOR(RAND()*3), 'PLACED','DELIVERED','CANCELLED')
        );

        SET i = i + 1;
    END WHILE;
END$$

DELIMITER ;

CALL generate_orders_1000();
DELIMITER $$

CREATE PROCEDURE generate_items_1000()
BEGIN
    DECLARE i INT DEFAULT 1;
    DECLARE v_order_id INT;
    DECLARE v_product_id INT;
    DECLARE v_price DECIMAL(10,2);

    WHILE i <= 1000 DO

        -- pick random EXISTING order
        SELECT order_id INTO v_order_id
        FROM orders
        ORDER BY RAND()
        LIMIT 1;

        -- pick random EXISTING product
        SELECT product_id, price INTO v_product_id, v_price
        FROM products
        ORDER BY RAND()
        LIMIT 1;

        INSERT INTO order_items(order_id, product_id, quantity, price)
        VALUES (
            v_order_id,
            v_product_id,
            FLOOR(1 + RAND()*5),
            v_price
        );

        SET i = i + 1;
    END WHILE;

END$$

DELIMITER ;

CALL generate_items_1000();