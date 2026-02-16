-- Database
create database sql_project;
use sql_project;

select * from orders order by delivery_delay_days desc;
select * from routes;
select * from deliveryagents;
select * from warehouses;
select * from shipment_track;

-- task1.1:-identifying duplicate record on basis of order id 
select Order_id,count(*) as orders from orders group by Order_id ; 
-- as per this there is no duplicate found;

-- task 1.2:-Replace null Traffic_Delay_Min with the average delay for that route. 
select * from routes where Traffic_Delay_Min='Null';
-- No null found but if found than this query is used
update routes r 
set Traffic_Delay_Min=(select Round(Avg(Traffic_Delay_Min),2) from routes 
where Route_ID=r.Route_ID and Traffic_Delay_Min is not null) 
where r.Traffic_Delay_Min is null;


-- tast 1.3:- Convert all date columns into YYYY-MM-DD format using SQL functions. 
ALTER TABLE Orders
MODIFY COLUMN Order_Date DATE,

MODIFY COLUMN Actual_Delivery_Date DATE,
MODIFY COLUMN Expected_Delivery_Date DATE;

ALTER TABLE shipment_track
MODIFY COLUMN Checkpoint_Time DATE;

ALTER TABLE warehouses
MODIFY COLUMN Dispatch_Time TIME;
 -- Now all dates column are in date format 

-- task 1.4:Ensure that no Actual_Delivery_Date is before Order_Date (flag such records). 
select * from orders where Actual_Delivery_Date<Order_Date;
-- No order found and else use this to flag
SELECT 
  Order_ID,
  Order_Date,
  Actual_Delivery_Date,
  CASE 
    WHEN Actual_Delivery_Date < Order_Date THEN 'Not_Valid'
    ELSE 'Valid'
  END AS Record_Status
FROM orders;


-- task 2.1:Calculate delivery delay (in days) for each order
SELECT 
  Order_ID,
  DATEDIFF(Actual_Delivery_Date, Expected_Delivery_Date) AS Delivery_Delay_Days
FROM Orders order by Delivery_Delay_Days desc;

-- task 2.2:Find Top 10 delayed routes based on average delay days. 
select orders.Route_id,routes.Start_Location,routes.End_Location,round(avg(orders.delivery_delay_days)) as Avg_delay_days from
orders join routes on orders.Route_ID=routes.Route_ID
group by orders.Route_id,routes.Start_Location,routes.End_Location
order by Avg_delay_days desc
limit 10;

-- task2.3:Use window functions to rank all orders by delay within each warehouse.
select Order_ID,orders.Warehouse_ID,warehouses.Location,delivery_delay_days,rank() over(partition by warehouse_ID order by delivery_delay_days) as delivery_rank
from orders join warehouses on orders.warehouse_id=warehouses.Warehouse_ID order by delivery_rank Asc;

-- task 3.1.1:For each route, calculate:Average delivery time (in days). 
select Route_ID,round(avg(datediff(Actual_Delivery_Date, Order_Date))) as Avg_delivery_time from orders group by Route_ID order by Avg_delivery_time desc;

-- task 3.1.2:For each route, calculate:Average traffic delay.
select Route_ID,Start_Location,End_Location,Round(avg(Traffic_Delay_Min)) as Avg_traffic_delay_min from routes 
group by Route_ID,Start_Location,End_Location order by Avg_traffic_delay_min desc;

-- task 3.1.3:For each route, calculate:Distance-to-time efficiency ratio: Distance_KM / Average_Travel_Time_Min.
Alter table routes add  distance_efficiency_ratio decimal;
set SQL_SAFE_UPDATES=0;
update routes set distance_efficiency_ratio=ROUND(Distance_KM / Average_Travel_Time_Min, 2);
select Route_ID,Distance_KM,Average_Travel_Time_Min,distance_efficiency_ratio from Routes order by distance_efficiency_ratio desc;

-- task3.2:Identify 3 routes with the worst efficiency ratio.
select Route_ID,Start_Location,End_Location,distance_efficiency_ratio from routes 
order by distance_efficiency_ratio Asc limit 3;

-- task 3.3: Find routes with >20% delayed shipments. 
select Route_ID ,(round(AVG(Delivery_Status = 'Delayed')*100,2)) as delay_percentage from orders
group by Route_ID having delay_percentage >20;

-- task 4.1:Find the top 3 warehouses with the highest average processing time. 
select Warehouse_ID,round(Avg(Processing_Time_Min),2) as processing_time from warehouses
group by Warehouse_ID order by processing_time desc limit 3;

