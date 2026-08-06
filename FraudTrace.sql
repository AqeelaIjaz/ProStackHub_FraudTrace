-- ============================================================
-- ProStackHub Internship - Task 4: FraudTrace
-- Bank Fraud Detection System
-- Author: Aqeela Ijaz
-- ============================================================

DROP TABLE IF EXISTS Transfers;
DROP TABLE IF EXISTS Accounts;
DROP TABLE IF EXISTS Customers;
DROP TABLE IF EXISTS Branches;

-- ============================================================
-- 1. BRANCHES TABLE
-- ============================================================
CREATE TABLE Branches (
    BranchID   INT AUTO_INCREMENT PRIMARY KEY,
    BranchName VARCHAR(100) NOT NULL,
    City       VARCHAR(80)  NOT NULL
);

-- ============================================================
-- 2. CUSTOMERS TABLE
-- ============================================================
CREATE TABLE Customers (
    CustomerID INT AUTO_INCREMENT PRIMARY KEY,
    FullName   VARCHAR(150) NOT NULL,
    CNIC       VARCHAR(20)  NOT NULL UNIQUE,
    Phone      VARCHAR(30),
    Email      VARCHAR(150)
);

-- ============================================================
-- 3. ACCOUNTS TABLE
-- ============================================================
CREATE TABLE Accounts (
    AccountID   INT AUTO_INCREMENT PRIMARY KEY,
    CustomerID  INT NOT NULL,
    BranchID    INT NOT NULL,
    AccountType VARCHAR(30) NOT NULL DEFAULT 'SAVINGS',
    Balance     DECIMAL(14,2) NOT NULL DEFAULT 0,
    CreatedDate DATE NOT NULL DEFAULT (CURRENT_DATE),

    -- RESTRICT: don't delete a customer while they still own accounts
    FOREIGN KEY (CustomerID) REFERENCES Customers(CustomerID)
        ON DELETE RESTRICT ON UPDATE CASCADE,

    -- CASCADE: if a branch closes, its accounts move/close with it in this simplified model
    FOREIGN KEY (BranchID) REFERENCES Branches(BranchID)
        ON DELETE CASCADE ON UPDATE CASCADE
);

