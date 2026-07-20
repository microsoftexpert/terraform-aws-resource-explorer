# 🟧 AWS **Resource Explorer** Terraform Module
> **Turns on account-wide, multi-Region resource search** — one secure-by-default index plus keyed search views, with `default_view` opt-in only. Built for the AWS provider **v6.x**.

![Terraform](https://img.shields.io/badge/Terraform-%3E%3D%201.12-7B42BC)
![aws](https://img.shields.io/badge/aws-6.x-FF9900)
![module](https://img.shields.io/badge/module-v1.0.0-1F6FEB)
![type](https://img.shields.io/badge/type-composite-8957E5)
![resources](https://img.shields.io/badge/resources-2-2E7D32)

---

## 🧩 Overview

- 🔎 Creates one **AWS Resource Explorer index** per Region — `LOCAL` (this Region only) or `AGGREGATOR` (cross-Region search from this Region)
- 🗂️ Creates zero-or-more **search views**, each with its own optional filter, included-property list, and account/OU/organization scope
- 🔒 **Never silently promotes a view to the account's default search scope** — `default_view` defaults to `false` per view, an explicit opt-in
- 🏷️ Full `tags` / `tags_all` support on both the index and every view, merging over provider `default_tags`
- 🔗 Emits `id` + `arn` for the index and a keyed map of view `{ id, arn, default_view, tags_all }`

> 💡 **Why it matters:** an account with dozens of accounts and Regions is unsearchable by ARN, tag, or type until Resource Explorer is turned on — this module turns it on the way: least-surprise view defaults, full tagging, and one call per Region.

---

## ❤️ Support this project

If these Terraform modules have been helpful to you or your organization, I'd appreciate your support in any of the following ways:

- ⭐ **Star this repository** to help others discover this Terraform module.
- 🤝 **Connect with me on LinkedIn:** [linkedin.com/in/microsoftexpert](https://www.linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee:** [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

Whether it's a star, a professional connection, or a coffee, every gesture helps keep these modules actively maintained and continually improving. Thank you for being part of the community!

---

## 🗺️ Where this fits in the family

```mermaid
flowchart LR
 ORG["terraform-aws-organizations<br/>(Phase 7 — org/OU ARNs)"] -. "views[*].scope".-> RE
 RE["terraform-aws-resource-explorer"]:::current -->|arn| IAMPOL["Caller IAM policies<br/>scoping resource-explorer-2:*"]
 RE -->|views map: id / arn| DASH["Governance & audit tooling<br/>(saved searches, dashboards)"]
 RGRP["terraform-aws-resource-groups<br/>(Phase 8 sibling)"] -.-> RE

 classDef current fill:#FF9900,color:#fff
```

> ℹ️ Resource Explorer is deliberately a light-touch module: it consumes no
> `vpc_id`/`kms_key_arn`-style infrastructure identifiers from sibling modules.
> The only cross-module input is an optional Organizations ARN for a view's
> `scope`.

---

## 🧬 What this module builds

```mermaid
flowchart TD
 IDX["aws_resourceexplorer2_index.this<br/>type = LOCAL | AGGREGATOR"]:::current
 IDX -. "depends_on (implicit ordering)".-> VIEW
 VIEW["aws_resourceexplorer2_view.this<br/>for_each = var.views"]
 VIEW --> FILT["dynamic filters<br/>{ filter_string }"]
 VIEW --> INCL["dynamic included_property<br/>{ name = tags }"]

 classDef current fill:#FF9900,color:#fff
```

---

## ✅ Provider / Versions

- Terraform `>= 1.12.0`
- `hashicorp/aws` `>= 6.0, < 7.0`

---

## 🔑 Required IAM Permissions

| Action | Required for | Notes |
|---|---|---|
| `resource-explorer-2:CreateIndex`, `resource-explorer-2:GetIndex`, `resource-explorer-2:UpdateIndexType`, `resource-explorer-2:DeleteIndex` | Index lifecycle | `UpdateIndexType` only applies to LOCAL→AGGREGATOR promotion outside Terraform's replace-on-FORCE-NEW path |
| `resource-explorer-2:CreateView`, `resource-explorer-2:GetView`, `resource-explorer-2:UpdateView`, `resource-explorer-2:DeleteView`, `resource-explorer-2:ListViews` | View lifecycle | — |
| `resource-explorer-2:AssociateDefaultView`, `resource-explorer-2:GetDefaultView`, `resource-explorer-2:DisassociateDefaultView` | `default_view = true` handling | Only exercised when a view opts in |
| `resource-explorer-2:TagResource`, `resource-explorer-2:UntagResource`, `resource-explorer-2:ListTagsForResource` | Tagging (index + views) | — |
| `iam:CreateServiceLinkedRole` | First index creation in the account | Service `resource-explorer-2.amazonaws.com`; auto-creates `AWSServiceRoleForResourceExplorer` once per account, not per Region |

No `iam:PassRole` is needed — Resource Explorer has no execution-role concept.

---

## 📋 AWS Prerequisites

- **Per-Region opt-in.** Resource Explorer is off until an index is created; this module's `type` argument turns it on for the Region the caller's provider targets.
- **Singleton shape.** Only **one index per account per Region**, and only **one `AGGREGATOR` index across the entire account** (any Region) — a second aggregator call anywhere in the account fails `CreateIndex` even if `terraform plan` shows no local conflict.
- **Service-linked role.** `AWSServiceRoleForResourceExplorer` auto-creates on first index in the account.
- **Organizations integration is a separate layer.** Org-wide indexing (a delegated administrator account, automatic member-account discovery) is configured at the Organizations service, not by this module; `views[*].scope` only accepts an org/OU ARN once that integration already exists.
- **No `region` variable** — one Region per module call, via provider inheritance. Not a us-east-1 global-service module.
- **Quotas:** 1 index per account per Region; 1 aggregator index per account; 1,000 views per account per Region; search results capped at 1,000 matches per query (the `aws_resourceexplorer2_search` data source, out of scope here).

---

## 📁 Module Structure

```
terraform-aws-resource-explorer/
├── providers.tf # terraform + required_providers (aws >= 6.0, < 7.0); no provider {} block
├── variables.tf # type, views (map(object)), tags, timeouts
├── main.tf # aws_resourceexplorer2_index.this + aws_resourceexplorer2_view.this (for_each)
├── outputs.tf # id, arn, type, views, tags_all
├── README.md # this file
└── SCOPE.md # in/out-of-scope resources, IAM permissions, AWS prerequisites, gotchas
```

---

## ⚙️ Quick Start

```hcl
module "resource_explorer" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-resource-explorer?ref=v1.0.0"

  type = "LOCAL"

  views = {
    default = {
      default_view        = true
      included_properties = ["tags"]
    }
  }

  tags = {
    environment = "shared-services"
    owner       = "cloud-infrastructure"
  }
}
```

---

## 🔌 Cross-Module Contract

### Consumes

| Input | Type | Source module |
|---|---|---|
| `views[*].scope` | `string` (root account/OU/organization ARN) | `terraform-aws-organizations` (Phase 7), when scoping a view beyond the current account |

### Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` | Index id (its ARN; provider-deprecated in favor of `arn`) | downstream references |
| `arn` | Index ARN — cross-resource reference type | IAM policies scoping `resource-explorer-2:*` |
| `type` | The index type (`LOCAL` or `AGGREGATOR`) | governance/audit, conditional root-module logic |
| `views` | Map of `{ id, arn, default_view, tags_all }` keyed by the `views` map key | search tooling, dashboards referencing a specific view ARN |
| `tags_all` | All tags on the index incl. provider `default_tags` | governance/audit |

---

## 📚 Example Library

<details><summary><strong>1 · Minimal LOCAL index, no views</strong></summary>

```hcl
module "resource_explorer" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-resource-explorer?ref=v1.0.0"

  type = "LOCAL"
}
```
</details>

<details><summary><strong>2 · Minimal index with a single default view</strong></summary>

```hcl
module "resource_explorer" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-resource-explorer?ref=v1.0.0"

  type = "LOCAL"

  views = {
    default = {
      default_view = true
    }
  }
}
```
</details>

<details><summary><strong>3 · AGGREGATOR index (cross-Region search home)</strong></summary>

```hcl
module "resource_explorer_aggregator" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-resource-explorer?ref=v1.0.0"

  # Only one AGGREGATOR index may exist across the whole account — this module
  # call should be the single, deliberate exception, typically in the region
  # your organization already treats as "home" (e.g. us-east-1 or the account's
  # primary operating Region).
  type = "AGGREGATOR"

  views = {
    default = {
      default_view = true
    }
  }

  tags = {
    role = "account-wide-search-home"
  }
}
```
</details>

<details><summary><strong>4 · Multiple views scoped by resource type</strong></summary>

```hcl
module "resource_explorer" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-resource-explorer?ref=v1.0.0"

  type = "LOCAL"

  views = {
    all = {
      default_view = true
    }
    ec2_only = {
      filters = {
        filter_string = "resourcetype:ec2:instance"
      }
    }
    s3_only = {
      filters = {
        filter_string = "resourcetype:s3:bucket"
      }
    }
  }
}
```
</details>

<details><summary><strong>5 · View with included_properties (tags in search results)</strong></summary>

```hcl
module "resource_explorer" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-resource-explorer?ref=v1.0.0"

  type = "LOCAL"

  views = {
    tagged_search = {
      default_view        = true
      included_properties = ["tags"]
    }
  }
}
```
</details>

<details><summary><strong>6 · tags example — merges with provider default_tags</strong></summary>

```hcl
# Root provider block (caller's concern, not this module's):
# provider "aws" {
# default_tags {
# tags = {
# managed_by = "terraform"
# cost_center = "shared-services"
# }
# }
# }

module "resource_explorer" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-resource-explorer?ref=v1.0.0"

  type = "LOCAL"

  tags = {
    # Resource-level tags win over default_tags on key conflict.
    cost_center = "governance"
    data_class  = "internal"
  }

  views = {
    default = {
      default_view = true
      tags = {
        # Per-view tags merge over (and win against) the module-level tags above.
        purpose = "account-wide-search"
      }
    }
  }
}

# module.resource_explorer.tags_all merges: provider default_tags
# + module tags (win on conflict) — view tags_all further layers per-view tags.
```
</details>

<details><summary><strong>7 · Secure-by-default opt-out — promote a second view to default (blocked)</strong></summary>

```hcl
# secure-by-default: default_view defaults to false per view, so promoting
# a view is always an explicit, single opt-in. Two default views is rejected
# at plan time by this module's validation:

module "resource_explorer_invalid" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-resource-explorer?ref=v1.0.0"

  type = "LOCAL"

  views = {
    a = { default_view = true }
    b = { default_view = true } # plan-time error: only one default_view = true allowed
  }
}

# The supported opt-in is exactly one view with default_view = true:
module "resource_explorer_valid" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-resource-explorer?ref=v1.0.0"

  type = "LOCAL"

  views = {
    a = { default_view = true }
    b = { default_view = false }
  }
}
```
</details>

<details><summary><strong>8 · Organization-scoped view</strong></summary>

```hcl
module "resource_explorer" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-resource-explorer?ref=v1.0.0"

  type = "AGGREGATOR"

  views = {
    org_wide = {
      default_view = true
      scope        = "arn:aws:organizations::123456789012:organization/o-exampleorgid"
    }
  }
}
```
</details>

<details><summary><strong>9 · for_each pattern — one index per Region via provider aliases</strong></summary>

```hcl
locals {
  regions = {
    use1 = { provider_alias = "aws.use1", type = "AGGREGATOR" }
    usw2 = { provider_alias = "aws.usw2", type = "LOCAL" }
    euw1 = { provider_alias = "aws.euw1", type = "LOCAL" }
  }
}

module "resource_explorer_use1" {
  source    = "git::https://github.com/microsoftexpert/terraform-aws-resource-explorer?ref=v1.0.0"
  providers = { aws = aws.use1 }
  type      = "AGGREGATOR"
  views     = { default = { default_view = true } }
}

module "resource_explorer_usw2" {
  source    = "git::https://github.com/microsoftexpert/terraform-aws-resource-explorer?ref=v1.0.0"
  providers = { aws = aws.usw2 }
  type      = "LOCAL"
  views     = { default = { default_view = true } }
}

# Note: this module itself takes no for_each — the caller composes one module
# call per Region/provider alias, since the index is a singleton per Region.
```
</details>

<details><summary><strong>10 · Custom timeouts</strong></summary>

```hcl
module "resource_explorer" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-resource-explorer?ref=v1.0.0"

  type = "LOCAL"

  timeouts = {
    create = "30m"
    delete = "10m"
  }
}
```
</details>

<details><summary><strong>11 · Filter narrowing to a single account within an aggregator view</strong></summary>

```hcl
module "resource_explorer" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-resource-explorer?ref=v1.0.0"

  type = "AGGREGATOR"

  views = {
    prod_account_only = {
      filters = {
        filter_string = "account:123456789012"
      }
      included_properties = ["tags"]
    }
  }
}
```
</details>

<details><summary><strong>12 · import block — bring an existing index and view under management</strong></summary>

```hcl
import {
  to = module.resource_explorer.aws_resourceexplorer2_index.this
  id = "arn:aws:resource-explorer-2:us-east-1:123456789012:index/6047ac4e-207e-4487-9bcf-cb53bb0ff5cc"
}

import {
  to = module.resource_explorer.aws_resourceexplorer2_view.this["default"]
  id = "arn:aws:resource-explorer-2:us-east-1:123456789012:view/default/e0914f6c-6c27-4b47-b5d4-6b28381a2421"
}
```
</details>

<details><summary><strong>13 · End-to-end composition — org-wide aggregator + IAM policy consuming the ARN</strong></summary>

```hcl
module "resource_explorer" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-resource-explorer?ref=v1.0.0"

  type = "AGGREGATOR"

  views = {
    org_default = {
      default_view        = true
      included_properties = ["tags"]
      scope               = "arn:aws:organizations::123456789012:organization/o-exampleorgid"
    }
    ec2_audit = {
      filters = {
        filter_string = "resourcetype:ec2:instance"
      }
    }
  }

  tags = {
    role = "account-wide-search-home"
  }
}

module "resource_explorer_readonly_policy" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-policy?ref=v1.0.0"

  name = "resource-explorer-readonly"

  policy_document = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "ResourceExplorerReadOnly"
        Effect   = "Allow"
        Action   = ["resource-explorer-2:Search", "resource-explorer-2:GetView", "resource-explorer-2:ListViews"]
        Resource = [module.resource_explorer.arn, module.resource_explorer.views["org_default"].arn]
      }
    ]
  })
}

output "resource_explorer_arn" {
  value = module.resource_explorer.arn
}

output "resource_explorer_views" {
  value = module.resource_explorer.views
}
```
</details>

---

## 📥 Inputs

**Core**
- `type` *(string, required, FORCE-NEW)* — `LOCAL` or `AGGREGATOR`

**Views**
- `views` *(map(object), default `{}`)* — keyed search views; each entry supports `name`, `filters.filter_string`, `included_properties` (only `"tags"` valid), `default_view` (default `false`), `scope`, `tags`

**Tagging**
- `tags` *(map(string), default `{}`)* — applied to the index and merged into every view's tags

**Lifecycle**
- `timeouts` *(object, default `{}`)* — `create`/`update`/`delete` overrides for the index only (the view resource has no configurable timeouts)

---

## 🧾 Outputs

- `id` — index id (its ARN; provider-deprecated attribute, kept for the house `id`+`arn` standard)
- `arn` — index ARN (cross-resource reference type)
- `type` — the index type (`LOCAL` or `AGGREGATOR`)
- `views` — map keyed by the `views` input key, each value `{ id, arn, default_view, tags_all }`; empty map when `views = {}`
- `tags_all` — computed merge of the index's tags with provider `default_tags`

No output in this module is `sensitive` — Resource Explorer indexes ARNs/types/tags only, never secret material.

---

## 🧠 Architecture Notes

- **ARN format:** `arn:aws:resource-explorer-2:<region>:<account-id>:index/<index-id>` for the index; `arn:aws:resource-explorer-2:<region>:<account-id>:view/<view-name>/<view-id>` for each view.
- **`type` is FORCE-NEW.** Flipping `LOCAL` ↔ `AGGREGATOR` destroys and recreates the index, and every view depending on it (views require an index to exist).
- **`id` is provider-deprecated** on the index in favor of `arn` (identical value today) — `terraform validate` surfaces a deprecation warning; new wiring should prefer `arn`.
- **No attribute-level dependency between view and index.** The view's arguments never reference the index's `id`/`arn`, so the module renders an explicit `depends_on = [aws_resourceexplorer2_index.this]` on every view — mirroring the AWS provider's own documented example — rather than relying on an implicit reference Terraform can't see.
- **`tags` ↔ `tags_all` ↔ `default_tags`:** `var.tags` flows to the index and (merged with each view's own `tags`) to every view; `tags_all` is the provider-computed merge of resource tags over provider `default_tags`, with resource tags winning on key conflict. `default_tags` is set at the caller's provider block, never in this module.
- **Eventual consistency:** none observed beyond standard AWS control-plane propagation; index/view reads are typically consistent within seconds of apply.
- **Destroy ordering:** views must be destroyed before (or alongside) the index; Terraform's implicit `for_each` + explicit `depends_on` graph handles this automatically — no manual ordering needed at the root.
- **No `us-east-1` global-service requirement.** Each Region needs its own index if that Region's resources should be searchable; the `AGGREGATOR` index's cross-Region reach is a Resource Explorer service behavior, not a Terraform provider-region concern.

---

## 🧱 Design Principles

- **`default_view` defaults to `false` on every view.** Opt-out variable: set `default_view = true` on exactly one view — enforced by a plan-time validation that rejects more than one.
- **Unfiltered by default, narrow deliberately.** `filters` is `null` unless the caller supplies a `filter_string`; there is no secure-vs-insecure axis here, just least-surprise (a view returns everything until scoped).
- **`included_properties` closed to the schema's only valid value (`"tags"`).** Blocks a typo from reaching `CreateView` rather than failing at apply.
- **Full tagging on every taggable resource** (index + views), with per-view tags layered over module tags, consistent with the rest of the AWS library.
- **No secrets, no credentials, no `region` variable** — Resource Explorer indexes are metadata-only; the module carries no encryption/opt-out axis because the provider schema exposes none for this resource pair.

---

## 🚀 Runbook

```powershell
cd C:\GitHubCode\newawsmodules\terraform-aws-resource-explorer
terraform init -backend=false
terraform validate
terraform fmt -check
```

> ⚠️ `terraform plan`/`apply` require valid AWS credentials (`AWS_PROFILE` / SSO
> session / OIDC role) and a target Region via the caller's provider block.
> Always pin the module source with `?ref=v1.0.0` — never a branch.

```powershell
terraform plan
terraform apply
terraform output
```

---

## 🧪 Testing

- `terraform init -backend=false && terraform validate && terraform fmt -check` — the offline structural gate; passes with zero errors (one expected provider deprecation warning on the index `id` attribute).
- Recommended live smoke test (non-production account, least-privilege role): apply with `type = "LOCAL"` and one `default_view = true` view, confirm `aws resourceexplorer2 get-index` shows `State = ACTIVE`, then destroy.
- `pwsh C:\GitHubCode\Scripts\validate_all_modules.ps1` runs the shared `tflint` + `checkov` pass across every `terraform-aws-*` module including this one.

---

## 💬 Example Output

```
$ terraform apply

Plan: 2 to add, 0 to change, 0 to destroy.

module.resource_explorer.aws_resourceexplorer2_index.this: Creating...
module.resource_explorer.aws_resourceexplorer2_index.this: Creation complete after 4s [id=arn:aws:resource-explorer-2:us-east-1:123456789012:index/6047ac4e-207e-4487-9bcf-cb53bb0ff5cc]
module.resource_explorer.aws_resourceexplorer2_view.this["default"]: Creating...
module.resource_explorer.aws_resourceexplorer2_view.this["default"]: Creation complete after 2s [id=arn:aws:resource-explorer-2:us-east-1:123456789012:view/default/e0914f6c-6c27-4b47-b5d4-6b28381a2421]

Apply complete! Resources: 2 added, 0 changed, 0 destroyed.

Outputs:

arn = "arn:aws:resource-explorer-2:us-east-1:123456789012:index/6047ac4e-207e-4487-9bcf-cb53bb0ff5cc"
type = "LOCAL"
views = {
 "default" = {
 "arn" = "arn:aws:resource-explorer-2:us-east-1:123456789012:view/default/e0914f6c-6c27-4b47-b5d4-6b28381a2421"
 "default_view" = true
 "id" = "arn:aws:resource-explorer-2:us-east-1:123456789012:view/default/e0914f6c-6c27-4b47-b5d4-6b28381a2421"
 "tags_all" = {}
 }
}
```

---

## 🔍 Troubleshooting

- **Tag drift from `default_tags` overlap** — if a key appears in both the caller's provider `default_tags` and this module's `tags`/per-view `tags`, the resource-level value wins; check `tags_all` on the affected output to see the merged result rather than assuming drift is a bug.
- **Credential-chain failures on `plan`/`apply`** — Resource Explorer calls require a valid AWS identity (`AWS_PROFILE`, SSO session, or OIDC role); `terraform validate`/`fmt` never need credentials, so a clean `validate` with a failing `plan` almost always means the credential chain, not the module.
- **`CreateIndex` fails with a conflict** — either an index already exists in this Region (only one per account per Region), or you're creating a second `AGGREGATOR` index somewhere else in the account (only one per account, account-wide). Check other Regions/root modules before assuming this call is wrong.
- **`region` confusion** — this module has no `region` variable; it always targets the Region of the provider (or provider alias) passed to the module call. To manage multiple Regions, call the module once per Region with distinct provider aliases (see Example 9).
- **IAM permission denials** — confirm the executing role has every action in `## Required IAM permissions` above; `iam:CreateServiceLinkedRole` is only needed the very first time an index is created anywhere in the account.
- **Destroy-ordering surprises** — if you see the view failing to delete because the index appears "still needed," check for another Terraform root or console change that added a second view outside this module's state; the module itself handles view-before-index ordering automatically via `depends_on`.
- **Deprecation warning on the `id` output** — expected; the provider deprecated `aws_resourceexplorer2_index.id` in favor of `arn`. Both carry the same value today; prefer `arn` for new references.

---

## 🔗 Related Docs

- Terraform Registry — `aws_resourceexplorer2_index` resource reference
- Terraform Registry — `aws_resourceexplorer2_view` resource reference
- Terraform Registry — `aws_resourceexplorer2_search` data source reference (out of scope for this module)
- AWS Resource Explorer User Guide — turning on cross-Region search using an aggregator index
- AWS Resource Explorer User Guide — search query syntax reference
- AWS Resource Explorer User Guide — managing views, including the default-view concept

---

> 🧡 *"Infrastructure as Code should be standardized, consistent, and secure."*