-- task 4.2:Calculate total vs. delayed shipments for each warehouse. 
select Warehouse_ID,count(*)as total_shipment,sum(Delivery_Status='Delayed') as delayed_shipment
from orders group by Warehouse_Id order by delayed_shipment desc;

-- task 4.3: Use CTEs to find bottleneck warehouses where processing time > global average.
with globalavg as (
select avg(processing_time_min) as avg_processing_time
from warehouse
)
select warehouse_id, location, processing_time_min, avg_processing_time
from warehouse w 
 join globalavg ga on w.processing_time_min > ga.avg_processing_time
order by w.processing_time_min desc;

-- task 4.4:Rank warehouses based on on-time delivery percentage.
select 
Warehouse_ID,
count(*) as Total_Orders,
sum(Delivery_Status='On Time') as on_time_orders,
Round(Avg(Delivery_Status='On Time')*100,2) as on_time_orders_percentage,
rank() over(order by avg(Delivery_Status='On Time') desc) as Warehouse_Rank_for_time_orders
from orders
group by Warehouse_ID;

-- task 5.1:Rank agents (per route) by on-time delivery percentage  
select 
Agent.Route_ID,
Agent.Agent_ID,
count(*) as Total_Orders,
sum(o.Delivery_Status='On Time') as on_time_orders,
Round(Avg(o.Delivery_Status='On Time')*100,2) as on_time_orders_percentage,
rank() over(order by avg(o.Delivery_Status='On Time') desc) as Routes_Rank_for_time_orders
from orders o join deliveryagents Agent on o.Route_ID=Agent.Route_ID
group by Agent.Route_ID, Agent.Agent_ID;

-- task 5.2:Find agents with on-time % < 80%. 
select deliveryagents.Agent_id, ROUND(AVG(orders.Delivery_Status = 'On Time') * 100, 2) AS OnTime_Percentage
from orders join deliveryagents on orders.Route_ID=deliveryagents.Route_ID
group by  deliveryagents.Agent_id
having onTime_percentage<80
order by Agent_ID;

-- task 5.3: Compare average speed of top 5 vs bottom 5 agents using subqueries.
select
 'Top 5 Agents' as category,
round(avg( Avg_Speed_KM_HR),2) as Avg_speed
 from 
 (select Avg_Speed_KM_HR from deliveryagents order by Avg_Speed_KM_HR desc limit 5) as top5_agents
 union all
 select
 'Bottom 5 Agents' as category,
round(avg( Avg_Speed_KM_HR),2) as Avg_speed
 from 
 (select Avg_Speed_KM_HR from deliveryagents order by Avg_Speed_KM_HR Asc limit 5) as bottom5_agents;

-- task 6.1: For each order, list the last checkpoint and time.
select Order_ID,
  Checkpoint,
  Checkpoint_Time
  from 
  (select Order_Id,checkpoint,Checkpoint_Time, 
  ROW_NUMBER() OVER (PARTITION BY Order_ID ORDER BY Checkpoint_Time DESC, Checkpoint desc) as rn  
  from shipment_track group by Order_Id,checkpoint,Checkpoint_Time) as ranked
  where rn=1;

-- task 6.2:Find the most common delay reasons (excluding None). 
select Delay_Reason,
count(*) as delay_count
 from shipment_track 
 where Delay_Reason is not null and Delay_Reason <> 'None'
 group by Delay_Reason
 order by Delay_count desc;

-- task 6.3: Identify orders with >2 delayed checkpoints 
select Order_ID,
count(*) as Delayed_checkpoints
from shipment_track
where Delay_Reason is not null and Delay_Reason <> 'None'
group by Order_ID
having count(*)>2
order by Delayed_checkpoints desc;

-- task 7.1:Average Delivery Delay per Region (Start_Location). 
select routes.Start_Location,round(avg(datediff(orders.Actual_Delivery_Date,orders.Expected_Delivery_Date)),2) as Avg_Delay_Days
from orders join routes on orders.Route_ID=routes.Route_ID
where orders.Actual_Delivery_Date is not null and orders.Expected_Delivery_Date is not null
group by routes.Start_Location
order by Avg_Delay_days;

-- task 7.2:On-Time Delivery % = (Total On-Time Deliveries / Total Deliveries) * 100.
select Route_ID,round(
(sum(case when Delivery_Status='On Time' then 1 else 0 end)*100)/count(*)
) as 'On_Time_Deliery%' from orders
group by Route_ID
order by Route_ID Asc;

-- task 7.3:Average Traffic Delay per Route. 
select Route_ID,Round(avg(Traffic_Delay_Min),2) as Average_Traffic_Delay
from routes where Traffic_Delay_Min is not null
group by Route_ID
order by Average_Traffic_Delay desc;