-- ============================================================
-- 4. TRANSFERS TABLE
-- ============================================================
CREATE TABLE Transfers (
    TransferID       INT AUTO_INCREMENT PRIMARY KEY,
    FromAccountID    INT NOT NULL,
    ToAccountID      INT NOT NULL,
    Amount           DECIMAL(14,2) NOT NULL,
    TransferTimestamp DATETIME NOT NULL,

    -- RESTRICT: preserve full transaction history even if an account is closed
    FOREIGN KEY (FromAccountID) REFERENCES Accounts(AccountID)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    FOREIGN KEY (ToAccountID) REFERENCES Accounts(AccountID)
        ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX idx_transfers_from ON Transfers(FromAccountID);
CREATE INDEX idx_transfers_to ON Transfers(ToAccountID);
CREATE INDEX idx_transfers_time ON Transfers(TransferTimestamp);

-- ============================================================
-- SEED DATA
-- ============================================================

-- 8 Branches
INSERT INTO Branches (BranchName, City) VALUES
('Gulberg Branch', 'Lahore'),
('DHA Branch', 'Lahore'),
('Clifton Branch', 'Karachi'),
('Saddar Branch', 'Karachi'),
('Blue Area Branch', 'Islamabad'),
('Cantt Branch', 'Rawalpindi'),
('Model Town Branch', 'Faisalabad'),
('Cantt Branch', 'Multan');

-- 60 Customers
DELIMITER $$
CREATE PROCEDURE SeedCustomers()
BEGIN
    DECLARE i INT DEFAULT 1;
    WHILE i <= 60 DO
        INSERT INTO Customers (FullName, CNIC, Phone, Email)
        VALUES (
            CONCAT('Customer ', i),
            CONCAT('35202-', LPAD(i,7,'0'), '-1'),
            CONCAT('0300-', LPAD(1000000 + i, 7, '0')),
            CONCAT('customer', i, '@mail.com')
        );
        SET i = i + 1;
    END WHILE;
END$$
DELIMITER ;
CALL SeedCustomers();
DROP PROCEDURE SeedCustomers;

-- 70 Accounts (some customers have 2 accounts)
DELIMITER $$
CREATE PROCEDURE SeedAccounts()
BEGIN
    DECLARE i INT DEFAULT 1;
    WHILE i <= 70 DO
        INSERT INTO Accounts (CustomerID, BranchID, AccountType, Balance, CreatedDate)
        VALUES (
            1 + FLOOR(RAND() * 60),
            1 + FLOOR(RAND() * 8),
            ELT(1 + (i % 2), 'SAVINGS', 'CURRENT'),
            ROUND(5000 + RAND() * 495000, 2),
            DATE_SUB(CURDATE(), INTERVAL FLOOR(RAND()*700) DAY)
        );
        SET i = i + 1;
    END WHILE;
END$$
DELIMITER ;
CALL SeedAccounts();
DROP PROCEDURE SeedAccounts;

-- Normal random transfers (background "noise" transactions - 300 of them)
DELIMITER $$
CREATE PROCEDURE SeedNormalTransfers()
BEGIN
    DECLARE i INT DEFAULT 1;
    DECLARE fromAcc INT;
    DECLARE toAcc INT;
    WHILE i <= 300 DO
        SET fromAcc = 1 + FLOOR(RAND() * 70);
        SET toAcc = 1 + FLOOR(RAND() * 70);
        IF fromAcc != toAcc THEN
            INSERT INTO Transfers (FromAccountID, ToAccountID, Amount, TransferTimestamp)
            VALUES (
                fromAcc, toAcc,
                ROUND(500 + RAND() * 49500, 2),
                DATE_SUB(NOW(), INTERVAL FLOOR(RAND()*180) DAY) - INTERVAL FLOOR(RAND()*24) HOUR
            );
        END IF;
        SET i = i + 1;
    END WHILE;
END$$
DELIMITER ;
CALL SeedNormalTransfers();
DROP PROCEDURE SeedNormalTransfers;

-- ------------------------------------------------------------
-- INTENTIONAL FRAUD PATTERNS (for the queries below to detect)
-- ------------------------------------------------------------

-- Pattern A: Linear laundering chain  1 -> 2 -> 3 -> 4 -> 5  (money moved fast, hop by hop)
INSERT INTO Transfers (FromAccountID, ToAccountID, Amount, TransferTimestamp) VALUES
(1, 2, 100000.00, '2026-07-01 09:00:00'),
(2, 3, 98000.00,  '2026-07-01 09:15:00'),
(3, 4, 96500.00,  '2026-07-01 09:40:00'),
(4, 5, 95000.00,  '2026-07-01 10:05:00');

-- Pattern B: Cyclic chain  10 -> 11 -> 12 -> 10  (tests that recursive CTE terminates, no infinite loop)
INSERT INTO Transfers (FromAccountID, ToAccountID, Amount, TransferTimestamp) VALUES
(10, 11, 50000.00, '2026-07-02 11:00:00'),
(11, 12, 49000.00, '2026-07-02 11:20:00'),
(12, 10, 48000.00, '2026-07-02 11:45:00');

-- Pattern C: Structuring - many small rapid transfers between SAME two accounts within minutes
INSERT INTO Transfers (FromAccountID, ToAccountID, Amount, TransferTimestamp) VALUES
(20, 21, 9500.00, '2026-07-03 14:00:00'),
(20, 21, 9700.00, '2026-07-03 14:04:00'),
(20, 21, 9200.00, '2026-07-03 14:07:00'),
(20, 21, 9800.00, '2026-07-03 14:09:00');

-- Pattern D: Sudden spike - account 30 normally transacts small amounts, then one day has a huge spike
INSERT INTO Transfers (FromAccountID, ToAccountID, Amount, TransferTimestamp) VALUES
(30, 31, 3000.00, '2026-06-01 10:00:00'),
(30, 32, 2500.00, '2026-06-05 10:00:00'),
(30, 33, 2800.00, '2026-06-10 10:00:00'),
(30, 34, 3100.00, '2026-06-15 10:00:00'),
(30, 35, 250000.00, '2026-07-04 10:00:00');  -- spike day

-- ============================================================
-- FRAUD DETECTION QUERIES
-- ============================================================

-- ------------------------------------------------------------
-- Q1: RECURSIVE CTE - trace multi-hop transfer chains (money laundering pattern)
-- Uses a path string to detect and stop on cycles (prevents infinite loop)
-- ------------------------------------------------------------
WITH RECURSIVE TransferChain AS (
    -- Anchor: every transfer is a starting point
    SELECT
        FromAccountID AS StartAccount,
        FromAccountID AS CurrentAccount,
        ToAccountID   AS NextAccount,
        Amount,
        TransferTimestamp,
        1 AS HopNumber,
        CAST(CONCAT(FromAccountID, '->', ToAccountID) AS CHAR(500)) AS Path
    FROM Transfers

    UNION ALL

    -- Recursive step: extend the chain only if the next account hasn't already appeared (no cycles)
    SELECT
        tc.StartAccount,
        t.FromAccountID,
        t.ToAccountID,
        t.Amount,
        t.TransferTimestamp,
        tc.HopNumber + 1,
        CONCAT(tc.Path, '->', t.ToAccountID)
    FROM TransferChain tc
    JOIN Transfers t
        ON t.FromAccountID = tc.NextAccount
       AND t.TransferTimestamp > tc.TransferTimestamp                 -- money must move forward in time
    WHERE tc.HopNumber < 5                                            -- depth limit (also guards against runaway recursion)
      AND FIND_IN_SET(t.ToAccountID, REPLACE(tc.Path, '->', ',')) = 0 -- stop if account already visited (breaks cycles)
)
SELECT StartAccount, Path, HopNumber, Amount, TransferTimestamp
FROM TransferChain
WHERE HopNumber >= 3   -- only show chains 3+ hops long (real laundering signal)
ORDER BY StartAccount, HopNumber;

-- ------------------------------------------------------------
-- Q2: SELF-JOIN - flag transfers between the SAME pair of accounts within a short time window (10 minutes)
-- ------------------------------------------------------------
SELECT
    t1.TransferID AS Transfer1, t2.TransferID AS Transfer2,
    t1.FromAccountID, t1.ToAccountID,
    t1.Amount AS Amount1, t2.Amount AS Amount2,
    t1.TransferTimestamp AS Time1, t2.TransferTimestamp AS Time2,
    TIMESTAMPDIFF(MINUTE, t1.TransferTimestamp, t2.TransferTimestamp) AS MinutesApart
FROM Transfers t1
JOIN Transfers t2
    ON t1.FromAccountID = t2.FromAccountID
   AND t1.ToAccountID   = t2.ToAccountID
   AND t1.TransferID    < t2.TransferID
   AND TIMESTAMPDIFF(MINUTE, t1.TransferTimestamp, t2.TransferTimestamp) BETWEEN 0 AND 10
ORDER BY t1.FromAccountID, t1.TransferTimestamp;

-- ------------------------------------------------------------
-- Q3: WINDOW FUNCTIONS - flag accounts whose transaction volume spikes above their own historical baseline
-- (baseline = average + 2*stddev of that account's own daily outgoing totals, computed entirely in SQL)
-- ------------------------------------------------------------
WITH DailyTotals AS (
    SELECT
        FromAccountID AS AccountID,
        DATE(TransferTimestamp) AS TxnDate,
        SUM(Amount) AS DailyTotal
    FROM Transfers
    GROUP BY FromAccountID, DATE(TransferTimestamp)
),
WithBaseline AS (
    SELECT
        AccountID,
        TxnDate,
        DailyTotal,
        AVG(DailyTotal) OVER (PARTITION BY AccountID) AS AvgDaily,
        STDDEV(DailyTotal) OVER (PARTITION BY AccountID) AS StdDevDaily
    FROM DailyTotals
)
SELECT
    AccountID, TxnDate, DailyTotal, ROUND(AvgDaily,2) AS AvgDaily, ROUND(StdDevDaily,2) AS StdDevDaily,
    ROUND(AvgDaily + 2*StdDevDaily, 2) AS SpikeThreshold
FROM WithBaseline
WHERE DailyTotal > (AvgDaily + 2*StdDevDaily)
ORDER BY DailyTotal DESC;

-- ------------------------------------------------------------
-- Q4 (bonus): Top 10 accounts by total outgoing transfer volume
-- ------------------------------------------------------------
SELECT a.AccountID, c.FullName, SUM(t.Amount) AS TotalSent
FROM Transfers t
JOIN Accounts a ON a.AccountID = t.FromAccountID
JOIN Customers c ON c.CustomerID = a.CustomerID
GROUP BY a.AccountID, c.FullName
ORDER BY TotalSent DESC
LIMIT 10;

-- ------------------------------------------------------------
-- QUERY PLANS (for documentation - run these separately and screenshot the output)
-- ------------------------------------------------------------
-- EXPLAIN <paste Q1 recursive CTE here>
-- EXPLAIN <paste Q3 window function query here>
