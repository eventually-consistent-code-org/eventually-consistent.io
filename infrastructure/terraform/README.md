# Infrastructure

The AWS side of the site, as code: a private bucket, a CloudFront
distribution, one edge function, security headers, budget alarms and a
deploy role. Run with OpenTofu (the 1.13 line); the folder is named for the
language.

**Stage 0 is applied (2026-12-20), and nothing past it:** a staging site on
a `cloudfront.net` address, a firewall with no rules, no certificate, no
DNS change. It is on pay-as-you-go; the Free plan refused it (see step 6
in the deploy doc). How it is meant
to be used, stage by stage, is in [docs/deploy.md](../../docs/deploy.md). What it would cost is
in [docs/cost.md](../../docs/cost.md).

```bash
scripts/check-infra.sh        # validates and plans it, without an account
```

| File | What is in it |
| --- | --- |
| `versions.tf` | The pinned tool and provider, and where state lives |
| `variables.tf` | The four stage switches, all off by default |
| `storage.tf` | The site bucket and the artifact bucket, both private |
| `cdn.tf` | The distribution, the cache policy, the headers and the edge function |
| `certificate.tf` | The certificate and its validation records (stages 1 and 2) |
| `dns.tf` | The cutover: three records, off by default (stage 4) |
| `budget.tf` | One alarm per threshold |
| `iam.tf` | The deploy role and who may take it |
| `functions/` | The edge function, its generated redirect list and its tests |
| `bootstrap/` | The state bucket. Run once, by hand |

State, plans, `terraform.tfvars` and `backend.hcl` are ignored by git. The
two `.example` files hold placeholders only.
