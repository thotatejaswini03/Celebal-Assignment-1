SELECT current_database();


-- 1. Customers table
CREATE TABLE customers (
    customer_id VARCHAR(50) PRIMARY KEY,
    customer_unique_id VARCHAR(50),
    customer_zip_code_prefix INTEGER,
    customer_city VARCHAR(100),
    customer_state VARCHAR(10)
);

-- 2. Products table
CREATE TABLE products (
    product_id VARCHAR(50) PRIMARY KEY,
    product_category_name VARCHAR(100),
    product_name_length INTEGER,
    product_description_length INTEGER,
    product_photos_qty INTEGER,
    product_weight_g INTEGER,
    product_length_cm INTEGER,
    product_height_cm INTEGER,
    product_width_cm INTEGER
);

-- 3. Orders table
CREATE TABLE orders (
    order_id VARCHAR(50) PRIMARY KEY,
    customer_id VARCHAR(50),
    order_status VARCHAR(30),
    order_purchase_timestamp TIMESTAMP,
    order_approved_at TIMESTAMP,
    order_delivered_carrier_date TIMESTAMP,
    order_delivered_customer_date TIMESTAMP,
    order_estimated_delivery_date TIMESTAMP,

    FOREIGN KEY (customer_id)
    REFERENCES customers(customer_id)
);

-- 4. Order items table
CREATE TABLE order_items (
    order_id VARCHAR(50),
    order_item_id INTEGER,
    product_id VARCHAR(50),
    seller_id VARCHAR(50),
    shipping_limit_date TIMESTAMP,
    price NUMERIC(10,2),
    freight_value NUMERIC(10,2),

    PRIMARY KEY (order_id, order_item_id),

    FOREIGN KEY (order_id)
    REFERENCES orders(order_id),

    FOREIGN KEY (product_id)
    REFERENCES products(product_id)
);

-- 5. Order payments table
CREATE TABLE order_payments (
    order_id VARCHAR(50),
    payment_sequential INTEGER,
    payment_type VARCHAR(50),
    payment_installments INTEGER,
    payment_value NUMERIC(10,2),

    PRIMARY KEY (order_id, payment_sequential),

    FOREIGN KEY (order_id)
    REFERENCES orders(order_id)
);


SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'public'
AND table_type = 'BASE TABLE'
ORDER BY table_name;


SELECT * FROM customers LIMIT 10;

SELECT COUNT(*) FROM customers;


SELECT COUNT(*) FROM products;

SELECT COUNT(*) FROM orders;

SELECT COUNT(*) FROM order_items;

SELECT COUNT(*) FROM order_payments;


SELECT 'customers' AS table_name, COUNT(*) AS total_records FROM customers
UNION ALL
SELECT 'products', COUNT(*) FROM products
UNION ALL
SELECT 'orders', COUNT(*) FROM orders
UNION ALL
SELECT 'order_items', COUNT(*) FROM order_items
UNION ALL
SELECT 'order_payments', COUNT(*) FROM order_payments;

--Task 3 assignment 1 

-- 1)Which is the third most expensive order placed by each customer?

WITH order_totals AS (
    SELECT
        c.customer_unique_id,
        o.order_id,
        SUM(oi.price) AS order_value
    FROM orders o
    JOIN customers c
        ON o.customer_id = c.customer_id
    JOIN order_items oi
        ON o.order_id = oi.order_id
    GROUP BY
        c.customer_unique_id,
        o.order_id
),
ranked_orders AS (
    SELECT
        customer_unique_id,
        order_id,
        order_value,
        DENSE_RANK() OVER (
            PARTITION BY customer_unique_id
            ORDER BY order_value DESC
        ) AS order_rank
    FROM order_totals
)
SELECT *
FROM ranked_orders
WHERE order_rank = 3
ORDER BY customer_unique_id;

-- 2)Who are the highest-spending customers?

WITH customer_spending AS (
    SELECT
        o.customer_id,
        SUM(oi.price) AS total_spending
    FROM orders o
    JOIN order_items oi
        ON o.order_id = oi.order_id
    GROUP BY o.customer_id
)
SELECT
    customer_id,
    total_spending,
    RANK() OVER (
        ORDER BY total_spending DESC
    ) AS spending_rank
