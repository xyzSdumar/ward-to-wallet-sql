# Ward to Wallet: Hospital SQL Analysis

Where does a hospital make money, and where does it leak?

Most SQL practice projects stop at "show me all rows where...". I wanted to ask a harder question: if I was the hospital's data analyst, where would I tell the administrator the money is coming from, and where is it going missing? This project follows the money from the ward to the wallet using MySQL.

The data is a small sample database with 30 patients and 50 appointments, so the numbers are not real hospital figures. What matters here is the way I asked the questions and found the answers.

## The idea: from ward to wallet

A patient walks into a ward, meets a doctor, gets treated and pays a bill. I followed that path in four steps:

1. **Ward:** who are the patients and where do they come from?
2. **Doctor:** who treats them, and how well?
3. **Bill:** what does the treatment cost and how is it paid?
4. **Wallet:** which departments, doctors and patients bring in the most money, and where does money get stuck?

## The database

Four tables:

- Departments (8 rows)
- Doctors (10 rows)
- Patients (30 rows)
- Appointments (50 rows)

Doctors link to Departments. Appointments link to both Patients and Doctors.

## What I tried to find out

**Ward (patients)**
- How many patients come back, and how much more do they spend?
- Which age groups and cities matter most?
- Who are the top spenders?
- How many days pass between visits?

**Doctor**
- Who earns the most inside each department?
- Do higher rated doctors earn more?
- Do experienced doctors see more patients?
- Which doctors have no appointments at all?

**Bill and wallet**
- Which departments bring in the most revenue?
- How much revenue depends on insurance?
- How much money is stuck in cancelled and pending appointments?
- Which department should grow and which needs fixing?

I also ran data quality checks first, because results mean nothing if the data is wrong.

## What I found

- Cardiology and Orthopedics bring in about 55% of the revenue, and one doctor alone brings 34%.
- 60% of patients came back at least once, and they gave 77% of the revenue.
- More than half of the billing (about 55%) is paid by insurance.
- The top 10 patients give almost 60% of the revenue.
- Two of the ten doctors have no appointments, while Cardiology depends heavily on one doctor.
- ENT has the lowest rating and the lowest revenue.

The full list of insights, with what I would suggest to the hospital, is in the PDF report.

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
- Every department has only one doctor with appointments, so I could not compare doctors inside the same department.
- Two doctors (Dr. Arjun Patel and Dr. Meera Joshi) have no appointments at all, so I could not measure their revenue or ratings.
- Ratings exist only for completed visits, and some doctors have just 3 to 5 ratings, so I treated rating differences as weak evidence.

## What I want to do next

Use a bigger dataset and build a Power BI dashboard on top of these queries.

Syed Umar
