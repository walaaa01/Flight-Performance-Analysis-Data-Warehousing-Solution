SELECT COUNT(*) AS NbRows
FROM Staging.dbo.FlightRaw;

SELECT MAX(ScheduledDeparture) AS MaxScheduledDeparture
FROM Staging.dbo.FlightRaw;

SELECT *
FROM FlightDW.etl.ExtractWatermark;