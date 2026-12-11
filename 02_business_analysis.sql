USE hospital_db;

-- ============================================================
-- SECTION A: DATA QUALITY CHECKS
-- ============================================================
-- [A1] Row counts per table
SELECT 'Departments' AS tbl, COUNT(*) AS row_count FROM Departments
UNION ALL SELECT 'Doctors', COUNT(*) FROM Doctors
UNION ALL SELECT 'Patients', COUNT(*) FROM Patients
UNION ALL SELECT 'Appointments', COUNT(*) FROM Appointments;

-- [A2] Appointments by status and NULL ratings (ratings exist only for completed visits)
SELECT status, COUNT(*) AS appointments,
       SUM(rating IS NULL) AS null_ratings,
       SUM(treatment_cost) AS total_cost
FROM Appointments GROUP BY status;

-- [A3] Doctors with no appointments at all
SELECT d.doctor_id, d.doctor_name, dep.department_name
FROM Doctors d
JOIN Departments dep ON dep.department_id = d.department_id
LEFT JOIN Appointments a ON a.doctor_id = d.doctor_id
WHERE a.appointment_id IS NULL;

-- ============================================================
-- SECTION B: REVENUE (completed appointments only)
-- ============================================================
-- [B1] Revenue and share by department
SELECT dep.department_name,
       COUNT(*) AS visits,
       SUM(a.treatment_cost) AS revenue,
       ROUND(100 * SUM(a.treatment_cost) / SUM(SUM(a.treatment_cost)) OVER (), 1) AS revenue_pct
FROM Appointments a
JOIN Doctors d ON d.doctor_id = a.doctor_id
JOIN Departments dep ON dep.department_id = d.department_id
WHERE a.status = 'Completed'
GROUP BY dep.department_name
ORDER BY revenue DESC;

-- [B2] Revenue at risk from cancelled and pending appointments
SELECT status,
       COUNT(*) AS appointments,
       SUM(treatment_cost) AS value,
       ROUND(100 * SUM(treatment_cost) / (SELECT SUM(treatment_cost) FROM Appointments), 1) AS pct_of_all_billing
FROM Appointments
WHERE status <> 'Completed'
GROUP BY status;

-- [B3] Payment mode mix
SELECT payment_mode,
       COUNT(*) AS visits,
       SUM(treatment_cost) AS revenue,
       ROUND(AVG(treatment_cost), 0) AS avg_bill,
       ROUND(100 * SUM(treatment_cost) / SUM(SUM(treatment_cost)) OVER (), 1) AS revenue_pct
FROM Appointments
WHERE status = 'Completed'
GROUP BY payment_mode
ORDER BY revenue DESC;

-- [B4] Monthly revenue and month-over-month change (July is a partial month: 1-11 July)
WITH monthly AS (
    SELECT DATE_FORMAT(appointment_date, '%Y-%m') AS month,
           COUNT(*) AS visits,
           SUM(treatment_cost) AS revenue
    FROM Appointments
    WHERE status = 'Completed'
    GROUP BY DATE_FORMAT(appointment_date, '%Y-%m')
)
SELECT month, visits, revenue,
       LAG(revenue) OVER (ORDER BY month) AS prev_month_revenue,
       ROUND(100 * (revenue - LAG(revenue) OVER (ORDER BY month))
             / LAG(revenue) OVER (ORDER BY month), 1) AS mom_change_pct
FROM monthly;

-- ============================================================
-- SECTION C: PATIENTS
-- ============================================================
-- [C1] Repeat vs one-time patients (completed visits)
WITH patient_visits AS (
    SELECT patient_id, COUNT(*) AS visits, SUM(treatment_cost) AS spend
    FROM Appointments
    WHERE status = 'Completed'
    GROUP BY patient_id
)
SELECT CASE WHEN visits > 1 THEN 'Repeat' ELSE 'One-time' END AS patient_type,
       COUNT(*) AS patients,
       SUM(visits) AS visits,
       SUM(spend) AS revenue,
       ROUND(AVG(spend), 0) AS avg_spend_per_patient
