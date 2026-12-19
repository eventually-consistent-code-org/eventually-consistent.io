#***************************************************************************
# Budget alarms: one per threshold, by email
#***************************************************************************
#
# The thresholds and the reasons for them are in docs/cost.md. A budget only
# counts what carries this project's tag, so the Project tag has to be
# switched on as a cost allocation tag in the billing console first. That is
# a one-time step by the account owner; this code cannot do it.

resource "aws_budgets_budget" "site" {
  for_each = var.budget_email == "" ? toset([]) : toset([for amount in var.budget_thresholds : tostring(amount)])

  name         = "${var.project}-${each.value}-usd"
  budget_type  = "COST"
  limit_amount = each.value
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  cost_filter {
    name   = "TagKeyValue"
    values = [format("user:Project$%s", var.project)]
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 80
    threshold_type             = "PERCENTAGE"
    notification_type          = "FORECASTED"
    subscriber_email_addresses = [var.budget_email]
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.budget_email]
  }
}