FROM customer_spending
ORDER BY spending_rank;

-- 3)What are the three most expensive orders placed by every customer?


WITH order_totals AS (
    SELECT
        o.customer_id,
        o.order_id,
        SUM(oi.price) AS order_value
    FROM orders o
    JOIN order_items oi
        ON o.order_id = oi.order_id
    GROUP BY o.customer_id, o.order_id
),
ranked AS (
    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY order_value DESC
        ) AS rn
    FROM order_totals
)
SELECT *
FROM ranked
WHERE rn <= 3
ORDER BY customer_id, rn;

-- 4)How does total sales accumulate over time?

WITH order_totals AS (
    SELECT
        o.order_id,
        o.order_purchase_timestamp,
        SUM(oi.price) AS order_value
    FROM orders o
    JOIN order_items oi
        ON o.order_id = oi.order_id
    GROUP BY
        o.order_id,
        o.order_purchase_timestamp
)
SELECT
    order_id,
    order_purchase_timestamp,
    order_value,
    SUM(order_value) OVER (
        ORDER BY order_purchase_timestamp, order_id
        ROWS BETWEEN UNBOUNDED PRECEDING
        AND CURRENT ROW
    ) AS running_total
FROM order_totals
ORDER BY order_purchase_timestamp, order_id;


--5)Did sales increase or decrease compared with the previous month?

WITH monthly_sales AS (
    SELECT
        DATE_TRUNC('month', o.order_purchase_timestamp) AS month,
        SUM(oi.price) AS total_sales
    FROM orders o
    JOIN order_items oi
        ON o.order_id = oi.order_id
    GROUP BY DATE_TRUNC(
        'month', o.order_purchase_timestamp
    )
),
sales_comparison AS (
    SELECT
        month,
        total_sales,
        LAG(total_sales) OVER (
            ORDER BY month
        ) AS previous_month_sales
    FROM monthly_sales
)
SELECT
    month,
    total_sales,
    previous_month_sales,
    ROUND(
        ((total_sales - previous_month_sales)
        / NULLIF(previous_month_sales, 0)) * 100,
        2
    ) AS growth_percentage
FROM sales_comparison
ORDER BY month;


--6)When did each customer place their previous order?

SELECT
    customer_id,
    order_id,
    order_purchase_timestamp,
    LAG(order_purchase_timestamp) OVER (
        PARTITION BY customer_id
        ORDER BY order_purchase_timestamp
    ) AS previous_order_date
FROM orders
ORDER BY customer_id, order_purchase_timestamp;

--7)When did the customer place their next order?

SELECT
    customer_id,
    order_id,
    order_purchase_timestamp,
    LEAD(order_purchase_timestamp) OVER (
        PARTITION BY customer_id
        ORDER BY order_purchase_timestamp
    ) AS next_order_date
FROM orders
ORDER BY customer_id, order_purchase_timestamp;

--8)What is the average monthly sales value over the current and previous two recorded months?

WITH monthly_sales AS (
    SELECT
        DATE_TRUNC('month', o.order_purchase_timestamp) AS month,
        SUM(oi.price) AS total_sales
    FROM orders o
    JOIN order_items oi
        ON o.order_id = oi.order_id
    GROUP BY DATE_TRUNC(
        'month', o.order_purchase_timestamp
    )
)
SELECT
    month,
    total_sales,
    ROUND(
        AVG(total_sales) OVER (
            ORDER BY month
            ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
        ), 2
    ) AS moving_average
FROM monthly_sales
ORDER BY month;


--9)What was each customer's first, second, third and subsequent order?

SELECT
    customer_id,
    order_id,
    order_purchase_timestamp,
    ROW_NUMBER() OVER (
        PARTITION BY customer_id
        ORDER BY order_purchase_timestamp
    ) AS order_number
FROM orders
ORDER BY customer_id, order_number;


--10)Which customers spent more in their latest recorded purchase month compared with their previous recorded purchase month?