FROM patient_visits
GROUP BY CASE WHEN visits > 1 THEN 'Repeat' ELSE 'One-time' END;

-- [C2] Top 10 patients by spend with cumulative revenue share (loyalty programme list)
WITH spend AS (
    SELECT p.patient_id, p.patient_name, p.city, SUM(a.treatment_cost) AS total_spend,
           COUNT(*) AS visits
    FROM Appointments a
    JOIN Patients p ON p.patient_id = a.patient_id
    WHERE a.status = 'Completed'
    GROUP BY p.patient_id, p.patient_name, p.city
)
SELECT patient_name, city, visits, total_spend,
       RANK() OVER (ORDER BY total_spend DESC) AS spend_rank,
       ROUND(100 * SUM(total_spend) OVER (ORDER BY total_spend DESC
             ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) / SUM(total_spend) OVER (), 1) AS cumulative_pct
FROM spend
ORDER BY total_spend DESC
LIMIT 10;

-- [C3] Days between a patient's visits (follow-up gap)
WITH visits AS (
    SELECT patient_id, appointment_date,
           LAG(appointment_date) OVER (PARTITION BY patient_id ORDER BY appointment_date) AS prev_visit
    FROM Appointments
    WHERE status = 'Completed'
)
SELECT COUNT(*) AS return_visits,
       MIN(DATEDIFF(appointment_date, prev_visit)) AS min_gap_days,
       ROUND(AVG(DATEDIFF(appointment_date, prev_visit)), 1) AS avg_gap_days,
       MAX(DATEDIFF(appointment_date, prev_visit)) AS max_gap_days
FROM visits
WHERE prev_visit IS NOT NULL;

-- [C4] Age group analysis
SELECT CASE WHEN p.age < 30 THEN 'Under 30'
            WHEN p.age BETWEEN 30 AND 44 THEN '30-44'
            ELSE '45 and above' END AS age_group,
       COUNT(*) AS visits,
       COUNT(DISTINCT p.patient_id) AS patients,
       SUM(a.treatment_cost) AS revenue,
       ROUND(AVG(a.treatment_cost), 0) AS avg_bill
FROM Appointments a
JOIN Patients p ON p.patient_id = a.patient_id
WHERE a.status = 'Completed'
GROUP BY CASE WHEN p.age < 30 THEN 'Under 30'
              WHEN p.age BETWEEN 30 AND 44 THEN '30-44'
              ELSE '45 and above' END
ORDER BY avg_bill DESC;

-- [C5] City-wise patients and revenue
SELECT p.city,
       COUNT(DISTINCT p.patient_id) AS patients,
       SUM(a.treatment_cost) AS revenue,
       ROUND(SUM(a.treatment_cost) / COUNT(DISTINCT p.patient_id), 0) AS revenue_per_patient
FROM Patients p
JOIN Appointments a ON a.patient_id = p.patient_id AND a.status = 'Completed'
GROUP BY p.city
ORDER BY revenue DESC
LIMIT 6;

-- ============================================================
-- SECTION D: DOCTOR PERFORMANCE
-- ============================================================
-- [D1] Doctor revenue rank inside each department (includes doctors with zero visits)
SELECT dep.department_name, d.doctor_name,
       COUNT(a.appointment_id) AS visits,
       COALESCE(SUM(a.treatment_cost), 0) AS revenue,
       RANK() OVER (PARTITION BY dep.department_id
                    ORDER BY COALESCE(SUM(a.treatment_cost), 0) DESC) AS rank_in_dept
FROM Doctors d
JOIN Departments dep ON dep.department_id = d.department_id
LEFT JOIN Appointments a ON a.doctor_id = d.doctor_id AND a.status = 'Completed'
GROUP BY dep.department_id, dep.department_name, d.doctor_id, d.doctor_name
ORDER BY dep.department_name, rank_in_dept;

-- [D2] Rating vs revenue per doctor
SELECT d.doctor_name, d.experience_years, d.consultation_fee,
       COUNT(*) AS visits,
       ROUND(AVG(a.rating), 2) AS avg_rating,
       SUM(a.treatment_cost) AS revenue,
       ROUND(AVG(a.treatment_cost), 0) AS avg_bill
