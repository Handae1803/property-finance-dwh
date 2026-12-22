{% docs budget_status %}
Traffic-light flag used on the budget dashboard.

| Value | Rule |
| --- | --- |
| Over budget | Expense code, actual above 105% of budget |
| Below target | Revenue code, actual below 95% of budget |
| On track | Everything else |
{% enddocs %}

{% docs aging_bucket %}
Age of the unpaid balance on `var('as_of_date')`, counted from the due date (15th of the fee month).

| Value | Rule |
| --- | --- |
| Paid | Nothing outstanding |
| Not due | Due date is on or after the reporting date |
| 1-30 days | 1 to 30 days past due |
| 31-90 days | 31 to 90 days past due |
| Over 90 days | More than 90 days past due |
{% enddocs %}

{% docs revenue_actual %}
Revenue actual is the cash **received** in the month, including late payments for earlier fee months and prepayments,
split across fee codes by that month's billing mix. Billing (accrual) stays in `fct_billing` and the receivables models.
Expense actual is **approved** spending, booked in the month it belongs to.
{% enddocs %}
