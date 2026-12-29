# Olist Delivery & Customer Experience Analytics

**Intermediate data analyst portfolio project** | Python / pandas • SQL (CTEs & window functions) • Power BI / DAX

## Dataset Access

The original dataset is available on Kaggle:

[Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce)

Due to file size limitations, the original and cleaned datasets are not included in this repository.

To reproduce the analysis:

1. Download the original dataset from Kaggle.
2. Extract the required CSV files into the `SourceData` folder.
3. Execute the Jupyter Notebook to clean, transform, and generate the analytical datasets.
4. Import the generated SQL staging tables into Microsoft SQL Server.
5. Execute the SQL queries and open the Power BI project.

The dataset is attributed to Olist under the CC BY-NC-SA 4.0 license.

## Business problem

Analyze historical e-commerce delivery operations, identify geographic and seller-order risk, compare reviews by delivery outcome, reconcile recorded payments and measure mature 90-day observed repeat-purchase cohorts.

## Data source and scope

[Olist Brazilian E-Commerce Public Dataset](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce), version 2, last updated **October 1, 2021**. Olist's source is real anonymized historical commercial data, not current operational performance. The original archive spans 2016–2018. Analysis scope: orders purchased **January 1, 2017 through August 31, 2018**, inclusive (20 observed purchase months). Five selected source tables, 514,642 original rows, reduced to the required columns; the archive also contains unused tables. Attribution, file checksums and data license are in `SourceData/SOURCE.json`.

**License:** Source data and derived data in this package are attributed to Olist and provided under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/). Column subsets, date scoping, review deduplication, joins and aggregates are modifications. Use for noncommercial portfolio/educational purposes; retain attribution, license and modification notice when sharing adapted data. The source archive is available on Kaggle.

## Key results

| Metric | Result |
|---|---:|
| Scoped orders | 99,092 |
| Observed distinct buyers | 95,774 |
| Recorded payments, BRL | R$ 15,944,480.57 |
| Eligible delivered orders | 96,203 |
| On-time deliveries | 89,672 |
| Late deliveries | 6,531 |
| Late delivery rate | 6.79% |
| On-time rate | 93.21% |
| Mean calendar delivery days | 12.48 |
| Reviewed orders | 98,330 |
| Average review score | 4.09 / 5 |
| Low review rate | 14.63% |

- SP and RJ account for 50.71% of late-delivery volume; AL has the highest late rate among states with at least 300 eligible deliveries (21.46%).
- Among reviewed orders, 62.42% of late orders have scores 1–2 vs. 9.25% of on-time orders. Association, not causation.
- Credit cards account for 78.36% of recorded payment values (not net revenue).
- Item and payment rows are preaggregated independently before joining to avoid fan-out.

## Power BI dashboard design previews

![Delivery Operations design preview](Evidence/PowerBI/DeliveryOperations_Preview.png)

![Customer & Payments design preview](Evidence/PowerBI/CustomerPayments_Preview.png)

The images above use actual computed values, but are not screenshots from Power BI Desktop. The editable project is included and its definition JSON was validated against official public schemas; Desktop refresh, rendering and DAX execution are still to be confirmed.

## Project files

- `Report/Olist - Structured Portfolio Report.docx` (editable structured report; PDF also included)
- `Report/Olist - Pandas SQL and DAX Syntax.docx` (complete code and setup instructions)
- `Python/Olist_Intermediate_Analysis.ipynb` (10 executed cells with saved output)
- `Python/Pandas_Syntax.py` (same operations as standalone code)
- `SQL/Olist_10_Queries.sql` (10 SQL Server-compatible queries; also separate Q01–Q10 files)
- `SQL/Olist_Analysis.sqlite` (preloaded database for reproducibility)
- `PowerBI/OlistDelivery/OlistDelivery.pbip` (native editable Power BI Project; keep folders together)
- `PowerBI/DAX_Measures.txt` (17 measure definitions and formats)
- `CleanData/` (five order-level SQL staging tables plus four Power BI tables)
- `Evidence/` (10 executed SQL result grids and CSVs, 10 captured pandas-output images, two dashboard previews and model diagram)
- `GET_STARTED.md` (step-by-step workflow and screenshot checklist)

## Reproducibility and limitations

Pandas steps were executed via Python/IPython and captured in the notebook JSON. Exact analytical SQL was executed against SQLite using a dbo alias, then independently cross-checked in pandas; native SQL Server execution is not tested. The Power BI project includes embedded aggregate tables (no external paths) and native visuals; actual Power BI Desktop/DAX runtime validation remains outstanding. Historical data, coverage gaps, order status and payment/review limitations constrain interpretation. Recorded payment values are not revenue/profit, and seller-order exposures are not additive unique late orders. The 90-day cohorts use first observed purchases, not lifetime acquisition, and exclude same-day repeat purchases and first-observed cohorts after May 2018.

Credit: Olist, Kaggle. Dataset-derived files are modified, noncommercial CC BY-NC-SA 4.0 materials.