FROM Doctors d
JOIN Appointments a ON a.doctor_id = d.doctor_id AND a.status = 'Completed'
GROUP BY d.doctor_id, d.doctor_name, d.experience_years, d.consultation_fee
ORDER BY avg_rating DESC, revenue DESC;

-- [D3] Doctors rated below the hospital average
SELECT d.doctor_name, ROUND(AVG(a.rating), 2) AS avg_rating, COUNT(*) AS rated_visits
FROM Doctors d
JOIN Appointments a ON a.doctor_id = d.doctor_id
WHERE a.rating IS NOT NULL
GROUP BY d.doctor_id, d.doctor_name
HAVING AVG(a.rating) < (SELECT AVG(rating) FROM Appointments WHERE rating IS NOT NULL)
ORDER BY avg_rating;

-- [D4] Doctor workload by experience band
SELECT CASE WHEN d.experience_years < 10 THEN 'Under 10 yrs'
            WHEN d.experience_years BETWEEN 10 AND 13 THEN '10-13 yrs'
            ELSE '14+ yrs' END AS experience_band,
       COUNT(DISTINCT d.doctor_id) AS doctors,
       COUNT(a.appointment_id) AS visits,
       ROUND(COUNT(a.appointment_id) / COUNT(DISTINCT d.doctor_id), 1) AS visits_per_doctor,
       COALESCE(SUM(a.treatment_cost), 0) AS revenue
FROM Doctors d
LEFT JOIN Appointments a ON a.doctor_id = d.doctor_id AND a.status = 'Completed'
GROUP BY CASE WHEN d.experience_years < 10 THEN 'Under 10 yrs'
              WHEN d.experience_years BETWEEN 10 AND 13 THEN '10-13 yrs'
              ELSE '14+ yrs' END
ORDER BY visits_per_doctor DESC;

-- ============================================================
-- SECTION E: OPERATIONS
-- ============================================================
-- [E1] Cancellation and pending rate by doctor
SELECT d.doctor_name, dep.department_name,
       COUNT(*) AS booked,
       SUM(a.status = 'Cancelled') AS cancelled,
       SUM(a.status = 'Pending') AS pending,
       ROUND(100 * SUM(a.status <> 'Completed') / COUNT(*), 1) AS not_completed_pct
FROM Appointments a
JOIN Doctors d ON d.doctor_id = a.doctor_id
JOIN Departments dep ON dep.department_id = d.department_id
GROUP BY d.doctor_id, d.doctor_name, dep.department_name
HAVING SUM(a.status <> 'Completed') > 0;

-- [E2] Most common diseases and highest-cost conditions
SELECT disease, COUNT(*) AS cases, SUM(treatment_cost) AS revenue, ROUND(AVG(treatment_cost), 0) AS avg_bill
FROM Appointments
WHERE status = 'Completed'
GROUP BY disease
ORDER BY revenue DESC
LIMIT 8;

-- [E3] Busiest weekdays
SELECT DAYNAME(appointment_date) AS weekday, COUNT(*) AS visits, SUM(treatment_cost) AS revenue
FROM Appointments
WHERE status = 'Completed'
GROUP BY DAYNAME(appointment_date), DAYOFWEEK(appointment_date)
ORDER BY DAYOFWEEK(appointment_date);

-- [E4] Department scorecard: demand, quality, revenue, ranked together
WITH dept AS (
    SELECT dep.department_name,
           COUNT(*) AS visits,
           ROUND(AVG(a.rating), 2) AS avg_rating,
           SUM(a.treatment_cost) AS revenue,
           COUNT(DISTINCT d.doctor_id) AS active_doctors
    FROM Appointments a
    JOIN Doctors d ON d.doctor_id = a.doctor_id
    JOIN Departments dep ON dep.department_id = d.department_id
    WHERE a.status = 'Completed'
    GROUP BY dep.department_name
)
SELECT department_name, visits, avg_rating, revenue, active_doctors,
       RANK() OVER (ORDER BY visits DESC)     AS demand_rank,
       RANK() OVER (ORDER BY avg_rating DESC) AS quality_rank,
       RANK() OVER (ORDER BY revenue DESC)    AS revenue_rank,
       RANK() OVER (ORDER BY visits DESC) + RANK() OVER (ORDER BY avg_rating DESC)
       + RANK() OVER (ORDER BY revenue DESC)  AS total_rank_score
