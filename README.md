# Flight Data Warehouse — Flight Performance Analysis

## Overview

This project implements a **Business Intelligence / Data Warehouse solution** for analyzing flight operational performance.

The solution extracts raw flight data from a CSV file, applies cleaning and type conversions using **SQL Server Integration Services (SSIS)**, loads the data incrementally into a staging table, and then feeds a dimensional **Data Warehouse** in SQL Server.

The final warehouse supports analysis of:

- flight punctuality;
- average delay;
- cancelled flights;
- diverted flights;
- airline performance;
- airport / route performance;
- aircraft and delay reason impact.

---

## Project Objective

The objective is to design and implement an ETL process capable of:

1. extracting flight data from a CSV source;
2. applying data cleaning and transformations;
3. loading only new records using an incremental technique;
4. storing validated data in a staging area;
5. loading dimensions and fact tables in a Data Warehouse;
6. preventing duplicate loads across executions;
7. preparing the data model for BI dashboards and KPI analysis.

---

## Business Process

The selected business process is:

> **Operational flight performance analysis**

The grain of the source and fact table is:

> **One row = one flight operation**

Each flight record contains operational information such as airline, flight number, origin, destination, scheduled and actual times, delay minutes, cancellation status, diversion status, aircraft information, and distance.

---

## Technologies Used

- **Microsoft Visual Studio**
- **SQL Server Integration Services (SSIS)**
- **SQL Server Management Studio (SSMS)**
- **Microsoft SQL Server**
- **T-SQL**
- **CSV / Flat File Source**
- **OLE DB Destination**
- **Data Warehouse dimensional modeling**

---

## Source Data

The source file is a CSV containing flight operation records.

Main fields:

```text
Airline
FlightNumber
Origin
Destination
ScheduledDeparture
ActualDeparture
ScheduledArrival
ActualArrival
DelayMinutes
DelayReason
Cancelled
Diverted
AircraftType
TailNumber
Distance
```

---

## Database Architecture

The project uses two SQL Server databases:

### 1. Staging Database

Database:

```sql
Staging
```

Main table:

```sql
Staging.dbo.FlightRaw
```

This table stores the cleaned raw flight records loaded by SSIS.

### 2. Data Warehouse Database

Database:

```sql
FlightDW
```

Schemas used:

```sql
dwh
etl
```

The `dwh` schema contains the dimensional model.

The `etl` schema contains ETL control and tracking tables.

---

## Data Warehouse Schema

The Data Warehouse is based on a star schema.

### Dimension Tables

```sql
FlightDW.dwh.DimAirline
FlightDW.dwh.DimAirport
FlightDW.dwh.DimAircraft
FlightDW.dwh.DimDate
FlightDW.dwh.DimDelayReason
```

### Fact Table

```sql
FlightDW.dwh.FactFlightOperations
```

The fact table stores measures and foreign keys to dimensions.

Main fact columns include:

```text
FlightFactKey
DepartureDateKey
ArrivalDateKey
AirlineKey
OriginAirportKey
DestinationAirportKey
AircraftKey
DelayReasonKey
FlightNumber
ScheduledDeparture
ActualDeparture
ScheduledArrival
ActualArrival
DelayMinutes
Distance
FlightCount
CancelledCount
DivertedCount
DepartureOnTimeFlag
ArrivalOnTimeFlag
DurationGapMinutes
LoadBatchID
LoadDate
```

---

## ETL Architecture

The implemented ETL follows a two-level architecture:

```text
CSV Source
   ↓
Staging Area
   ↓
Data Warehouse
```

Detailed flow:

```text
CSV Flight Data
      ↓
SSIS Data Flow
      ↓
Cleaning + Data Conversion
      ↓
Incremental Filter
      ↓
Staging.dbo.FlightRaw
      ↓
Load Dimensions
      ↓
Load FactFlightOperations
      ↓
Update Watermark
```

---

## SSIS Control Flow

The SSIS package contains the following main tasks:

```text
Get Previous Watermark
        ↓
Excel_DS_to_Staging
        ↓
Load DW Dimensions
        ↓
Load DW FactFlightOperations
        ↓
Update Watermark
```

### 1. Get Previous Watermark

Reads the last loaded `ScheduledDeparture` value from:

```sql
FlightDW.etl.ExtractWatermark
```

This value is stored in an SSIS variable:

```text
User::PreviousWatermark
```

### 2. Excel_DS_to_Staging

Main Data Flow responsible for reading and transforming the CSV file.

