#***************************************************************************
# Variables
#***************************************************************************
#
# The four switches below are the stages of the move, in order. All four are
# off by default, and with all four off this code touches no certificate and
# no DNS record: it builds a private bucket and a distribution on a
# cloudfront.net address, which is the staging site.
#
#   request_certificate   ask for the certificate
#   validate_with_dns     add the certificate's validation records (changes
#                         where nothing points)
#   attach_domain         put the domain and the certificate on the
#                         distribution
#   cutover_dns           point the apex and www at the distribution. This is
#                         the production cutover

variable "project" {
  description = "Short name used in resource names and in the Project tag."
  type        = string
  default     = "eventually-consistent-io"
}

variable "domain_name" {
  description = "The apex domain the site answers on. www is redirected to it."
  type        = string
  default     = "eventually-consistent.io"
}

variable "hosted_zone_id" {
  description = "Route 53 hosted zone for the domain. Only needed by validate_with_dns and cutover_dns."
  type        = string
  default     = ""
}

variable "request_certificate" {
  description = "Stage 1: request the certificate for the apex and www."
  type        = bool
  default     = false
}

variable "validate_with_dns" {
  description = "Stage 2: create the certificate's validation records in the hosted zone."
  type        = bool
  default     = false
}

variable "attach_domain" {
  description = "Stage 3: put the domain names and the certificate on the distribution."
  type        = bool
  default     = false
}

variable "cutover_dns" {
  description = "Stage 4: point the apex and www at the distribution. Production cutover."
  type        = bool
  default     = false
}

variable "content_security_policy" {
  description = "Sent as Content-Security-Policy-Report-Only until it has been watched for a while."
  type        = string
  default     = "default-src 'self'; script-src 'self' 'unsafe-inline' https://gc.zgo.at; style-src 'self' 'unsafe-inline'; img-src 'self' data: https://eventually-consistent.goatcounter.com; connect-src 'self' https://eventually-consistent.goatcounter.com; base-uri 'self'; form-action 'self'; frame-ancestors 'none'"
}

variable "budget_email" {
  description = "Where budget alarms are sent. Leave empty and no budget is created."
  type        = string
  default     = ""
}

variable "budget_thresholds" {
  description = "Monthly amounts in US dollars, one alarm each. See docs/cost.md."
  type        = list(number)
  default     = [5, 15, 30]
}

variable "github_repository" {
  description = "The repository whose deploy workflow may take the deploy role, as GitHub writes it in a token: owner@id/name@id."
  type        = string
  # Read it back: gh api repos/<owner>/<name>/actions/oidc/customization/sub
  default = "eventually-consistent-code-org@343333063/eventually-consistent.io@1274229125"

  validation {
    condition     = can(regex("^[A-Za-z0-9-]+@[0-9]+/[A-Za-z0-9._-]+@[0-9]+$", var.github_repository))
    error_message = "github_repository has to carry both ids: owner@id/name@id, no wildcard."
  }
}

variable "github_environment" {
  description = "The GitHub environment the deploy job has to run in to take the deploy role."
  type        = string
  default     = "aws-production"
}

variable "github_ref" {
  description = "The one git ref a run has to be started from to take the deploy role."
  type        = string
  default     = "refs/heads/main"

  validation {
    condition     = can(regex("^refs/heads/[A-Za-z0-9._/-]+$", var.github_ref))
    error_message = "github_ref has to be one branch, written out: refs/heads/<name>, no wildcard."
  }
}

variable "github_oidc_provider_arn" {
  description = "An account holds one GitHub OIDC provider. Name an existing one here, or leave empty to create it."
  type        = string
  default     = ""
}