FROM dept
ORDER BY total_rank_score;

-- ============================================================
-- SECTION F: ANSWERS TO THE BUSINESS / CHALLENGE QUESTIONS (41-50)
-- ============================================================
-- [Q41] City with the most patients
SELECT city, COUNT(*) AS patient_count FROM Patients GROUP BY city ORDER BY patient_count DESC LIMIT 1;

-- [Q42] Doctor with the highest treatment revenue
SELECT d.doctor_name, SUM(a.treatment_cost) AS revenue
FROM Doctors d JOIN Appointments a ON a.doctor_id = d.doctor_id
WHERE a.status = 'Completed'
GROUP BY d.doctor_id, d.doctor_name ORDER BY revenue DESC LIMIT 1;

-- [Q43] Department with the most appointments
SELECT dep.department_name, COUNT(*) AS appointments
FROM Appointments a
JOIN Doctors d ON d.doctor_id = a.doctor_id
JOIN Departments dep ON dep.department_id = d.department_id
GROUP BY dep.department_name ORDER BY appointments DESC LIMIT 1;

-- [Q44] Patients with the highest number of visits (ties shown)
SELECT p.patient_name, COUNT(*) AS visits
FROM Patients p JOIN Appointments a ON a.patient_id = p.patient_id
GROUP BY p.patient_id, p.patient_name
HAVING COUNT(*) = (SELECT MAX(c) FROM (SELECT COUNT(*) AS c FROM Appointments GROUP BY patient_id) t);

-- [Q45] Most commonly treated disease
SELECT disease, COUNT(*) AS cases FROM Appointments GROUP BY disease ORDER BY cases DESC, disease LIMIT 3;

-- [Q46] Patients who consulted more than one doctor
SELECT p.patient_name, COUNT(DISTINCT a.doctor_id) AS doctors_consulted
FROM Patients p JOIN Appointments a ON a.patient_id = p.patient_id
GROUP BY p.patient_id, p.patient_name
HAVING COUNT(DISTINCT a.doctor_id) > 1;

-- [Q47] Doctors who never received a rating below 4
SELECT d.doctor_name, MIN(a.rating) AS lowest_rating
FROM Doctors d JOIN Appointments a ON a.doctor_id = d.doctor_id
WHERE a.status = 'Completed'
GROUP BY d.doctor_id, d.doctor_name
HAVING MIN(a.rating) >= 4;

-- [Q48] Doctor who treated the most unique patients
SELECT d.doctor_name, COUNT(DISTINCT a.patient_id) AS unique_patients
FROM Doctors d JOIN Appointments a ON a.doctor_id = d.doctor_id
GROUP BY d.doctor_id, d.doctor_name ORDER BY unique_patients DESC LIMIT 3;

-- [Q49] Departments with average cost above the hospital average
SELECT dep.department_name, ROUND(AVG(a.treatment_cost), 0) AS avg_cost
FROM Appointments a
JOIN Doctors d ON d.doctor_id = a.doctor_id
JOIN Departments dep ON dep.department_id = d.department_id
GROUP BY dep.department_name
HAVING AVG(a.treatment_cost) > (SELECT AVG(treatment_cost) FROM Appointments)
ORDER BY avg_cost DESC;

-- [Q50] Loyal patients: at least 3 visits AND total cost above 10,000
SELECT p.patient_name, COUNT(*) AS visits, SUM(a.treatment_cost) AS total_cost
FROM Patients p JOIN Appointments a ON a.patient_id = p.patient_id
GROUP BY p.patient_id, p.patient_name
HAVING COUNT(*) >= 3 AND SUM(a.treatment_cost) > 10000;
