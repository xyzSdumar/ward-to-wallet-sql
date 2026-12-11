# Ward to Wallet: Hospital SQL Analysis

Where does a hospital make money, and where does it leak?

Most SQL practice projects stop at "show me all rows where...". I wanted to ask a harder question: if I was the hospital's data analyst, where would I tell the administrator the money is coming from, and where is it going missing? This project follows the money from the ward to the wallet using MySQL.

The data is a small sample database with 30 patients and 50 appointments, so the numbers are not real hospital figures. What matters here is the way I asked the questions and found the answers.

## What the database looks like

Four tables:

- Departments (8 rows)
- Doctors (10 rows)
- Patients (30 rows)
- Appointments (50 rows)

Doctors link to Departments. Appointments link to both Patients and Doctors.

## What I tried to find out

1. Where does the money come from? By department, doctor and payment mode.
2. Who are the patients that matter? Repeat patients, top spenders, age groups and cities.
3. How are the doctors doing? Ratings, workload and who has no appointments at all.
4. What is going wrong? Cancelled and pending appointments, and weak departments.

I also ran a few data quality checks first, because results mean nothing if the data is wrong.

## What I found

- Cardiology and Orthopedics bring in about 55% of the revenue, and one doctor alone brings 34%.
- 60% of patients came back at least once, and they gave 77% of the revenue.
- More than half of the billing is paid by insurance.
- The top 10 patients give almost 60% of the revenue.
- Two doctors have no appointments, while Cardiology depends heavily on one doctor.
- ENT has the lowest rating and the lowest revenue.

The full list of insights and what I would suggest to the hospital is in the PDF report.

## SQL I used

Joins and left joins, GROUP BY and HAVING, subqueries, CTEs, RANK, LAG, SUM OVER, CASE, COALESCE and date functions.

## Files

- `01_schema_and_data.sql` creates the tables and loads the data
- `02_business_analysis.sql` has all the queries
- `Hospital_SQL_Project_Report.pdf` has the results and explanation for each query

## How to run it

You need MySQL 8.0 or newer because I used CTEs and window functions. Run the first file, then run the queries from the second file one by one.

## Things I noticed about the data

- It is small, and no patient has more than 2 visits.
- Dates only cover 1 to 15 June and 1 to 11 July 2024, so I did not trust the month to month trend.
- Disease names are typed freely, so similar diseases get counted separately.

If I continue this project, I want to use a bigger dataset and build a Power BI dashboard on top of these queries.

Syed Umar