WITH monthly_customer_sales AS (
    SELECT
        o.customer_id,
        DATE_TRUNC(
            'month', o.order_purchase_timestamp
        ) AS month,
        SUM(oi.price) AS monthly_spending
    FROM orders o
    JOIN order_items oi
        ON o.order_id = oi.order_id
    GROUP BY
        o.customer_id,
        DATE_TRUNC('month', o.order_purchase_timestamp)
),
comparison AS (
    SELECT
        customer_id,
        month,
        monthly_spending,
        LAG(monthly_spending) OVER (
            PARTITION BY customer_id
            ORDER BY month
        ) AS previous_month_spending
    FROM monthly_customer_sales
)
SELECT
    customer_id,
    month,
    previous_month_spending,
    monthly_spending
FROM comparison
WHERE monthly_spending > previous_month_spending
ORDER BY customer_id, month;



-- MINI PROJECT ASSIGNMENT 1

-- 1)The business wants to identify its 10 most valuable customers based on their total purchase amount.

SELECT
    c.customer_unique_id,
    SUM(oi.price + oi.freight_value) AS total_purchase
FROM customers c
JOIN orders o
    ON c.customer_id = o.customer_id
JOIN order_items oi
    ON o.order_id = oi.order_id
WHERE o.order_status = 'delivered'
GROUP BY c.customer_unique_id
ORDER BY total_purchase DESC
LIMIT 10;

-- 2)How much revenue did the e-commerce business generate each month?

SELECT
    DATE_TRUNC(
        'month',
        o.order_purchase_timestamp
    ) AS sales_month,

    SUM(oi.price + oi.freight_value) AS monthly_revenue

FROM orders o

JOIN order_items oi
    ON o.order_id = oi.order_id

WHERE o.order_status = 'delivered'

GROUP BY
    DATE_TRUNC(
        'month',
        o.order_purchase_timestamp
    )

ORDER BY sales_month;


--3)How much did sales increase or decrease compared with the same month in the previous year?

WITH monthly_sales AS (
    SELECT
        DATE_TRUNC(
            'month',
            o.order_purchase_timestamp
        ) AS sales_month,
        SUM(oi.price + oi.freight_value) AS revenue
    FROM orders o
    JOIN order_items oi
        ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY 1
),

calendar AS (
    SELECT GENERATE_SERIES(
        (SELECT MIN(sales_month) FROM monthly_sales),
        (SELECT MAX(sales_month) FROM monthly_sales),
        INTERVAL '1 month'
    ) AS sales_month
),

complete_sales AS (
    SELECT
        c.sales_month,
        COALESCE(m.revenue, 0) AS revenue
    FROM calendar c
    LEFT JOIN monthly_sales m
        ON c.sales_month = m.sales_month
),

yearly_comparison AS (
    SELECT
        sales_month,
        revenue,
        LAG(revenue, 12) OVER (
            ORDER BY sales_month
        ) AS previous_year_revenue
    FROM complete_sales
)

SELECT
    sales_month,
    revenue,
    previous_year_revenue,
    ROUND(
        (
            (revenue - previous_year_revenue)
            / NULLIF(previous_year_revenue, 0)
        ) * 100,
        2
    ) AS yoy_growth_percentage
FROM yearly_comparison
ORDER BY sales_month;

--4)Which 10 products generate the highest revenue for the e-commerce business?


SELECT
    p.product_id,
    p.product_category_name,
    COUNT(DISTINCT oi.order_id) AS total_orders,
    SUM(oi.price) AS total_revenue

FROM products p

JOIN order_items oi
    ON p.product_id = oi.product_id

JOIN orders o
    ON oi.order_id = o.order_id

WHERE o.order_status = 'delivered'

GROUP BY
    p.product_id,
    p.product_category_name

ORDER BY total_revenue DESC

LIMIT 10;


--5)Which customers have purchased more than once from the e-commerce platform?


SELECT
    c.customer_unique_id,
    COUNT(DISTINCT o.order_id) AS total_orders

FROM customers c

JOIN orders o
    ON c.customer_id = o.customer_id

WHERE o.order_status = 'delivered'

GROUP BY c.customer_unique_id

HAVING COUNT(DISTINCT o.order_id) > 1

ORDER BY total_orders DESC;

--6)How much does a customer spend on average per delivered order?

WITH order_values AS (
    SELECT
        o.order_id,
        SUM(oi.price + oi.freight_value) AS order_value

    FROM orders o

    JOIN order_items oi
        ON o.order_id = oi.order_id

    WHERE o.order_status = 'delivered'

    GROUP BY o.order_id
)

