# 🕵️‍♀️ FraudTrace — Bank Fraud Detection System

A SQL-based fraud detection engine built for **ProStackHub's SQL & DBMS Internship**, using recursive queries, self-joins, and window functions — entirely inside the database, no application-layer logic.

## 📌 Project Overview

FraudTrace simulates a banking transfer network across **70 accounts**, **60 customers**, and **8 branches**, seeded with realistic transaction noise plus **intentional fraud patterns** for the detection queries to catch:

- 🔗 **Laundering chains** — money hopping through multiple accounts in quick succession
- 🔁 **Cyclic transfers** — funds looping back to the origin account
- ⚡ **Structuring** — many small rapid transfers between the same two accounts
- 📈 **Sudden spikes** — an account's transaction volume jumping far above its own history

## 🗂 Database Schema

| Table | Purpose |
|---|---|
| `Branches` | Bank branch details |
| `Customers` | Customer profiles |
| `Accounts` | Bank accounts, linked to customers & branches |
| `Transfers` | All money transfers between accounts |

### Entity Relationship Diagram
![ERD](screenshots/erd.jpg)

## 🔗 Referential Integrity (ON DELETE Justification)

| Relationship | Rule | Reason |
|---|---|---|
| Customer → Accounts | `RESTRICT` | Can't delete a customer who still owns accounts |
| Branch → Accounts | `CASCADE` | Closing a branch closes its accounts |
| Account → Transfers (From/To) | `RESTRICT` | Full transaction history must be preserved for audits |

## 🔍 Detection Queries

| # | Technique | What it catches |
|---|---|---|
| Q1 | **Recursive CTE** | Multi-hop transfer chains (money laundering pattern), with cycle-safe termination |
| Q2 | **Self-Join** | Rapid repeated transfers between the same account pair (structuring) |
| Q3 | **Window Functions** | Accounts whose daily volume spikes above their own historical average |
| Q4 | Bonus | Top 10 accounts by total outgoing transfer volume |

### Screenshots

| Query | Screenshot |
|---|---|
| Schema structure | `screenshots/structure.png` |
| Seed data execution | `screenshots/seed.png` |
| Q1 — Recursive CTE result | `screenshots/q1_recursive_cte.png` |
| Q1 — Query plan (EXPLAIN) | `screenshots/q1_explain.png` |
| Q2 — Self-join result | `screenshots/q2_selfjoin.png` |
| Q3 — Window function result | `screenshots/q3_window.png` |
| Q3 — Query plan (EXPLAIN) | `screenshots/q3_explain.png` |
| Q4 — Top 10 accounts | `screenshots/q4_top10.png` |

## 🛠 Tech Stack
- **Database:** MySQL (phpMyAdmin)
- **ERD Tool:** draw.io
- **Language:** SQL (Recursive CTEs, Window Functions, Self-Joins)

## 📁 Repository Structure
```
ProStackHub_FraudTrace/
├── FraudTrace.sql          # Full schema + seed data + fraud patterns + detection queries
├── screenshots/             # ERD + query result screenshots
├── README.md
├── LICENSE
└── .gitignore
```

## 🚀 How to Run
1. Create a new database in phpMyAdmin/MySQL: `fraudtrace`
2. Import `FraudTrace.sql`
3. Run each detection query (Q1–Q4) individually to see fraud patterns surface

## 🎥 Walkthrough Video
[Link to LinkedIn video walkthrough]

## 👩‍💻 Author
**Aqeela Ijaz**
BSIT Student, UMT Lahore | Full Stack Developer | Graphic Designer
Built as part of the ProStackHub SQL & DBMS Internship (2026)

## 📄 License
This project is licensed under the MIT License — see the [LICENSE](LICENSE) file for details.