### 3. Load DW Dimensions

Loads new dimension members from staging into the Data Warehouse dimensions using T-SQL `MERGE`.

### 4. Load DW FactFlightOperations

Loads the fact table by joining staging records with dimension tables to retrieve surrogate keys.

### 5. Update Watermark

Updates the control table with the latest loaded `ScheduledDeparture`.

---

## SSIS Data Flow

The Data Flow contains:

```text
Flat File Source
   ↓
Derived Column
   ↓
Data Conversion
   ↓
Conditional Split
   ↓
OLE DB Destination
```

### Flat File Source

Reads the CSV source file.

### Derived Column

Creates cleaned or technical columns such as:

```text
DelayReason_Clean
Cancelled_Clean
Diverted_Clean
SourceFileName
```

### Data Conversion

Converts CSV text values into SQL-compatible types:

```text
datetime
int
bit
nvarchar
```

### Conditional Split

Implements the incremental filter.

Condition:

```text
!ISNULL([Copy of ScheduledDeparture]) 
&& [Copy of ScheduledDeparture] > @[User::PreviousWatermark]
```

Only rows newer than the previous watermark are sent to the destination.

### OLE DB Destination

Loads accepted rows into:

```sql
Staging.dbo.FlightRaw
```

---

## Incremental Loading Technique

The project uses the **DateTime High Water Mark** technique.

The watermark column is:

```sql
ScheduledDeparture
```

The control table is:

```sql
FlightDW.etl.ExtractWatermark
```

Table structure:

```sql
ProcessName
LastWatermark
LastRunDate
```

Incremental logic:

```text
1. Read LastWatermark from SQL Server.
2. Read the CSV file.
3. Keep only records where ScheduledDeparture > LastWatermark.
4. Load new rows into staging.
5. Load the Data Warehouse.
6. Update LastWatermark with the latest ScheduledDeparture.
```

This prevents old records from being reloaded during future executions.

---

## Data Warehouse Loading

After the staging load, the package loads the Data Warehouse.

### Dimension Loading

The task `Load DW Dimensions` inserts new members into:

```sql
DimAirline
DimAirport
DimAircraft
DimDate
DimDelayReason
```

The loading is done with `MERGE` statements to avoid duplicates.

Example logic:

```text
If the dimension member already exists → keep it.
If the dimension member does not exist → insert it.
```

### Fact Loading

The task `Load DW FactFlightOperations` loads the fact table by joining staging data with dimensions.

Example mapping:

```text
FlightRaw.Airline       → DimAirline.AirlineKey
FlightRaw.Origin        → DimAirport.AirportKey
FlightRaw.Destination   → DimAirport.AirportKey
FlightRaw.AircraftType  → DimAircraft.AircraftKey
FlightRaw.DelayReason   → DimDelayReason.DelayReasonKey
FlightRaw.Date          → DimDate.DateKey
```

The fact load also uses `MERGE` to prevent duplicate fact records.


## Key Performance Indicators

The warehouse supports the following KPIs:

| KPI | Logic |
|---|---|
| Total flights | `SUM(FlightCount)` |
| Average delay | `AVG(DelayMinutes)` |
| Cancellation rate | `SUM(CancelledCount) / SUM(FlightCount)` |
| Diversion rate | `SUM(DivertedCount) / SUM(FlightCount)` |
| Departure punctuality | `SUM(DepartureOnTimeFlag) / SUM(FlightCount)` |
| Arrival punctuality | `SUM(ArrivalOnTimeFlag) / SUM(FlightCount)` |
| Delay reasons | analysis by `DelayReason` |
| Airline performance | analysis by `AirlineName` |
| Route performance | analysis by origin and destination airports |

---

## Project Deliverables

The project includes:

```text
SSIS package
SQL Server staging table
SQL Server Data Warehouse schema
ETL watermark table
Dimension loading logic
Fact loading logic
PowerPoint presentation
README documentation
```

---

## Suggested Repository Structure

```text
flight-datawarehouse-project/
│
├── README.md
├── presentation/
│   └── Flight_DataWarehouse_PresentationVF_complete.pptx
│
├── ssis/
│   ├── Package.dtsx
│   └── Project.params
│
├── sql/
│   ├── create_databases.sql
│   ├── create_staging_tables.sql
│   ├── create_datawarehouse_schema.sql
│   ├── load_dimensions.sql
│   ├── load_fact_flight_operations.sql
│   └── validation_queries.sql
│
├── data/
│   └── flight_delays_sample.csv

```