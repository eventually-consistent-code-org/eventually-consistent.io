#***************************************************************************
# The deploy role: what a deploy may do, and who may be a deploy
#***************************************************************************
#
# No long-lived keys. The deploy workflow proves who it is with a token
# GitHub signs for that one job. The role wants three things from that
# token, all exact, no wildcard:
#
#   aud  the token was made for AWS
#   sub  this repository, this environment. The repository is written with
#        its owner's id and its own, the way this repository's tokens carry
#        it (seen in a refused run, 2026-12-22). A name can be given up and
#        taken by someone else; an id cannot.
#   ref  the run was started from the release branch
#
# Why ref as well as sub: sub names the environment, not the branch. Left
# at that, a workflow on any branch that declares the environment could
# ask, and only the environment's own rules in GitHub would stand in the
# way. With ref pinned, the workflow file that runs is the one on the
# release branch, and getting a file there takes a merge. The environment's
# rules (that branch only, a required reviewer) are still a setup step in
# docs/deploy.md: two locks, kept by two different systems.
#
# Not bound: which workflow file. GitHub documents job_workflow_ref for
# reusable workflows only, so pinning it for an ordinary one would be a
# guess that could lock the role (as of 2026-12-19, GitHub's OIDC
# reference and the IAM condition keys reference).
#
# This role cannot change infrastructure. Plans and applies are run by the
# owner, by hand.

locals {
  github_oidc_provider_arn = (
    var.github_oidc_provider_arn != "" ? var.github_oidc_provider_arn :
    one(aws_iam_openid_connect_provider.github[*].arn)
  )
}

resource "aws_iam_openid_connect_provider" "github" {
  count = var.github_oidc_provider_arn == "" ? 1 : 0

  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

data "aws_iam_policy_document" "deploy_trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [local.github_oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    # Exactly one subject: this repository, this environment. No wildcard.
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:${var.github_repository}:environment:${var.github_environment}"]
    }

    # And only a run started from the release branch.
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:ref"
      values   = [var.github_ref]
    }
  }
}

resource "aws_iam_role" "deploy" {
  name                 = "${var.project}-deploy"
  description          = "Uploads a built site and its artifact, and invalidates the cache. Nothing else."
  assume_role_policy   = data.aws_iam_policy_document.deploy_trust.json
  max_session_duration = 3600
}

data "aws_iam_policy_document" "deploy" {
  statement {
    sid       = "ListBothBuckets"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.site.arn, aws_s3_bucket.artifacts.arn]
  }

  # Write and read, never delete: a deploy cannot remove a file, and an
  # overwritten one is still there as an older version. In the artifact
  # bucket a saved release cannot be overwritten either (see storage.tf).
  statement {
    sid       = "ReadAndWriteObjects"
    actions   = ["s3:GetObject", "s3:PutObject"]
    resources = ["${aws_s3_bucket.site.arn}/*", "${aws_s3_bucket.artifacts.arn}/*"]
  }

  statement {
    sid       = "InvalidateThisDistribution"
    actions   = ["cloudfront:CreateInvalidation", "cloudfront:GetInvalidation"]
    resources = [aws_cloudfront_distribution.site.arn]
  }
}

resource "aws_iam_role_policy" "deploy" {
  name   = "deploy"
  role   = aws_iam_role.deploy.id
  policy = data.aws_iam_policy_document.deploy.json
}