SELECT
    ROUND(AVG(order_value), 2) AS average_order_value
FROM order_values;

--7)Which month generated the highest revenue for the e-commerce business?

SELECT
    DATE_TRUNC(
        'month',
        o.order_purchase_timestamp
    ) AS sales_month,

    SUM(oi.price + oi.freight_value) AS total_sales

FROM orders o

JOIN order_items oi
    ON o.order_id = oi.order_id

WHERE o.order_status = 'delivered'

GROUP BY
    DATE_TRUNC(
        'month',
        o.order_purchase_timestamp
    )

ORDER BY total_sales DESC

LIMIT 1;


--8)What percentage of customers purchased more than once?

WITH customer_orders AS (
    SELECT
        c.customer_unique_id,
        COUNT(DISTINCT o.order_id) AS total_orders

    FROM customers c

    JOIN orders o
        ON c.customer_id = o.customer_id

    WHERE o.order_status = 'delivered'

    GROUP BY c.customer_unique_id
),

customer_summary AS (
    SELECT
        COUNT(*) AS total_customers,

        COUNT(*) FILTER (
            WHERE total_orders >= 2
        ) AS repeat_customers

    FROM customer_orders
)

SELECT
    total_customers,
    repeat_customers,

    ROUND(
        repeat_customers * 100.0 /
        NULLIF(total_customers, 0),
        2
    ) AS repeat_purchase_percentage

FROM customer_summary;


--9)Of the customers who first purchased in a particular month, how many returned to purchase in subsequent months?

WITH first_purchase AS (
    SELECT
        c.customer_unique_id,
        DATE_TRUNC(
            'month',
            MIN(o.order_purchase_timestamp)
        ) AS cohort_month
    FROM customers c
    JOIN orders o
        ON c.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
),

customer_activity AS (
    SELECT DISTINCT
        c.customer_unique_id,
        DATE_TRUNC(
            'month',
            o.order_purchase_timestamp
        ) AS activity_month
    FROM customers c
    JOIN orders o
        ON c.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
),

cohort_data AS (
    SELECT
        fp.cohort_month,
        ca.activity_month,
        fp.customer_unique_id,
        (
            EXTRACT(YEAR FROM ca.activity_month) -
            EXTRACT(YEAR FROM fp.cohort_month)
        ) * 12
        +
        (
            EXTRACT(MONTH FROM ca.activity_month) -
            EXTRACT(MONTH FROM fp.cohort_month)
        ) AS month_number
    FROM first_purchase fp
    JOIN customer_activity ca
        ON fp.customer_unique_id = ca.customer_unique_id
    WHERE ca.activity_month >= fp.cohort_month
),

cohort_counts AS (
    SELECT
        cohort_month,
        month_number,
        COUNT(DISTINCT customer_unique_id) AS customers
    FROM cohort_data
    GROUP BY cohort_month, month_number
),

cohort_sizes AS (
    SELECT
        cohort_month,
        COUNT(*) AS total_customers
    FROM first_purchase
    GROUP BY cohort_month
)

SELECT
    cc.cohort_month,
    cc.month_number,
    cc.customers,
    cs.total_customers,
    ROUND(
        cc.customers * 100.0 /
        cs.total_customers,
        2
    ) AS retention_percentage
FROM cohort_counts cc
JOIN cohort_sizes cs
    ON cc.cohort_month = cs.cohort_month
ORDER BY cc.cohort_month, cc.month_number;


--10)Who are the highest-spending customers, and what is their rank?

WITH customer_spending AS (
    SELECT
        c.customer_unique_id,
        SUM(oi.price + oi.freight_value) AS total_spending

    FROM customers c

    JOIN orders o
        ON c.customer_id = o.customer_id

    JOIN order_items oi
        ON o.order_id = oi.order_id

    WHERE o.order_status = 'delivered'

    GROUP BY c.customer_unique_id
)

SELECT
    customer_unique_id,
    total_spending,

    DENSE_RANK() OVER (
        ORDER BY total_spending DESC
    ) AS customer_rank

FROM customer_spending

ORDER BY customer_rank

LIMIT 20;
